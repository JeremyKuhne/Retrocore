; rom: $C000-$FFFF sha256=b42c5ac902f2fa5daea11438ddbb928a7cd5a1d3a9e7c69dd33b8b3c3f8913db
; rom: $C000-$FFFF sha256=48c1e39091334978ef9762349045481060eb872ee8254fdaa2f213d61d5a89d6
; data: $C22E-$C259
; data: $C25B-$C25D
; data: $C261-$C263
; data: $C267-$C269
; data: $C26E-$C270
; data: $C275-$C277
; data: $C28A-$C28C
; data: $C294-$C296
; data: $C299-$C29B
; data: $C29E-$C2A0
; data: $C2A3-$C2A5
; data: $C2A8-$C2AA
; data: $C2AE-$C2B4
; data: $C2B8-$C2BA
; data: $C2BF-$C2C1
; data: $C2C6-$C2CD
; data: $C2D1-$C2D3
; data: $C2D8-$C2DA
; data: $C2DE-$C2E0
; data: $C2E4-$C2E6
; data: $C2EA-$C2EC
; data: $C2F0-$C2F2
; data: $C2FB-$C2FD
; data: $C301-$C303
; data: $C307-$C309
; data: $C30D-$C321
; data: $C351-$C351
; data: $C355-$C355
; data: $C359-$C359
; data: $C36C-$E00F
; data: $E013-$E018
; data: $E032-$E04C
; data: $E06C-$E081
; data: $E0E1-$E0F0
; data: $E162-$E171
; data: $E1C5-$E287
; data: $E2A3-$E388
; data: $E4CC-$E4CF
; data: $E654-$E673
; data: $E678-$E687
; data: $E6CB-$E6CE
; data: $E759-$E760
; data: $E7DE-$E7E5
; data: $E7F1-$E7FE
; data: $E8B3-$E8B3
; data: $EA25-$EA2C
; data: $EB99-$EBBC
; data: $EEE0-$EEEE
; data: $F002-$F009
; data: $F035-$F044
; data: $F06C-$F08B
; data: $F09D-$F39C
; data: $F702-$F72F
; data: $FA0C-$FFFF
; runs: $C03F-$C259 at $4000
; runs: $C25A-$C25A at $80C0
; runs: $C25B-$C25D at $421C
; runs: $C25E-$C260 at $B8D4
; runs: $C261-$C263 at $4222
; runs: $C264-$C266 at $B7F3
; runs: $C267-$C269 at $4228
; runs: $C26A-$C26D at $8150
; runs: $C26E-$C270 at $422F
; runs: $C271-$C274 at $816C
; runs: $C275-$C277 at $4236
; runs: $C278-$C289 at $8834
; runs: $C28A-$C28C at $424B
; runs: $C28D-$C293 at $87EB
; runs: $C294-$C296 at $4255
; runs: $C297-$C298 at $880C
; runs: $C299-$C29B at $425A
; runs: $C29C-$C29D at $8826
; runs: $C29E-$C2A0 at $425F
; runs: $C2A1-$C2A2 at $87E7
; runs: $C2A3-$C2A5 at $4264
; runs: $C2A6-$C2A7 at $886A
; runs: $C2A8-$C2AA at $4269
; runs: $C2AB-$C2AD at $80B2
; runs: $C2AE-$C2B0 at $426F
; runs: $C2B1-$C2B1 at $813A
; runs: $C2B2-$C2B4 at $4273
; runs: $C2B5-$C2B7 at $9703
; runs: $C2B8-$C2BA at $4279
; runs: $C2BB-$C2BE at $ADF0
; runs: $C2BF-$C2C1 at $4280
; runs: $C2C2-$C2C5 at $A3C2
; runs: $C2C6-$C2C8 at $4287
; runs: $C2C9-$C2CA at $B03D
; runs: $C2CB-$C2CD at $428C
; runs: $C2CE-$C2D0 at $AF42
; runs: $C2D1-$C2D3 at $4292
; runs: $C2D4-$C2D7 at $AD3F
; runs: $C2D8-$C2DA at $4299
; runs: $C2DB-$C2DD at $AC46
; runs: $C2DE-$C2E0 at $429F
; runs: $C2E1-$C2E3 at $AC73
; runs: $C2E4-$C2E6 at $42A5
; runs: $C2E7-$C2E9 at $A30A
; runs: $C2EA-$C2EC at $42AB
; runs: $C2ED-$C2EF at $A910
; runs: $C2F0-$C2F2 at $42B1
; runs: $C2F3-$C2FA at $A1B1
; runs: $C2FB-$C2FD at $42BC
; runs: $C2FE-$C300 at $B902
; runs: $C301-$C303 at $42C2
; runs: $C304-$C306 at $B95C
; runs: $C307-$C309 at $42C8
; runs: $C30A-$C30C at $A38D
; runs: $C30D-$C351 at $42CE
; runs: $C352-$C354 at $C0D9
; runs: $C355-$C355 at $4316
; runs: $C356-$C358 at $C0C6
; runs: $C359-$C36B at $FEED
; label: $C03F STARTUP
; label: $C056 STARTUP_VIDEO
; label: $C091 STARTUP_SAM
; label: $C0B1 STARTUP_KEYS
; label: $C0C2 STARTUP_CHECK
; label: $C0DE STARTUP_BLOCK0
; label: $C0F1 STARTUP_BLOCK7
; label: $C0F6 STARTUP_COPY
; label: $C106 STARTUP_PATCH
; label: $C10C STARTUP_PATCHBYTE
; label: $C137 STARTUP_SUPER
; label: $C165 STARTUP_ALTTEXT
; label: $C175 STARTUP_ALTGRAPH
; label: $C180 STARTUP_CLEAR
; label: $C185 STARTUP_CLEARLOOP
; label: $C18C STARTUP_WARM
; label: $C19A STARTUP_PALETTE
; label: $C1AA ROMTORAM
; label: $C1B1 ROMTORAM_LOOP
; label: $C1D6 MOVEXY
; label: $C1DE AUTHNAMES
; label: $C1E7 AUTHNAMES_LOOP
; label: $C1F0 AUTHSHOW
; label: $C20A AUTHSHOW_COPY
; label: $C22C AUTHSHOW_WAIT
; label: $C22E VIDIMAGE
; label: $C236 PALIMAGE
; label: $C246 MMUIMAGE
; label: $C256 PATCHTAB
; label: $C25A XBWMST_PATCH
; label: $C25E CRUNCH_FUNCTIONS_PATCH
; label: $C264 DETOK_TABLE_PATCH
; label: $C26A XCOMMAND_DISK_PATCH
; label: $C271 XFUNCTION_DISK_PATCH
; label: $C278 HEXOCT_SHIFT_PATCH
; label: $C27B HEXPATCH_CLEAR
; label: $C283 HEXPATCH_TOP
; label: $C287 HEXPATCH_OCTAL
; label: $C28D HEXOCT_PATCH
; label: $C290 HEXPATCH_RTS
; label: $C291 HEXPATCH_POINT
; label: $C297 HEXOCT_OCTAL_CHECK_PATCH
; label: $C29C HEXOCT_HEX_END_PATCH
; label: $C2A1 XVEC19_AMPERSAND_PATCH
; label: $C2A6 NODIRECT_RUNNING_PATCH
; label: $C2AB XBINIT_SIGNON_PATCH
; label: $C2B1 XSIGNON_LAST_PATCH
; label: $C2B5 GRINIT_END_PATCH
; label: $C2BB ISCNTC_KEY_PATCH
; label: $C2C2 LINEIN_BREAK_PATCH
; label: $C2C9 INPLIN_BREAK_PATCH
; label: $C2CE ON_PATCH
; label: $C2D4 RSTSTK_OLDPTR_PATCH
; label: $C2DB ERROR_PATCH
; label: $C2E1 OKPRMT_PATCH
; label: $C2E7 SCRCHR_PATCH
; label: $C2ED CLS_PATCH
; label: $C2F3 WAITKY_PATCH
; label: $C2FE PRINT_AT_CURSOR_PATCH
; label: $C304 NEWLIN_PATCH
; label: $C30A LINEIN_CLEAR_PATCH
; label: $C30D AUTHCODED
; label: $C322 DSKPATCH
; label: $C334 DSKPATCH_11
; label: $C33B DSKPATCH_NOP
; label: $C349 DSKPATCH_COPY
; label: $C351 DSK11PATCH
; label: $C352 DSKSIGNON11_PATCH
; label: $C355 DSK10PATCH
; label: $C356 DSKSIGNON10_PATCH
; equate: DCNVEC
;; The names of the CoCo 3's start-up and Super Extended Color BASIC, $C000-$FFFF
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

;; The block the hi-res text screen is in, which <SELTEXT> maps at <HRESSCRN>.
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

