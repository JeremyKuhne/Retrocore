; rom: $C000-$CFFF sha256=25f3b915e0cf0b08fb30bc9f2d0cfb8a628cd70c5456a9eb2e65579dcfd4262f
; data: $C028-$C3E3
; data: $C54F-$C566
; data: $C83D-$C847
; data: $CC74-$CC7A
; data: $CFFE-$CFFF
;; The names of the Deluxe RS-232 Program Pak's ROM, $C000-$CFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M6809

;; A host's enquiry, ENQ, which the terminal answers.
ENQUIRY = 5

;; Where Y points in the work area: past its first 17 bytes, so most of it is reached with short offsets.
WORK_BASE = 17

;; The control bits of a seven-bit word, with the menu's W.
CONTROL_SEVEN_BITS = 32

;; What <SendCharacter> keeps in the receive buffer when the ACIA never takes a character.
SEND_FAILED = 36

;; In an option's text, after the '=' it shows: the offset in `Work` of a field whose text follows it.
TEXT_FIELD = 61

;; A packet's type: the host asks for one of the terminal's pages.
PACKET_REQUEST = 82

;; A blank on the text screen: the VDG's space.
SCREEN_BLANK = 96

;; The size of the work area, which <Initialize> takes just below BASIC's strings in use.
WORK_SIZE = 102

;; What a byte a receiver keeps is masked with: seven bits, or eight for machine code and semigraphics.
MASK_SEVEN_BITS = 127

;; A blank in semigraphics: a black graphics block.
GRAPHICS_BLANK = 128

;; What ends <Options>.
OPTIONS_END = 128

;; SKIPF
TK_SKIPF = 163

;; +
TK_PLUS = 171

;; What <TerminalActive> holds while the terminal runs.
TERMINAL_ACTIVE = 205

;; The line input buffer's length, 250.
;;
;; See: <LINBUF>, <LINEIN>
LBUFMX = 250

;; No character for the key.
KEY_NONE = 255

;; In an option's text: a label from <Labels> follows, as its offset from there.
TEXT_LABEL = 255

;; The terminal's work area, which Y points into. Its fields are offsets from Y. When the terminal starts again, the
;; settings before <Work::SCREEN_START> (the line feeds, the blank, the baud rate, the mask and the word length)
;; keep their values, and <Initialize> clears the rest: the other settings come back half duplex, no parity, one
;; stop bit, upper case only and MODEM I.
.scope Work

;; Whether a carriage return also moves down a line: $FF, ON, or 0, OFF, the menu's L.
AUTO_LINE_FEED = -16

;; What a cleared screen is filled with: <SCREEN_BLANK>, or <GRAPHICS_BLANK> in semigraphics.
BLANK = -15

;; What a character received is masked with: <MASK_SEVEN_BITS>, or $FF for eight bits.
RECEIVE_MASK = -13

;; The first byte of the page being written to.
SCREEN_START = -11

;; Where the next character goes.
CURSOR = -7

;; Nonzero while the cursor does not blink.
CURSOR_HELD = -3

;; The keys held with the one pressed: 1 SHIFT, 2 the down arrow, which is the terminal's control key.
MODIFIERS = -2

;; Nonzero for upper and lower case; 0 for upper case only, the menu's U.
LOWERCASE = -1

;; The sum of the machine code sent or received; $FF after a receive whose sum is wrong.
CHECKSUM = 0

;; Where the line is: the column after the last character written, which is 0 only when that character filled its
;; line; negated by a carriage return without a line feed. Other control characters leave it.
COLUMN = 4

;; Nonzero while <ReadReceived> waits a while for a character.
WAITING = 14

;; Counted down by each <ENQUIRY> the host sends, so nonzero once one has come (until the 256th): from then a key
;; pressed while the carrier is lost starts the review of the pages rather than being sent.
ENQUIRY_ANSWERED = 17

;; The rows each column read last, column 0 at the last byte.
KEY_ROWS = 20

;; Nonzero while a field takes a *, a dial's pause.
STAR_ALLOWED = 31

.endscope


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

;; SWI3's JMP, which `VECTRS` sends SWI3 to.
;;
;; Color BASIC leaves it; Disk BASIC uses it.
;; See: `VECTRS`
SW3VEC = $0100

;; SWI2's JMP, which `VECTRS` sends SWI2 to.
;;
;; See: `VECTRS`
SW2VEC = $0103