;; The hi-res graphics mode HSCREEN set, 0 when none is on; DLOAD's baud rate, <DLBAUD>, on a CoCo 2.
HRMODE = $E6

;; The hi-res text screen's width, 40 or 80, or 0 for the 32-column screen; DLOAD's timeout, <TIMOUT>, on a CoCo 2.
HRWIDTH = $E7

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

;; Where task 1 and <SELTEXT> map the hi-res screens: graphics from here to $9FFF, text to $3FFF.
HRESSCRN = $2000

;; Sets the hardware up, copies BASIC from ROM into the RAM under it and patches it, then starts Color BASIC at its
;; reset, <RESVEC>, which warm or cold starts it. Runs in RAM at $4000, where <COCO3RESET> copied it.
;;
;; The video registers come from <VIDIMAGE>, the PIAs and the SAM are set as Color BASIC sets them, and F1 held down
;; picks the alternate color set. ALT and CTRL held down show the authors' picture (<AUTHSHOW>) instead.
;;
;; BASIC is copied again unless the constant page's interrupt jumps are set up (<INT_FLAG>) and BASIC's warm start
;; is good, as `WARMCK` checks it, in the RAM BASIC used or in block $30, where a program may have moved the direct
;; page. The copy goes through <ROMTORAM>, Extended and Color BASIC first, then a Disk BASIC ROM if the cartridge
;; has one, then $E000-$FDFF; then <PATCHTAB>'s patches go in, <DSKPATCH> patches Disk BASIC, <AUTHNAMES> decodes
;; the authors' names, and `INTIMAGE` sets up the interrupt jumps.
STARTUP = $4000

STARTUP_VIDEO = $4017

STARTUP_SAM = $4052

STARTUP_KEYS = $4072

STARTUP_CHECK = $4083

STARTUP_BLOCK0 = $409F

STARTUP_BLOCK7 = $40B2

STARTUP_COPY = $40B7

STARTUP_PATCH = $40C7

STARTUP_PATCHBYTE = $40CD

STARTUP_SUPER = $40F8

STARTUP_ALTTEXT = $4126

STARTUP_ALTGRAPH = $4136

STARTUP_CLEAR = $4141

STARTUP_CLEARLOOP = $4146

STARTUP_WARM = $414D

STARTUP_PALETTE = $415B

;; Copies ROM into the RAM under it, eight bytes at a time: each is read with the ROM switched in and written with
;; it switched out, through D, X, U and S, so the stack pointer is kept aside meanwhile.
;;
;; In:   Y = the first address, X = the end, plus one
ROMTORAM = $416B

ROMTORAM_LOOP = $4172

;; Copies bytes from Y to X.
;;
;; In:   B = the count, X = where to, Y = where from
;; Out:  X = past the bytes written, Y = past the bytes read
MOVEXY = $4197

;; Decodes the authors' names from <AUTHCODED> into <AUTHORMS>, where the copy of Super Extended BASIC in RAM shows
;; them with the picture.
AUTHNAMES = $419F

AUTHNAMES_LOOP = $41A8

;; Shows the authors' picture: copies <AUTHPIC> to RAM at $0E00 and shows it as the VDG's 256x192 two-color graphics,
;; white on black, then waits forever. RESET then copies BASIC afresh, since the interrupt jumps' flag and
;; <RSTFLG> are cleared.
AUTHSHOW = $41B1

AUTHSHOW_COPY = $41CB

AUTHSHOW_WAIT = $41ED

;; What <STARTUP> puts in the video registers, $FF98-$FF9F: the CoCo compatible text mode, its display based at
;; block $38, BASIC's first, so the SAM's offset places the screen as on a CoCo 2, and the vertical scroll that
;; mode needs.
VIDIMAGE = $41EF

;; What <STARTUP> puts in the palette registers, $FFB0-$FFBF: the composite colors the VDG showed, as the GIME
;; makes them.
PALIMAGE = $41F7

;; What <COCO3RESET> puts in the MMU's registers: task 0, BASIC's 64K with block $34 at $4000 for start-up, then
;; task 1, the hi-res graphics screen, blocks $30-$33, at $2000-$9FFF, with block $35 at $C000 for its stack.
MMUIMAGE = $4207

;; The patches <STARTUP> makes to the copies of Extended and Color BASIC in RAM, after a count: each is where it
;; goes, its length, and its code, which mostly jumps to Super Extended BASIC's code for what the CoCo 3 does
;; differently.
PATCHTAB = $4217

;; The authors' names, complemented, which <AUTHNAMES> decodes into <AUTHORMS>.
AUTHCODED = $42CE

;; Patches the copy of Disk BASIC in RAM: its sign-on goes to <DISK20MS> or <DISK21MS>, and 1.1's quick
;; keyboard check before each statement goes, as Color BASIC's <ColorBasic:KEYCHK> went.
DSKPATCH = $42E3

DSKPATCH_11 = $42F5

DSKPATCH_NOP = $42FC

DSKPATCH_COPY = $430A

;; Disk BASIC 1.1's sign-on patch for <DSKPATCH>: its length, then a jump to <DISK21SIGNON>, assembled for where it
;; runs.
DSK11PATCH = $4312

;; Disk BASIC 1.0's sign-on patch for <DSKPATCH>: its length, then a jump to <DISK20SIGNON>, assembled for where it
;; runs.
DSK10PATCH = $4316

;; The stack pointer, kept while <ROMTORAM> borrows S.
COPYSTK = $5F00

;; The end of the range <ROMTORAM> copies.
COPYEND = $5F02

;; Where Extended Color BASIC's ROM starts, when one is fitted: it begins with EX.
;;
;; `COLDST` looks for EX here and, when it finds it, jumps to the ROM's start after it, $8002, so Extended BASIC
;; signs on instead.
;; See: `COLDST`
EXBAS = $8000

;; XBINIT where it shows the sign-on
XBINIT_SIGNON = $80B2

XBINIT_SIGNON_PATCH = $80B2

;; XBINIT where it shows the sign-on at X
XBINIT_SHOW = $80B5

;; XBINIT past its sign-on: sets the warm start and ends the cold start
XBINIT_RSTVEC = $80B8

;; Inherit: <ExtendedBasic:XBWMST>
XBWMST = $80C0

XBWMST_PATCH = $80C0

;; Inherit: <ExtendedBasic:XSIGNON>
XSIGNON = $80E8

;; XSIGNON's last byte before its zero, which Coco3.asm patches to end it sooner
XSIGNON_LAST = $813A

XSIGNON_LAST_PATCH = $813A

;; Inherit: <ExtendedBasic:XCOMMAND>
XCOMMAND = $813C

;; XCOMMAND's jump to Disk BASIC's commands
XCOMMAND_DISK = $8150

XCOMMAND_DISK_PATCH = $8150

;; Inherit: <ExtendedBasic:XFUNCTION>
XFUNCTION = $8168

;; XFUNCTION's jump to Disk BASIC's functions
XFUNCTION_DISK = $816C

XFUNCTION_DISK_PATCH = $816C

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

XVEC19_AMPERSAND_PATCH = $87E7

;; XVEC19 past its & check: reads the number after &
HEXOCT = $87EB

HEXOCT_PATCH = $87EB

HEXPATCH_RTS = $87EE

HEXPATCH_POINT = $87EF

;; HEXOCT's octal digit: ?SN ERROR for 9, else shifts it in
HEXOCT_OCTAL_DIGIT = $8800

;; HEXOCT's octal loop, where a character that is not a digit ends the number
HEXOCT_OCTAL_CHECK = $880C

HEXOCT_OCTAL_CHECK_PATCH = $880C

;; Inherit: <ExtendedBasic:GIVINT>
GIVINT = $880E

;; GIVINT with FPA0's top bytes left as they are
GIVINT_TYPE = $8812

;; HEXOCT's hex loop, where a character that is not a letter ends the number
HEXOCT_HEX_END = $8826

HEXOCT_HEX_END_PATCH = $8826

;; Inherit: <ExtendedBasic:HEXOCT_SHIFT>
HEXOCT_SHIFT = $8834

HEXOCT_SHIFT_PATCH = $8834

HEXPATCH_CLEAR = $8837

HEXPATCH_TOP = $883F

HEXPATCH_OCTAL = $8843

;; Inherit: <ExtendedBasic:XVEC15>
XVEC15 = $8846

;; NODIRECT's check for a running program
NODIRECT_RUNNING = $886A

NODIRECT_RUNNING_PATCH = $886A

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

GRINIT_END_PATCH = $9703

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

WAITKY_PATCH = $A1B1

;; Inherit: <ColorBasic:KEYIN>
KEYIN = $A1CB

;; Inherit: <ColorBasic:PUTCHR>
PUTCHR = $A282

;; PRINTR where it compares the column with the width
PRINTR_COLUMN = $A2E9

;; Inherit: <ColorBasic:SCRCHR>
SCRCHR = $A30A

SCRCHR_PATCH = $A30A

;; SCRCHR with its registers saved: prints A on the 32-column screen
SCRCHR_SAVED = $A30E

;; Inherit: <ColorBasic:SETPRM>
SETPRM = $A35F

;; SETPRM's end: sets the comma fields, position and width from X, B and A
SETPRM_STORE = $A37C

;; Inherit: <ColorBasic:LINEIN_CLEAR>
LINEIN_CLEAR = $A38D

LINEIN_CLEAR_PATCH = $A38D

;; Inherit: <ColorBasic:LINEIN>
LINEIN = $A390

;; LINEIN's check for BREAK
LINEIN_BREAK = $A3C2

LINEIN_BREAK_PATCH = $A3C2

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

CLS_PATCH = $A910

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

ERROR_PATCH = $AC46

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

OKPRMT_PATCH = $AC73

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

RSTSTK_OLDPTR_PATCH = $AD3F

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

ISCNTC_KEY_PATCH = $ADF0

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

ON_PATCH = $AF42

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

INPLIN_BREAK_PATCH = $B03D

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

DETOK_TABLE_PATCH = $B7F3

;; detokenizing a line, in a ROM's table: the token's place in it
DETOK_FIND = $B7F9

;; Inherit: <ColorBasic:CRUNCH>
CRUNCH = $B821

;; CRUNCH's search of a ROM's words, with U at the table before it
CRUNCH_TABLE = $B89D

;; CRUNCH once the commands are searched: the functions' tables next
CRUNCH_FUNCTIONS = $B8D4

CRUNCH_FUNCTIONS_PATCH = $B8D4

;; CRUNCH's step to the next ROM's table, or to the functions after the last
CRUNCH_SEARCH = $B8D7

;; PRINT @ once its position is read: moves the cursor there
PRINT_AT_CURSOR = $B902

PRINT_AT_CURSOR_PATCH = $B902

;; PRINT @ with the cursor moved: the comma, then the rest of PRINT
PRINT_AT_COMMA = $B905

;; Inherit: <ColorBasic:PRNTCR>
PRNTCR = $B958

;; Inherit: <ColorBasic:NEWLIN>
NEWLIN = $B95C

NEWLIN_PATCH = $B95C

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

;; Starts the CoCo 3 after RESET, from the ROM that <INTRESET> mapped in: blanks the screen by setting every
;; palette register to one color, maps the MMU's blocks from <MMUIMAGE>, and copies <STARTUP> to RAM at $4000 to
;; run there, since copying BASIC to RAM switches this ROM out.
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

COCO3RESET_PALETTE = $C00D

COCO3RESET_MMU = $C01B

COCO3RESET_COPY = $C02F

BEGMOVE = $C03F

;; Disk BASIC 1.0's cold start where it loads the sign-on: <DSKPATCH> jumps from here to <DISK20MS>.
DSKSIGNON10 = $C0C6

DSKSIGNON10_PATCH = $C0C6

;; Disk BASIC 1.1's cold start where it loads the sign-on: <DSKPATCH> jumps from here to <DISK21MS>.
DSKSIGNON11 = $C0D9

DSKSIGNON11_PATCH = $C0D9

ENDMOVE = $C36C

;; Room past what start-up copies to RAM, which nothing uses.
STARTUP_SPARE = $C36C

;; The authors' picture, which <AUTHSHOW> shows: 256x192 pixels, a bit each, 32 bytes to a row.
AUTHPIC = $C405

;; Disk BASIC 1.1's statement loop where it checks the keyboard quickly: <DSKPATCH> fills its eleven bytes with NOP.
DVEC20_KEYS11 = $C8B4

;; Room past the picture, which nothing uses.
AUTHPIC_END = $DC05

;; The top of the stack task 1 uses while hi-res graphics commands run: the top of <BLOCK6_5>.
TMPSTACK = $DFFF

;; The addresses Tandy documents for programs: where Super Extended BASIC's direct page variables start, then the
;; routines that set the video for text or graphics, load the MMU, map the text screen or a block in, and pick a
;; task; then a jump that starts a ROM pack by hand, for EXEC &HE010.
SUPERVAR = $E000

;; Inherit: <SUPERVAR>
PRGTEXT = $E002

;; Inherit: <SUPERVAR>
PRGGRAPH = $E004

;; Inherit: <SUPERVAR>
PRGMMU = $E006

;; Inherit: <SUPERVAR>
GETTEXT = $E008

;; Inherit: <SUPERVAR>
GETBLOK0 = $E00A

;; Inherit: <SUPERVAR>
GETTASK0 = $E00C

;; Inherit: <SUPERVAR>
GETTASK1 = $E00E

;; Inherit: <SUPERVAR>
EXECCARTVEC = $E010

;; Three spare entries, never filled in.
SPARE0 = $E013

;; Sets the video for the text screen <HRWIDTH> chooses: the 32-column screen, or 40 or 80 columns.
;;
;; Keeps: A, X, Y
SETTEXT = $E019

;; The video's images for the three text screens, each INIT0's then $FF98-$FF9F's, for <SETVIDEO>: the 32-column
;; CoCo compatible screen, then 40 and 80 columns with attributes, from block $36 (<BLOCK6_6>).
IM_TEXT = $E032

IM_TEXT40 = $E03B

IM_TEXT80 = $E044

;; Sets the video for the hi-res graphics mode <HRMODE> chooses, putting its resolution from <RESTABLE> in the
;; image first: modes 1 and 2 are 320 pixels across, 3 and 4 are 640.
;;
;; Keeps: A, X, Y
SETGRAPH = $E04D

SETGRAPH_MODE = $E063

;; The resolution register's value, $FF99, for each HSCREEN mode: 320x192 in 4 and 16 colors, and 640x192 in 2 and
;; 4 colors.
RESTABLE = $E06C

;; The video's images for the graphics screens, for <SETVIDEO>: 320 pixels across, then 640, each with the screen
;; at block $30 (<BLOCK6_0>).
IM_GRAPH = $E070

IM_GRAPH640 = $E079

;; Loads INIT0 and the video registers, $FF98-$FF9F, from an image, then returns to <SETTEXT>'s or
;; <SETGRAPH>'s caller.
;;
;; In:   X = the image, nine bytes
SETVIDEO = $E082

SETVIDEO_LOOP = $E08B

;; Loads the MMU's registers from <IM_MMU>, BASIC's mapping.
;;
;; Keeps: A, B, X, Y
SETMMU = $E097

;; Maps a block at $0000-$1FFF, as task 0 and the MMU's image say from now on until the next change, then puts
;; <BLOCK7_0> back in the image, so the next load puts BASIC's own back.
;;
;; In:   B = the block
;; Keeps: A, B, X, Y
SELBLOK0 = $E0A1

;; Maps the hi-res text screen, block $36, at $2000-$3FFF, then puts BASIC's own block back in the MMU's image,
;; so the next load maps it again.
;;
;; Keeps: A, B, X, Y
SELTEXT = $E0B5

;; Maps the HGET and HPUT buffers' block, $34, at $C000-$DFFF in task 1, then puts task 1's stack block back in
;; the MMU's image.
;;
;; Keeps: A, B, X, Y
SELBUFF = $E0CB

;; The image of the MMU's registers that BASIC keeps: task 0, BASIC's 64K, then task 1, the hi-res graphics screen
;; at $2000-$9FFF and its stack block at $C000.
IM_MMU = $E0E1

;; Loads the MMU's sixteen registers.
;;
;; In:   X = the image
LOADMMU = $E0F1

LOADMMU_LOOP = $E0F7

;; Goes back to task 0, BASIC's map, from task 1, and to BASIC's stack, which <SELTASK1> left under the return
;; address on the stack, then lets interrupts in again.
;;
;; Keeps: D, X, Y, U
SELTASK0 = $E0FF

;; Goes to task 1, the hi-res graphics screen's map, with interrupts off: the stack moves to <TMPSTACK>, in task
;; 1's own block, with BASIC's stack pointer under the return address for <SELTASK0>.
;;
;; Keeps: D, X, Y, U
SELTASK1 = $E119

;; Crunching a line, once every ROM's table has been searched, Disk BASIC's included when it is there: the patch at
;; <CRUNCH_FUNCTIONS> comes here, so Super Extended BASIC's words, from <EBCOMTAB>, crunch to their tokens, $E2 and
;; up for commands and $A9 and up for functions, and then the functions' tables are searched.
;;
;; In:   U = the table being searched, V41 = nonzero while functions are searched, V42 = the tokens so far
CRUNCH20 = $E138

CRUNCH20_COMMANDS = $E148

CRUNCH20_SEARCH = $E14D

CRUNCH20_FUNCTIONS = $E152

CRUNCH20_OURS = $E15B