;; Whether the terminal's interrupt handler owns the ACIA: <TERMINAL_ACTIVE> in the high byte of the address in
;; <SW2VEC>'s JMP, and anything else when BASIC runs.
TerminalActive = $0104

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

;; Where the terminal keeps the address Y holds, <WORK_BASE> bytes into its work area: the address in <RVEC24>, the
;; hook Color BASIC's listing of a line goes through (<DETOK>).
WorkPointer = $01A7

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

;; The screen byte the menu's phone number prompt ends on, row 14's last column, which it clears before finding the
;; prompt's question mark.
MenuPromptEnd = $05DF

;; Where Extended Color BASIC's ROM starts, when one is fitted: it begins with EX.
;;
;; `COLDST` looks for EX here and, when it finds it, jumps to the ROM's start after it, $8002, so Extended BASIC
;; signs on instead.
;; See: `COLDST`
EXBAS = $8000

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

;; Starts the terminal: EXEC &HC000, as the manual says, or EXEC 49152.
Start = $C000

;; Puts a character the ACIA has received into the receive buffer: the FIRQ the ACIA's interrupt raises through CART
;; and PIA 1's CB1, and SWI, which the program uses to take a character while it waits for something else.
;;
;; While <TerminalActive> is not <TERMINAL_ACTIVE>, it only reads the ACIA's data and status to let the interrupt go.
;; A character that came with an overrun is dropped. Reading PIA 1's port B clears CB1's flag.
;; Keeps: A, B, X, Y, U
InterruptHandler = $C003

;; The Protocol Menu's options, which <ShowMenu> shows and <CycleOption> steps through: each is a field and a value
;; (`Option`), then the text the menu shows when the field holds the value, ending with a zero. In the text, a
;; <TEXT_LABEL> byte brings in a label from <Labels>, and '=' a field's own text (<TEXT_FIELD>). The options of a
;; field follow one another in the order a key steps through them; <OPTIONS_END> ends the table.
Options = $C028

;; The version line, which the menu shows at its foot.
Version = $C207

;; A line nothing shows, and with no zero after it.
AllRightsReserved = $C227

;; The menu's prompt, above <Version>. BREAK is in lower case, which the VDG shows inverted.
MenuPrompt = $C23A

;; The menu's title.
Title = $C25A

;; Inherit: <Labels>
BaudRateLabel = $C275

;; Inherit: <Labels>
DuplexLabel = $C283

;; Inherit: <Labels>
WordLengthLabel = $C28E

;; Inherit: <Labels>
ParityLabel = $C29E

;; Inherit: <Labels>
StopBitsLabel = $C2A9

;; Inherit: <Labels>
AutoLineFeedLabel = $C2B7

;; Inherit: <Labels>
PhoneLabel = $C2CA

;; Inherit: <Labels>
EndingAddressLabel = $C2D5

;; Inherit: <Labels>
BasicProgramLabel = $C2EE

;; Where the offsets an option's text gives for a label count from: <BasicProgramLabel>'s second character, so that
;; every label is within a signed byte of it.
Labels = $C2EF

;; Inherit: <Labels>
ReceiveCodeLabel = $C2FD

;; Inherit: <Labels>
StartingAddressLabel = $C314

;; Inherit: <Labels>
TransmitCodeLabel = $C32D

;; What the terminal answers ESC I with: VIDTEX's identification of a terminal, then a carriage return.
TerminalId = $C345

;; What each key sends, three bytes a key: alone, with SHIFT, and with the down arrow (`Key`). The keys are in
;; <ReadKey>'s order, the row times eight plus the column: @ and the letters, the arrows and the space bar, the digits
;; and the punctuation, then ENTER, CLEAR and BREAK. Codes from $F5 up are the terminal's own (the KEY_ codes), and
;; <KEY_NONE> is no character.
KeyTable = $C34B

;; Fills the rest of a line with the blank in <Work::BLANK>.
;; In: U = where on the screen to start
;; Out: U = the start of the next line, A = the blank, B = 0
;; Keeps: X, Y
ClearToLineEnd = $C3E4