;; Super Extended BASIC's command table, as <COMVEC> holds each ROM's: its 23 commands, their words and the routine
;; that runs them, then its 5 functions, their words and routine, then an empty table, which ends the search.
EBCOMTAB = $E162

EBCOMTAB_END = $E16C

;; Listing a line: the patch at <DETOK_TABLE> comes here, so tokens past Disk BASIC's are found in Super Extended
;; BASIC's table, <EBCOMTAB>.
;;
;; In:   U = the table before the next, A = the token, less $80, X = past the token
DETOK20 = $E172

DETOK20_FUNCTION = $E18B

;; Extended BASIC's command dispatch: the patch at <XCOMMAND_DISK> comes here, so tokens $E2 to $F8 run Super
;; Extended BASIC's commands, through <COMDIS20>, and the rest go to Disk BASIC's.
;;
;; In:   A = the token
XCOMMAND20 = $E192

XCOMMAND20_DISK = $E19A

XCOMMAND20_OURS = $E19E

;; Extended BASIC's function dispatch: the patch at <XFUNCTION_DISK> comes here, so function tokens $A9 to $AD run
;; Super Extended BASIC's functions, through <FUNDIS20>, and the rest go to Disk BASIC's. LPEEK, BUTTON and HPOINT
;; take an argument in parentheses first.
;;
;; In:   B = the token, less $80, times 2
XFUNCTION20 = $E1A6

XFUNCTION20_DISK = $E1AE

XFUNCTION20_OURS = $E1B2

XFUNCTION20_RUN = $E1BF

;; Super Extended BASIC's command words, the tokens from $E2.
COMDIC20 = $E1C5

;; The routines that run Super Extended BASIC's commands, in token order.
COMDIS20 = $E236

;; Super Extended BASIC's function words, the tokens $FF then $A9 on.
FUNDIC20 = $E264

;; The routines that run Super Extended BASIC's functions, in token order.
FUNDIS20 = $E27E

;; Extended BASIC's sign-on: the patch at <XBINIT_SIGNON> comes here, so <MWAREMS> follows Tandy's or the
;; Micro-SEP's own.
XSIGNON20 = $E288

;; Disk BASIC 1.0's sign-on, patched by <DSKPATCH>: Disk BASIC 2.0's message instead.
DISK20SIGNON = $E297

;; Disk BASIC 1.1's sign-on, patched by <DSKPATCH>: Disk BASIC 2.1's message instead.
DISK21SIGNON = $E29D

;; Disk BASIC 2.0's sign-on, which ends with <MWAREMS>.
DISK20MS = $E2A3

;; What Extended and Disk BASIC's sign-ons end with: Microware's copyright, or the Micro-SEP Model 3's blocks and year.
MWAREMS = $E2F8

;; Disk BASIC 2.1's sign-on.
DISK21MS = $E316

;; The end of Extended BASIC's GRINIT: the patch at <GRINIT_END> comes here, so a cold start or NEW also resets
;; Super Extended BASIC: no hi-res screens, ON ERR and ON BRK off, HCOLOR's colors 1 on 0, and no HGET and HPUT
;; buffers. Then it erases the program, as GRINIT did.
GRINIT20 = $E389

;; ON: the patch at <ON> comes here, so ON ERR GOTO and ON BRK GOTO go to <ERR> and <BRK>, and anything else goes on
;; as ON n GOTO or GOSUB does.
ON20 = $E3B4

;; Reads GO TO after ON ERR or ON BRK, or raises ?SN ERROR from the caller's caller.
ONGOTO = $E3C2

ONGOTO_SN = $E3CF

;; Runs ON ERR GOTO line: keeps the line to go to when an error happens, and the line the statement is in.
ERR = $E3D4

;; Runs ON BRK GOTO line: keeps the line to go to when BREAK is pressed, and the line the statement is in.
BRK = $E3E6

;; Shifts the &H or &O number being read left a digit's bits and adds the digit, as <HEXOCT_SHIFT> did but in
;; three bytes, for LPEEK and LPOKE's addresses: the patch at <HEXOCT_SHIFT> comes here.
;;
;; In:   A = the digit's character, B = its bits, X = the value, three bytes
;; Errors: ?OV ERROR past 24 bits
HEXSHIFT = $E3F8

;; The octal digits' loop, which the patch at <HEXOCT_OCTAL_CHECK> sends here: a digit goes on to
;; <HEXOCT_OCTAL_DIGIT>, and anything else ends the number with its top byte cleared.
HEXOCTAL = $E40C

;; BREAK while a line is typed: the patch at <LINEIN_BREAK> comes here, to put the text screen back first when a
;; hi-res graphics screen shows.
;;
;; In:   A = the key
;; Out:  carry = set
LINEBRK20 = $E413

LINEBRK20_TEXT = $E424

LINEBRK20_DONE = $E426

;; BREAK during a program: the patch at <ISCNTC_KEY> comes here. With ON BRK set it goes to that line, and otherwise
;; it puts the text screen back and stops, as STOP does.
;;
;; In:   A = the key
BREAK20 = $E429

BREAK20_STOP = $E430

BREAK20_TEXT = $E43F

BREAK20_END = $E446

;; Goes to the line that ON ERR or ON BRK named, as GOTO does. For an error the stack is reset and the interpreter
;; loop returns to; a missing line raises ?UL ERROR from <ONTRAP_UL>.
;;
;; In:   D = the line, H_ERRBRK = nonzero for BREAK
ONTRAP = $E449

ONTRAP_FIND = $E458

ONTRAP_SEARCH = $E466

;; Errors: the patch at <ERROR> comes here. With ON ERR set and a program running, the error's code and line are
;; kept and the program goes on at ON ERR's line. Otherwise the text screen comes back and the error shows, with ?HR
;; and ?HP for Super Extended BASIC's errors, which Color BASIC has no letters for.
;;
;; In:   B = the error's code
ERROR20 = $E470

ERROR20_SHOW = $E47D

ERROR20_HR = $E488

ERROR20_CODE = $E496

ERROR20_HP = $E49F

ERROR20_OTHER = $E4B0

ERROR20_TRAP = $E4B3

ERROR20_GO = $E4C7

;; The letters of Super Extended BASIC's errors: HR, then HP.
BAS20ERR = $E4CC

;; Resetting the stack, for NEW, RUN and CLEAR: the patch at <RSTSTK_OLDPTR> comes here, so ON ERR and ON BRK go
;; off and ERNO and ERLIN show no error.
;;
;; Keeps: D
RSTSTK20 = $E4D0

;; Returns ERNO: the number of the last error ON ERR caught, or -1 for none.
ERNO = $E4E9

ERNO_NUMBER = $E4F4

ERNO_HALF = $E4F9

ERNO_GIVE = $E4FA

;; Returns ERLIN: the line the last error ON ERR caught was in.
ERLIN = $E4FD

;; The OK prompt: the patch at <OKPRMT> comes here, so the prompt shows on the text screen WIDTH chose, and HGET and
;; HPUT's buffers are emptied, as their block may have changed.
OKPRMT20 = $E502

;; ON ERR or ON BRK's line is missing: raises ?UL ERROR in the line that set the trap. It enters <ERROR> past its
;; hook, so the debugger stops for it at ONTRAP_UL_RAISE, the jump there; other errors stop at <ERROR>.
ONTRAP_UL = $E51E

ONTRAP_ERRLINE = $E528

ONTRAP_LINE = $E52B

ONTRAP_UL_RAISE = $E52F

;; BREAK during INPUT: the patch in <INPLIN_BREAK> comes here, so with ON BRK set the program goes on at that line,
;; and otherwise stops as before.
INPUTBRK20 = $E532

;; Runs LPOKE address,value: stores a byte anywhere in the 512K the MMU reaches, the address from 0 to $7FFFF.
;;
;; Errors: ?FC ERROR past 512K
LPOKE = $E545

;; Returns LPEEK(address): the byte anywhere in the 512K the MMU reaches.
;;
;; Errors: ?FC ERROR past 512K
LPEEK = $E573

;; Splits FPA0, an address in the 512K the MMU reaches, into an 8K block and an offset in it.
;;
;; Out:  B = the block, past the last when the address is past 512K; X = the offset, 0 to $1FFF
;; Keeps: A
LONGADR = $E58E

LONGADR_SPLIT = $E59A

LONGADR_DONE = $E5AF

;; Returns BUTTON(n): 1 while a joystick button is down, else 0. n is 0 for the right joystick's first button, 1
;; the left's, 2 the right's second, 3 the left's second.
;;
;; Errors: ?FC ERROR past 3
BUTTON = $E5B1

BUTTON_TESTS = $E5D5

BUTTON_TEST = $E5E3

BUTTON_UP = $E5EA

BUTTON_GIVE = $E5EC

;; Runs PALETTE: PALETTE RGB or PALETTE CMP sets all sixteen registers to the colors for an RGB or composite
;; monitor, and PALETTE n,color sets one, from 0 to 63. A change waits for an interrupt, so the screen does not
;; flash.
;;
;; Errors: ?FC ERROR for a register past 15
PALETTE = $E5F0

PALETTE_RGB = $E5FA

PALETTE_CMP = $E600

PALETTE_CMPSET = $E606

PALETTE_ONE = $E60C

PALETTE_SET = $E62A

;; Sets all sixteen palette registers, and their image <IM_PALET>, from a table, after an interrupt.
;;
;; In:   X = the table
PALETTE_ALL = $E634

;; Copies the palette from X to Y, then lets interrupts in again; it copies only the first fifteen.
;;
;; In:   X = from, Y = to
PALETTE_COPY = $E648

PALETTE_COPYLOOP = $E64A

;; The palette for a composite monitor, which PALETTE CMP sets: the colors a CoCo 2 shows.
IM_CMP = $E654

;; The palette for an RGB monitor, which PALETTE RGB sets.
IM_RGB = $E664

;; Runs RGB: sets the palette for an RGB monitor, as PALETTE RGB does.
RGB = $E674

;; Runs CMP: sets the palette for a composite monitor, as PALETTE CMP does.
CMP = $E676

;; The palette registers' image, which BASIC keeps since they cannot be read back.
IM_PALET = $E678

;; Runs HSCREEN [mode]: 0, or none, shows the text screen again; 1 to 4 show the hi-res graphics screen, 320x192 in
;; 4 or 16 colors or 640x192 in 2 or 4, cleared to the background color, with the default point at its center.
;;
;; Errors: ?FC ERROR past 4
HSCREEN = $E688

HSCREEN_MODE = $E693

HSCREEN_SET = $E69C

HSCREEN_GRAPH = $E6A5

HSCREEN_640 = $E6B9

HSCREEN_CENTER = $E6BC

;; The bytes in a row of the hi-res graphics screen, for each HSCREEN mode.
HORBYTTAB = $E6CB

;; Runs HCLS [color]: clears the hi-res graphics screen to a color, or to the background color.
;;
;; Errors: ?HR ERROR with no hi-res graphics screen; ?FC ERROR past color 15
HCLS = $E6CF

HCLS_COLOR = $E6D6

;; Clears the hi-res graphics screen to a color.
;;
;; In:   B = the color
;; Errors: ?HR ERROR with no hi-res graphics screen
CLRHIRES = $E6D8

CLRHIRES_LOOP = $E6E4

;; Raises ?HR ERROR: a hi-res graphics command with no HSCREEN.
HRERR = $E6EF

;; Runs HCOLOR [foreground][,background]: the colors, 0 to 15, hi-res graphics and HPRINT draw with.
;;
;; Errors: ?FC ERROR past 15
HCOLOR = $E6F4

HCOLOR_BACK = $E705

HCOLOR_DONE = $E70D

;; Reads a color, 0 to 15.
;;
;; Out:  B = the color
;; Errors: ?FC ERROR past 15
HCOLORARG = $E70E

HCOLORCHK = $E711

;; Reads the optional color after a command's coordinates and makes it the working color, or the foreground color
;; for HSET and the background for HRESET when there is none, as `GETCOLOR` does for Extended BASIC.
;;
;; Out:  A = the character after it
HGETCOLOR = $E718

HGETCOLOR_DONE = $E72F

;; Makes the foreground color, or the background for HRESET, the working color, as `SETWORK` does for Extended
;; BASIC.
;;
;; Out:  B = the working color in every pixel of a byte
HSETWORK = $E731

HSETWORK_COLOR = $E73B

;; Repeats a color through a byte of the hi-res graphics screen: in each of its 8, 4 or 2 pixels, as the mode has.
;;
;; In:   B = the color
;; Out:  B = the byte
;; Keeps: X
PIXELFIL = $E742

;; The bits of a pixel's color in each HSCREEN mode.
PIXMASKTAB = $E759

;; What multiplies a pixel's color into every pixel of a byte, in each HSCREEN mode.
PIXMULTAB = $E75D

;; Runs HSET(x,y[,color]): sets a pixel of the hi-res graphics screen, in the color given or the foreground color.
;;
;; Errors: ?HR ERROR with no hi-res graphics screen
HSET = $E761

;; Runs HRESET(x,y): sets a pixel of the hi-res graphics screen to the background color.
;;
;; Errors: ?HR ERROR with no hi-res graphics screen
HRESET = $E765

HSETRESET = $E76A

HSETRESET_COLOR = $E77F

HSETRESET_PIXEL = $E782

;; Sets the pixel at <HORBEG> and <VERBEG> to the working color, in task 1.
;;
;; In:   A = the pixel's mask, X = its byte
HPIXSET = $E788

;; Sets a pixel to the working color, as `PIXSET` does for Extended BASIC, with task 1 mapped: <CHGFLG> becomes
;; nonzero when it changes.
;;
;; In:   A = the pixel's mask, X = its byte
HPIXSET1 = $E792

;; Reads two coordinates into <HORBEG> and <VERBEG>, held to the screen's size.
;;
;; Out:  U = HORBEG
HGETXY = $E7AA

HGETXY_DONE = $E7AD

;; Where Extended BASIC scaled coordinates for the mode, which hi-res graphics do not need: it returns.
HNOSCALE = $E7B0

;; Reads two coordinates and holds them to the screen's size: the vertical to 191, and the horizontal to 319 or
;; 639, as the mode has.
;;
;; Out:  Y = HORBEG, HORBEG and VERBEG = the coordinates
HGETXYS = $E7B2

;; Holds coordinates to the hi-res graphics screen's size.
;;
;; In:   BINVAL = the horizontal, B = the vertical, Y = where they go
HLIMXY = $E7B9

HLIMXY_V = $E7BF

HLIMXY_640 = $E7CD

HLIMXY_H = $E7D0

HLIMXY_STORE = $E7D7

;; Finds the byte and mask of the hi-res graphics screen's pixel at <HORBEG> and <VERBEG>, for the mode's pixel
;; size.
;;
;; Out:  X = the byte, A = the pixel's mask
HCALPOS = $E7DA

;; <HCALPOS>'s routines for each HSCREEN mode, by the bits in a pixel.
CALTABLE = $E7DE

;; Finds <HCALPOS>'s routine for the mode.
;;
;; Out:  U = the routine
HCALADR = $E7E6

;; The masks of the eight pixels in a byte of two colors, the leftmost first.
PIX1MASK = $E7F1

;; The masks of the four pixels in a byte of four colors.
PIX2MASK = $E7F9

;; The masks of the two pixels in a byte of sixteen colors.
PIX4MASK = $E7FD

;; Finds the byte and mask of a pixel on a screen of one bit to a pixel.
;;
;; Out:  X = the byte, A = the mask
;; Keeps: B, U
G1BITPIX = $E7FF

;; Finds the byte and mask of a pixel on a screen of two bits to a pixel.
;;
;; Out:  X = the byte, A = the mask
;; Keeps: B, U
G2BITPIX = $E820

;; Finds the byte and mask of a pixel on a screen of four bits to a pixel.
;;
;; Out:  X = the byte, A = the mask
;; Keeps: B, U
G4BITPIX = $E83F

;; Returns HPOINT(x,y): the color of a pixel of the hi-res graphics screen.
;;
;; Errors: ?HR ERROR with no hi-res graphics screen
HPOINT = $E85C

HPOINT_SHIFT = $E875

HPOINT_GIVE = $E87B

;; Runs HLINE[(x1,y1)]-(x2,y2),PSET|PRESET[,B[F]]: draws a line on the hi-res graphics screen, or with B a box, or
;; with BF a filled box, from the last line's end when the start is left out, as LINE does for Extended BASIC.
;;
;; Errors: ?HR ERROR with no hi-res graphics screen; ?SN ERROR without PSET or PRESET
HLINE = $E882

HLINE_ENDS = $E899

HLINE_PRESET = $E8B4

HLINE_FILL = $E8EB

HLINE_UP = $E8F2

HLINE_ROW = $E8F4

HLINE_FILLROW = $E8F6

HLINE_DONE = $E905

;; Draws a row of pixels in the working color from <HORBEG> to <HOREND>, at <VERBEG>.
HORLINE = $E906

HORLINE_COUNT = $E913

;; Sets pixels in the working color, stepping through the routine at U, until Y counts down to zero.
;;
;; In:   A = the first pixel's mask, X = its byte, U = the step, Y = the pixels
HLINEDRAW = $E921

VERLINE_POP = $E92F

;; Draws a column of pixels in the working color from <VERBEG> to <VEREND>, at <HORBEG>.
VERLINE = $E931

VERLINE_COUNT = $E93E