;; Writes a character at the cursor, moving it on and scrolling the page up when it passes the end.
;;
;; Form feed clears the page and homes the cursor (<ClearPage>). A tab moves to the next column that is a multiple of
;; 8, and a backspace moves back one, erasing that character with the one under the cursor, but not past the page's
;; start. A carriage return without <Work::AUTO_LINE_FEED> blanks the rest of the line and goes back to its
;; start; with it, it also moves down a line, as a line feed does. Right after a line filled to its end, which has
;; moved down already, the first carriage return or line feed does not move again. Other control characters are
;; ignored. Others are written in the VDG's codes: lower case as the inverted letters, and bytes from $80 as they
;; are, semigraphics.
;; In: A = the character
;; Out: Work::CURSOR = after it, Work::COLUMN = see <Work::COLUMN>
;; Keeps: A, B, X, Y, U
ShowCharacter = $C3F2

;; Clears the page with the blank in <Work::BLANK> and puts the cursor at its start.
;; Entry:
;;   Fill = fills from the cursor to the page's end; A, X and U are on the stack
;; Out: Work::CURSOR = the page's start
;; Keeps: A, B, X, Y, U
ClearPage = $C483

.scope ClearPage

Fill = $C489

.endscope


;; Clears the page from the cursor to its end: ESC J.
;; Keeps: A, B, X, Y, U
ClearToPageEnd = $C495

;; Moves the page up a line and blanks its last line with text blanks.
;; Keeps: A, B, X, Y, U
ScrollUp = $C499

;; Moves a word cut off at the end of a line onto the next, before a character after it is written there.
;;
;; When a printable character is to go at a line's start, below a line that filled to its end, the characters after
;; that line's last blank are blanked out and written again at the cursor. A line with no blank is left as it is.
;; In: A = the character about to be written
;; Keeps: A, B, X, Y, U
WrapWord = $C4B8

;; Draws a picture on a two-color graphics page from run lengths: ESC G M, after <Escape> has set the 128 by 96 mode
;; on page 1.
;;
;; The page grows to the 1,536 bytes the mode shows. Each pair of characters is a run of black dots, then a run of
;; green ones, each its length plus 32 (a space is 0); the dots fill each byte from its top bit and each row of 16
;; bytes in turn. Two spaces end a row: the byte being built is stored as it is, its marker bit with it, and drawing
;; goes on at the next row's start. Form feed clears the picture and starts again at the top. Any other control
;; character ends the picture.
;; Out: zero = set when ESC ended it
;; Keeps: A, B, X, Y, U
ShowGraphics = $C4F2

;; The escape codes <Escape> knows: each is the character after ESC and its handler, as an offset from
;; <Escape::Identify>. The last is for any other character.
EscapeKeys = $C54F

;; Carries out a host's escape code, the characters after ESC: VIDTEX's codes, which CompuServe's hosts send.
;;
;; ESC I sends <TerminalId>. ESC K clears to the line's end and ESC J to the page's end; ESC H and ESC j clear the
;; page. ESC A, B, C and D move the cursor up, down, right and left, and ESC Y, then the row and the column each plus
;; 32, puts it there: the column is added to the row's start as a signed byte, so a large one reaches into the next row
;; or back, and only a place off the page is ignored. ESC G, then N, 4 or M, chooses text, semigraphics (where a
;; blank is a black block, and eight bits are kept), or a run-length picture (<ShowGraphics>); any other letter is
;; text. A picture ended by ESC goes on with the next escape code; one ended by another control character leaves
;; the terminal in semigraphics, since A then holds the '4' <StartAcia> leaves in it. Other codes are ignored.
;;
;; The characters read are not made upper case, and the cursor does not blink meanwhile. Each character read also
;; goes into the packet checksum, and is cleared from the receive buffer.
;; Entry:
;;   ReadCharacter = reads a character of the code into A; keeps B, X, Y, U
;;   Next = carries out the next code; B, X and U are on the stack and <Work::LOWERCASE> is lowered
;; Keeps: B, X, Y, U
Escape = $C567

.scope Escape

Next = $C56B

ReadCharacter = $C58F

Identify = $C596

.endscope