;; Draws a line in the working color from <HORBEG>, <VERBEG> to <HOREND>, <VEREND>: a row or a column when it is
;; straight, and otherwise stepping along the longer side, as <ExtendedBasic:DLINE> does.
HDLINE = $E94E

HDLINE_H = $E95D

HDLINE_MAJOR = $E96C

HDLINE_SETUP = $E977

HDLINE_FRAME = $E988

HDLINE_LOOP = $E98D

HDLINE_DONE = $E9AD

;; Steps <HORBEG> right. <HDLINE> keeps these four steps in this order: right, down, left, up.
HINCX = $E9B1

;; Steps <VERBEG> down.
HINCY = $E9B8

;; Steps <HORBEG> left.
HDECX = $E9BF

;; Steps <VERBEG> up.
HDECY = $E9C6

HDIFF_DONE = $E9CC

;; Finds the height from <VERBEG> to <VEREND>.
;;
;; Out:  D = the height, carry = set when the end is above the start
HDIFFY = $E9CD

HDIFF_ABS = $E9D1

;; Finds the width from <HORBEG> to <HOREND>.
;;
;; Out:  D = the width, carry = set when the end is left of the start
HDIFFX = $E9DB

;; Reads a line's ends, [(x1,y1)]-(x2,y2), into <HORBEG>, <VERBEG>, <HOREND> and <VEREND>: the start is the last
;; line's end, <HORDEF> and <VERDEF>, when it is left out.
HLINEPTS = $E9E1

HLINEPTS_END = $E9F0

;; Reads (x,y) into <HORBEG> and <VERBEG>, held to the screen.
HPARXY = $EA04

HPARXY_CLOSE = $EA0A

;; Where Extended BASIC scaled a line's ends, which hi-res graphics do not: it does nothing.
HLINESCALE = $EA0D

;; Finds the routine that steps a pixel's byte and mask one pixel right, for the mode.
;;
;; Out:  U = the routine
HRIGHTRTN = $EA16

;; Finds the routine that steps a pixel's byte one row down.
;;
;; Out:  U = the routine
HDOWNRTN = $EA21

;; The routines that step one pixel right, for each HSCREEN mode.
HRIGHTTAB = $EA25

;; Steps a pixel's byte and mask one pixel right, at a bit to a pixel.
;;
;; In:   A = the mask, X = the byte
HRIGHT1 = $EA2D

HRIGHT_DONE = $EA33

;; Steps a pixel's byte and mask one pixel right, at two bits to a pixel.
;;
;; In:   A = the mask, X = the byte
HRIGHT2 = $EA34

;; Steps a pixel's byte and mask one pixel right, at four bits to a pixel.
;;
;; In:   A = the mask, X = the byte
HRIGHT4 = $EA3D

HRIGHT4_DONE = $EA44

;; Steps a pixel's byte one row down.
;;
;; In:   X = the byte
HDOWN = $EA45

;; Runs HCIRCLE[@](x,y),radius[,color[,ratio[,start[,end]]]]: draws a circle, an ellipse or an arc on the hi-res
;; graphics screen, as CIRCLE does for Extended BASIC: 64 short lines around the center, the height scaled by the
;; ratio, from the start to the end, each a fraction of a turn.
;;
;; Errors: ?HR ERROR with no hi-res graphics screen; ?FC ERROR when the height is too great
HCIRCLE = $EA49

HCIRCLE_ARGS = $EA59

HCIRCLE_RATIO = $EA95

HCIRCLE_START = $EA9F

HCIRCLE_ARC = $EAB3

HCIRCLE_ENTRY = $EAC7

HCIRCLE_SCALE = $EAE7

HCIRCLE_RIGHT = $EB13

HCIRCLE_HMAX = $EB1E

HCIRCLE_H = $EB20

HCIRCLE_DOWN = $EB32

HCIRCLE_VMAX = $EB3D

HCIRCLE_V = $EB3F

HCIRCLE_NEXT = $EB48

HCIRCLE_STEP = $EB53

HCIRCLE_LOOP = $EB5C

HCIRCLE_DONE = $EB5F

;; Puts the hi-res graphics screen's largest coordinates in VD3 and VD5: 319 or 639 across, and 191 down.
HCIRCLIM = $EB60

HCIRCLIM_V = $EB73

;; Reads HCIRCLE's start or end, a fraction of a turn, as 64ths: 0 when there is none.
;;
;; Out:  A = the eighth, B = the 64th in it
HCIRCARG = $EB7B

HCIRCARG_SPLIT = $EB91

;; The sines and cosines of the nine points from 0 to an eighth of a turn, in 65536ths: each entry's cosine, then
;; its sine, the first after 1 and 0.
CIRCDATA = $EB99

;; Multiplies the radius, VCF, by a sine or cosine from <CIRCDATA>.
;;
;; In:   U = the entry
;; Out:  X = the offset
HCIRCMUL = $EBBD

HCIRCMUL_DONE = $EBCA

;; Multiplies two 16-bit numbers, as Extended BASIC's <MUL16> does.
;;
;; In:   D = a number, X = the other
;; Out:  Y = the product's high word, U = its low word
HMUL16 = $EBCB

HMUL16_HIGH = $EBEA

;; Runs HPAINT[@](x,y)[,color[,border]]: fills the hi-res graphics screen from a point out to a border, as PAINT
;; does for Extended BASIC. The color is the foreground's and the border the color's unless given. Lines still to
;; fill are kept on task 1's stack, six bytes each: the direction, up or down, the row, the left end and the length.
;;
;; Errors: ?HR ERROR with no hi-res graphics screen; ?OM ERROR when the stack runs out
HPAINT = $EBF5

HPAINT_POINT = $EC05

HPAINT_BORDER = $EC1D

HPAINT_KEEP = $EC47

HPAINT_NEXT = $EC4A

HPAINT_LINE = $EC51

HPAINT_UP = $EC6A

HPAINT_ROW = $EC6E

HPAINT_RIGHT = $EC80

HPAINT_SAVE = $EC83

HPAINT_REST = $EC86

HPAINT_ALONG = $EC88

HPAINT_GAP = $EC9B

HPAINT_PAST = $ECA5

HPAINT_LOOP = $ECB7

HPAINT_DONE = $ECBA

;; Fills leftward from the point, at <HORBEG> and <VERBEG>, to a border or the screen's left edge.
;;
;; Out:  D and X = the pixels filled, zero = set when none
HPNTLEFT = $ECBE

;; Fills rightward from one past the point to a border or the screen's right edge.
;;
;; Out:  D and X = the pixels filled, zero = set when none
HPNTRIGHT = $ECC7

;; Fills along the row, a step at a time through the routine at Y, until a border or an edge.
;;
;; In:   Y = the step, <HINCX> or <HDECX>
;; Out:  D and X = the pixels filled, zero = set when none
HPNTSCAN = $ECCD

HPNTSCAN_LOOP = $ECD1

HPNTSCAN_BORDER = $ECE8

HPNTSCAN_DONE = $ECEA

;; Checks whether the pixel at <HORBEG> and <VERBEG> is the border's color, in VD8.
;;
;; Out:  zero = set for the border, A = its mask, X = its byte
HPNTBORDER = $ECF1

;; Fills rightward after a leftward fill, from where the leftward one began; <HOREND> becomes the row's left end.
;;
;; In:   D = the pixels filled leftward
;; Out:  D = the row's length, X = the pixels filled, less one
HPNTWIDE = $ED01

;; Saves a line to fill on the stack, in the direction opposite to the one being filled.
;;
;; In:   D = kept in VCB; X = the line's length
;; Out:  D = as it came
HPNTBACK = $ED15

HPNTPUSH = $ED20

;; Saves a line to fill on the stack, in the direction being filled, from <HOREND>.
;;
;; In:   D = kept in VCB; X = the line's length
;; Out:  D = as it came
HPNTSAVE = $ED2E

;; Keeps the point's horizontal coordinate in <HOREND>.
HPNTMARK = $ED3A

;; Checks that the stack has room for some bytes more, in task 1's stack block.
;;
;; In:   B = the bytes, up to 127
;; Errors: ?OM ERROR when it has not
HPNTROOM = $ED3F

HPNTROOM_OM = $ED4E

;; Runs HBUFF n,size: makes buffer n, 1 to 255, of size bytes for HGET and HPUT, in block $34; HBUFF 0 frees them
;; all. Each buffer follows the last, with a header: the next one's address, 0 after the last, its number and its
;; size. The first header's address is $FFFF while there are none.
;;
;; Errors: ?FC ERROR past 255; ?DD ERROR when n exists; ?OM ERROR past the block's 7.75K
HBUFF = $ED58

HBUFF_MAP = $ED72

HBUFF_FIND = $ED85

HBUFF_LAST = $ED95

HBUFF_LOOP = $ED97

HBUFF_ADD = $EDA3

HBUFF_HEADER = $EDB0

HBUFF_DONE = $EDBD

;; Checks that a buffer of the size asked for fits from Y.
;;
;; In:   Y = where its header goes, VD3 = its size
;; Errors: ?OM ERROR when it does not
HBUFFROOM = $EDC4

HBUFF_DD = $EDD2

HBUFF_OM = $EDD6

HBUFF_ERROR = $EDD8

;; Runs HGET[@](x1,y1)-(x2,y2),n: copies a rectangle of the hi-res graphics screen into HBUFF's buffer n, as GET
;; does for Extended BASIC, whole bytes at a time.
;;
;; Errors: ?HR ERROR with no hi-res graphics screen; ?FC ERROR when there is no buffer n or it is too small
HGET = $EDE5

;; Runs HPUT[@](x1,y1)-(x2,y2),n[,action]: copies HBUFF's buffer n onto a rectangle of the hi-res graphics screen,
;; as PUT does for Extended BASIC: PSET as it was, the default; PRESET inverted; AND, OR, or NOT, which inverts the
;; screen rather than the buffer.
;;
;; Errors: ?HR ERROR with no hi-res graphics screen; ?FC ERROR when there is no buffer n or it is too small; ?SN
;; ERROR for an action HPUT does not have
HPUT = $EDED

HGETPUT = $EDF4

HGETPUT_RECT = $EE06

HGETPUT_ACTION = $EE23

HGETPUT_FIND = $EE28

HGETPUT_FOUND = $EE34

HGETPUT_MAP = $EE38

HGETPUT_V = $EE50

HGETPUT_BYTES = $EE5D

HGETPUT_ROUND = $EE6D

HGETPUT_FOUR = $EE92

HGETPUT_TWO = $EE96

HGETPUT_ROW = $EEA7

HGETPUT_BYTE = $EEAB

;; HGET's copy: a byte from the screen into the buffer.
;;
;; In:   X = the screen's byte
HGETBYTE = $EEC0

;; Steps to the buffer's next byte.
;;
;; Out:  U = the byte
;; Errors: ?FC ERROR past the buffer's end
HBUFNEXT = $EEC7

;; Raises ?FC ERROR from task 1: goes back to task 0 and BASIC's map first.
HBUFFC = $EED3

;; HPUT's actions: each copy's routine and the token that names it.
HPUTTAB = $EEE0

;; HPUT's PSET: a byte from the buffer onto the screen.
;;
;; In:   X = the screen's byte
HPUTPSET = $EEEF

;; HPUT's PRESET: a byte from the buffer, inverted, onto the screen.
;;
;; In:   X = the screen's byte
HPUTPRESET = $EEF6

;; HPUT's AND: a byte from the buffer ANDed with the screen's.
;;
;; In:   X = the screen's byte
HPUTAND = $EEFE

;; HPUT's OR: a byte from the buffer ORed with the screen's.
;;
;; In:   X = the screen's byte
HPUTOR = $EF07

;; HPUT's NOT: the screen's byte inverted; the buffer's byte is stepped past but not used.
;;
;; In:   X = the screen's byte
HPUTNOT = $EF10

;; Finds HBUFF's buffer, with task 1 and the buffers' block mapped: VCF becomes one before its data, and VD1 its
;; data's end.
;;
;; In:   B = the buffer's number
;; Errors: ?FC ERROR when there is no such buffer
HBUFADR = $EF18

HBUFADR_NEXT = $EF25

HBUFADR_CHECK = $EF2C

;; Runs HPRINT(column,row),expression: draws a string or a number on the hi-res graphics screen in the foreground
;; color, with the 8x8 characters of <HIRESCHR>, from a character column and row: up to 40 columns in modes 1 and 2
;; and 80 in 3 and 4, and 24 rows. What passes the right edge is left off, and control characters show as spaces.
;;
;; Errors: ?HR ERROR with no hi-res graphics screen
HPRINT = $EF3F

HPRINT_STRING = $EF62

HPRINT_COPY = $EF6C

HPRINT_FIT = $EF75

HPRINT_ROOM = $EF7F

HPRINT_ROW = $EF8E

HPRINT_PLACE = $EF96

HPRINT_CHARS = $EFA3

HPRINT_NEXTCHAR = $EFAD

HPRINT_LINE = $EFD9

HPRINT_BYTE = $EFDB

HPRINT_DONE = $EFFE

HPRINT_EXIT = $F001

;; HPRINT's routines that draw a row of a character, eight pixels, for each HSCREEN mode.
HPRINTTAB = $F002

;; Draws a byte of pixels in the foreground color where the mask has them, leaving the rest: a row of a
;; character at one bit to a pixel, and the routine the others draw through.
;;
;; In:   A = the mask, X = the screen's byte
;; Out:  X = the next byte
HPRINT1 = $F00A

;; Draws a row of a character at two bits to a pixel: two bytes, each four pixels of the row.
;;
;; In:   A = the row, X = the screen's byte
HPRINT2 = $F01A

;; Each four pixels of a character's row, as a mask of two bits to a pixel.
HPRINT2TAB = $F035

;; Draws a row of a character at four bits to a pixel: four bytes, each two pixels of the row.
;;
;; In:   A = the row, X = the screen's byte
HPRINT4 = $F045

;; Each four pixels of a character's row, as a mask of four bits to a pixel, two bytes.
HPRINT4TAB = $F06C

;; Turns HPRINT's column and row into pixels, eight to a character.
HPRINTPOS = $F08C

;; HPRINT's characters, 8x8 pixels, from space to DEL: each eight rows, the top row first.
HIRESCHR = $F09D

;; Runs HDRAW string: draws on the hi-res graphics screen as DRAW does for Extended BASIC, with its commands: U, D,
;; L, R, E, F, G and H to move and draw, M to move to a point or by an offset, C for the color, A for the angle,
;; S for the scale, N and B for a move that does not keep its place or does not draw, and X to run a string
;; variable's commands. A number after a command may be =variable;.
;;
;; Errors: ?HR ERROR with no hi-res graphics screen; ?FC ERROR for a command or number HDRAW does not take
HDRAW = $F39D

HDRAW_STRING = $F3B8

;; Reads a command's number, or =variable;.
;;
;; Out:  D = the number, also in VD3
HDRAW_NUMBER = $F3BD

HDRAW_POP = $F3C3

HDRAW_START = $F3C5

HDRAW_NEXT = $F3CF

HDRAW_B = $F3E6

HDRAW_X = $F3EE

HDRAW_LETTER = $F417

HDRAW_C = $F445

HDRAW_A = $F451

HDRAW_S = $F45C

HDRAW_H = $F467

HDRAW_F = $F46D

HDRAW_DIAG = $F46F

HDRAW_E = $F473

HDRAW_G = $F47D

HDRAW_R = $F485

HDRAW_LEVEL = $F487

HDRAW_L = $F48C

HDRAW_D = $F492

HDRAW_U = $F496

HDRAW_UPRIGHT = $F49A

HDRAW_SUB = $F4A1

;; Scales an offset by HDRAW's S: a quarter of it for each step of the scale, or the offset itself at 0.
;;
;; In:   X = the offset
;; Out:  D = the scaled offset
HDRAWSCALE = $F4B2

HDRAWSCALE_MUL = $F4BF

;; Negates D.
NEGACCD = $F4CC

NEGACCD_DONE = $F4D0

HDRAWSCALE_NONE = $F4D1

;; Moves HDRAW's place by an offset, scaled and turned by its scale and angle, and draws a line to it unless B came
;; before, as `DRAWBY` does for Extended BASIC.
;;
;; In:   D = the horizontal offset, X = the vertical offset
HDRAWBY = $F4D4

HDRAWBY_TURN = $F4E5

HDRAWBY_ADD = $F4F1

HDRAWBY_V = $F4FC

;; Moves HDRAW's place to a point, held to the screen, and draws a line to it unless B came before; with N the
;; place stays where it was.
;;
;; In:   U = the horizontal coordinate, X = the vertical coordinate
HDRAWTO = $F507

HDRAWTO_320 = $F510

HDRAWTO_V = $F51F

HDRAWTO_LINE = $F527

HDRAWTO_DRAW = $F53B

HDRAWTO_DONE = $F545

;; HDRAW's M: Mx,y moves to a point, and M+x,y or M-x,y by an offset.
HDRAW_M = $F54C

HDRAW_MBY = $F570

;; Reads one of M's numbers, with a sign when it has one.
;;
;; Out:  D = the number
HDRAW_MNEXT = $F575

HDRAW_MNUM = $F578

HDRAW_MPLUS = $F583

HDRAW_MSIGN = $F584

HDRAW_MDONE = $F590

;; Reads HDRAW's next character, skipping spaces.
;;
;; Out:  A = the character
;; Errors: ?FC ERROR past the string's end
;; Keeps: X
HDRAWCHR = $F591