;; Sets what characters received are masked with, shows a page and starts the ACIA again: an ESC G mode.
;; In: A = the page, 0 to 7, B = the mask
;; Out: A = '4' (<StartAcia>'s value), B = <TERMINAL_ACTIVE>, X = <InterruptHandler>
;; Keeps: Y, U
SelectMode = $C628

;; Takes a packet from the host, after its DLE: B, a sequence digit, a type and its data, ETX and a checksum
;; (<AddToChecksum>). Control characters inside it are quoted with DLE (<SendPacketCharacter>).
;;
;; R P and a page number asks for one of the terminal's pages, which it sends (<SendPage>); P and a page number
;; sends a page of text, which replaces that page (<ReceivePagePacket>); D and a page number shows one. Each is
;; acknowledged with DLE and the sequence digit, or refused with NAK when its checksum is wrong. A packet of another
;; type is answered with a failure (<SendFailure>) and refused. Anything but B after the DLE is ignored.
;; Keeps: Y
ReceivePacket = $C634

;; Refuses a packet: sends NAK.
;; Out: A = NAK
;; Keeps: B, X, Y, U
SendRefusal = $C69C

;; Adds a character to a packet's checksum: rotates the checksum left a bit, its top bit coming around to the
;; bottom, then adds the character and the carry from that.
;; In: A = the character
;; Keeps: A, B, X, Y, U
AddToChecksum = $C6A2

;; Moves the sequence digit on, from '9' back to '0'.
;; Out: A = the new digit
;; Keeps: B, X, Y, U
NextSequence = $C6B3

;; Sends a character of a packet, adding it to the checksum: a control character other than ETX goes as DLE and the
;; character plus 64.
;; In: A = the character
;; Keeps: A, B, X, Y, U
SendPacketCharacter = $C6C1

;; Sends a packet's DLE B.
;; Keeps: A, B, X, Y, U
SendPacketStart = $C6DB

;; Tells the host its packet has failed: DLE B, the sequence digit and the next, which becomes the sequence, then
;; F, the page number, ETX and the checksum of those three.
;; Keeps: A, B, X, Y, U
SendFailure = $C6E9

;; Acknowledges a packet: sends DLE and the sequence digit.
;; Out: A = the sequence digit
;; Keeps: B, X, Y, U
SendAcknowledge = $C710

;; Reads a character of a packet, waiting for it, adds it to the checksum and makes it upper case unless
;; <Work::LOWERCASE> allows lower case.
;; Out: A = the character, zero = set for ETX
;; Keeps: B, X, Y, U
ReadPacketCharacter = $C71C

;; Finds the last character on the page that is not a blank.
;; Out: X = where it is, or the page's start, A = the character there
;; Keeps: B, Y, U
FindLastCharacter = $C728

;; Sends a page to the host as an H packet: DLE B, the next sequence digit, H, the page's text up to its last
;; character that is not a blank, ETX and the checksum. The page written to and the cursor are kept.
;; In: A = the page, 0 to 7
;; Keeps: A, X, Y, U
SendPage = $C735

;; Makes a page the one written to, with the cursor at its start: page n is at $0400 plus 512 times n.
;; In: A = the page, 0 to 7 (higher pages repeat them)
;; Entry:
;;   AtAddress = makes the page at an address the one written to (In: A = its high byte)
;; Out: A = the page's high byte, B = 0
;; Keeps: X, Y, U
SelectPage = $C777

.scope SelectPage

AtAddress = $C77C

.endscope


;; Shows a page: sets the SAM's video offset, its bits F0 to F5, to the page's address.
;; In: A = the page's high byte
;; Keeps: A, B, X, Y, U
ShowPage = $C78A

;; Shows a page the host names, which becomes the page written to: D, a page number, ETX and the checksum.
;; Out: zero = set when the checksum is right
DisplayPagePacket = $C7A0

;; Takes a page of text from the host: P, a page number, the text, ETX and the checksum. The page is cleared, and the
;; text is written on it with its escape codes, without being shown; it stays the page written to.
;; Out: zero = set when the checksum is right
ReceivePagePacket = $C7AE

;; Makes a page the one written to and shows it, when its number is 0 to 7; a higher number changes nothing.
;; In: A = the page
;; Keeps: A, X, Y, U
SelectAndShowPage = $C7CC

;; Reads a packet's page number.
;; Out: A = the page, 0 to 7
;; Keeps: B, X, Y, U
ReadPageNumber = $C7DB

;; Skips the rest of a packet to its ETX, then checks its checksum.
;; Entry:
;;   Check = checks the checksum, the ETX read
;; Out: zero = set when the checksum is right
;; Keeps: B, X, Y, U
SkipToPacketEnd = $C7E1

.scope SkipToPacketEnd

Check = $C7E6

.endscope


;; Reads a byte of a packet, waiting for it, and takes a DLE's quoted control character. The byte after a DLE is
;; waited for a while only: when none comes, A is the DLE less 64 and the carry is set.
;; Out: A = the byte
;; Keeps: B, X, Y, U
ReadPacketByte = $C7EE

;; Store and forward: shows page 3 for the user to write a message on, until BREAK, then copies it to page 6, where
;; the host can ask for it (<ReceivePacket>), and shows a cleared page 0. <Menu> then shows PLACE CALL,
;; unless a Modem II has a number to dial.
;; Keeps: A, B, X, Y, U
StoreAndForward = $C801

;; Makes a page the one written to, shows it and clears it.
;; In: A = the page, 0 to 7
;; Out: A = the page's high byte, B = 0
;; Keeps: X, Y, U
ShowClearPage = $C833

;; What <ShowPlaceCall> shows.
PlaceCallText = $C83D

;; Clears page 0 and shows PLACE CALL on it, once the page to forward is stored.
;; Keeps: A, B, X, Y, U
ShowPlaceCall = $C848

;; Reviews the eight pages, until BREAK: the down arrow shows the next page and the up arrow the one before, and
;; CLEAR prints the one shown (<PrintPage>). Page 0 is shown again at the end.
;; In: A = the key that started the review
;; Keeps: A, B, X, Y, U
Review = $C85E

.scope Review

Menu = $C884

.endscope


;; Turns a screen code into ASCII: the VDG's inverted letters into lower case, and semigraphics into spaces.
;; In: A = the screen code
;; Out: A = the character
;; Keeps: B, X, Y, U
ScreenToAscii = $C89D

;; Prints the page written to, its 16 lines, then six carriage returns. A key pressed stops it.
;; Keeps: A, B, X, Y, U
PrintPage = $C8B0

;; Prints a character once the printer is ready (<PrintReceived::Send>), or stops when a key is pressed. A key with no
;; code (<KEY_NONE>) does not stop it but takes the character's place, so $7F is printed.
;; In: A = the character
;; Out: zero = clear when a key stopped it, with A = the key
;; Keeps: B, X, Y, U
PrintCharacter = $C8D2

;; Checks that the printer is ready: its busy line, PIA 1's PB0, must read ready four times in a row, a bit time
;; apart.
;; Out: carry = set when it is busy
;; Keeps: A, B, X, Y, U
WaitForPrinter = $C8DF

;; Prints the next character received, when printing is on and the printer is ready.
;;
;; The character goes as seven bits: a zero and a line feed are not printed, and other control characters print as
;; carriage returns. It goes through the serial I/O port's PA1 as a start bit and eight bits, each two <BitDelay>s,
;; Color BASIC's printer rate, with interrupts off, then the stop bit, which stays until the next character. The COMB
;; that sets the carry also complements PIA 1's other bits, the DAC's, which stay so until the next character.
;; Entry:
;;   Send = prints the character in A; CC, A, B, X, Y and U are on the stack
;; Keeps: A, B, X, Y, U
PrintReceived = $C8F2

.scope PrintReceived

Send = $C90B

.endscope


;; Waits half a bit time at Color BASIC's printer rate, <LPTBTD>.
;; Out: X = 0
;; Keeps: A, B, Y, U
BitDelay = $C93E

;; Finds the next prompt on the menu, its question mark, and puts the cursor two places after it, where the field is
;; typed. The end of the menu's prompt line, where the cursor was left, is blanked first.
;; Out: U = Work::CURSOR = where the field starts, A = the question mark
;; Keeps: B, X, Y
FindPrompt = $C945

;; Turns a digit into its value.
;; In: B = the character
;; Out: B = its value, carry = set when it is not a digit
;; Keeps: A, X, Y, U
DigitValue = $C957

;; Reads a decimal number, skipping any $60s first, the screen's blanks.
;;
;; A number past 65535 is not always caught: the tens of the high byte past 255 are added to the low byte instead,
;; and a digit added to 65535 wraps.
;; In: U = the text, ending with a zero
;; Out: X = the number when the carry is clear; carry = set when a character other than a digit, or a number too big,
;;   stopped it
;; Keeps: A, B, Y, U
ParseNumber = $C964

;; Takes a field typed on the menu after its prompt (<FindPrompt>): digits, and a * for a pause where
;; <Work::STAR_ALLOWED> allows it, up to the line's end. ENTER ends it; the left arrow takes a digit back. Any other
;; key ends it and puts the cursor back at the field's start.
;; In: X = where the field goes
;; Out: carry = set when ENTER ended it after at least one character; the field ends with a zero
;; Keeps: A, B, X, Y, U
InputDigits = $C994

;; Shows the Protocol Menu on the page written to: the title, each option whose field holds its value (<Options>),
;; a line at a time, then the prompt and the version at the foot.
;; Keeps: A, B, X, Y, U
ShowMenu = $C9E1

;; Shows text up to a zero; a carriage return in it also moves down a line.
;; In: X = the text
;; Out: X = after its zero, A = 0
;; Keeps: B, Y, U
ShowText = $CA6B

;; Sets a field to the next option for a key: the option after the one the field holds, or the first for the key
;; after the last. A key no option has changes nothing.
;; In: A = the key
;; Keeps: A, B, X, Y, U
CycleOption = $CA79

;; The Protocol Menu: shows the options and takes keys until BREAK, then starts the mode chosen.
;;
;; The page shown is kept on the stack meanwhile, and printing stops. With a MODEM II, it asks for the phone number
;; the first time, which it dials when the menu is left. Machine code's modes ask for their addresses on the menu;
;; leaving an address out moves on to the next mode, as Z would. On BREAK, store and forward is done and its page put
;; aside, transfers of machine code are made and the menu comes back, and a BASIC program's transfer starts BASIC.
;; Otherwise the page comes back, and a Modem II dials a number just given; when it does not, PLACE CALL shows when a
;; page is waiting to be forwarded.
;; Keeps: A, B, X, Y, U
Menu = $CAAF

;; Starts the ACIA with the menu's settings and the terminal's interrupt handler.
;;
;; FIRQ and SWI go to <InterruptHandler>, PIA 1 lets CART interrupt on its falling edge, as the ACIA's active-low IRQ
;; pulls it down, and the ACIA is reset and set to the baud rate, word length, stop bits and parity, with DTR on and
;; its receiver interrupting. <TerminalActive> then lets the handler take characters, a SWI takes one already
;; waiting, and FIRQ is allowed; IRQ stays off.
;; Out: A = $34, B = <TERMINAL_ACTIVE>, X = <InterruptHandler>
;; Keeps: Y, U
StartAcia = $CBBC

;; Points at BASIC's console hooks, <RVEC3> and <RVEC4>, and the work area's copy of them.
;; Out: B = their size, X = <RVEC3>, U = the copy
;; Keeps: A, Y
PointAtHooks = $CBF7

;; Saves BASIC's console hooks in the work area.
;; Keeps: Y
SaveHooks = $CC00

;; Puts back BASIC's console hooks from the work area.
;; Out: X = after <RVEC4>
;; Keeps: Y
RestoreHooks = $CC0A

;; BASIC's console input while a program is received, after the first character: the next character received, or
;; the end of the transfer when a key is pressed (<EndBasicTransfer>).
;; Out: A = the character, returned to the routine that called BASIC's console input
NextBasicInput = $CC14

;; Ends a BASIC program's transfer: puts BASIC's console hooks back, waits a moment and returns to BASIC.
EndBasicTransfer = $CC28

;; BASIC's console input when a program is to be received, the first time BASIC asks: starts the ACIA again, and
;; returns the first character received, or a key pressed. From then <NextBasicInput> takes BASIC's input.
;; Out: A = the character or the key, returned to the routine that called BASIC's console input
FirstBasicInput = $CC31

;; Receive BASIC program: points BASIC's console input at <FirstBasicInput>, so what arrives is typed into BASIC, and
;; returns to BASIC.
ReceiveBasic = $CC51

;; BASIC's console output while LLIST sends a program: sends the character and shows it, and sets BASIC's printer
;; column to the character less 13, 0 after a carriage return. BASIC's own output of the character is skipped.
;; In: A = the character
;; Out: A = the character less 13
;; Keeps: B, X, Y, U
SendBasicOutput = $CC61

;; What <TypeLlist> types.
LlistText = $CC74

;; BASIC's console input when a program is to be sent: starts the ACIA again, then types LLIST a character at a time,
;; pausing between them. At its carriage return BASIC's console output goes to <SendBasicOutput>; when BASIC asks for
;; input again, LLIST is done, and the transfer ends (<EndBasicTransfer>).
;; Out: A = the character typed, returned to the routine that called BASIC's console input
;; Keeps: B, X, Y
TypeLlist = $CC7B

;; Transmit BASIC program: points BASIC's console input at <TypeLlist>, and returns to BASIC.
TransmitBasic = $CCA8

;; Transmit machine code: sends the bytes from the starting address to the ending address the menu took, each shown at
;; the cursor, then the negative of their sum, so that the receiver's sum comes to 0. A key pressed stops it, without
;; the sum. The addresses are used as <ParseNumber> leaves them, even when it stopped early. The mode goes back to the
;; terminal.
;; Keeps: A, B, X, Y, U
TransmitCode = $CCBB

;; Receive machine code: waits for the first byte, showing a block at the cursor, then stores each byte from the
;; starting address the menu took, showing it at the cursor, until none comes for a while. The last byte is the sum,
;; which is stored too: when the bytes do not add up to 0, or a key stopped it before the first, <Work::CHECKSUM> is
;; $FF, which the menu shows as a data error. A bad address receives nothing. The mode goes back to the terminal.
;; Keeps: A, B, Y, U
ReceiveCode = $CCFD

;; Dials the phone number on a Modem II, in eight bits without parity.
;;
;; It sends * until the modem echoes it, with a C between tries, then D, the number with each * as P, and X, each
;; followed by a wait. A key pressed while it waits for the echo stops it. The word length and parity come back
;; afterwards, but the duplex is set from the word length, a slip: after eight bits it is half, and after seven it is
;; $20, which the terminal takes as full but the menu neither shows nor steps with D until the terminal starts again.
;; Keeps: A, B, X, Y, U
Dial = $CD3B

;; Sends the modem a character, dropping anything received before, and waits a while for its answer.
;; In: A = the character
;; Out: zero = set when the modem echoed it
;; Keeps: A, B, X, Y, U
SendToModem = $CD84

;; Reads the keys held with the one pressed into <Work::MODIFIERS>: 1 for SHIFT, or else 2 for the down arrow, the
;; terminal's control key; never both, so the value picks one of <KeyTable>'s three columns.
;; Keeps: A, B, X, Y, U
ReadModifiers = $CD9E

;; Scans the keyboard for a key newly pressed, and gives its code from <KeyTable>, with SHIFT or the down arrow
;; (<ReadModifiers>) but not while the pages are reviewed.
;;
;; A key must read pressed ten times. SHIFT 0 changes the case, the control key with CLEAR turns printing on or off,
;; and the control key with BREAK sends a break while BREAK and the down arrow are held, after which the receiver's
;; interrupt stays off until the ACIA is started again; none of these gives a key. Letters are made upper case unless
;; <Work::LOWERCASE> allows lower case. When no key is pressed, the cursor blinks every 256 scans.
;; Out: A = the code and zero = clear for a key; zero = set for none, with A kept, or A = <KEY_NONE> for a key with no
;;   code
;; Keeps: B, X, Y, U
ReadKey = $CDC2

;; Blinks the cursor: shows the cursor block, keeping the screen byte it covers, or puts the byte back. While
;; <Work::CURSOR_HELD> is nonzero, it only puts the byte back.
;; Keeps: A, B, X, Y, U, CC
BlinkCursor = $CE65

;; Moves a pointer into the receive buffer back to its start when it has passed its end.
;; In: U = the pointer
;; Out: U = the pointer, inside the buffer
;; Keeps: A, B, X, Y
WrapBuffer = $CE85

;; Puts a character received into the receive buffer, for <InterruptHandler>. Nothing stops a full buffer from
;; going round onto characters not yet read.
;; In: A = the character
;; Keeps: A, B, X, Y, U
BufferReceived = $CE8E

;; Takes the next character from the receive buffer, masked with <Work::RECEIVE_MASK>. While <Work::WAITING> is
;; nonzero it waits a while for one; a character clears it.
;; Out: A = the character, zero and carry = clear; zero = set when there is none and it did not wait; carry = set
;;   when none came while it waited
;; Keeps: B, X, Y, U
ReadReceived = $CE9E

;; Makes a letter upper case, unless <Work::LOWERCASE> allows lower case.
;; In: A = the character
;; Out: A = the character
;; Keeps: B, X, Y, U, CC
Uppercase = $CEC5

;; Puts a character into the receive buffer as though it had been received, with interrupts off: what is typed in
;; half duplex, and <SEND_FAILED>.
;; In: A = the character
;; Keeps: A, B, X, Y, U, CC
BufferCharacter = $CED7

;; Sends a character once the ACIA can take it, taking any character it has received meanwhile through SWI and
;; dropping an overrun. When it cannot send for a long while, the character is lost and a $ is put in the receive
;; buffer (<SEND_FAILED>).
;; In: A = the character
;; Keeps: A, B, X, Y, U
SendCharacter = $CEE5

;; Answers a host's enquiry, ENQ, with DLE and the sequence digit, and notes that it came
;; (<Work::ENQUIRY_ANSWERED>).
;; In: A = the character received
;; Out: zero = set and A = 0 when it was ENQ
;; Keeps: B, X, Y, U
AnswerEnquiry = $CF0A

;; Starts the terminal: takes its work area and receive buffer from BASIC's string space, the first time, then
;; shows the Protocol Menu and runs the mode chosen.
;;
;; The receive buffer is the string space below the work area, made at least 512 bytes by moving <FRETOP> down, with
;; the stack below it; the work area is <WORK_SIZE> bytes below the strings in use, which <MEMSIZ> then leaves out,
;; above BASIC's string space.
;; With too little room above the arrays it returns to BASIC. When <WorkPointer> already points just above
;; <STRTAB>, the terminal is starting again and keeps its place.
Initialize = $CF1C

;; The terminal: shows what is received and sends what is typed, and prints what is received when printing is on.
;;
;; ESC starts an escape code (<Escape>), DLE a packet (<ReceivePacket>) and ENQ is answered (<AnswerEnquiry>);
;; other characters are shown, wrapping words at the line's end. A key is sent, and shown too in half duplex; BREAK
;; brings up the Protocol Menu, and the control key with ; reviews the pages, as does any key once a host's enquiry
;; has come and the carrier is lost. GO TO "BASIC" leaves it.
;; Entry:
;;   CheckMode = leaves for BASIC when the mode is GO TO "BASIC", and otherwise runs the terminal
Terminal = $CF87

.scope Terminal

CheckMode = $CFA3

.endscope


;; Turns the ACIA's DTR off and returns to BASIC (<ResetToBasic>).
ExitToBasic = $CFF2

;; Returns to BASIC through the reset vector, so BASIC starts warm with its program kept. The interrupt handler lets
;; the ACIA be from then on (<TerminalActive>).
ResetToBasic = $CFF5

;; Two bytes after the code, which nothing reads.
Unused = $CFFE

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

;; The ACIA's data register: reading takes the character received, and writing sends one.
;;
;; The pak decodes $FF68-$FF6B itself, so it answers beside the disk controller in a Multi-Pak.
;; See: <AciaStatus>, <AciaCommand>, <AciaControl>
AciaData = $FF68

;; The ACIA's status register: bit 7 an interrupt, bit 5 no carrier (DCD high), bit 4 the transmitter ready for a
;; character, bit 3 a character received, and bits 0 to 2 a parity, framing or overrun error. Writing it resets the
;; ACIA.
AciaStatus = $FF69

;; The ACIA's command register: bits 5 to 7 the parity, bit 3 and 2 the transmitter's interrupt and RTS (or a break),
;; bit 1 the receiver's interrupt off, and bit 0 DTR, without which the ACIA neither receives nor interrupts.
AciaCommand = $FF6A

;; The ACIA's control register: bit 7 two stop bits, bits 5 and 6 the word length, bit 4 the baud rate from its own
;; 1.8432 MHz crystal, and bits 0 to 3 the rate.
AciaControl = $FF6B

;; The SAM's control bits, $FFC0-$FFDF: a write to an even address clears a bit and to the odd one after it sets
;; it.
;;
;; The bits are the VDG's mode (V0-V2), the display offset (F0-F6), the page (P1), the CPU rate (R0-R1), the
;; memory size (M0-M1) and the map type (TY). `INITHW` clears them all, then sets the display offset for the
;; text screen at <VIDRAM> and the memory size for the RAM chips the jumper names.
;; See: `INITHW`, <VIDRAM>
SAMREG = $FFC0

;; The 6809's reset vector, at the top of Color BASIC's ROM: where BASIC starts, warm when its program is kept.
ResetVector = $FFFE