HDRAWCHR_LOOP = $F593

;; Reads a command's number: =variable; or digits, up to the screen's width.
;;
;; In:   A = the number's first character
;; Out:  D = the number, also in VD3
;; Errors: ?FC ERROR when it is not a number, or past the screen's width
HDRAWVAL = $F5A7

HDRAWVAL_DIGITS = $F5B6

HDRAWVAL_DIGIT = $F5C1

HDRAWVAL_640 = $F5DA

HDRAWVAL_CHECK = $F5DD

;; Steps HDRAW's string back a character.
;;
;; Out:  D = VD3
HDRAWBACK = $F5F2

HDRAWVAL_DONE = $F5FA

;; Multiplies D by ten.
HMUL10 = $F5FD

;; Checks for a digit.
;;
;; In:   A = the character
;; Out:  carry = clear for 0 to 9
HDRAWDIGIT = $F608

HDRAWDIGIT_DONE = $F610

;; Reads the variable a command names, up to the ; that ends it, as BASIC would read it in an expression.
;;
;; Out:  FPA0 = its value, a number or a string's descriptor
HDRAWVAR = $F611

HDRAWVAR_END = $F61F

;; Runs WIDTH 32|40|80: the text screen BASIC prints on, the 32-column CoCo compatible screen or the 40 or 80-column
;; hi-res screen, cleared, with any hi-res graphics screen gone.
;;
;; Errors: ?FC ERROR for any other width
WIDTH = $F636

WIDTH_FC = $F64F

;; WIDTH 32: the CoCo compatible screen, cleared.
COL32 = $F652

;; WIDTH 40: the 40-column screen, cleared.
COL40 = $F65C

COL40_END = $F66D

;; WIDTH 80: the 80-column screen, cleared.
COL80 = $F679

;; Clears the hi-res text screen to spaces in the attributes <H_CRSATT> holds, and puts the cursor at its top left.
;; The screen must be mapped in, as <SELTEXT> maps it.
;;
;; Out:  X = the screen's start
HCLRTEXT = $F68C

;; Fills the hi-res text screen from X to its end.
;;
;; In:   A = the character, B = its attributes, X = where to start
HCLRTEXT_LOOP = $F69B

;; CLS on the hi-res text screen, from <CLS3>: CLS or CLS 0 clears it in the attributes it has; CLS 1 to 8 clears
;; it with the color's palette register as the border and as the characters' attributes; past 8 it clears it to
;; plain spaces, with a message, as Color BASIC's CLS does: Microware's, or once, for CLS 100, the authors'.
;;
;; In:   CC = <CLS>'s, zero = set when CLS has no color
CLS20 = $F6AD

CLS20_DONE = $F6DC

CLS20_PLAIN = $F6E0

CLS20_MSG = $F6E7

CLS20_AUTHORS = $F6F4

;; The message CLS past 8 shows on the hi-res text screen.
MICROMS = $F702

;; The authors' names, which <AUTHNAMES> decodes here at start-up, for CLS 100 to show once.
AUTHORMS = $F71B

CLS20_SHOWNAMES = $F730

CLS20_ERASE = $F74D

;; Typing a line: the patch at <LINEIN_CLEAR> comes here, so the line's input clears the text screen in use.
LINEIN20 = $F757

LINEIN20_GO = $F75E

LINEIN20_HIRES = $F761

;; Puts a border color in the 40 and 80-column screens' video images.
;;
;; In:   A = the color
;; Keeps: Y
SETBORDER = $F766

;; Maps the hi-res text screen in at $2000, with interrupts off.
HTEXTON = $F772

;; Maps BASIC's own RAM back at $2000, and lets interrupts in.
HTEXTOFF = $F778

;; Waits for a key on the hi-res text screen, blinking its cursor, from <WAITKY3>.
;;
;; Out:  A = the key
WAITKY20 = $F77E

;; Blinks the hi-res text screen's cursor: every eleventh call underlines it or not, then waits a moment.
HBLINK = $F787

HBLINK_ON = $F79F

HBLINK_SET = $F7A4

HBLINK_WAIT = $F7A8

;; Prints a character on the hi-res text screen, from <PUTCHR3>: backspace and carriage return move the cursor,
;; other control characters are ignored, and the screen scrolls when the cursor passes the bottom. The cursor is
;; an underlined space.
;;
;; In:   A = the character, and A, B and X on the stack, which it pulls and returns past
PUTCHR20 = $F7AE

PUTCHR20_CR = $F7C4

PUTCHR20_CHAR = $F7CC

PUTCHR20_SCROLL = $F7D7

PUTCHR20_DONE = $F7DE

;; Moves the hi-res text cursor back a character, erasing the one it was on.
;;
;; In:   X = the cursor's address
HBACKSP = $F7E2

HCURSX = $F802

;; Moves the hi-res text cursor forward a character, to the next row past the right edge.
;;
;; In:   X = the cursor's address
;; Out:  X = the new address
HCURFWD = $F807

;; Blanks the rest of the hi-res text cursor's row and moves it to the next row's start.
;;
;; In:   X = the cursor's address
;; Out:  X = the new address
HNEWLINE = $F827

HNEWLINE_LOOP = $F82E

;; Scrolls the hi-res text screen up a row and blanks the last, with the cursor at its start.
;;
;; Out:  X = the cursor's address
HSCROLL = $F854

HSCROLL40 = $F860

HSCROLL_DONE = $F86A

HSCROLL80 = $F86E

;; Blanks the hi-res text screen from X to its end and puts the cursor at X, in the last row.
;;
;; In:   X = where the last row starts
HLASTROW = $F87B

HLASTROW_LOOP = $F88A

;; Starting a new line: the patch at <NEWLIN> comes here, so the hi-res text screen's cursor column counts.
NEWLIN20 = $F8A3

NEWLIN20_LORES = $F8AB

NEWLIN20_HIRES = $F8B1

;; PRINT @: the patch in <ColorBasic:PRINT_AT> comes here. PRINT @ is only for the 32-column screen; on the
;; hi-res text screen it raises ?HP ERROR.
;;
;; In:   D = the position
PRINTAT20 = $F8C3

;; Raises ?HP ERROR: a command for the 32-column screen used on the hi-res text screen, or LOCATE or ATTR without it.
HPERR = $F8CD

;; Runs LOCATE column,row: moves the hi-res text screen's cursor.
;;
;; Errors: ?HP ERROR on the 32-column screen; ?FC ERROR past the screen's columns or 24 rows
LOCATE = $F8D2

LOCATE_80 = $F8EB

LOCATE_CHECK = $F8ED

;; Runs HSTAT character$,attributes,column,row: puts the hi-res text cursor's character, its attributes and its
;; place into four variables.
;;
;; Errors: ?HP ERROR on the 32-column screen; ?TM ERROR for a variable of the wrong type
HSTAT = $F925

HSTAT_COPY = $F963

;; Runs ATTR foreground,background[,B][,U]: the attributes the hi-res text screen prints in, the colors 0 to 7 and
;; blinking or underlined.
;;
;; Errors: ?FC ERROR for a color past 7, or anything but B or U
ATTR = $F9B9

ATTR_FLAGS = $F9E3

ATTR_U = $F9F6

ATTR_SET = $FA06

;; Room past Super Extended BASIC to the constant page, which nothing uses.
SUPEREND = $FA0C

;; The hi-res text cursor's address, in the screen as <SELTEXT> maps it.
H_CRSLOC = $FE00

;; What the ROM holds under the constant page and the I/O page, which the GIME maps elsewhere: a pattern of $FF
;; and $00, eight bytes of each.
ROMFILL = $FE00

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
;; See: <MMUREG>, <SELTASK0>, <SELTASK1>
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
;; attributes. <SETTEXT> and <SETGRAPH> write the eight registers from $FF98 from their images.
;; See: <VIDIMAGE>, <SETVIDEO>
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
;; See: <PALETTE>, <PALIMAGE>
PALETREG = $FFB0

;; The SAM's control bits, $FFC0-$FFDF: a write to an even address clears a bit and to the odd one after it sets
;; it.
;;
;; The bits are the VDG's mode (V0-V2), the display offset (F0-F6), the page (P1), the CPU rate (R0-R1), the
;; memory size (M0-M1) and the map type (TY). `INITHW` clears them all, then sets the display offset for the
;; text screen at <VIDRAM> and the memory size for the RAM chips the jumper names.
;; See: `INITHW`, <VIDRAM>
SAMREG = $FFC0

;; The 6809's interrupt vectors, which the GIME reads from here whatever the ROM's map: each points to the
;; constant page's jump, from `INTIMAGE`, and RESET to <INTRESET>, as Color BASIC's own do in the CoCo 3.
VECTORS = $FFF0

