; rom: $4000-$AFFF sha256=0affb21968498e81413db363bff2a40c458f1db828f2d8318107f482ce9eb25e
; data: $4020-$4022
; data: $4189-$418C
; data: $41BB-$4250
; data: $4267-$4278
; data: $42CB-$42CD
; data: $4417-$4845
; data: $484B-$4A81
; data: $4BE8-$4BEF
; data: $4C88-$4C88
; data: $4D2D-$4D35
; data: $4D39-$4D39
; data: $4DA8-$4DAE
; data: $51C6-$51C6
; data: $5250-$5253
; data: $52A4-$52A4
; data: $5606-$5606
; data: $5609-$5609
; data: $56AF-$56AF
; data: $5767-$5778
; data: $57B9-$57C8
; data: $58B6-$58B6
; data: $591B-$591B
; data: $5AF0-$5AF7
; data: $5EF9-$5EFA
; data: $5F5B-$5F5B
; data: $60B6-$60B6
; data: $619D-$61A7
; data: $63ED-$640A
; data: $650B-$650B
; data: $6624-$6624
; data: $6646-$6646
; data: $66C0-$66C4
; data: $69D8-$69E1
; data: $6A4C-$6A5B
; data: $6BC4-$6BC8
; data: $6CB3-$6CBA
; data: $6DD9-$6DE0
; data: $6F6B-$6F6B
; data: $6F77-$6F77
; data: $6FE4-$7045
; data: $751B-$751B
; data: $751E-$751E
; data: $7541-$7541
; data: $7566-$7566
; data: $75CE-$75D0
; data: $7663-$76C4
; data: $77E9-$77E9
; data: $77F9-$77F9
; data: $78FE-$7902
; data: $7958-$7958
; data: $795B-$795B
; data: $7D27-$7D27
; data: $7EB9-$7ED0
; data: $7ED9-$7FFF
; data: $81F3-$8202
; data: $8242-$824C
; data: $835B-$8360
; data: $8490-$849E
; data: $84DF-$84DF
; data: $899C-$89C9
; data: $8AF8-$8AF8
; data: $8B2E-$8B32
; data: $8BFB-$8BFB
; data: $8E17-$8E25
; data: $8E29-$8E2D
; data: $8F76-$8FB6
; data: $9005-$9032
; data: $912B-$912B
; data: $915A-$915E
; data: $9485-$94B2
; data: $94E3-$951F
; data: $98A5-$98A5
; data: $9A53-$9A53
; data: $9CCA-$9CE2
; data: $9D1C-$9D23
; data: $9F25-$9F4E
; data: $A1A6-$A1A6
; data: $A3B8-$A3BE
; data: $A5E9-$A5E9
; data: $A5EC-$A5EC
; data: $A627-$A666
; data: $A744-$A744
; data: $A7E8-$A7F5
; data: $A82A-$A82F
; data: $AA81-$AEFF
; data: $AFA8-$AFFF
;; The names of the Commodore 128's BASIC 7.0, 1986, $4000-$AFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; Value the stack pointer is reset to (low byte $FB) when BASIC starts or clears its stack.
STKEND = 507

;; Base ($09FF) of BASIC's run-time stack for FOR, GOSUB and DO entries, which grows downward toward STKTOP.
STKBOT = 2559

;; Processor port data register of the 8502 at $01 (cassette lines and the CAPS LOCK key sense bit on the 128).
;; Also: R8502 (M128)
_6510_DATA_REG = $01

;; Token that the run-time stack search looks for (FOR, GOSUB or DO); SYS also uses this byte as the bank number for
;; the kernal's JSRFAR.
SRCHTK = $02

;; Bank number for the kernal's JSRFAR/JMPFAR; SYS stores the target bank here.
_BANK = $02

;; High byte of the target address for the kernal's JSRFAR/JMPFAR (used by SYS).
_PCHI = $03

;; Low byte of the target address for the kernal's JSRFAR/JMPFAR (used by SYS).
_PCLO = $04

;; Status register passed to and returned from a SYS call (via JSRFAR); RREG reads it.
;; Also: S_REG (M128)
_S_REG = $05

;; Accumulator passed to and returned from a SYS call; RREG reads it.
;; Also: A_REG (M128)
_A_REG = $06

;; X register passed to and returned from a SYS call; RREG reads it.
;; Also: X_REG (M128)
_X_REG = $07

;; Y register passed to and returned from a SYS call; RREG reads it.
;; Also: Y_REG (M128)
_Y_REG = $08

;; Scan delimiter character used while searching text (for example the character that ends a DATA item or string);
;; shares its byte with INTEGR.
CHARAC = $09

;; One-byte integer work location, the same byte as CHARAC.
INTEGR = $09

;; Second scan delimiter, used together with CHARAC when scanning strings and statements (for example the closing
;; quote).
ENDCHR = $0A

;; Screen column saved for the TAB and SPC calculations of PRINT.
TRMPOS = $0B

;; LOAD/VERIFY flag passed to the kernal: 0 for load, nonzero for verify.
VERCK = $0C

;; General counter, for example the buffer index during tokenizing and the dimension count when an array is located.
COUNT = $0D

;; Flag set while a DIM statement is creating an array, so the variable lookup creates rather than complains.
DIMFLG = $0E

;; Type of the last expression evaluated: $FF for a string, $00 for a number.
VALTYP = $0F

;; Numeric type of the last expression: $80 for an integer, $00 for floating point.
INTFLG = $10

;; Quote-mode flag while LIST prints a line: toggled at each quote so tokens inside strings are not expanded. Shares
;; its byte with GARBFL.
DORES = $11

;; Garbage-collection flag: GETSPA uses it to try string garbage collection only once before reporting OUT OF MEMORY.
;; The DS function also uses this byte as a temporary while it converts the status digits. Same byte as DORES.
GARBFL = $11

;; Flag that forbids subscripted and integer variables where they are not allowed, such as FN names and FOR loop
;; variables.
SUBFLG = $12

;; Kind of input in progress, telling INPUT, GET and READ apart in their shared code.
INPFLG = $13

;; Mask of the relational comparisons wanted (less, equal, greater) while evaluating a comparison operator; shares its
;; byte with TANSGN.
DOMASK = $14

;; Sign flag used by the TAN and trigonometric routines; the same byte as DOMASK.
TANSGN = $14

;; Logical file number of the current input/output channel used by BASIC (0 for screen and keyboard).
CHANNL = $15

;; Two-byte integer result: a line number being searched for, or the address for PEEK, POKE, SYS and WAIT. Same bytes
;; as POKER.
LINNUM = $16

;; Address for POKE, PEEK and similar statements; the same two bytes as LINNUM.
POKER = $16

;; Offset of the next free entry in the temporary string descriptor stack TEMPST.
TEMPPT = $18

;; Pointer to the most recently used entry of the temporary string descriptor stack.
LASTPT = $19

;; Temporary string descriptor stack: room for three descriptors of three bytes each.
TEMPST = $1B

;; General-purpose two-byte pointer; the same location as INDEX1.
INDEX = $24

;; General-purpose two-byte pointer, used for indirect loads through INDIN1_RAM1 and by many string routines.
INDEX1 = $24

;; Second general-purpose two-byte pointer, read through INDIN2.
INDEX2 = $26

;; High byte of the product built by the integer multiply (UMULT) used for array indexing; RESHO..RESLO hold the
;; result.
RESHO = $28

;; Second byte of the integer multiply product.
RESMOH = $29

;; Value added during integer multiply; the same byte as RESMO.
ADDEND = $2A

;; Third byte of the integer multiply product.
RESMO = $2A

;; Low byte of the integer multiply product.
RESLO = $2B

;; Pointer to the start of BASIC program text in bank 0.
TXTTAB = $2D

;; Pointer to the start of the simple-variable table in bank 1.
VARTAB = $2F

;; Pointer to the start of the array table in bank 1.
ARYTAB = $31

;; Pointer to the end of the array table (start of free memory) in bank 1.
STREND = $33

;; Pointer to the bottom of string space in bank 1; strings are allocated downward from MAX_MEM_1.
FRETOP = $35

;; Pointer to the most recently allocated string in bank 1.
FRESPC = $37

;; Pointer to the top of memory available for variables and strings in bank 1.
MAX_MEM_1 = $39

;; Line number of the BASIC line being executed; the high byte is $FF in direct mode.
CURLIN = $3B

;; Pointer to the current character of BASIC text, advanced by CHRGET.
TXTPTR = $3D

;; Pointer to the entry found by the run-time stack search (FOR, GOSUB or DO); the same bytes as FORM.
FNDPNT = $3F

;; Line number of the DATA statement currently being read.
DATLIN = $41

;; Pointer to the next DATA item for READ.
DATPTR = $43

;; Pointer into the input being processed by INPUT, GET and READ.
INPPTR = $45

;; Name of the variable being looked up, two bytes with type bits in bit 7.
VARNAM = $47

;; Position of the decimal point while a number is converted to text; the same bytes as VARPNT.
FDECPT = $49

;; Pointer to the value of the variable just found or created.
VARPNT = $49

;; AND mask for WAIT; the same byte as the low byte of FORPNT.
ANDMSK = $4B

;; Pointer to the variable of a FOR loop, or to the variable receiving a value in LET, INPUT and READ.
FORPNT = $4B

;; Index into the line being printed by LIST; the same location as FORPNT.
LSTPNT = $4B

;; Exclusive-OR mask for WAIT; the high byte of FORPNT.
EORMSK = $4C

;; Pointer into the operator table during expression evaluation; the same bytes as VARTXT.
OPPTR = $4D

;; Mask of the relational operators found so far in an expression.
OPMASK = $4F

;; Pointer to the FN definition being evaluated; the same location as GRBPNT and TEMPF3.
DEFPNT = $50

;; Pointer used by string garbage collection; shares the bytes of DEFPNT and TEMPF3.
GRBPNT = $50

;; Pointer to a string descriptor being worked on.
DSCPNT = $52

;; Flags for LIST: bit 7 is set while HELP lists the line, until HELPSB clears it on switching the error highlight on.
HELPER = $55

;; JMP opcode followed by a two-byte address ($57-$58), built at run time to dispatch to a function routine.
JMPER = $56

;; Overflow (rounding) byte kept between steps of floating-point multiply; the same byte as the high byte of JMPER's
;; address.
OLDOV = $58

;; Temporary floating-point register at $59; INSTR reuses it for its pointers and counters.
TEMPF1 = $59

;; Pointer into an array during DIM and array setup; the same bytes as HIGHDS.
;; Also: ARRYPNT (M128)
ARYPNT = $5A

;; Destination end pointer for the block move routine BLTU.
HIGHDS = $5A

;; Source end pointer for the block move routine BLTU.
HIGHTR = $5C

;; INSTR: descriptor of the first string (length and address).
STR1 = $5D

;; Temporary floating-point register at $5E.
TEMPF2 = $5E

;; Count of digits before the decimal point while a number is converted to text.
DECCNT = $5F

;; INSTR: descriptor of the second string.
STR2 = $60

;; Exponent of ten accumulated while a number is read from text (FIN); the same byte as STR2.
TENEXP = $60

;; Flag set once a decimal point has been seen while reading a number; the same byte as LOWTR.
DPTFLG = $61

;; Pointer used by string garbage collection; shares its bytes with LOWTR.
GRBTOP = $61

;; Pointer to the line found by the line search (FNDLIN), and the source start pointer for BLTU.
LOWTR = $61

;; Sign of the exponent while a number is read from text.
EXPSGN = $62

;; Temporary string descriptor built when a new string is made; overlaps FAC1.
DSCTMP = $63

;; Floating-point accumulator 1 (FAC1), six bytes from FACEXP to FACSGN.
;; Also: FAC1 (M128)
FAC = $63

;; Exponent byte of FAC1.
FACEXP = $63

;; PAINT: flag that the fill may continue to the left; the same byte as FACEXP.
LEFT_FLAG = $63

;; INSTR: starting position for the search.
POSITN = $63

;; Most significant mantissa byte of FAC1.
FACHO = $64

;; INSTR: count of characters matched so far, the index into the second string.
MATCH = $64

;; PAINT: flag that the fill may continue to the right.
RIGHT_FLAG = $64

;; Second mantissa byte of FAC1.
FACMOH = $65

;; Third mantissa byte of FAC1; integer results are returned in FACMO (high) and FACLO (low).
FACMO = $66

;; Array index being processed while an array element is located; the same byte as FACMO.
INDICE = $66

;; Least significant mantissa byte of FAC1.
FACLO = $67

;; Sign byte of FAC1 (bit 7 set for negative).
FACSGN = $68

;; Number of terms left while a polynomial is evaluated; the same byte as SGNFLG.
DEGREE = $69

;; Sign flag used while converting text to a number and in polynomial evaluation.
SGNFLG = $69

;; Exponent byte of floating-point accumulator 2 (ARG).
;; Also: FAC2 (M128)
ARGEXP = $6A

;; Most significant mantissa byte of ARG.
ARGHO = $6B

;; Second mantissa byte of ARG.
ARGMOH = $6C

;; Third mantissa byte of ARG.
ARGMO = $6D

;; Least significant mantissa byte of ARG.
ARGLO = $6E

;; Sign byte of ARG.
ARGSGN = $6F

;; Sign comparison of FAC1 and ARG ($FF when they differ), set before arithmetic.
ARISGN = $70

;; Pointer to a string being worked on; the same location as ARISGN.
STRNG1 = $70

;; Rounding (overflow) byte below FACLO.
FACOV = $71

;; Running size total while the size of an array is computed.
CURTOL = $72

;; Pointer into the number-output buffer FBUFFR while a number is converted to text.
FBUFPT = $72

;; Pointer to the coefficient table during polynomial evaluation.
POLYPT = $72

;; Pointer to a second string being worked on.
STRNG2 = $72

;; Line-number increment for AUTO; 0 when AUTO is off.
AUTINC = $74

;; Flag set when the 9K/10K bitmap graphics area has been allocated (program text moved up).
MVDFLG = $76

;; General temporary: leading-zero counter in PRINT USING, temporary for MOVSPR and SPRITE, and for MID$ assignment.
Z_P_TEMP_1 = $77

;; Counter used by various routines (MID$ assignment, INSTR, sprite code); the same byte as KEYSIZ.
HULP = $78

;; Length of the KEY definition being listed or assigned.
KEYSIZ = $78

;; Temporary used by the indirect load routines and their callers.
SYNTMP = $79

;; Descriptor (length and address) of the DS$ disk status string.
DSDESC = $7A

;; Pointer to the top of BASIC's run-time stack (FOR, GOSUB and DO entries) at $0800-$09FF.
TOS = $7D

;; Run/direct mode flag: nonzero while a program runs.
RUNMOD = $7F

;; Status bits of the DOS command parser, one bit for each parameter found; also POINT.
;; Also: PARST (M128)
PARSTS = $80

POINT = $80

;; Second status byte of the DOS command parser.
PARSTX = $81

;; Stack pointer saved by NEWSTT at the start of each statement.
OLDSTK = $82

;; Current color source selected for drawing (0 background, 1 foreground, 2 and 3 multicolor).
COLSEL = $83

;; Color for multicolor source 2 in multicolor bitmap mode.
MULTICOLOR_1 = $84

;; Color for multicolor source 3 in multicolor bitmap mode.
MULTICOLOR_2 = $85

;; Current foreground drawing color for the bitmap screen.
FOREGROUND = $86

;; Scale factor for X coordinates (two bytes).
SCALE_X = $87

;; Scale factor for Y coordinates (two bytes).
SCALE_Y = $89

;; PAINT mode: stop at any non-background pixel, or only at pixels of the fill color.
STOPNB = $8B

;; Pointer into the bitmap or color memory, set by the pixel address routines.
GRAPNT = $8C

;; Temporary for the graphics and sprite routines.
;; Also: VTEMP (M128)
VTEMP1 = $8E

;; Second temporary for the graphics and sprite routines.
VTEMP2 = $8F

;; Kernal's load start address ($AC-$AD); after BLOAD it holds the address the file was loaded to.
;; Also: SAL (M128)
_STARTING_ADDR = $AC

;; Kernal's current device number.
;; Also: FA (M128)
_FA = $BA

;; Kernal's count of characters waiting in the keyboard buffer.
;; Also: NDX (M128)
_NDX = $D0

;; Screen editor's active-display flag: bit 7 set when the 80-column screen is active.
;; Also: MODE (M128)
_MODE = $D7

;; Screen editor's graphics mode byte for the VIC: bit 7 multicolor, bit 6 split screen, bit 5 bitmap; BASIC sets it
;; in GRAPHIC.
;; Also: GRAPHM (M128)
_GRAPHM = $D8

;; Screen editor's bottom row of the current window.
;; Also: SCBOT (M128)
_SCREEN_BOTTOM = $E4

;; Screen editor's top row of the current window.
;; Also: SCTOP (M128)
_SCREEN_TOP = $E5

;; Screen editor's left column of the current window.
;; Also: SCLF (M128)
_SCREEN_LEFT = $E6

;; Screen editor's right column of the current window.
;; Also: SCRT (M128)
_SCREEN_RIGHT = $E7

;; Screen editor's current character color (attribute).
_TEXT_COLOR = $F1

;; Screen editor's auto-insert mode flag.
;; Also: INSFLG (M128)
_AUTOINSERT = $F6

;; Work buffer at the bottom of the stack page: the number-to-text output buffer; the DOS statements clear it with
;; their work area (they build filenames in SAVRAM).
FBUFFR = $0100

;; Loop counter used while the DOS command string is built.
XCNT = $0110

;; Length of DOS filename 1.
DOSF1L = $0111

;; Drive number 1 for a DOS command.
DOSDS1 = $0112

;; Length of DOS filename 2.
DOSF2L = $0113

;; Drive number 2 for a DOS command.
DOSDS2 = $0114

;; Address of DOS filename 2.
DOSF2A = $0115

;; Start address for BLOAD and BSAVE (two bytes).
DOSOFL = $0117

;; End address for BSAVE (two bytes).
DOSOFH = $0119

;; Logical file number for a DOS command.
DOSLA = $011B

;; Device number for a DOS command.
DOSFA = $011C

;; Secondary address for a DOS command.
DOSSA = $011D

;; Record length for a relative file (DOPEN with L).
DOSRCL = $011E

;; Bank number for BLOAD, BSAVE and other DOS commands.
DOSBNK = $011F

;; Disk ID for HEADER (two characters).
DOSDID = $0120

;; Flag set when a disk ID was given.
DIDCHK = $0122

;; PRINT USING: index of the start of the number.
BNR = $0123

;; PRINT USING: index of the end of the number.
ENR = $0124

;; PRINT USING: dollar-sign flag.
DOLR = $0125

FLAG = $0126

;; PRINT USING: counter.
SWE = $0127

;; PRINT USING: sign of the exponent.
USGN = $0128

;; PRINT USING: index of the exponent.
UEXP = $0129

;; PRINT USING: number of digits before the decimal point.
VN = $012A

;; PRINT USING: justify flag.
CHSN = $012B

;; PRINT USING: number of field positions before the decimal point.
VF = $012C

;; PRINT USING: number of field positions after the decimal point.
NF = $012D

;; PRINT USING: plus/minus flag for the field.
POSP = $012E

;; PRINT USING: exponent flag for the field.
FESP = $012F

;; PRINT USING: switch.
ETOF = $0130

;; PRINT USING: character counter for the field.
CFORM = $0131

;; PRINT USING: sign of the number.
SNO = $0132

;; PRINT USING: blank or asterisk fill flag.
BLFD = $0133

;; PRINT USING: index of the start of the field.
BEGFD = $0134

;; PRINT USING: length of the format string.
LFOR = $0135

;; PRINT USING: index of the end of the field.
ENDFD = $0136

;; BASIC and monitor input buffer (161 bytes).
BUF = $0200

;; Kernal location holding the zero-page address of the pointer used by the kernal STASH (INDSTA) call.
_STASH_VECTOR = $02B9

;; Vector for extended (escaped) functions not handled by BASIC itself; BASIC jumps through it for unknown $CE
;; function tokens.
ESC_FN_VEC = $02FC

;; Indirect vector for the error handler (error number in X).
IERROR = $0300

;; Indirect vector for the main direct-mode loop.
IMAIN = $0302

;; Indirect vector for the tokenizer (CRUNCH).
ICRNCH = $0304

;; Indirect vector for listing one character or token (QPLOP).
IQPLOP = $0306

;; Indirect vector for executing one statement (GONE).
IGONE = $0308

;; Indirect vector for evaluating one expression element (EVAL).
IEVAL = $030A

;; Indirect vector for tokenizing keywords that need escape tokens, so new keywords can be added.
;; Also: ICRNCH2 (M128)
IESCLK = $030C

;; Indirect vector for listing escape tokens.
;; Also: IQPLOP2 (M128)
IESCPR = $030E

;; Indirect vector for executing escaped statements.
;; Also: IGONE2 (M128)
IESCEX = $0310

;; Kernal keyboard buffer (10 bytes).
;; Also: KEYBUF (M128)
_KEYD = $034A

;; RAM copy of the character-fetch routine: advances TXTPTR and returns the next text character from bank 0, with
;; carry clear for a digit and zero set at the end of a statement.
CHRGET = $0380

;; Entry of the RAM character-fetch routine that rereads the current character without advancing TXTPTR.
CHRGOT = $0386

;; Part of the RAM character-fetch routine that classifies the character (skips spaces, sets carry and zero flags).
QNUM = $0390

;; RAM routine that reads a byte from bank 0 through a zero-page pointer whose address is in A (offset in Y).
;; Also: INDSUB_RAMO (M128)
INDSUB_RAM0 = $039F

;; RAM routine that reads a byte from bank 1 through a zero-page pointer whose address is in A (offset in Y).
INDSUB_RAM1 = $03AB

;; RAM routine that reads a byte from bank 1 through INDEX1 (offset in Y).
INDIN1_RAM1 = $03B7

;; RAM routine that reads a byte through INDEX2 (offset in Y).
INDIN2 = $03C0

;; RAM routine that reads a byte of program text through TXTPTR (offset in Y).
INDTXT = $03C9

;; Three zero bytes in RAM, copied from ROM: a null string descriptor and the dummy value returned for reserved
;; variable names.
ZERO = $03D2

;; Bank used by PEEK, POKE, SYS, WAIT and similar statements, set by the BANK statement.
CURRENT_BANK = $03D5

;; Four-byte temporary for INSTR (saved string descriptors).
TMPDES = $03D6

;; Bank from which the text-to-number routine (FIN) reads its characters.
FIN_BANK = $03DA

;; Four-byte temporary for SSHAPE and GSHAPE (shape size), also used by SPRSAV.
SAVSIZ = $03DB

;; Fill byte the floating-point right shifts copy into the top of the mantissa (SHIFTR, QINT): 0, except $FF while
;; QINT shifts a negative FAC1.
BITS = $03DF

;; Temporary for SPRSAV.
;; Also: SPRTMP (M128)
SPRTMP_1 = $03E0

;; Second temporary for SPRSAV.
SPRTMP_2 = $03E1

;; Foreground and background colors packed into one byte (high and low nybble), as written to bitmap color memory.
FG_BG = $03E2

;; Foreground and multicolor 1 colors packed into one byte.
FG_MC1 = $03E3

;; Kernal's system restart vector; BASIC points it at its warm start ($4003) during cold start.
;; Also: SYSTEM_VECTOR (M128)
_RESTART_VECTOR = $0A00

;; Kernal's video standard flag: $FF for PAL, $00 for NTSC.
;; Also: PALNTS (M128)
_PAL_NTSC = $0A03

;; Kernal initialization status byte; BASIC sets bit 0 at cold start, which makes the kernal's IRQ handler call
;; BASIC's.
;; Also: INIT_STATUS (M128)
_INIT_STATUS = $0A04

;; Kernal's three-byte countdown timer (jiffies), which SLEEP loads and waits on.
;; Also: TIMER (M128)
_SLEEP_COUNTER = $0A1D

;; Screen editor's raster line for the split between bitmap and text in split-screen mode.
;; Also: SPLIT (M128)
_SPLIT = $0A34

;; Text of the programmable key definitions, after their length table.
_PKY_BUFFER = $100A

;; Buffer where DOS statements build the command string sent to the drive (49 bytes).
DOSSTR = $1100

;; Start of the graphics work variables.
VWORK = $1131

;; Pixel cursor X coordinate.
XPOS = $1131

;; Pixel cursor position (X then Y), the same address as XPOS.
XYPOS = $1131

;; Pixel cursor Y coordinate.
YPOS = $1133

;; Destination X coordinate of a graphics operation.
XDEST = $1135

;; Destination Y coordinate of a graphics operation.
YDEST = $1137

;; Line drawing: absolute X and Y distances, the same address as XABS.
XYABS = $1139

;; Line drawing: signs (directions) of the X and Y steps, two bytes each.
XYSGN = $113D

;; Line drawing: four-byte work area for the step counts.
FCT = $1141

;; Line drawing: error term (two bytes).
ERRVAL = $1145

;; Line drawing: index of the smaller of the two distances.
LESSER = $1147

;; Line drawing: index of the larger of the two distances.
GREATR = $1148

;; Sign (quadrant) of the angle being converted.
ANGSGN = $1149

;; Sine of the angle, as a fraction (two bytes).
SINVAL = $114A

;; Cosine of the angle, as a fraction (two bytes).
COSVAL = $114C

;; Temporary for the angle and distance routines.
ANGCNT = $114E

;; General graphics parameter: center X, the same address as XCIRCL.
XCENTR = $1150

;; General graphics parameter: center Y.
YCENTR = $1152

;; SSHAPE/GSHAPE: string length.
STRSZ = $1153

;; BOX: rotation angle.
BOXANG = $1154

;; GSHAPE: replace mode (how the shape is combined with the screen).
GETTYP = $1154

;; General graphics parameter: first X distance.
XDIST1 = $1154

;; CIRCLE: X radius.
XRADUS = $1154

;; SSHAPE/GSHAPE: position counter in the shape string.
STRPTR = $1155

;; SSHAPE/GSHAPE: old bitmap byte.
OLDBYT = $1156

;; BOX: X count.
XCOUNT = $1156

;; CIRCLE: Y radius.
YRADUS = $1156

;; SSHAPE/GSHAPE: new string or bitmap byte.
NEWBYT = $1157

;; General graphics parameter: second X distance.
XDIST2 = $1158

;; SSHAPE/GSHAPE: shape width (two bytes).
XSIZE = $1159

;; BOX: length of a side.
BXLENG = $115A

;; SSHAPE/GSHAPE: shape height (two bytes).
YSIZE = $115B

;; CIRCLE: starting arc angle.
ANGBEG = $115C

;; BOX: X coordinate of corner 2.
XCORD2 = $115C

;; SSHAPE/GSHAPE: saved shape width.
XSAVE = $115D

;; CIRCLE: ending arc angle.
ANGEND = $115E

;; CHAR: column counter.
COLCNT = $115E

;; BOX: Y coordinate of corner 2.
YCORD2 = $115E

;; CHAR: row counter.
ROWCNT = $115F

;; SSHAPE/GSHAPE: saved string descriptor address.
STRADR = $115F

;; CHAR: string character counter.
STRCNT = $1160

;; CIRCLE: X radius times the cosine of the rotation angle.
XRCOS = $1160

;; SSHAPE/GSHAPE: bit index within a byte.
BITIDX = $1161

;; High byte of the character ROM address used by CHAR on the bitmap screen.
;; Also: CHRPAG (M128)
CHARACTER_ROM = $1168

;; GSHAPE: bit counter.
BITCNT = $1169

;; SCALE on/off flag.
SCALEM = $116A

;; Line width for drawing (0 single, nonzero double), set by WIDTH.
WIDTH = $116B

;; BOX fill flag.
FILFLG = $116C

;; Temporary bit mask for the pixel and sprite routines.
BITMSK = $116D

;; Counter used by CHAR and the sprite routines.
NUMCNT = $116E

;; Trace mode flag (TRON/TROFF).
TRCFLG = $116F

;; RENUMBER: new starting line number.
;; Also: RENUM_TMPS (M128)
RENUM_TMP_1 = $1170

;; RENUMBER: increment.
RENUM_TMP_2 = $1172

;; CATALOG: count of words left to read in a directory entry's header.
T3 = $1174

;; CATALOG: two bytes read from the directory (the block count printed for each entry).
T4 = $1175

;; Graphics temporary.
VTEMP3 = $1177

;; Graphics temporary.
VTEMP4 = $1178

;; Graphics temporary.
VTEMP5 = $1179

;; Pointer to the routine that converts floating point to a signed integer (FLPINT), for machine language users.
ADRAY1 = $117A

;; Pointer to the routine that converts an integer to floating point (GIVAYF), for machine language users.
ADRAY2 = $117C

;; Speed and direction tables for moving sprites (88 bytes), updated by the BASIC IRQ routine.
SPRITE_DATA = $117E

;; Copy of the VIC sprite registers (21 bytes) that the IRQ routine writes to the chip during retrace.
VIC_SAVE = $11D6

;; High byte of the upper/lower case character ROM set, for CHAR.
UPPER_LOWER = $11EB

;; High byte of the upper case/graphics character ROM set, for CHAR.
UPPER_GRAPHIC = $11EC

;; Secondary address of the file saved during RECORD.
DOSSA_TEMP = $11ED

;; Line number where the program stopped, for CONT.
OLDLIN = $1200

;; Text pointer where the program stopped, for CONT.
OLDTXT = $1202

;; The four PRINT USING characters set by PUDEF, starting with PUFILL.
PUCHRS = $1204

;; PRINT USING fill character.
PUFILL = $1204

;; PRINT USING comma character.
PUCOMA = $1205

;; PRINT USING decimal point character.
PUDOT = $1206

;; PRINT USING currency character.
PUMONY = $1207

;; Number of the last error, read by ER.
ERRNUM = $1208

;; Line of the last error, read by EL ($FFFF when none).
ERRLIN = $1209

;; Line number set by TRAP; a high byte of $FF means no trap.
TRAPNO = $120B

;; High byte of the trap line, kept while a trap is being serviced (TRAPNO is disabled meanwhile) and restored by
;; RESUME.
TMPTRP = $120D

;; Text pointer of the statement that caused the trapped error, for RESUME.
ERRTXT = $120E

;; Pointer to the end of program text in bank 0.
TEXT_TOP = $1210

;; Pointer to the top of memory for program text in bank 0.
MAX_MEM_0 = $1212

;; Text pointer saved by DO/LOOP.
TMPTXT = $1214

;; Line number saved by DO/LOOP.
TMPLIN = $1216

;; JMP instruction and address for the USR function (3 bytes).
USRPOK = $1218

;; Seed of the RND function (5 bytes).
RNDX = $121B

;; Degrees per segment when drawing a circle.
CIRCLE_SEGMENT = $1220

;; PLAY tempo, set by TEMPO.
TEMPO_RATE = $1222

;; PLAY: duration counters of the three voices (two bytes each).
VOICES = $1223

;; PLAY: duration of the current note.
NTIME = $1229

;; PLAY: current octave.
OCTAVE = $122B

;; PLAY: sharp/flat flag for the next note.
SHARP = $122C

;; PLAY: frequency of the current note.
PITCH = $122D

;; PLAY: current voice.
VOICE = $122F

;; PLAY: waveform control byte of each voice (3 bytes).
WAVE0 = $1230

;; PLAY: dotted-note flag.
DNOTE = $1233

;; FILTER: saved filter parameters (4 bytes).
;; Also: FILTSAV (M128)
FLTSAV = $1234

;; FILTER: flag.
FLTFLG = $1238

;; ENVELOPE/PLAY: temporary nybble.
NIBBLE = $1239

;; ENVELOPE: instrument (envelope) number being set.
TONNUM = $123A

;; ENVELOPE: parameter values (3 bytes).
TONVAL = $123B

;; ENVELOPE: parameter counter.
PARCNT = $123E

;; Attack/decay value of each of the ten instruments.
ATKTAB = $123F

;; Sustain/release value of each instrument.
SUSTAB = $1249

;; Waveform of each instrument.
WAVTAB = $1253

;; Pulse width low byte of each instrument.
PULSLW = $125D

;; Pulse width high byte of each instrument.
PULSHI = $1267

;; Current filter settings (5 bytes) used by PLAY and FILTER.
FILTERS = $1271

;; COLLISION: one flag per collision type, set by the IRQ routine when that collision happened.
INT_TRIP_FLAG = $1276

;; COLLISION: low bytes of the handler line number for each collision type.
;; Also: INT_ADR (M128)
INT_ADR_LO = $1279

;; COLLISION: high bytes of the handler line number for each collision type.
INT_ADR_HI = $127C

;; COLLISION: enable bits of the collision types being watched.
INTVAL = $127F

;; COLLISION: type being serviced.
COLTYP = $1280

;; SOUND: voice of the statement being executed.
SOUND_VOICE = $1281

;; SOUND: duration low byte, one per voice.
SOUND_TIME_LO = $1282

;; SOUND: duration high byte, one per voice.
SOUND_TIME_HI = $1285

;; SOUND: frequency (sweep maximum) low byte, one per voice.
SOUND_MAX_LO = $1288

;; SOUND: frequency (sweep maximum) high byte, one per voice.
SOUND_MAX_HI = $128B

;; SOUND: minimum sweep frequency low byte, one per voice.
SOUND_MIN_LO = $128E

;; SOUND: minimum sweep frequency high byte, one per voice.
SOUND_MIN_HI = $1291

;; SOUND: sweep direction, one per voice.
SOUND_DIRECTION = $1294

;; SOUND: sweep step low byte, one per voice.
SOUND_STEP_LO = $1297

;; SOUND: sweep step high byte, one per voice.
SOUND_STEP_HI = $129A

;; SOUND: current frequency low byte, one per voice.
SOUND_FREQ_LO = $129D

;; SOUND: current frequency high byte, one per voice.
SOUND_FREQ_HI = $12A0

;; SOUND: duration low byte of the statement being parsed.
TEMP_TIME_LO = $12A3

;; SOUND: duration high byte of the statement being parsed.
TEMP_TIME_HI = $12A4

;; SOUND: frequency low byte being parsed.
TEMP_MAX_LO = $12A5

;; SOUND: frequency high byte being parsed.
TEMP_MAX_HI = $12A6

;; SOUND: minimum sweep frequency low byte being parsed.
TEMP_MIN_LO = $12A7

;; SOUND: minimum sweep frequency high byte being parsed.
TEMP_MIN_HI = $12A8

;; SOUND: sweep direction being parsed.
TEMP_DIRECTION = $12A9

;; SOUND: sweep step low byte being parsed.
TEMP_STEP_LO = $12AA

;; SOUND: sweep step high byte being parsed.
TEMP_STEP_HI = $12AB

;; SOUND: starting frequency low byte being parsed.
TEMP_FREQ_LO = $12AC

;; SOUND: starting frequency high byte being parsed.
TEMP_FREQ_HI = $12AD

;; SOUND: pulse width low byte being parsed.
TEMP_PULSE_LO = $12AE

;; SOUND: pulse width high byte being parsed.
TEMP_PULSE_HI = $12AF

;; SOUND: waveform being parsed.
TEMP_WAVEFORM = $12B0

;; Temporary for the POT and PEN functions.
POT_TEMP_1 = $12B1

;; Temporary for the POT function.
POT_TEMP_2 = $12B2

;; WINDOW: the four parameters (left, top, right, bottom) while they are checked.
;; Also: WINDOW_TEMPS (M128)
WINDOW_TEMP = $12B3

;; Work area (67 bytes) used by SPRDEF and SPRSAV for a sprite pattern, and by the DOS parser.
SAVRAM = $12B7

;; SPRDEF: mode indicator.
DEFMOD = $12FA

;; SPRDEF: line counter.
LINCNT = $12FB

;; SPRDEF: number of the sprite being edited.
SPRITE_NUMBER = $12FC

;; Flag set while BASIC's IRQ routine runs, so a second IRQ does not enter it again.
IRQ_WRAP_FLAG = $12FD

;; Default start of BASIC memory in bank 0 ($1C00); the byte here must be zero, and program text starts one byte
;; later.
BASBGN = $1C00

;; The cold start entry: the kernal's start-up reaches BASIC here, through the system vector.
JHARD_RESET = $4000

;; The warm start entry, which HARD_RESET puts in the kernal's restart vector for RUN/STOP-RESTORE.
JSOFT_RESET = $4003

;; The entry the kernal's interrupt handler calls for BASIC's part of the IRQ.
JBASIC_IRQ = $4006

;; Warm start, reached through the JMP at $4003 (the address HARD_RESET leaves in the Kernal restart vector, so it
;; runs after RUN/STOP-RESTORE). It restores default I/O channels, reloads the MMU preconfiguration registers, halts
;; moving sprites, silences and resets the sound variables and resets the processor stack and the string temporaries
;; (STKINI), then enables interrupts and goes to READY. Program, variables and the BASIC vectors are left alone.
SOFT_RESET = $4009

;; Common tail of both resets: CLI, then READY.
GO_READY = $401C

;; Cold start, reached through the JMP at $4000. It programs the MMU preconfiguration registers, installs the page-3
;; vectors and all working storage (INIT_VECTORS, INIT_STORAGE), prints the sign-on banner, sets bit 0 of the Kernal's
;; _INIT_STATUS so the Kernal IRQ calls BASIC's IRQ code, points the low byte of the restart vector at $4003, sets S
;; to $FB and calls the Kernal PHOENIX routine (function ROMs, disk boot) before going to READY.
HARD_RESET = $4023

;; Cold-start setup of BASIC's RAM: plants JMP opcodes in JMPER and USRPOK (USR defaults to ILLEGAL QUANTITY), sets
;; ADRAY1/ADRAY2, copies CHRGET and the bank-switching fetch routines to $0380, clears trace, AUTO, SCALE, collision
;; traps and assorted flags, sets BANK 15, the default bitmap colors, the text start (TXTTAB = $1C01), the variable
;; start ($0400 in bank 1), both memory tops ($FF00), the sprite pointers and the sprite and sound tables, then ends
;; in SCRTCH (NEW).
INIT_STORAGE = $4045

INIT_STORAGE_COPY_CHRGET = $406C

;; Loop meant to zero SPRITE_DATA+0..88, but A still holds the last byte copied by the CHRGET loop (the INC opcode
;; $E6), so it fills with $E6. Harmless: INIT_STORAGE_CLEAR_SPRITES zeroes SPRITE_DATA+0..$6C afterwards.
INIT_STORAGE_FILL_SPRITES = $40A5

INIT_STORAGE_SPRITE_PTRS = $40F0

INIT_STORAGE_CLEAR_SPRITES = $40FC

;; Resets the sound state: default note length (NTIME), octave 4, tempo 16, gate bits of the three SID voice control
;; registers cleared, two FILTERS bytes and the SID volume register set to $0F, the ten envelope presets and the pulse
;; width high bytes copied from ROM, all voices marked free, and envelope 0 assigned to voices 2, 1 and 0. Ends with
;; VOICE = 0. Only those SID registers are written, not all of them as M128 says.
INIT_VOICES = $4112

INIT_VOICES_COPY_ENVELOPES = $4141

INIT_VOICES_COPY_PULSE = $414C

INIT_VOICES_SET_ENVELOPE = $416C

;; Maps I/O in and loads the four MMU preconfiguration registers ($D501-$D504) from INIT_MMU_PRECONFIG_TABLE, so that
;; the SW_RAM0, SW_RAM1, SW_ROM_RAM0 and SW_ROM_RAM1 load registers select the four configurations BASIC switches
;; between.
INIT_MMU = $417A

INIT_MMU_COPY = $417F

;; Four MMU configuration values: all RAM bank 0, all RAM bank 1, ROMs over RAM bank 0, ROMs over RAM bank 1 (no I/O
;; in the last two).
INIT_MMU_PRECONFIG_TABLE = $4189

;; Stops all MOVSPR motion by zeroing the speed byte of each of the eight sprites' entries in SPRITE_DATA (offsets
;; from SPROFF).
STOP_SPRITES = $418D

STOP_SPRITES_NEXT = $4191

;; Prints SIGNON_MSG. Each '@' in the text becomes 20 spaces on the 80-column screen (to centre the lines) and is
;; dropped on the 40-column screen.
SIGNON_MESSAGE = $419B

SIGNON_MESSAGE_NEXT_CHAR = $419D

SIGNON_MESSAGE_INDENT = $41AA

SIGNON_MESSAGE_PRINT = $41B2

SIGNON_MESSAGE_ADVANCE = $41B5

;; Power-on banner text: clear screen, "COMMODORE BASIC V7.0 122365 BYTES FREE" (a fixed figure, not computed) and the
;; copyright lines, ending in a 0 byte. The -02 ROM reads (C)1985; -04 changed it to (C)1986 so updated machines can
;; be recognized on sight (release note 9).
SIGNON_MSG = $41BB

;; Copies INIT_VECTORS_TABLE into the page-3 vectors IERROR through IESCEX ($0300-$0311) and points ESC_FN_VEC ($02FC)
;; at N_ESC_FN_VEC.
INIT_VECTORS = $4251

;; End marker of SIGNON_MSG, used for its length.
SIGNON_END = $4251

INIT_VECTORS_COPY = $4253

;; Default values of the nine page-3 BASIC vectors, in the order IERROR, IMAIN, ICRNCH, IQPLOP, IGONE, IEVAL, IESCLK,
;; IESCPR, IESCEX.
INIT_VECTORS_TABLE = $4267

;; ROM image of the routines INIT_STORAGE copies to $0380-$03D4: CHRGET ($0380), CHRGOT ($0386), QNUM ($0390),
;; INDSUB_RAM0 ($039F), INDSUB_RAM1 ($03AB), INDIN1_RAM1 ($03B7), INDIN2 ($03C0), INDTXT ($03C9) and three zero bytes
;; at ZERO ($03D2). Each fetch switches the MMU to an all-RAM bank, reads the byte and switches back to ROM over RAM;
;; CHRGET reads program text from bank 0, skips spaces, returns carry clear for a digit and zero set for ':' or end of
;; line, and always leaves Y = 0. The INDSUB copies write their A argument (a zero-page pointer address) into their
;; own LDA (zp),Y operand.
CHRGET_PATTERN = $4279

INIT_VECTORS_TABLE_END = $4279

;; Start of the CHRGOT copy: re-read the current text byte without advancing.
CHRGET_PATTERN_CHRGOT = $427F

CHRGET_PATTERN_DONE = $4297

;; The self-modified LDA (zp),Y of the INDSUB_RAM0 copy.
CHRGET_PATTERN_RAM0_LOAD = $429E

;; The self-modified LDA (zp),Y of the INDSUB_RAM1 copy.
CHRGET_PATTERN_RAM1_LOAD = $42AA

;; End of CHRGET_PATTERN, used for the copy length.
ENDMOV = $42CE

;; Reads the byte at (DEFPNT)+Y from RAM bank 1 through INDSUB_RAM1. This and the following IND... entries all load A
;; with the address of a zero-page pointer and jump to the RAM fetch routine, which returns the byte in A with zero
;; and negative set from it.
;; In: Y = offset
;; Out: A = byte
INDDEF = $42CE

;; Reads (FORM)+Y from RAM bank 1.
;; In: Y = offset
;; Out: A = byte
INDFRM = $42D3

;; Reads (DSCPNT)+Y from RAM bank 1.
;; In: Y = offset
;; Out: A = byte
INDDPT = $42D8

;; Reads (HIGHTR)+Y from RAM bank 0.
;; In: Y = offset
;; Out: A = byte
INDHTR = $42DD

;; Reads (HIGHTR)+Y from RAM bank 1.
;; In: Y = offset
;; Out: A = byte
INDHTR_RAM1 = $42E2

;; Reads (FACMO)+Y from RAM bank 1, typically a byte of the string or descriptor FAC1 points to.
;; In: Y = offset
;; Out: A = byte
INDFMO = $42E7

;; Reads (LOWTR)+Y from RAM bank 0, typically a byte of a program line.
;; In: Y = offset
;; Out: A = byte
INDLOW = $42EC

;; Reads (STRNG1)+Y from RAM bank 0.
;; In: Y = offset
;; Out: A = byte
INDST1 = $42F1

;; Reads (STRNG1)+Y from RAM bank 1.
;; In: Y = offset
;; Out: A = byte
INDST1_RAM1 = $42F6

;; Reads (GRBPNT)+Y from RAM bank 1, used by garbage collection.
;; In: Y = offset
;; Out: A = byte
INDGRB = $42FB

;; Reads (LOWTR)+Y from RAM bank 1.
;; In: Y = offset
;; Out: A = byte
INDLOW_RAM1 = $4300

;; Reads (INDEX1)+Y from RAM bank 0.
;; In: Y = offset
;; Out: A = byte
INDIN1 = $4305

;; Tokenizes the line at TXTPTR in place, through the ICRNCH vector (default NCRNCH). Called by MAIN for every line
;; typed and through the JCRUNCH jump table entry.
;; In: TXTPTR = first character of the line (zero-terminated)
;; Out: TXTPTR unchanged, Y = length of the tokenized line including its terminating 0
CRUNCH = $430A

;; Default CRUNCH. Numbers and quoted strings are copied unchanged, '?' becomes the PRINT token, characters with bit 7
;; set other than pi are deleted, the rest of a line after REM and the rest of a DATA statement are left alone, and
;; each keyword is replaced by its token: first the extended statement list (two-byte $FE tokens), then the extended
;; function list ($CE tokens), then the one-byte list. Every scanned position, except digits and the text inside
;; quotes, is first offered to the IESCLK vector with carry set.
NCRNCH = $430D

;; Rescan from the current character (CHRGOT) after the text has been shortened.
CRUN05 = $4313

;; Advance to the next character and scan it.
CRUN10 = $4319

CRUN20 = $431C

;; Default IESCLK handler, end of the tokenizer chain. With carry clear a wedge has recognized a keyword: Y = keyword
;; length minus one, A = second token byte, X = 0 for a statement or $FF for a function, and it goes to CRUN95 to
;; store the two-byte token. (The listing's comment asks a wedge for the length itself, which would make CRUN95
;; overwrite one character too many; uncertain which was intended.) With carry set it does the built-in checks.
;; In: carry = clear if a wedge claimed the keyword, A = character or second token, X, Y as above
NESCLK = $4321

NESCLK_NOT_CLAIMED = $4326

CRUN30 = $4336

CRUN40 = $4345

CRUN50 = $4349

;; Looks the text up in the three keyword lists in turn and stores the token found.
CRUN_ESC = $4356

CRUN_ESC_TRY_FN = $4365

CRUN_ESC_TRY_RESLST = $4374

CRUN_ESC_PUT_TOKEN = $4384

;; Stores the one-byte token in A at TXTPTR; after REM it skips the rest of the line and after DATA the rest of the
;; statement.
CRUN75 = $4386

CRUN80 = $439B

;; End of line: restores TXTPTR and returns the line length in Y.
CRUN90 = $43A1

;; Turns the list index from RESER into the second byte of an extended token.
CRUN94 = $43B0

;; Stores an extended token: removes all but two characters of the keyword, writes $FE (statement, X = 0) or $CE
;; (function, X = $FF) and the second byte, and continues scanning after them.
;; In: A = second token byte, X = 0 or $FF, Y = keyword length minus one
CRUN95 = $43B2

CRUN95_STORE_PAIR = $43BE

;; Deletes Y characters at TXTPTR by moving the rest of the zero-terminated line down (the terminator included). M128
;; describes it as deleting one character, which is only the Y = 1 case.
;; In: Y = number of characters to remove
;; Out: A = 0, zero set
;; Keeps: X
KLOOP = $43CC

KLOOP_SHIFT = $43DA

;; Searches a keyword list for the word at TXTPTR. Characters that are equal keep the comparison going; a match ends
;; where the text character minus the list character is $80: at the keyword's last character, which has bit 7 set in
;; the list, or at a shifted letter in the text (the abbreviation form such as "dO" for DLOAD).
;; In: A = list address high, Y = list address low, TXTPTR = text
;; Out: carry = set if found, COUNT = $80 + index of the keyword in the list, Y = offset of the keyword's last
;; character in the text; carry clear if not found
;; Keeps: X
RESER = $43E2

RESE10 = $43EB

RESE20 = $43EC

RESE30 = $43F7

RESE40 = $43FE

RESE50 = $440B

RESE60 = $4412

;; One-byte token keywords in token order from END ($80) to WHILE ($FD), the last character of each with bit 7 set,
;; ending in a 0 byte. Includes the operators and function names; the slot of $CE is a lone $80 byte and $FE has no
;; entry.
RESLST = $4417

;; Keywords of the $FE extended statement tokens, from BANK ($02) to SLOW ($26). The entries for $20 and $22 are a
;; lone shifted space, which can never match a typed line, since CHRGET skips spaces; they reserve the token values
;; $20 (a space) and $22 (a quote).
ESC_CMD_LST = $4609

;; Keywords of the $CE extended function tokens: POT ($02) to POINTER ($0A). The list is followed by two spare 0
;; bytes.
ESC_FN_LST = $46C9

;; Statement dispatch table, each entry the routine address minus one for the RTS trick in XEQCM5: tokens $80-$A2 (END
;; to NEW), then $D5-$FA (ELSE to MONITOR) packed right after them, then the $FE extended statements $02-$26. BEGIN
;; dispatches to SNERR and BEND to DATA (both only make sense inside IF), QUIT and OFF to BAD_COMMAND, and the unused
;; extended tokens $20 and $22 hold 0, so a hand-poked $FE $20 or $FE $22 would jump to $0001.
STMDSP = $46FC

;; Function dispatch table (exact addresses, called through JMPER): tokens $B4-$CA (SGN to MID$), then $CC-$D3 (RGR to
;; ERR$) shifted down one to close the gap left by GO, then the $CE extended functions $02-$0A. The 0 entry stands in
;; the slot of the $CE escape token itself. M128 gives this table's address as $478D (digits transposed); it starts at
;; $47D8. M128's $4816 for the extended part is right.
FUNDSP = $47D8

;; Binary operator table used by FRMEVL: for +, -, *, /, ^, AND and OR in token order, a priority byte followed by the
;; routine address minus one. The JOPTAB entry of the BASIC jump table JMPs here, into data, as in the listing.
OPTAB = $4828

;; Operator entries for unary minus (priority 125, NEGOP) and NOT (priority 90, NOTOP), same format as OPTAB.
NEGTAB = $483D

;; Operator entry for the relational operators (priority 100, DOREL).
PTDORL = $4843

;; Executes QUIT and OFF, which are reserved but unimplemented: UNIMPLEMENTED COMMAND error.
BAD_COMMAND = $4846

;; Error message texts in error number order (1 TOO MANY FILES to 41 FILE READ), the last character of each with bit 7
;; set. BREAK (30) carries a stray 0 byte and a trailing space; both print as nothing visible and ERR$ skips the 0.
ERR01 = $484B

;; Points INDEX2 at the text of an error message by counting past the earlier ones. Used by the error handler and
;; ERR$.
;; In: A = error number minus one
;; Out: INDEX2 = message address, Y = 0
ERSTUP = $4A82

ERSTUP_NEXT_MSG = $4A8D

ERSTUP_SKIP_CHAR = $4A90

ERSTUP_TEST_END = $4A99

ERSTUP_DONE = $4A9E

;; Executes the statement after TXTPTR, through the IGONE vector (default NGONE).
;; Also: GONE (M128)
XEQCM = $4A9F

;; Default IGONE handler. In a running program, unless a COLLISION trap is already being serviced (INTVAL bit 7), it
;; checks the three trap flags (sprite-sprite, sprite-background, light pen) set by the IRQ code; for each pending one
;; it clears the flag, pushes a GOSUB frame and runs the trap's line with a nested NEWSTT until the handler's RETURN
;; comes back here, then restores TXTPTR. Then it reads the next character and executes it.
NGONE = $4AA2

NGONE_CHECK_TRIP = $4AAD

NGONE_NEXT_TRIP = $4AED

NGONE_NEXT_STATEMENT = $4AF0

;; Executes the statement whose first character is in A (from CHRGOT), then continues with NEWSTT. MAIN enters here
;; for a direct-mode line.
XEQDIR = $4AF3

;; Interpreter loop: checks RUN/STOP, in a program saves TXTPTR in OLDTXT for CONT and S in OLDSTK for TRAP, and then
;; either continues after a ':' or, at the end of a line, goes to READY (direct mode or end of program) or loads
;; CURLIN with the next line's number and executes its first statement. Statements return here because XEQCM3 is
;; called just before it.
NEWSTT = $4AF6

NEWSTT_CHECK_END = $4B03

NEWSTT_END_OF_LINE = $4B0D

NEWSTT_GO_LINE = $4B2E

;; End of a direct line or of the program: READY.
NSTT5 = $4B31

;; Saves the text pointer in OLDTXT (where CONT resumes).
;; Out: A, Y = TXTPTR
;; Keeps: X
TTO = $4B34

XEQRTS = $4B3E

;; Executes one statement. Returns at once if A is 0 or ':' (zero set, an empty statement); in a running program with
;; TRON in effect it first prints the line number in brackets. Also called by IF to run the statement after THEN or
;; ELSE.
;; In: A = first character, zero = set for end of statement
XEQCM3 = $4B3F

;; Dispatches the statement whose first byte is in A: $FE goes to XEQESC, GO to GO_WITHOUT_TO, MID$ to the MID$=
;; statement, statement tokens to their STMDSP entry, any byte below $80 to LET, and any other token to SYNTAX ERROR.
;; ON...GOTO/GOSUB also enters here.
;; In: A = first character
XEQCM2 = $4B59

XEQCM2_NOT_GO = $4B64

XEQCM4 = $4B76

;; Pushes the STMDSP entry for the index in A and leaves through CHRGET, whose RTS starts the statement with the next
;; character already read.
;; In: A = token minus $80, after the gap is closed
XEQCM5 = $4B7E

;; Statement starting with MID$: the MID$( )= assignment at MIDWRK+1, entered through CHRGET.
XEQMID = $4B8B

XEQCHR = $4B91

;; Executes a $FE extended statement. Second bytes $02-$26 go through STMDSP; others are passed to the IESCEX vector
;; with carry set for a wedge. A missing second byte is a SYNTAX ERROR.
XEQESC = $4B94

XEQESC_FOREIGN = $4BA5

;; Default IESCEX handler: SYNTAX ERROR if no wedge cleared carry, otherwise reads the next character and returns.
;; In: carry = set if the token was not handled
NESCEX = $4BA9

;; SYNTAX ERROR, shared by the dispatcher.
SNERR1 = $4BAB

;; A statement ended on something other than ':' or end of line: SYNTAX ERROR; after ':' the next statement runs.
MORSTS = $4BAE

;; Tests the RUN/STOP key. If it is up it returns. If down and no TRAP is set it breaks like STOP (BREAK message, CONT
;; possible). With TRAP set it waits for the key to be released and raises error 30 (BREAK), which the trap catches.
;; Called by NEWSTT and by slow statements.
IS_STOP_KEY_DOWN = $4BB5

IS_STOP_KEY_PRESSED = $4BBB

IS_STOP_KEY_WAIT_RELEASE = $4BC1

;; STOP statement: a BREAK stop that CONT can resume. If more text follows the keyword it returns and NEWSTT reports a
;; SYNTAX ERROR.
;; In: carry = set and zero = set at end of statement (from CHRGET)
STOP = $4BCB

;; END statement: stops the program quietly and goes to READY; CONT can resume.
END = $4BCD

STOPC = $4BCE

;; Common stop: in a running program saves TXTPTR and CURLIN (OLDTXT, OLDLIN) for CONT, then goes to DIRIS. Entered
;; with carry set for STOP and RUN/STOP, clear for END.
STOP_1 = $4BD0

;; Drops the return address, then with carry set prints "BREAK" and the line (ERRFIN), with carry clear just READY.
DIRIS = $4BE1

DIRIS_END = $4BF3

;; Returns when STOP or END is followed by more text.
DO_RTS = $4BF6

;; Evaluates a function call from EVAL. Tokens above INSTR are a SYNTAX ERROR; $CE goes to DO_ESC_FN. LEFT$, RIGHT$
;; and MID$ take ( string , byte and leave the descriptor and byte on the stack for the function; INSTR is handed the
;; string; the others evaluate their parenthesized argument with PARCHK. The token GO ($CB) is not excluded and is
;; folded onto MID$ by the gap closing, so GO( ) in an expression appears to act as MID$ (untested).
;; In: A = token, TXTPTR at the token
;; Out: FAC1 = result
ISFUN = $4BF7

ISFUN_HAVE_INDEX = $4C05

ISFUN_STRING_ARGS = $4C16

;; Evaluates a single parenthesized argument for a numeric-style function.
OKNORM = $4C3B

;; Calls the FUNDSP routine for the index in A through JMPER, then checks the result is numeric. String functions
;; discard this return address and so skip the check.
;; In: A = token, gap-adjusted
;; Out: FAC1 = result
FINGO = $4C3F

;; Evaluates a $CE extended function. Except for POINTER (whose argument is a variable name), it checks '(' and
;; evaluates the first argument before dispatching. Unknown second bytes go to ESC_FN_VEC.
DO_ESC_FN = $4C54

DO_ESC_FN_CHECK_RANGE = $4C68

;; Offers an unknown $CE function to a wedge through ESC_FN_VEC with carry set.
FOREIGN_ESC_FN = $4C74

;; Default ESC_FN_VEC target, also where a wedge returns: SYNTAX ERROR if carry is still set, otherwise checks the
;; result is numeric.
;; In: carry = set if no wedge handled the function
N_ESC_FN_VEC = $4C78

;; JMP (ESC_FN_VEC).
GO_FOREIGN_ESC_FN = $4C7D

;; Goes on to INSTR.
INSTGO = $4C80

;; SYNTAX ERROR for the function dispatcher.
SNERR6 = $4C83

;; OR operator: converts both operands to 16-bit integers and ORs them (computed as AND with both operands and the
;; result complemented). On entry: FAC1, ARG = operands.
;; Out: FAC1 = result
;; Also: OR (M128)
OROP = $4C86

;; AND operator: 16-bit bitwise AND of the integer values of ARG and FAC1. On entry: FAC1, ARG = operands.
;; Out: FAC1 = result
;; Also: AND (M128)
ANDOP = $4C89

;; Relational operators (less than, equal, greater than, and their combinations). Compares ARG with FAC1, numerically
;; or as strings, and tests the outcome against the relation bits in DOMASK. On entry: Carry = set if the left operand
;; is a string, FAC1 = right operand, ARG = left operand, DOMASK = relation bits.
;; Out: FAC1 = -1 if the relation holds, else 0
DOREL = $4CB6

;; String comparison: frees both temporaries and compares the strings in bank 1 byte by byte; when one is a prefix of
;; the other the shorter is less.
STRCMP = $4CCE

STASGN = $4CF6

NXTCMP = $4CFB

;; Turns the -1/0/1 comparison result in X into true or false.
QCOMP = $4D01

GETCMP = $4D06

;; Builds the outcome bit and masks it with DOMASK.
DOCMP = $4D1E

GOFLOT = $4D27

;; Prints CR, "READY.", CR.
REDDY = $4D2A

;; Returns to direct mode with READY: enters the error handler with X = $80, so the IERROR vector also sees it.
READY = $4D37

;; OUT OF MEMORY error.
OMERR = $4D3A

;; Raises a BASIC error through the IERROR vector (default NERROR).
;; In: X = error number, or $80 for plain READY
ERROR = $4D3C

;; Default error handler. Selects ROM over RAM bank 0; X = $80 just prints READY. Otherwise it records the error
;; number in ERRNUM and, in a program, the line and text position in ERRLIN and ERRTXT. If a TRAP is set it disables
;; the trap, keeps the line high byte in TMPTRP for RESUME, restores S from OLDSTK and continues at the trap line.
;; Otherwise it prints the message (ERRISD). In the -02 ROM string temporaries piled up when errors were trapped; -04
;; calls ERROR_PATCH, which also resets TEMPPT (release note 8).
;; In: X = error number or $80
NERROR = $4D3F

NERROR_SAVE_LINE = $4D4E

;; Prints an untrapped error: restores the default input and output channels, returns the 40-column screen to text
;; mode, prints "?", the message and " ERROR", resets the processor stack (STKINI) and goes on to ERRFIN.
;; In: X = error number
ERRISD = $4D7C

ERRISD_PRINT = $4D8E

;; Prints the message at INDEX2 up to its last character.
GETERR = $4D96

;; Prints " IN line" when a program was running, then READYX.
ERRFIN = $4DAF

;; Prints READY., turns Kernal control messages on, sets direct mode and falls into MAIN. M128 calls this address
;; MAIN.
READYX = $4DB7

;; Direct-mode input loop, through the IMAIN vector (default NMAIN).
MAIN = $4DC3

;; Default IMAIN: marks direct mode (CURLIN+1 = $FF), reads a line with INLIN and handles it.
NMAIN = $4DC6

;; Handles the line before X/Y: an empty line is ignored, a line starting with a number is stored in the program
;; (MAIN1), anything else is tokenized and executed directly. Reached from NMAIN and through the JEXECUTE_A_LINE
;; jump-table entry.
;; In: X, Y = address of the byte before the line (low, high)
EXECUTE_A_LINE = $4DCD

;; Dispatches on the first character of the input line (zero for empty, carry clear for a digit).
MAIN00 = $4DD5

;; Stores a numbered line: reads the number, tokenizes the text and looks for the line. An existing line is first
;; checked so that its replacement will fit (to avoid losing the old line on OUT OF MEMORY, assuming lines under 256
;; bytes), then removed by moving the following text down; NODEL inserts the new text.
MAIN1 = $4DE2

MAIN1_CHECK_ROOM = $4E0B

MAIN1_NO_ROOM = $4E17

MAIN1_DELETE_LINE = $4E1A

;; Block move of the program text down over the deleted line.
QDECT1 = $4E53

QDECT1_MOVE_DOWN = $4E5B

;; Inserts the new line (unless only a number was typed, which just deletes): resets the processor stack (STKINI) but
;; leaves variables alone, checks room below MAX_MEM_0, moves the following text up, writes a dummy link, the line
;; number and the tokenized text, relinks, resets TXTPTR and, with AUTO on, types the next line number (below 64000)
;; into the keyboard buffer followed by a cursor-right.
NODEL = $4E6A

NODEL_INSERT = $4E79

NODEL_ADD_HEADER = $4E89

NODEL_CHECK_ROOM = $4E8F

NODEL_NO_ROOM = $4E9F

NODEL_OPEN_GAP = $4EA2

NODEL_ADJUST_DEST = $4EC5

NODEL_MOVE_BYTE = $4ED1

NODEL_MOVE_NEXT = $4ED6

NODEL_MOVE_PAGE = $4EDE

NODEL_COPY_TEXT = $4F03

NODEL_COPY_LOOP = $4F06

;; Copies the AUTO line number digits into the keyboard buffer.
ALINE1 = $4F39

ALINE2 = $4F44

;; Back to MAIN.
GOMAIN = $4F4C

;; Rebuilds the link field of every program line in bank 0 by scanning each line for its terminating 0, and stops at
;; the closing double-zero link; it does not set TEXT_TOP (callers use FIXLNK for that).
LNKPRG = $4F4F

;; Relinks lines from the one at INDEX onward.
CHEAD = $4F58

CHEAD_FIND_END = $4F65

CHEAD_SCAN = $4F67

;; Sets TEXT_TOP to INDEX + 2 (just past the end link). Also used when GRAPHIC moves the program.
;; In: INDEX = address of the end link
FIXLNK = $4F82

;; Returns from LNKPRG.
LNKRTS = $4F92

;; Reads a line from the input channel into BUF until RETURN and terminates it with 0. More than 160 characters gives
;; STRING TOO LONG.
;; Out: X, Y = BUF-1 ($01FF, low and high)
INLIN = $4F93

INLIN_NEXT_CHAR = $4F95

INLIN_STORE = $4F9F

;; Searches the run-time stack, from the top towards STKBOT, for an entry of the given type (FOR, GOSUB or DO). For
;; FOR it only looks at consecutive FOR entries, matching the variable in FORPNT or any FOR when FORPNT high is $FF
;; (NEXT without a variable).
;; In: A = token, FORPNT = FOR variable
;; Out: zero = set if found, FNDPNT = entry address
SEARCH = $4FAA

SRCH05 = $4FAF

SRCH10 = $4FBB

SRCH15 = $4FDD

SRCH20 = $4FE1

SRCH30 = $4FEF

;; Bottom of the stack reached: not found.
SRCH98 = $4FFB

SRCH99 = $4FFD

;; Reserves A bytes on the run-time stack by lowering TOS; OUT OF MEMORY if it would go below $0800.
;; In: A = byte count
;; Out: TOS = new top
;; Keeps: X
GETSTK = $4FFE

GETSTK_CHECK = $500A

GETSTK_DONE = $5016

;; Checks that the address A/Y is below FRETOP; if not it runs a garbage collection (saving HIGHDS through HIGHDS+8)
;; and tries once more, then gives OUT OF MEMORY. A and Y come back unchanged.
;; In: A = address low, Y = address high
REASON = $5017

REASON_COLLECT = $5021

REASON_SAVE_HIGHDS = $5025

REASON_RESTORE_HIGHDS = $5030

REASON_DONE = $5043

;; OUT OF MEMORY, shared by GETSTK and REASON.
GOMERR = $5044

;; Copies TOS to FNDPNT.
;; Keeps: X, Y
MOVTOS = $5047

;; Copies FNDPNT to TOS, popping everything above a found entry.
;; Keeps: X, Y
MOVFND = $5050

;; Releases Y bytes from the run-time stack by raising TOS.
;; In: Y = byte count
;; Keeps: X, Y
RLSSTK = $5059

RLSSTK_DONE = $5063

;; Searches the program for line LINNUM from the start.
;; In: LINNUM = line number
;; Out: carry = set if found, LOWTR = address of that line, or of the first higher line or the end link when not found
FNDLIN = $5064

;; FNDLIN starting from the line at A/X.
;; In: A = address low, X = address high, LINNUM = line number
;; On exit: As FNDLIN.
FNDLNC = $5068

FNDLNC_CHECK_LOW = $5085

AFFRTS = $5093

;; Not found: clear carry.
FLINRT = $509E

FLNRTS = $509F

;; Reads a decimal line number from the text into LINNUM, stopping at the first non-digit. A number of 64000 or more
;; gives SYNTAX ERROR.
;; In: A = current character, carry = clear if it is a digit (as CHRGET leaves it)
;; Out: LINNUM = number (0 if none), ENDCHR = nonzero if any digit was read, A = character after the number
LINGET = $50A0

LINGET_NEXT_DIGIT = $50A8

LINGET_TIMES_TEN = $50BB

LINGET_GET_CHAR = $50DB

LINGET_DONE = $50E1

;; The LIST statement: LIST [first][-[last]]. RANGE parses the line range, then each line from the first one up to the
;; last requested line number is printed with P1LINE, each preceded by a carriage return and a STOP-key check. Ends
;; with a final carriage return.
;; In: A = character after LIST, zero = set if nothing follows
LIST = $50E2

LIST_LINE_LOOP = $50E5

LIST_CHECK_LAST = $50F2

LIST_PAST_RANGE = $510A

LIST_PRINT_LINE = $510C

;; Common exit of LIST and P1LINE: prints a carriage return and returns. P1LINE also bails out here if its line index
;; wraps past 255 bytes (mangled program text).
GORDY2 = $5120

;; Prints one program line: its number, a space, then the line's text with tokens expanded to keywords. A quote flag
;; (DORES) keeps tokens inside quoted strings from being expanded. Each byte goes through the IQPLOP vector (normally
;; NQPLOP), and when HELPER bit 7 is set (HELP) HELPSB is called before every byte so the faulty part is highlighted.
;; Called by LIST and HELP.
;; In: X = line number low byte, A = line number high byte, LOWTR = address of the line's link bytes
P1LINE = $5123

P1L010 = $512E

;; P1LINE's loop: prints the character in A as it is, toggles the quote flag on a quote, then fetches the next byte of
;; the line.
;; In: A = character, Y = its offset in the line (the next byte is read from Y + 1)
P1L015 = $5132

P1L019 = $513F

P1L020 = $5149

;; Default target of the IQPLOP vector: prints one byte of a line being listed. Plain characters, pi and anything
;; inside quotes are printed as they are; a token is looked up in the keyword list RESLST (escape tokens in
;; ESC_CMD_LST or ESC_FN_LST) and its keyword text is printed.
;; In: A = text byte, negative = bit 7 of that byte, Y = offset of the byte in the line
NQPLOP = $5151

P1L026 = $516A

P1L030 = $5170

P1L040 = $5173

P1L050 = $517C

P1L060 = $5181

P1L070 = $5182

P1LRTS = $518B

;; Lists a two-byte escape command token: if the second byte is one of BASIC's own escape commands, its keyword is
;; printed from ESC_CMD_LST, otherwise the token is offered to the IESCPR vector.
PRINT_ESC_CMD = $518C

;; Lists a two-byte escape function token the same way, using ESC_FN_LST.
PRINT_ESC_FN = $51A6

;; An escape token BASIC does not know: jumps through the IESCPR vector with carry set so that an extension can claim
;; it.
;; Out: carry = set (unclaimed), X = 0 for an escape command or $FF for an escape function, A = the token's second
;; byte
PRINT_FOREIGN_ESC = $51C0

PRINT_FOREIGN_ESC_FN = $51C7

;; Default target of the IESCPR vector. With carry still set nobody claimed the escape token, so the second byte is
;; simply printed as a character. With carry clear, a wedge has set INDEX1 to the keyword text it wants printed (last
;; character with bit 7 set, in RAM bank 0) and that text is printed.
;; In: carry = set if unclaimed, A = token's second byte, INDEX1 = keyword text when carry is clear
NESCPR = $51CD

NESCPR_UNCLAIMED = $51D3

;; The NEW statement. Anything following NEW makes it return without doing anything (the interpreter then reports the
;; syntax error); otherwise it falls into SCRTCH.
;; In: zero = set if NEW is followed by end of statement
NEW = $51D6

;; Erases the program: zeroes the first link, turns TRACE off, sets TEXT_TOP just past the empty link and falls into
;; RUNC to clear variables. Also used by the cold start (INIT_STORAGE).
SCRTCH = $51D9

;; Points TXTPTR at the start of the program (via STXTPT) and falls into CLEAR with A = 0, so that all variables, the
;; stacks and the DATA pointer are reset. Used by RUN and after loading a program.
RUNC = $51F3

;; The CLR statement. If anything follows CLR it returns at once (the interpreter reports the syntax error); otherwise
;; it falls into CLEARC.
;; In: zero = set if CLR is followed by end of statement
;; Also: CLR (M128)
CLEAR = $51F8

;; Clears all program state without touching the text: closes all files, forgets DS$, turns TRAP off, resets the error
;; status (ERRNUM, ERRLIN), empties string space (FRETOP = MAX_MEM_1) and the runtime stack (TOS = STKBOT), discards
;; all variables and arrays (ARYTAB = STREND = VARTAB), restores the PRINT USING characters from PUDEFS, then resets
;; the DATA pointer and the stack (FLOAD, STKINI). Called by RUN with a line number.
CLEARC = $51FA

CLEARC_PUDEF_LOOP = $522C

;; Resets the DATA pointer to the start of the program and falls into STKINI. Reached by CLEARC and by a jump from the
;; LOAD code.
FLOAD = $5235

;; Resets the 6502 stack to $01FA, keeping only the caller's return address, empties the string temporary stack, and
;; clears OLDTXT+1 (so CONT is refused), SUBFLG and BITS. Called by CLEARC, the warm start and the error handler.
STKINI = $5238

STKRTS = $524F

;; The default PRINT USING characters copied into PUCHRS by CLR: fill (space), comma, decimal point and money symbol.
PUDEFS = $5250

;; Sets TXTPTR to the byte before the start of the program text (TXTTAB - 1), so that the next CHRGET reads the first
;; link byte.
;; Out: TXTPTR = TXTTAB - 1
STXTPT = $5254

;; The RETURN statement. First drops one surplus return address from the 6502 stack (left there by the way statements
;; and collision/trap handlers are entered), then finds the most recent GOSUB entry on the runtime stack (RETURN
;; WITHOUT GOSUB if none), pops it, restores TXTPTR and CURLIN from it and skips the rest of the GOSUB statement via
;; DATA (needed after ON ... GOSUB).
RETURN = $5262

RET010 = $5270

;; The DATA statement; the BEND token is dispatched here as well. Moves TXTPTR to the ':' or end of line that ends the
;; statement, honoring quotes.
DATA = $528F

;; Adds Y to TXTPTR.
;; In: Y = number of bytes to skip
ADDON = $5292

REMRTS = $529C

;; The REM statement: moves TXTPTR to the end of the line. Also used by IF, ELSE and FIND_BEND to discard the rest of
;; a line.
REM = $529D

;; Finds the end of the current statement: scans from TXTPTR for ':' or a zero byte, ignoring ':' inside quotes.
;; TXTPTR is not changed.
;; Out: Y = offset of the terminator from TXTPTR, A = the terminator, zero = set
DATAN = $52A2

;; Finds the end of the current line (only a zero byte ends it). TXTPTR is not changed.
;; Out: Y = offset of the terminating zero from TXTPTR, A = 0, zero = set
REMN = $52A5

EXCHQT = $52AD

REMER = $52B5

;; The IF statement: IF expr THEN ... | IF expr GOTO ... [: ELSE ...]. Evaluates the condition and requires THEN or
;; GOTO after it; a nonzero value goes to IF_TRUE, zero falls into IF_FALSE.
IF = $52C5

IF_TEST_RESULT = $52D4

;; The condition was false. If the THEN part starts with BEGIN, the block is skipped with FIND_BEND. Then the rest of
;; the line is scanned statement by statement for ELSE; if one is found its clause is executed through IF_TRUE,
;; otherwise the rest of the line is skipped.
IF_FALSE = $52D8

IF_FALSE_SCAN_ELSE = $52EA

;; Executes the clause after THEN or ELSE: a line number becomes a GOTO, a BEGIN token pair is skipped, and anything
;; else is executed as a statement (XEQCM3).
IF_TRUE = $52FE

IF_TRUE_CHECK_BEGIN = $5308

IF_TRUE_EXECUTE = $531A

;; Skips a BEGIN ... BEND block: scans forward for the matching BEND, skipping strings and REM statements and
;; recursing for nested BEGIN blocks. In program mode the scan continues across lines, updating CURLIN; reaching the
;; end of the program, or the end of the line in direct mode, gives BEND NOT FOUND. Called by IF and ELSE.
;; Out: TXTPTR = the BEND token's second byte
FIND_BEND = $5320

FIND_BEND_END_STMT = $5325

FIND_BEND_NEXT_LINE = $5329

FIND_BEND_CHECK_QUOTE = $534C

FIND_BEND_CHECK_REM = $5357

FIND_BEND_CHECK_ESC = $5361

FIND_BEND_FOUND = $5376

FIND_BEND_NOT_FOUND = $5377

;; Skips a quoted string: advances TXTPTR to the closing quote and reads the character after it with CHRGET. If the
;; line ends first, returns at the zero byte.
;; In: TXTPTR = the opening quote
;; Out: A = next character, zero = set at end of statement or line
UN_QUOTE = $537C

UN_QUOTE_ADVANCE = $537E

UN_QUOTE_TEST_CHAR = $5384

UN_QUOTE_END_OF_LINE = $5390

;; The ELSE statement, reached when the THEN part has been executed and ELSE follows on the same line: skips an ELSE
;; BEGIN block with FIND_BEND, then skips the rest of the line.
;; In: A = character after ELSE
ELSE = $5391

ELSE_SKIP_LINE = $53A0

;; The ON statement: ON expr GOTO|GOSUB line[,line...]. Counts down the line number list; the n-th number is reached
;; with TXTPTR before it and the GOTO or GOSUB token is executed (XEQCM2). An index of 0 or one beyond the list falls
;; through to the next statement.
ONGOTO = $53A3

ONGOTO_COUNT_DOWN = $53B2

ONGOTO_SKIP_NUMBER = $53BA

;; The LET statement and implied assignment: var = expression. Gets the variable's address into FORPNT, requires '=',
;; evaluates the expression, checks its type against the variable, then stores a number through QINTGR or a string
;; through INPCOM. Also used by FOR to assign the start value.
LET = $53C6

;; Stores FAC1 into a numeric variable in bank 1: as a rounded two-byte integer (high byte first) when A has bit 7
;; set, otherwise as a five-byte float. Also used by INPUT/READ and RREG.
;; In: A = the variable's INTFLG (bit 7 set for an integer variable), FAC1 = value, FORPNT = variable's address
QINTGR = $53E3

COPFLT = $53FA

COPSTR = $5404

;; Assigns a string result to the string variable at FORPNT. TI$ is recognized by its address (PTRGET points it at
;; ZERO): its value must be exactly six digits HHMMSS, which are converted to jiffies and given to the Kernal's
;; SETTIM. Any other variable goes through GETSPT/COPY to decide whether the string must be copied. Also used by
;; INPUT/READ and SPRSAV.
;; In: FACMO = address of the string's descriptor, FORPNT = variable's address
INPCOM = $5405

TIMELP = $5418

NOML6 = $5432

;; Adds one decimal digit of the TI$ string to FAC1; ILLEGAL QUANTITY if the character is not a digit.
;; In: Y = offset in the string, INDEX1 = string data in bank 1
TIMNUM = $5448

FCERR2 = $5450

GOTNUM = $5453

DSKX1 = $5458

DSKX2 = $545A

QVARIA = $5468

DNTCPY = $5476

;; Decides whether an assigned string must be copied into fresh string space: always when it is the current DS$ string
;; (non-empty), never when it lies below FRETOP, and when it is already in string space only if its descriptor belongs
;; to a variable rather than being a temporary.
GETSPT = $547D

;; Copies the string whose descriptor FACMO points to into newly allocated string space, frees the temporary, then
;; falls into COPYC with the new descriptor. Also called by the graphics shape code.
;; In: FACMO = address of the source descriptor, FORPNT = variable's descriptor
COPY = $5494

;; Installs a string in a variable: writes the variable's address into the new string's back-link bytes, marks the
;; variable's old string as garbage ($FF and its length), and copies the three-byte descriptor into the variable.
;; In: A = descriptor address low, Y = high, FORPNT = the variable's descriptor (bank 1)
COPYC = $54B2

COPYC_FREE_OLD = $54D0

COPYC_SET_DESCRIPTOR = $54E9

COPYC_DESCRIPTOR_LOOP = $54EB

;; Finds a string's back-link bytes. If the string described at INDEX is in dynamic string space (FRETOP up to
;; MAX_MEM_1, and not the DS$ string), points INDEX just past its data, where the two link bytes are. Used by COPYC
;; and FRETMP.
;; In: INDEX = address of a descriptor in bank 1
;; Out: carry = set if the string is in string space, then INDEX = address of the link bytes, X = length; carry =
;; clear otherwise
STRADJ = $54F6

SADJ2 = $5511

SADJ3 = $551E

SADJ4 = $5526

SADJ6 = $5535

SADJ8 = $5537

;; The PRINT# statement: performs CMD, then restores the default channels (IODONE).
PRINTN = $553A

;; The CMD statement: CMD channel[,list]. Makes the channel the output channel (CHANNL, Kernal CHKOUT) and prints the
;; list with PRINT; with no list only a carriage return is sent.
CMD = $5540

SAVEIT = $554A

STRDON = $5554

NEWCHR = $5557

;; The PRINT statement. An empty statement prints a carriage return, USING goes to the PRINT USING code, and otherwise
;; each item is handled by PRINTC.
;; In: A = character after PRINT, zero = set at end of statement
PRINT = $555A

;; Prints the items of a PRINT list: TAB( and SPC(, ',' (to the next 10-column zone), ';', strings, and numbers
;; (converted with FOUT and followed by a cursor-right or space). Ending the statement right after ',' or ';'
;; suppresses the final carriage return.
;; In: A = current character, zero = set at end of statement
PRINTC = $5563

;; End of line input (jumped to from INLIN): terminates the buffer with a zero and, when input came from the keyboard,
;; prints a carriage return.
;; In: X = length of the input
;; Out: X = $FF, Y = $01 (pointer to $01FF, just before BUF)
FININL = $558B

;; Prints a carriage return, plus a line feed when the current output channel is a logical file of 128 or more.
;; Out: A = nonzero, zero = clear
CRDO = $5598

;; Complements A and returns. STRPRT calls it after printing a carriage return, where it changes nothing visible; this
;; looks like a leftover from older BASICs.
CRFIN = $55A6

PRTRTS = $55A8

;; PRINT's comma: reads the cursor column with the Kernal's PLOT and prints enough spaces (cursor-rights on the
;; screen) to reach the next multiple of 10 columns.
COMPRT = $55A9

MORCO1 = $55AF

;; PRINT's TAB( and SPC(: reads the argument and the closing ')'. SPC prints that many spaces (cursor-rights on the
;; screen); TAB prints spaces up to that column and does nothing if the cursor is already past it.
;; In: carry = set for TAB, clear for SPC
TABER = $55B9

ASPAC = $55CF

XSPAC = $55D0

XSPAC2 = $55D1

NOTABR = $55D4

SNERR4 = $55DA

XSPAC1 = $55DD

;; Prints a zero-terminated string from memory. Used by LINPRT.
;; In: A = address low, Y = address high
STROUT = $55E2

;; Prints the string described by FAC1 (freeing it if it is a temporary), reading the characters from bank 1.
;; In: FACMO = address of the string's descriptor
STRPRT = $55E5

;; STRPRT's character loop.
;; In: X = characters left plus one, Y = offset in the string
STRPR2 = $55EC

;; Prints a space if output goes to a file, or a cursor-right (code 29) on the screen.
OUTSPC = $5600

;; Prints a space.
REALSP = $5604

CRTSKP = $5607

;; Prints a question mark.
OUTQST = $560A

;; Prints the character in A on the current output channel (OUTCH reports an I/O error if the Kernal fails).
;; In: A = character
;; Out: zero = set only if A is zero
OUTDO = $560C

;; The GET statement, including GETKEY and GET#. Remembers which form is used in Z_P_TEMP_1 for INLOOP; not allowed in
;; direct mode.
;; In: A = character after GET
GET = $5612

GETN = $5625

;; Reads characters for GET/GETKEY through the INPUT/READ variable loop with INPFLG = $40, then restores the default
;; channels if GET# was used.
GETTTY = $5635

;; The INPUT# statement: makes the given channel the input channel, performs INPUT without a prompt, then restores the
;; default channels.
INPUTN = $5648

;; Restores the default input/output channels (Kernal CLRCHN) and resets CHANNL to 0.
;; Out: X = 0
IODONE = $5658

IORELE = $565A

;; The INPUT statement: prints an optional quoted prompt (which must be followed by ';') and falls into NOTQTI.
;; In: A = character after INPUT
INPUT = $5662

;; The body of INPUT and INPUT#; not allowed in direct mode. Reads a line, prompting with '? ' on the screen. An empty
;; line typed at the keyboard leaves the variables unchanged and ends the statement; on a file an empty line is read
;; again, and a timeout (status bit 1) restores the default channels and ends the statement. Otherwise the variables
;; are filled by INLOOP with INPFLG = 0.
NOTQTI = $5671

GETAGN = $5679

BUFFUL = $568D

;; Reads a line into BUF with INLIN, first printing '? ' when input comes from the keyboard.
;; Out: X/Y = pointer to just before BUF (from FININL)
QINLIN = $569C

GINLIN = $56A6

;; The READ statement: fills the variables from DATA statements, starting at DATPTR, with INPFLG = $98.
READ = $56A9

INPCON = $56B0

;; Common entry for GET, INPUT and READ: stores the mode and the data pointer, then fills each variable in the list
;; (INLOOP).
;; In: A = INPFLG (0 INPUT, $40 GET, $98 READ), X/Y = pointer to the data to read
INPCO1 = $56B2

;; Assigns one variable of a GET/INPUT/READ list. When the current data is used up it gets more: GET reads one key
;; (GETKEY waits for a nonzero key), READ moves to the next DATA statement (DATLOP), INPUT prints '??' and reads
;; another line. The item is then parsed as a string or a number and assigned.
INLOOP = $56B8

INLOOP_SWAP_POINTERS = $56C1

INLOOP_GETKEY_WAIT = $56DB

INLOP1 = $56E3

INLOP2 = $56E6

QDATA = $56EF

QDATA1 = $56F4

GETNTH = $56FB

DATBK = $56FE

;; Parses one data item at TXTPTR for INLOOP. For a string variable GET takes the single character as it is, a quoted
;; item ends at the closing quote, and an unquoted one ends at ',' or ':'; numbers are converted with FIN.
DATBK1 = $5702

SETQUT = $5716

RESETC = $5722

NOWGET = $5723

NOWGE1 = $572E

NUMINS = $573A

;; Checks what follows a data item. Anything but ',' or end gives TYPE MISMATCH for READ (and for GET from the
;; keyboard), FILE DATA for input from a file, and '?REDO FROM START' with a restart of the statement for keyboard
;; INPUT.
STRDN2 = $5744

TMERR = $5757

TRMN01 = $575B

TRMN02 = $575F

TRMN03 = $5761

;; Prints '?REDO FROM START' and restarts the INPUT statement from OLDTXT.
DOAGIN = $5764

;; A data item was accepted: moves on to the next variable, or when the list is done stores the new DATA pointer
;; (READ) or prints '?EXTRA IGNORED' if keyboard input has data left over.
TRMOK = $5784

TRMOK_SWAP_POINTERS = $5786

TRMOK_ALL_DONE = $579C

TRMOK_CHECK_EXTRA = $57A9

INPRTS = $57C9

;; Searches forward for the next DATA statement for READ, updating DATLIN with each line passed; OUT OF DATA at the
;; end of the program.
DATLOP = $57CA

NOWLIN = $57E6

;; The NEXT statement: NEXT [var[,var...]]. Finds the FOR entry for the variable on the runtime stack (the innermost
;; one if no variable is given; NEXT WITHOUT FOR if none), adds the step to the variable and compares the result with
;; the limit. If the loop continues, CURLIN and TXTPTR are reloaded from the entry; if it is finished the entry is
;; removed and the next variable in the list, if any, is handled.
;; In: A = character after NEXT, zero = set if no variable follows
NEXT = $57F4

NEXT50 = $57FA

NEXT10 = $5809

NEXT20 = $580E

NEXT25 = $5819

NEXT30 = $581C

NEXT35 = $5829

NEXT40 = $5855

NEXT45 = $5877

DIM3 = $5878

;; The DIM statement: creates each array in the list with PTRGT1.
;; In: A = first character of the list (nonzero, used as the DIM flag)
DIM = $587B

;; The SYS statement: SYS address[,a[,x[,y[,s]]]]. Stores the address, the current BANK and any given register values
;; in the Kernal's register save area and calls the code with the Kernal's far JSR, which also saves the registers on
;; return for RREG.
SYS = $5885

SYS_GET_X = $589C

SYS_GET_Y = $58A3

SYS_GET_S = $58AA

SYS_CALL = $58B1

;; The TRON statement: turns trace mode on (TRCFLG = $FF).
TRON = $58B4

;; The TROFF statement: turns trace mode off (TRCFLG = 0).
TROFF = $58B7

;; The RREG statement: RREG [a][,[x][,[y][,s]]]. Copies the A, X, Y and status values saved by the last SYS into
;; numeric variables; a position may be left empty. A string variable gives TYPE MISMATCH.
RREG = $58BD

RREG_NEXT_ITEM = $58C1

RREG_ASSIGN = $58E0

RREG_NEXT_REGISTER = $58EB

RREG_DONE = $58FD

RREG_TYPE_ERROR = $58FE

;; MID$ used as a statement: MID$(var$,start[,length]) = expression. Overwrites characters of the variable's string in
;; place with those of the expression; the count is the smaller of the given length and the expression's length.
;; ILLEGAL QUANTITY if the replaced part would run past the end of the variable's string (or the start is 0 and
;; something is to be copied). Reached through the address MIDWRK (MIDD2 - 1) that XEQMID pushes for the RTS dispatch.
MIDD2 = $5901

MIDD2_DEFAULT_LENGTH = $591C

MIDD2_GET_DESCRIPTORS = $5930

MIDD2_COPY_LOOP = $5964

MIDD2_DONE = $596F

MIDD2_RANGE_ERROR = $5972

;; The AUTO statement (direct mode only): AUTO [increment]. Stores the line number increment for automatic line
;; numbering in AUTINC (0 or no argument turns it off) and goes to READY.
AUTO = $5975

;; The HELP statement: if an error has occurred in a program line, lists that line with the part from the error
;; position onward highlighted (HELPER bit 7 set during P1LINE); always ends with a carriage return.
HELP = $5986

HELP_DONE = $59A9

;; Called by P1LINE before each byte while HELPER bit 7 is set. Once the listing has passed the error position ERRTXT,
;; it prints reverse-on (40 columns) or underline-on (80 columns) once and clears HELPER. It only compares positions
;; in the same page as ERRTXT, so if ERRTXT is the last byte of a page the highlight is apparently never switched on.
;; In: Y = offset in the line, LOWTR = line address
HELPSB = $59AC

HELPSB_COMPARE = $59B5

HELPSB_PRINT_ATTRIBUTE = $59CB

HELPSB_RTS = $59CE

;; The GOSUB statement: pushes a GOSUB entry (GOSUB_SUB), performs GOTO and continues at NEWSTT.
GOSUB = $59CF

;; The GOTO statement (also GO TO and THEN line). Reads the line number (SYNTAX ERROR if there is none) and falls into
;; GOTO_1.
GOTO = $59DB

;; Transfers control to the line in LINNUM: searches from the line after the current one when the target is further
;; on, otherwise from the start of the program; UNDEF'D STATEMENT if it does not exist. Used from direct mode it
;; switches to run mode (SETEXC). Also used by the interrupt (collision) dispatcher.
;; In: LINNUM = line number
GOTO_1 = $59E2

;; Searches for the line in LINNUM from the start of the program and makes it the next line to execute (see GOTO_1).
;; Used by RESUME line and by TRAP handling.
;; In: LINNUM = line number
LUK4IT = $59FB

LUKALL = $59FF

;; Reports UNDEF'D STATEMENT.
USERR = $5A15

NO_NUMBER_ERROR = $5A1A

;; Pushes a five-byte GOSUB entry on the runtime stack: the GOSUB token, CURLIN and TXTPTR. Also used by the interrupt
;; (collision) dispatcher.
GOSUB_SUB = $5A1D

;; The GO statement: GO TO line is treated as GOTO; GO 64 asks 'ARE YOU SURE?' in direct mode and, if confirmed,
;; switches to C64 mode through the Kernal's GO64. Any other number is a SYNTAX ERROR.
;; Also: GO (M128)
GO_WITHOUT_TO = $5A3D

GO_CHECK_64 = $5A4A

GO_64_CONFIRM = $5A54

GO_64_CANCELLED = $5A5F

;; The CONT statement: resumes a program halted by STOP, END or the STOP key, restoring TXTPTR and CURLIN from OLDTXT
;; and OLDLIN. CAN'T CONTINUE if nothing was saved; does nothing when used inside a running program.
;; In: zero = set if nothing follows CONT
CONT = $5A60

CONT_RESTORE_POINTERS = $5A70

;; Switches to run mode: sets RUNMOD to $80, turns AUTO and the auto-insert mode off, resets the collision interrupt
;; flags and turns Kernal messages off (SETMSG with 0).
SETEXC = $5A81

SETEXC_CLEAR_TRIPS = $5A91

CONT_RTS = $5A9A

;; The RUN statement: RUN, RUN line, or RUN "file" [options]. A file name loads the program with DLOAD (RUNMOD = $40
;; tells it not to return to READY) and continues at RUN_A_PROGRAM; a line number clears the variables and starts
;; there; no argument clears and starts from the first line.
;; In: A = character after RUN, zero = set if none, carry = clear if a digit
RUN = $5A9B

;; Starts a program that is already in memory: run mode, clear variables, relink the lines, print a carriage return
;; and execute from the start. Also the target of the JRUN_A_PROGRAM jump table entry.
RUN_A_PROGRAM = $5AA6

RUN_10 = $5AB5

RUN_20 = $5ABB

;; The RESTORE statement: RESTORE [line]. Points the DATA pointer at the start of the program or at the given line
;; (UNDEF'D STATEMENT if it does not exist).
;; Also: RESTORE (M128)
RESTOR = $5ACA

RESTOR_FOUND_LINE = $5ADB

;; Sets DATPTR to the byte before the start of the program, so READ starts at the first DATA statement.
RESTORE_1 = $5AE1

RESTORE_2 = $5AE6

RESTORE_SET_DATPTR = $5AEB

;; The eight tokens after which RENUMBER expects line numbers: GOTO, RUN, GOSUB, THEN, RESTORE, RESUME, TRAP and ELSE.
;; GO TO and the line argument of COLLISION are recognized separately.
TESTWD = $5AF0

;; The RENUMBER statement (direct mode only): RENUMBER [new[,[step][,old]]] with defaults 10, 10 and the first line.
;; ILLEGAL QUANTITY for a step of 0 or if the new numbers would overlap lines before old. Pass 1 checks that no line
;; would exceed 63999, pass 2 checks memory and unresolved references without changing anything, pass 3 rewrites the
;; line numbers inside statements and pass 4 renumbers the lines themselves; the program is then relinked through
;; NOTDEL.
;; Also: RENUMBER (M128)
RENUM = $5AF8

RENUM_10 = $5B25

RENUM_20 = $5B35

RENUM_30 = $5B38

;; RENUMBER pass 1: walks the lines to be renumbered adding the step, and reports LINE NUMBER TOO LARGE if a number
;; would wrap or exceed the limit. Only the high byte is compared with that of 63999, so numbers from 63744 to 63999
;; are rejected as well.
REN_PASS_1 = $5B68

R_PASS1_10 = $5B74

R_PASS1_20 = $5B8A

R_PASS1_30 = $5B98

;; Moves TXTPTR to the next line through the current line's link, unless the link's high byte is zero.
;; Out: zero = set at the end of the program
SET_NEXT = $5B9D

SET_END = $5BAD

;; RENUMBER pass 2: runs IMBED_LINES with Z_P_TEMP_1 = 1, which only measures, keeping a simulated end of text in
;; FNDPNT.
REN_PASS_2 = $5BAE

;; RENUMBER pass 3: runs IMBED_LINES with Z_P_TEMP_1 = 0, which rewrites the line number references.
REN_PASS_3 = $5BBF

;; RENUMBER pass 4: gives each line from the start line on its new number.
REN_PASS_4 = $5BC4

R_PASS4_10 = $5BDF

R_PASS4_20 = $5BF0

REN_EXIT = $5BF8

;; Scans the whole program for line number references (after the TESTWD tokens, GO TO, and COLLISION's line argument,
;; including the lists of ON ... GOTO), skipping strings. Each number is translated by FORM_LINE and then either
;; measured (P2CODE, pass 2) or written into the text (P3CODE, pass 3).
;; In: Z_P_TEMP_1 = 1 for pass 2, 0 for pass 3
IMBED_LINES = $5BFB

NEXT_LINE = $5BFE

RENUM_LINE_HEADER = $5C06

NEXT_CHAR = $5C10

CHK_QUOTE = $5C13

RENUM_SKIP_STRING = $5C17

NOT_QUOTE = $5C22

RENUM_TOKEN_LOOP = $5C29

HOP_1 = $5C35

CHK_ESCAPE = $5C40

RENUM_SKIP_COLLISION_ARG = $5C4D

;; Handles one line number reference for IMBED_LINES. In -04 pass 2 goes through P2CODE_PATCH, which re-reads the
;; current character after P2CODE. In -02 P2CODE was called directly, so when the new number had more digits than the
;; old one it came back with A = 0, and the rest of that line (for example further numbers of an ON ... GOTO list) was
;; skipped, making the out-of-memory check unreliable (release note 5).
ILINE_10 = $5C56

ILINE_15 = $5C7E

;; After a reference: a ',' means another line number follows (ON ... GOTO lists); otherwise scanning continues.
;; In: A = character after the number
ILINE_20 = $5C89

;; RENUMBER pass 2 for one reference: compares the new number's digits in FBUFFR with the old ones in the text and
;; moves the simulated end of text in FNDPNT up or down accordingly, reporting OUT OF MEMORY if it would pass
;; MAX_MEM_0.
;; In: X = $FF, TXTPTR = byte before the old number
;; Out: A = character after the old number, except when the new number is longer, where A = 0
P2CODE = $5C8F

P2CD10 = $5C9A

P2CD20 = $5CA0

P2CD30 = $5CB4

P2CD40 = $5CBF

P2CD50 = $5CC3

P2CD60 = $5CC4

;; RENUMBER pass 3 for one reference: writes the new number's digits over the old ones, opening up the text one byte
;; at a time when the new number is longer and closing it when shorter, adjusting TEXT_TOP.
P3CODE = $5CC7

P3CD10 = $5CC8

P3CD15 = $5CE1

P3CD20 = $5CF1

P3CD30 = $5CF9

P3CD40 = $5CFE

P3CD40_DEC_LOW = $5D0E

;; Finds the new number for the line referenced in LINNUM and formats it as text with FOUT (digits at FBUFFR+1). A
;; line before the renumber start keeps its number. If the line does not exist, reports UNRESOLVED REFERENCE in the
;; line that contains the reference (FORPNT).
;; In: LINNUM = referenced line, FORPNT = number of the line being scanned
FORM_LINE = $5D19

FIND_IT = $5D1C

FIND_IT_CHECK_LINE = $5D2E

FIND_IT_KEEP_NUMBER = $5D4D

FIND_IT_FORMAT = $5D55

FIND_IT_SKIP_HIGH = $5D5E

FIND_IT_NEXT_LINE = $5D63

;; Loads the first new line number into FACHO (high byte first) and points TXTPTR before the start of the program.
N1_RESET = $5D68

;; Advances the simulated new line number by the step if the line just passed (HIGHDS) is at or after the renumber
;; start, then skips to the end of the line.
LINE_ADD = $5D75

;; Adds the step to the new line number in FACHO and skips to the end of the line.
LINE_INC = $5D80

;; Advances TXTPTR to the zero byte that ends the current line.
;; Out: A = 0, Y = 0, zero = set
SCAN_THRU = $5D83

;; Adds the RENUMBER step to the new line number in FACHO (high byte) / FACHO+1 (low byte).
;; Out: A = new high byte, carry = set if the number wrapped past 65535
NEW_NUM = $5D89

;; Advances TXTPTR by two bytes and returns the second (see CHARGT).
CHARGT_X2 = $5D99

;; Advances TXTPTR by one and reads the byte there from bank 0, without skipping spaces like CHRGET.
;; Out: A = byte, Y = 0, zero = set if the byte is zero
CHARGT = $5D9C

CHARGT_FETCH = $5DA4

;; Sets up the RENUMBER text moves: INDEX1 = TXTPTR, INDEX2 = TEXT_TOP, COUNT = ARGMO = 0.
;; Out: Y = 0
MOVE_INIT = $5DA7

MOVEDOWN = $5DC0

;; Closes up the program text by one byte at TXTPTR: moves every byte above it down by one until INDEX1 reaches
;; INDEX2.
;; In: COUNT = 0, ARGMO = $FF (set up by MOVE_INIT and a DEC)
MOVEDOWN_10 = $5DC6

MOVEUP = $5DD7

MOVEUP_10 = $5DDD

;; Opens a one-byte gap in the program text: moves the bytes from INDEX2 down to TXTPTR up by one, working downward
;; from the end of text.
;; In: COUNT = 0, ARGMO = 1 (set up by MOVE_INIT and an INC)
MOVEUP_20 = $5DDF

;; Compares INDEX1 with INDEX2.
;; Out: zero = set if equal
COMPARE = $5DEE

COMPARE_DONE = $5DF8

;; The FOR statement: FOR var = start TO limit [STEP step]. Assigns the start value with LET, reuses an existing FOR
;; entry for the same variable or allocates a new 18-byte one, and stores in it the variable's address, the step and
;; its sign, the limit, the current line number and the text position after the statement.
FOR = $5DF9

FOR010 = $5E0F

FOR020 = $5E45

FOR030 = $5E61

FOR040 = $5E6D

;; DELETE with no range: SYNTAX ERROR.
NRANGE = $5E84

;; The DELETE statement (direct mode only): DELETE [first][-[last]]. Removes the lines in the range by moving the rest
;; of the program down, then relinks and sets TEXT_TOP (NOTDEL).
DELETE = $5E87

NOTEOS = $5EAD

DEL300 = $5EB4

;; DELETE's move loop. In -04 it copies byte by byte and stops at TEXT_TOP (the test is in DELETE_PATCH). In -02 it
;; copied whole pages until it passed TEXT_TOP's page, so deleting near the top of bank 0 could write into the MMU
;; registers (release note 6).
DEL500 = $5ED2

DEL500_CHECK_END = $5EDD

;; Relinks the program and sets TEXT_TOP to just past the final link. In -04 it returns, so a direct-mode line can go
;; on after DELETE or RENUMBER; in -02 it jumped to READY instead (release note 6).
NOTDEL = $5EE5

NOT500 = $5EF5

;; Parses a line range for LIST and DELETE: [first][-[last]]. A range that starts with '-' must have something after
;; the '-'. Leaves LOWTR at the first line to process and LINNUM at the last line number ($FFFF if open-ended; equal
;; to the first if only one number is given). SYNTAX ERROR for anything else. In -02 a first character that was
;; neither a digit nor '-' was passed on to LINGET with carry clear (left by the compare with the minus token), so it
;; was taken as a digit: LIST A listed a made-up line number instead of reporting an error (release note 1).
;; In: A = current character, zero = set at end of statement, carry = clear for a digit
;; Out: LOWTR = address of the first line, LINNUM = last line number
RANGE = $5EFB

RANGE_GET_FIRST = $5F0F

RANGE_CHECK_LAST = $5F26

RNGRTS = $5F30

RNGERR = $5F31

;; The PUDEF statement: PUDEF string. Copies 1 to 4 characters into PUCHRS, replacing PRINT USING's fill, comma,
;; decimal point and money characters in that order; ILLEGAL QUANTITY for an empty or longer string.
;; Also: PUDEF (M128)
PUCTRL = $5F34

PUCTRL_COPY_LOOP = $5F40

;; The TRAP statement (not in direct mode): TRAP [line]. Sets the line to go to on an error, or turns error trapping
;; off when no line is given (TRAPNO+1 = $FF).
TRAP = $5F4D

TRAP_OFF = $5F5C

;; The RESUME statement (not in direct mode): RESUME, RESUME NEXT or RESUME line. Continues after a trapped error: at
;; the statement that failed, at the statement after it, or at the given line. CAN'T RESUME if no error is pending.
;; Error trapping is turned back on.
RESUME = $5F62

RESUME_NEXT_LINE = $5F8F

RESUME_SKIP_STATEMENT = $5FA6

RESNUM = $5FAC

;; Makes the failed statement current again (CURLIN = ERRLIN, TXTPTR = ERRTXT) and falls into RESEND.
RESSWP = $5FB7

RESSWP_LOOP = $5FB9

;; Clears the pending error (ERRNUM and ERRLIN = $FF) and turns the trap back on from TMPTRP.
RESEND = $5FC6

RESSNR = $5FD8

;; Reports CAN'T RESUME.
RESCNT = $5FDB

;; The DO statement: DO [WHILE expr | UNTIL expr]. Saves the statement's position in TMPTXT/TMPLIN. If there is no
;; condition or it allows the loop to run, a five-byte DO entry (DO token, line number, text position) is pushed on
;; the runtime stack; otherwise execution skips past the matching LOOP (DONO). LOOP jumps back here to test the
;; condition again.
DO = $5FE0

DO_SAVE_POSITION = $5FE2

;; Skips a DO loop that is not to be run: scans for the matching LOOP and continues after its statement.
DONO = $6005

DO10 = $600B

DOYES = $6012

;; The EXIT statement: removes the innermost DO entry (LOOP WITHOUT DO if none) and continues after the matching LOOP.
EXIT = $6039

SNRJMP = $6041

;; Scans forward for the LOOP that matches the current DO, skipping strings and nested DO ... LOOP blocks. In program
;; mode the scan continues across lines; reaching the end of the program, or the end of the line in direct mode, gives
;; LOOP NOT FOUND in the line of the last DO (TMPLIN). REM and DATA text is not skipped (FIND_BEND skips REM), so a
;; stray byte equal to the DO or LOOP token there might confuse it (not verified).
FNDEND = $6044

;; FNDEND's test of the current character; entry used by DONO and EXIT with the character already in A.
;; In: A = current character, zero = set at end of statement
FND010 = $6047

FND40 = $605B

FND50 = $6060

FND60 = $6087

;; The LOOP statement: LOOP [WHILE expr | UNTIL expr]. When the loop is to repeat, the DO entry is popped and control
;; goes back to the DO statement, which tests its own condition again and pushes a new entry; otherwise the entry is
;; popped and execution continues after LOOP.
;; In: A = character after LOOP, zero = set if none
LOOP = $608A

;; Finds the innermost DO entry on the runtime stack (LOOP WITHOUT DO if none) and pops it.
;; Out: FNDPNT = the popped entry, Y = 5
POPDGO = $609B

FNDERR = $60AA

POPERR = $60B7

LOOP10 = $60BC

POPNGO = $60C1

;; Skips the WHILE or UNTIL token with CHRGET and evaluates the condition with FRMEVL.
;; Out: FAC1 = value, A = FACEXP, zero = set if the value is zero
FRMJMP = $60DB

;; KEY n, string: assigns the string to function key 1 to 8 through the Kernal's DOAKEY (ILLEGAL QUANTITY for another
;; key number, OUT OF MEMORY if the key buffer is full).
CHGKEY = $60E1

CHGKEY_GET_STRING = $60EC

CHGKEY_NO_ROOM = $6107

;; The KEY statement. Without arguments lists the definitions of all eight function keys as KEY n,"..." lines, showing
;; carriage return, shifted return, quote and escape as CHR$(n). KEY ON and KEY OFF give UNIMPLEMENTED COMMAND;
;; anything else defines a key (CHGKEY).
;; In: A = character after KEY, zero = set if none
KEY = $610A

KEY_ON_OFF = $611E

KEY_LIST_ALL = $6121

LSTKY1 = $6125

LSTKY1_PREAMBLE_LOOP = $6131

LSTKY1_PRINT_PREAMBLE = $6139

LSLOOP = $6141

LSLOOP_CHECK_SPECIAL = $614A

LSLOOP_OPEN_QUOTE = $615F

LSLOOP_PRINT_CHAR = $6164

LSTND = $616A

LSTND_END_KEY = $6177

LSTEST = $617E

LIST_SPECIAL = $6183

LIST_SPECIAL_PREFIX = $6185

;; The text '"+CHR$(' stored backward. The KEY listing prints it from index 4, 5 or 6 down to 0, giving CHR$(, +CHR$(
;; or "+CHR$( in front of a special character's code, depending on whether it starts the definition, follows another
;; special character or follows quoted text.
KEYDAT = $619D

;; The four characters that the KEY listing shows as CHR$(n): carriage return, shifted return, quote and escape.
KEYCHR = $61A4

;; Runs PAINT [source][,x,y][,mode]: flood-fills an area of the bitmap with a colour source, starting at the given
;; point or the pixel cursor. Mode 0 stops at pixels of the fill source, mode 1 at any pixel that is not background;
;; mode 1 with source 0 does nothing, and mode 2 or more is an illegal quantity. Seed points are kept on a stack of
;; 4-byte entries in the free memory between STREND and FRETOP (RAM bank 1), after a garbage collection to make that
;; gap as large as possible; OUT OF MEMORY is reported when it fills. The pixel cursor is left at the starting point.
;; Called through the statement dispatch table.
PAINT = $61A8

PAINT2 = $61BD

PNTOK1 = $61C8

PNTERR = $61CF

PNTOK2 = $61D0

;; Start of one fill pass of PAINT: moves up (decreasing y) from the current point to the boundary, then fills
;; downward pixel by pixel, using TSTVAL on the pixels left and right of each filled one to push the start of every
;; unfilled run. When the column ends it pops the next seed into XPOS/YPOS, checks the STOP key and loops; an empty
;; stack ends the fill.
PTLOOP = $61EB

PTDOWN = $61F1

PTDWN2 = $61F9

PTBOTM = $6203

PTFILL = $620B

PTFIL2 = $6216

PTFIL3 = $622E

PTFIL4 = $623D

PTFIL6 = $6248

PTMAX = $624F

PTMAX2 = $625F

PAINT_POP_BYTE = $6265

PTDONE = $6279

;; Tests the pixel at XPOS/YPOS during PAINT and pushes it as a new seed when it begins an unfilled run. A boundary
;; pixel or an out-of-range one returns 0; a fillable pixel is pushed only when the flag is 0 (the previous pixel on
;; that side was boundary), so each run is pushed once. Ends in OUT OF MEMORY when the seed stack has reached TEMPST
;; (FRETOP-3, set up by PAINT).
;; In: A = side flag (0 = previous pixel was boundary), XPOS/YPOS = point, INDEX1 = seed stack top
;; Out: A = new side flag ($00 boundary, $80 pushed, or the nonzero flag unchanged)
TSTVAL = $627C

PTERR = $6297

TSTGO = $629A

TSTXIT = $629D

PTSAVE = $629E

PAINT_PUSH_NEXT = $62AF

;; Runs BOX [source],x1,y1[,x2,y2][,angle][,fill]: draws a rectangle with corners at the two points (the second
;; defaults to the pixel cursor), rotated by angle degrees about its centre, outlined or, when fill is 1, filled with
;; parallel lines. A fill value of 2 or more is an illegal quantity. Because the work is done on doubled coordinates,
;; the usable range is about -16384 to 16383 (unscaled). The pixel cursor ends at the second corner. Called through
;; the statement dispatch table.
BOX = $62B7

BOX_FILL_FLAG_OK = $62D7

BOX10 = $62E4

BOX15 = $62E7

BOX20 = $62EF

BOX30 = $62F1

BOXFIL = $62FE

BOXF05 = $6308

BOXF10 = $6318

BOXF20 = $631E

BOXF25 = $6320

BOXF28 = $632C

BOXF30 = $6335

BOXF40 = $633F

BOXF45 = $634E

BOXF50 = $6350

BOXF60 = $6361

BOXF65 = $636C

BOXF70 = $6378

BOXF80 = $6382

;; Prepares BOX: stores the doubled centre (x1+x2, y1+y2) over XCORD1/YCORD1 and the absolute side lengths in the
;; distance slots, gets sine and cosine of BOXANG and scales the distances by them, picks the corner sign patterns
;; from BOXTAB for the angle's quadrant, puts the first corner in XPOS/YPOS and the second in XDEST/YDEST.
;; In: XCORD1/YCORD1, XCORD2/YCORD2 = corners, BOXANG = rotation angle
;; Out: XPOS/YPOS = first corner, XDEST/YDEST = second corner, ANGCNT/ANGCNT+1 = sign patterns of the remaining
;; corners, ANGSGN = quadrant 0-3
BOXSUB = $6389

BOXS10 = $6392

;; Corner sign patterns for ANGLPT, indexed by the rotation quadrant 0-3: in BOXTAB,X the high nibble gives the first
;; corner and the low nibble the second, in BOXTAB+4,X the high and low nibbles give the third and fourth, and the
;; first corner's nibble is used again to close the outline. The 22 bytes after them are never read: the text "FRED
;; B", "TERRY R", "MIKE I" with carriage returns, the initials of the BASIC 7.0 programmers (Fred Bowen signs the
;; release notes).
BOXTAB = $63ED

;; Computes the next BOX corner: calls ANGLPT with the sign pattern in A, then halves XDEST and YDEST (arithmetic
;; shift, rounding up) to undo the doubling done by BOXSUB.
;; In: A = sign pattern
;; Out: XDEST/YDEST = corner, ANGCNT = pattern for the following corner (0 when all corners are done)
BOXPNT = $640B

BOXP10 = $6410

BOXP20 = $6424

;; Runs SSHAPE var$,x1,y1[,x2,y2]: copies the rectangle between the two points (the second defaults to the pixel
;; cursor) from the bitmap into a string variable, row by row, each row starting a new byte (8 pixels per byte in
;; hi-res, 4 in multicolor), followed by 4 bytes holding the column and row extents (the column extent doubled in
;; multicolor mode). A numeric variable gives TYPE MISMATCH, more than 252 data bytes STRING TOO LONG. The pixel
;; cursor ends at the second point. Called through the statement dispatch table.
SSHAPE = $642B

;; SSHAPE after the target variable has been checked to be a string: reads the corners, builds the shape in a 255-byte
;; string space and assigns it with COPY.
HAVSTR = $6441

SSHAPE_SIZE_LOOP = $6453

SSHAPE_SAVE_SIZE = $646C

SSHAPE_ROW_LOOP = $649C

SSHAPE_BIT_OFFSET = $64AC

SSHAPE_HAVE_BYTE = $64B1

SSHAPE_SAVE_BITIDX = $64B6

SSHAPE_ALIGN_BITS = $64B9

SSHAPE_NEXT_COLUMN = $64C7

SSHAPE_READ_NEXT = $64D3

SSHAPE_KEEP_NEXT = $64DC

SSHAPE_RIGHT_JUSTIFY = $64E1

SSHAPE_STORE_BYTE = $64F6

SSHAPE_SUBTRACT_8 = $650C

SSHAPE_APPEND_SIZE = $652E

SSHAPE_SIZE_BYTE = $6530

SSHAPE_NEXT_ROW = $6567

SSHAPE_RESET_COLUMN = $6572

;; Runs GSHAPE string$[,x,y][,mode]: draws a shape saved by SSHAPE with its top left corner at the point (default the
;; pixel cursor). Mode 0 replaces the screen pixels, 1 replaces them with the inverted shape, 2 ORs, 3 ANDs and 4 XORs
;; with them; mode 5 or more is an illegal quantity. A string shorter than 5 bytes is silently ignored. The size comes
;; from the last 4 bytes of the string. Called through the statement dispatch table.
GSHAPE = $658D

GSHAPE_MODE_OK = $65AC

GSHAPE_GET_SIZE = $65B9

;; GSHAPE loop entry that fetches the next shape byte from the string into NEWBYT (8 bits to use).
GSA = $65DA

;; GSHAPE per-pixel loop: reads the screen pixel, takes the next 1 (hi-res) or 2 (multicolor) bits of NEWBYT, combines
;; them as the mode asks and plots the result as the colour source; at the end of a row it moves to the next row and
;; fetches a fresh byte, and it returns when all rows are done.
GSB = $65F0

GSHAPE_COMBINE = $6608

GSHAPE_AND = $6616

GSHAPE_LOW_MODES = $661B

GSHAPE_INVERT = $6625

GSHAPE_PLOT = $6627

GSHAPE_COUNT_COLUMN = $663C

GSHAPE_SUBTRACT_1 = $6647

GSHAPE_NEW_ROW = $6658

GSHAPE_COUNT_ROW = $666F

GSHAPE_NEXT_BIT = $6683

GSHAPE_NEXT_BYTE = $668B

;; Runs CIRCLE [source],[x,y],xr[,yr][,start][,end][,angle][,inc]: draws an ellipse or arc around the centre (default
;; the pixel cursor) as a series of lines, one every inc degrees (default 2; 0 is an illegal quantity), from start to
;; end degrees (360 is added to end when it is not larger than start, so equal or omitted angles give a full circle),
;; rotated by angle. An omitted yr equals xr, doubled in multicolor mode (kept for compatibility with older Commodore
;; BASICs). When SCALE is on the radii are scaled after the default is filled in. In REVISION = 2 the radii were
;; scaled first, so a default yr was the x radius already scaled for the x axis. Called through the statement dispatch
;; table.
CIRCLE = $668E

CIRCLE_STORE_YRADIUS = $66B8

CIRC10 = $66F9

CIRC20 = $66FB

CIRC30 = $670B

CIRCLE_INC_OK = $6725

CIRC45 = $6729

CIRC50 = $6737

CIREND = $6748

;; Computes the point of the CIRCLE ellipse at arc angle ANGBEG: the radius-times-rotation products in XRCOS are
;; multiplied by the arc angle's sine and cosine, and the result is added to the centre. Also reached through the
;; JCIRSUB jump vector.
;; In: ANGBEG = arc angle in degrees, XRCOS = 8 bytes of radius times rotation sine/cosine, XCENTR/YCENTR = centre
;; Out: XDEST/YDEST = point
CIRSUB = $6750

;; CIRSUB for an angle held elsewhere in the graphics work area; CIRCLE uses it with ANGEND for the closing point of
;; an arc.
;; In: Y = offset of the angle from VWORK
CIRS10 = $6752

CIRSUB_COPY_DIST = $6757

;; Forms a point from the centre and four distances: XDEST = XCENTR +/- XDIST1 +/- YDIST1 and YDEST = YCENTR +/-
;; XDIST2 +/- YDIST2. The four signs are the high bits of A, taken from bit 7 down (a 1 subtracts); the bits of
;; ANGCNT+1 are shifted into ANGCNT behind them.
;; In: A = sign bits in bits 7-4, ANGCNT+1 = further pattern bits, XCENTR/YCENTR, XDIST1, YDIST1, XDIST2, YDIST2
;; Out: XDEST/YDEST = point, ANGCNT = A shifted left 4 with the top of ANGCNT+1 shifted in
ANGLPT = $6767

ANGLPT_AXIS_LOOP = $676E

ANGLPT_STORE_DEST = $678F

;; Runs DRAW [source][,x,y][TO x,y]...: each point after a comma is plotted and becomes the pixel cursor, each point
;; after TO is joined to the previous one by a line. With no points at all it plots the pixel cursor. Returns at
;; anything other than a comma or TO, leaving the caller to report a syntax error if the statement does not end there.
;; Called through the statement dispatch table.
DRAW = $6797

DRAW_NEXT = $67B0

DRAW_POINT = $67BC

DRAW_PLOT_ONLY = $67CE

;; Runs CHAR [source],column,row[,string$][,reverse]: on the text screen (when _GRAPHM is 0, so GRAPHIC 5 after a
;; bitmap mode still draws on the bitmap) it moves the cursor within the window and prints the string, bracketed by
;; RVS ON/OFF when reverse is odd; on a bitmap it draws the characters from the character ROM. The text limits come
;; from SCRORG; on the bitmap the checks accept column 40 and row 25, one more than the screen has, and row 25 would
;; read past the 25-entry line tables (seems to be an oversight). In REVISION = 2 the cursor was set through the
;; Kernal PLOT and the RVS codes printed without the I/O block in context, which wrote to RAM at $D600/$D601 (release
;; note 4). Called through the statement dispatch table.
CHAR = $67D7

CHAR_SET_LIMITS = $67E7

CHARER = $6800

CHAR10 = $6803

CHAR_GET_STRING = $680F

CHAR_HAVE_STRING = $6815

CHAR_TEXT_LOOP = $6847

CHAR_TEXT_DONE = $6858

CHAR_TEXT_EXIT = $6862

;; CHAR on a bitmap: draws each character with CHRDSP, handles codes 14 and 142 by switching between the lower/upper
;; and upper/graphic sets, wraps after column 39, and stops rather than wrap onto row 24. It also loads FOREGROUND
;; with a colour chosen from the source and restores it at the end, but nothing in the drawing path reads FOREGROUND
;; (DOCOLR uses FG_BG/FG_MC1), so this seems to have no effect. After a set-switch code the wrap test compares the
;; string offset rather than the column, so a long string can wrap early (possible bug).
CHAR20 = $6863

CHAR25 = $6885

CHAR27 = $6890

CHAR30 = $689A

CHAR_TEST_UPPER = $68B4

CHAR_SET_ROM = $68BB

CHAR_DRAW_ONE = $68C0

CHAR_TEST_WRAP = $68C9

CHAR50 = $68D7

;; Draws one character cell on the bitmap from the character ROM: sets the cell's colour with DOCOLR, then copies the
;; 8 glyph bytes, inverted when XYSGN bit 7 is set; in multicolor mode only every other bit is used and the bit pairs
;; are chosen from the colour source. The bitmap address is the text line address times 8. The code is used as
;; PETSCII: bit 6 is dropped and bit 7 becomes bit 6 of the glyph number. Also called by SPRDEF.
;; In: A = character code, X = row 0-24, Y = column 0-39, CHARACTER_ROM = high byte of the character set, XYSGN bit 7
;; = reverse, COLSEL = colour source
;; Keeps: A, X, Y
CHRDSP = $68DB

MOVCHR = $6913

MOVCH0 = $691D

MOVRVS = $6934

MOVCH1 = $6938

MOVCH2 = $6940

MOVCH3 = $6949

DOCHR0 = $694C

;; Runs LOCATE x,y: moves the pixel cursor to the point without plotting. Called through the statement dispatch table.
LOCATE = $6955

;; Runs SCALE n[,xmax,ymax]: turns coordinate scaling off (0) or on (1); 2 or more is an illegal quantity. Without
;; limits the factors are set for a 0-1023 range on both axes (x halved in multicolor mode). With limits the factors
;; are INT(320*65535/xmax) and INT(200*65535/ymax); each limit must be below 32768 and give a factor of 1-65535, so in
;; practice xmax >= 320 and ymax >= 200. The explicit x factor is not halved in multicolor mode, unlike the default
;; (possible oversight). Called through the statement dispatch table.
SCALE = $6960

SCALE_FLAG_OK = $696A

SCALE_SET_DEFAULT = $697D

SCALE_GET_MAX = $6986

SCALE_X_OK = $699E

SCALE_Y_OK = $69B9

;; Skips a comma and evaluates a numeric expression for SCALE, giving ILLEGAL QUANTITY when it is negative or 32768 or
;; more.
;; Out: FAC1 = value
GET_LT_32768 = $69C4

;; Illegal quantity exit for SCALE.
BAD_BAD_VALUE = $69D5

;; The constant 320*65535 = 20971200 in packed floating point, divided by xmax to get the SCALE x factor.
N20971200 = $69D8

;; The constant 200*65535 = 13107000 in packed floating point, divided by ymax to get the SCALE y factor.
N13107000 = $69DD

;; Runs COLOR n,v[,lum]: sets colour v (1-16) for source n: 0 VIC background, 1 bitmap foreground, 2 multicolor 1, 3
;; multicolor 2, 4 VIC border, 5 text colour of the active text screen (translated through _8563_ADJUST into the low
;; nibble when the 80-column screen is active, keeping its attribute bits), 6 the 8563 background (register 26). The
;; VDC is accessed directly without waiting for its ready bit. A third argument is read and ignored, for compatibility
;; with Plus/4 programs. Out-of-range values are illegal quantities. Called through the statement dispatch table.
COLOR = $69E2

COLOR_FOREGROUND = $6A04

COLOR_ABOVE_1 = $6A08

COLOR_MULTI_2 = $6A12

COLOR_ABOVE_3 = $6A16

COLOR_TEXT = $6A21

COLOR_STORE_TEXT = $6A2D

COLOR_VDC_BACKGROUND = $6A32

COLOR_DONE = $6A43

;; Illegal quantity exit for COLOR.
SCLERR = $6A49

;; Translation from VIC colour numbers 0-15 to the 8563's RGBI colour numbers, used for COLOR 5 on the 80-column
;; screen and COLOR 6.
_8563_ADJUST = $6A4C

;; Recomputes the packed colour bytes used to colour bitmap cells: FG_BG = foreground in the high nibble with the VIC
;; background in the low nibble, FG_MC1 = foreground with multicolor 1. Called by COLOR and by BASIC initialisation.
;; Leaves the I/O block in context. On exit: FG_BG, FG_MC1 updated.
SET_PACKED_COLOR = $6A5C

;; Runs SCNCLR [n]: clears the screen of GRAPHIC mode n (0-5). Without an argument it clears what is in use: the
;; 80-column screen when it is active, and the 40-column text screen or bitmap of the current mode. Called through the
;; statement dispatch table.
;; In: zero = set when no argument follows
SCNCLR = $6A79

SCNCLR_DEFAULT_MODE = $6A8B

SCNCLR_GET_ARG = $6A8F

;; Clears the screen of GRAPHIC mode X; entry used by GRAPHIC when its clear flag is set. Mode 5 clears the 80-column
;; screen, above 5 is an illegal quantity.
;; In: X = mode 0-5
SCNCLR_1 = $6A92

;; Clears for GRAPHIC mode 0-4: mode 0 clears the 40-column text screen; bitmap modes require an allocated graphics
;; area, clear the 40-column text screen and put its cursor on the split line in split modes, fill the second colour
;; RAM bank with multicolor 2 in modes 2 and 3 (the split multicolor mode 4 skips it: the test is bit 1 of the mode),
;; clear the bitmap with CLEAR_GRAPHICS and home the pixel cursor.
;; In: X = mode 0-4
SCNCLR_2 = $6A9B

SCNCLR_SPLIT_CURSOR = $6AB2

SCNCLR_TEST_MULTI = $6AC8

SCNCLR_BITMAP = $6AD0

SCNCLR_HOME_LOOP = $6AD7

;; Clears the 80-column text screen by printing CLR (code 147), swapping the screen editor to it and back when the
;; 40-column screen is active.
CLEAR_80 = $6ADE

CLEAR_80_PRINT = $6AE6

CLEAR_80_EXIT = $6AF1

;; Clears the 40-column text screen by printing CLR (code 147), swapping the screen editor to it and back when the
;; 80-column screen is active.
CLEAR_40 = $6AF2

CLEAR_40_PRINT = $6AFA

CLEAR_40_EXIT = $6B05

;; Fills whole pages with one byte, starting at page Y. X = 0 fills 256 pages.
;; In: A = fill byte, Y = high byte of the first page, X = number of pages
;; Out: X = 0, Y = 0, GRAPNT = address after the last page
;; Keeps: A
SCREEN_FILL = $6B06

SCREEN_FILL_LOOP = $6B0C

;; Fills the 1K of colour RAM at $D800 with multicolor 2, with bit 0 of the processor port cleared so that the other
;; colour RAM bank is the one written (the bank DOCOLR also uses for multicolor 2). Runs with interrupts disabled and
;; restores the port.
CLEAR_HIGH_COLOR = $6B17

;; Clears the 8K bitmap at $2000, fills the video matrix at $1C00 with FG_BG (hi-res) or FG_MC1 (multicolor), then
;; rewrites the eight sprite pointers at the end of the matrix to point at the sprite data at $0E00. Also called by
;; SPRDEF.
CLEAR_GRAPHICS = $6B30

CLEAR_GRAPHICS_MATRIX = $6B43

CLEAR_GRAPHICS_SPRITE_PTRS = $6B51

;; Runs GRAPHIC n[,clear][,split] and GRAPHIC CLR. GRAPHIC CLR releases the bitmap memory (moving the program back
;; down) and sets _GRAPHM to 0 (text). For n = 0-4 it sets the mode from MODES, allocating the 9K graphics area when
;; needed, and switches the display to the 40-column screen for modes 0, 2 and 4; n = 5 switches to the 80-column
;; screen, turning a split mode into full graphics when it switches from 40 columns. The split line (0-25, default 20;
;; the listing's header says 19) is stored as a raster value, a clear flag of 1 clears the screen through SCNCLR_1,
;; and scaling is always turned off. Called through the statement dispatch table.
;; In: A = character after the GRAPHIC token
GRAPHIC = $6B5A

GRAPHIC_GET_MODE = $6B69

GRAPHIC_TO_40 = $6B82

GRAPHIC_SWAP = $6B86

GRAPHIC_GET_CLEAR = $6B89

GRAPHIC_SCALE_OFF = $6BAE

GRAPHIC_TO_80 = $6BB4

;; Illegal quantity exit for GRAPHIC.
GRAPER = $6BC1

;; _GRAPHM values for GRAPHIC modes 0-4: bit 5 = bitmap, bit 6 = split screen, bit 7 = multicolor.
MODES = $6BC4

;; Implements BANK n: sets the memory configuration (0-15) that PEEK, POKE, SYS, WAIT and friends use, by storing it
;; in CURRENT_BANK. Values of 16 or more give ILLEGAL QUANTITY.
BANK = $6BC9

BANK_ERROR = $6BD4

;; Implements SLEEP n (n = 0-65535 seconds). Loads n * 60 into the 24-bit jiffy count-down _SLEEP_COUNTER, which the
;; Kernal IRQ decrements, then loops until it underflows, checking the STOP key (and TRAP) on each pass through
;; IS_STOP_KEY_DOWN. The multiplier assumes 60 interrupts per second.
SLEEP = $6BD7

SLEEP_WAIT_LOOP = $6BFF

;; Shifts the 24-bit _SLEEP_COUNTER left twice (times 4).
;; Out: carry = last bit shifted out
SLEEP_TIMES_4 = $6C09

;; Shifts the 24-bit _SLEEP_COUNTER left once (times 2).
;; Out: carry = bit shifted out of the top byte
;; Keeps: X, Y
SLEEP_TIMES_2 = $6C0C

;; Adds the 24-bit value X:A:Y plus the carry to _SLEEP_COUNTER. It does no CLC: SLEEP relies on the preceding shift
;; leaving carry clear, which holds because 60 * 65535 fits in 24 bits.
;; In: Y = low byte, A = middle byte, X = high byte, carry = added in (clear)
;; Keeps: X, Y
ADD_XAY_TO_SLEEP = $6C16

WAIT = $6C2D

WAIT_SET_XOR_MASK = $6C3C

WAIT_POLL = $6C3E

;; Implements SPRITE n [,on [,color [,priority [,xexpand [,yexpand [,mode]]]]]]. Each given argument changes one VIC
;; register for sprite n: enable ($D015), color 1-16 ($D027+n), priority ($D01B, 1 puts the sprite behind the
;; background), X expand ($D01D), Y expand ($D017) and multicolor ($D01C). Omitted arguments leave the setting alone.
SPRITE = $6C4F

SPRITE_GET_COLOR = $6C5C

SPRITE_GET_PRIORITY = $6C6F

SPRITE_GET_X_EXPAND = $6C79

SPRITE_GET_Y_EXPAND = $6C83

SPRITE_GET_MODE = $6C8D

SPRITE_DONE = $6C97

;; Shared ILLEGAL QUANTITY exit for SPRITE, SPRBIT and GET_SPRITE_NUMBER.
SPRITE_ERROR = $6C98

;; Sets or clears the bit for sprite Z_P_TEMP_1 in VIC register Y, after checking that X is 0 or 1 (ILLEGAL QUANTITY
;; otherwise). Maps I/O in.
;; In: X = 0 to clear, 1 to set, Y = VIC register offset, Z_P_TEMP_1 = sprite number 0-7
SPRBIT = $6C9B

SPRBIT_STORE = $6CAF

;; Bit masks $01-$80 for bits 0-7, indexed by sprite or voice number. SBITS+4 to SBITS+7 double as the SID waveform
;; bits (triangle, sawtooth, pulse, noise) for SOUND and ENVELOPE. Also read by the IRQ handler and the sprite
;; functions.
SBITS = $6CB3

;; Evaluates a sprite number 1-8 and converts it to 0-7; anything else is ILLEGAL QUANTITY.
;; Out: X = sprite number 0-7, Z_P_TEMP_1 = same
GET_SPRITE_NUMBER = $6CBB

;; Implements MOVSPR n, x, y (absolute, or relative when a coordinate starts with + or -), MOVSPR n, distance ; angle
;; (move from the current position by distance in the given direction) and MOVSPR n, angle # speed (continuous motion
;; driven by the BASIC IRQ). Positions are written to the VIC shadow registers VIC_SAVE under SEI, and pass through
;; the SCALE transformation. The # form stores the halved sine and cosine of the angle and the speed (only its low 4
;; bits, so speeds above 15 wrap silently) in the 11-byte SPRITE_DATA slot for the sprite; speed 0 stops the motion. A
;; ; or # after the sprite number is a SYNTAX ERROR.
MOVSPR = $6CC6

MOVSPR_SAVE_FIRST = $6CD4

MOVSPR_HALVE_TRIG = $6CFE

MOVSPR_COPY_ANGLE = $6D08

MOVSPR_CLEAR_COUNTS = $6D16

MOVSPR_POLAR = $6D24

MOVSPR_POLAR_AXIS = $6D34

MOVSPR_CARTESIAN = $6D49

MOVSPR_SET_POSITION = $6D54

MOVSPR_ADD_Y = $6D67

MOVSPR_STORE_Y = $6D6A

MOVSPR_RELATIVE_X_MSB = $6D82

MOVSPR_ABSOLUTE_X = $6D88

MOVSPR_FIX_X_MSB = $6D91

MOVSPR_STORE_X_MSB = $6D99

;; Reads one MOVSPR coordinate: consumes the separator in front of it (comma, ; or #), notes whether the value is
;; relative, and evaluates it as a signed 16-bit number. Two flag bits are rotated into NUMCNT (old bit 7 moves to bit
;; 6): after the second call bit 6 clear means a comma separator, with bit 7 = relative; bit 6 set with bit 7 set
;; means ; (angular), with bit 7 clear means # (speed). Any other separator is a SYNTAX ERROR.
;; Out: Y = low byte, A = high byte of the value, NUMCNT = flags as above
SPRCOR = $6D9E

SPRCOR_AFTER_COMMA = $6DB1

SPRCOR_ABSOLUTE = $6DBC

SPRCOR_SET_FLAG = $6DBD

;; Tail of SPRCOR that evaluates a numeric expression and converts it with GETSAD to a signed 16-bit value (any value
;; of magnitude below 65536 accepted). In -04 CORDSB (the graphics commands' coordinate reader) also calls it. In -02
;; CORDSB used GETWRD instead, so negative relative coordinates in LOCATE, DRAW, PAINT, BOX, CIRCLE, GSHAPE and SSHAPE
;; gave ILLEGAL QUANTITY (release note 15); MOVSPR already worked.
;; Out: Y = low byte, A = high byte, POKER = same
CORDSB_PATCH = $6DC0

;; Looks at the current text character and, unless it ends the statement, steps past it whatever it is.
;; Out: A = the character, carry clear = it was a comma, carry set and zero set = end of statement (nothing consumed),
;; carry set and zero clear = some other character
CHKCOM_1 = $6DC6

CHKCOM_1_SKIP = $6DD1

CHKCOM_1_DONE = $6DD8

;; Offsets 0, 11, 22, ... 77 of each sprite's 11-byte motion record in SPRITE_DATA. Also used by the BASIC IRQ and by
;; STOP_SPRITES.
SPROFF = $6DD9

PLAY = $6DE1

PLAY_NEXT_CHAR = $6DEE

PLAY_DONE = $6E01

;; Interprets one PLAY character: space is ignored, A-G play a note, W H Q I S set the note length, R rests, . dots
;; the next note, V O T X U M are commands, # and $ make the next note sharp or flat, and a digit supplies the value
;; for the pending V, O, T, X or U command. A digit with no command pending is taken as a volume (U). Any other
;; character is ILLEGAL QUANTITY.
;; In: A = character
PLAY_ONE_CHARACTER = $6E02

PLAY_CHAR_NOT_SPACE = $6E07

PLAY_CHAR_TRY_LENGTH = $6E12

PLAY_CHAR_LENGTH_LOOP = $6E14

PLAY_CHAR_LENGTH_NEXT = $6E1C

PLAY_CHAR_TRY_DOT = $6E26

PLAY_CHAR_TRY_COMMAND = $6E2D

PLAY_CHAR_COMMAND_LOOP = $6E2F

PLAY_CHAR_COMMAND_NEXT = $6E37

PLAY_CHAR_TRY_FLAT = $6E41

PLAY_CHAR_TRY_DIGIT = $6E48

PLAY_CHAR_DIGIT = $6E52

;; Digit handler for PLAY's X command: X1 routes the current voice through the filter and X0 takes it out. Waits until
;; the voice has finished its note, then writes all four filter registers ($D415-$D418) from the FILTERS shadow, which
;; also makes the latest FILTER statement settings take effect (FILTERS+3 is copied to FILTERS+4). Values above 1 are
;; ILLEGAL QUANTITY.
;; In: A = digit value 0-9
SET_FILTER = $6E66

SET_FILTER_OK = $6E6D

SET_FILTER_WAIT_VOICE = $6E74

SET_FILTER_SAVE_ROUTING = $6E84

SET_FILTER_TO_SID = $6E8F

;; Digit handler for PLAY's V command: selects voice 1-3 (stored as 0-2 in VOICE).
;; In: A = digit value 0-9
SET_VOICE = $6E9D

;; Digit handler for PLAY's O command: sets OCTAVE to 0-6.
;; In: A = digit value 0-9
SET_OCTAVE = $6EA8

;; Digit handler for PLAY's T command: loads envelope 0-9 into the current voice.
;; In: A = envelope number 0-9
SET_ENVELOPE = $6EB1

;; Programs the current voice with envelope X from the RAM tables: waveform into WAVE0 (used when the note is gated),
;; attack/decay, sustain/release and pulse width straight into the SID. Also called by INIT_VOICES at reset. Ends
;; through CLEAR_FLAG.
;; In: X = envelope number 0-9, VOICE = voice 0-2
;; Out: A = 0, FLAG = 0
SET_ENVELOPE_1 = $6EB2

;; Digit handler for PLAY's U command (and for a bare digit): converts 0-9 to a SID volume 0-15 through VOLTAB and
;; stores it in FILTERS+3 and, merged with the high nibble (filter bits) of FILTERS+4, in $D418; FILTERS+4 itself is
;; not written.
;; In: A = digit value 0-9
SET_VOLUME = $6EDD

;; Clears FLAG so the next digit is not taken for a pending PLAY command.
;; Out: A = 0
CLEAR_FLAG = $6EF7

;; Clears the pending PLAY command and exits with ILLEGAL QUANTITY.
PLAY_BAD_VALUE = $6EFD

;; Handles . in PLAY: makes the next note or rest last one and a half times its length.
;; In: A = '.' (any non-zero value)
PLAY_DOT = $6F03

;; Handles W, H, Q, I and S in PLAY: sets NTIME to the whole-note length BEATS halved X times.
;; In: X = index into NOTES (0 = whole ... 4 = sixteenth)
SET_NOTE_LENGTH = $6F07

SET_NOTE_LENGTH_HALVE = $6F11

SET_NOTE_LENGTH_DONE = $6F1D

;; Handles A-G in PLAY: looks up the semitone through SCALEN, applies the sharp or flat (moving to the next octave
;; when it wraps past B or below C), fetches the top-octave frequency and halves it 6 - OCTAVE times, then starts the
;; note through PLAY_REST_1. B sharp in octave 6 has no higher octave to go to and plays C of octave 6 instead. In -04
;; the high byte comes from PLAY_PAL, which picks the NTSC or PAL table; -02 read SCALEH directly and had only one
;; table (release note 7).
;; In: A = note letter 'A'-'G'
PLAY_NOTE = $6F1E

PLAY_NOTE_CHECK_WRAP = $6F37

PLAY_NOTE_LOOKUP = $6F3E

PLAY_NOTE_OCTAVE_SHIFT = $6F48

;; Handles V, O, T, X and U in PLAY by setting FLAG to the bit that tells the next digit which command it belongs to,
;; and M (measure) by waiting until all three voices have finished their notes.
;; In: A = character, X = its index in MUTABL
PLAY_COMMAND = $6F52

PLAY_MEASURE = $6F5D

PLAY_MEASURE_WAIT = $6F5F

;; Handles # in PLAY: raises the next note by a semitone.
PLAY_SHARP = $6F69

;; Handles $ in PLAY: lowers the next note by a semitone.
PLAY_FLAT = $6F6C

;; Entry from PLAY_NOTE: stores the pitch high byte and plays a note on the current voice via the PLAY_REST code.
;; In: A = pitch high byte, PITCH = pitch low byte
PLAY_REST_1 = $6F72

;; Handles R in PLAY, and the common tail for notes: waits until the current voice's previous note has run out, loads
;; its duration counter with NTIME (times 1.5 when dotted), and for a note writes the frequency to the SID and
;; retriggers the gate with the voice's waveform. Clears the sharp and dot flags afterwards.
PLAY_REST = $6F78

PLAY_REST_WAIT_VOICE = $6F81

PLAY_REST_START = $6FAE

;; Clears the sharp/flat and dot flags.
;; Out: A = 0
CLEAR_PLAY_FLAGS = $6FCE

;; Implements TEMPO n (1-255): sets TEMPO_RATE, the amount the IRQ subtracts from the PLAY duration counters each
;; jiffy. 0 is ILLEGAL QUANTITY.
TEMPO = $6FD7

TEMPO_ERROR = $6FE1

;; Voice number times 2 (0, 2, 4): index into the two-byte VOICES duration counters.
TIMES2 = $6FE4

;; The PLAY note-length letters W H Q I S, whole to sixteenth.
NOTES = $6FE7

;; The PLAY command letters V O T X U M. The index of V-U selects the FLAG bit from RBITS.
MUTABL = $6FEC

;; Semitone number (C = 0) of the notes A-G, indexed by letter - 'A'.
SCALEN = $6FF2

;; Low bytes of the NTSC SID frequencies of C to B in octave 6. -02 had different values throughout SCALEL and SCALEH:
;; its tuning was not at concert pitch (its A works out near 2000 Hz instead of 1760 Hz on NTSC), and there was no PAL
;; table (release note 7).
SCALEL = $6FF9

;; High bytes of the NTSC SID frequencies of C to B in octave 6 (see SCALEL). In -04 the PAL equivalents are SCALELP
;; and SCALEHP, chosen by PLAY_PAL.
SCALEH = $7005

;; Default attack/decay values of the ten PLAY envelopes (0 piano, 1 accordion, 2 calliope, 3 drum, 4 flute, 5 guitar,
;; 6 harpsichord, 7 organ, 8 trumpet, 9 xylophone). INIT_VOICES copies ATKMUS, SUSMUS and WAVMUS together, 30 bytes,
;; into ATKTAB, SUSTAB and WAVTAB.
ATKMUS = $7011

;; Default sustain/release values of the ten PLAY envelopes.
SUSMUS = $701B

;; Default SID control values (waveform plus gate bit) of the ten PLAY envelopes.
WAVMUS = $7025

;; Default pulse-width high bytes of the ten PLAY envelopes, copied to PULSHI at reset. There is no low-byte table;
;; PULSLW is not set here.
PWHMUS = $702F

;; SID register offset (0, 7, 14) of each voice. Also used by the SOUND IRQ code.
OFFTAB = $7039

;; Maps the PLAY volume digits 0-9 to SID volumes 0-15.
VOLTAB = $703C

;; Implements FILTER [freq] [,lowpass [,bandpass [,highpass [,resonance]]]]: frequency 0-2047, pass flags 0 or 1,
;; resonance 0-15; omitted values keep their old setting. Only the FILTERS shadow is changed; nothing reaches the SID
;; until a PLAY X command writes it.
;; In: A = first character after the keyword
FILTER = $7046

FILTER_COPY_IN = $7049

FILTER_GET_TYPES = $7070

FILTER_TYPE_LOOP = $7075

FILTER_TYPE_SET = $7083

FILTER_TYPE_STORE = $708E

FILTER_TYPE_NEXT = $7091

FILTER_STORE = $70B2

FILTER_COPY_OUT = $70B4

FILTER_ERROR = $70BE

;; Implements ENVELOPE n [,attack [,decay [,sustain [,release [,waveform [,pulse]]]]]] for envelope n = 0-9, editing
;; the RAM tables that PLAY's T command loads. Waveform 0-3 is triangle, sawtooth, pulse or noise and 4 is triangle
;; with ring modulation; above 4 is ILLEGAL QUANTITY. The rate values are not range-checked: only their low 4 bits are
;; used. The pulse width is stored only when the envelope's waveform (new or old) is pulse.
ENVELOPE = $70C1

;; ILLEGAL QUANTITY exit for ENVELOPE.
TONERR = $70C8

;; ENVELOPE after the number check: copies the envelope's current values into TONVAL for editing.
TONE10 = $70CB

;; ENVELOPE loop over the two register pairs: reads the upper-nibble value (attack, then sustain).
TONE20 = $70E2

;; ENVELOPE: reads the lower-nibble value (decay, then release).
TONE30 = $7100

;; ENVELOPE: steps to the second register pair, then reads the waveform.
TONE40 = $7119

;; ENVELOPE: stores the chosen waveform control value.
TONE80 = $7133

;; ENVELOPE: reads the optional pulse width.
TONE90 = $7136

;; ENVELOPE: writes the edited values back to ATKTAB, SUSTAB and WAVTAB.
TON110 = $714E

;; Implements COLLISION type [,line]: type 1 is sprite-sprite, 2 sprite-background, 3 light pen. With a line number it
;; records the line and enables the interrupt bit in INTVAL so the BASIC IRQ arranges a GOSUB to it; without one it
;; disables that type.
COLLISION = $7164

COLLISION_STORE = $7189

COLLISION_ERROR = $718D

;; Implements SPRCOLOR [mc1] [,mc2]: sets the shared sprite multicolor registers $D025 and $D026 to colors 1-16.
;; In: A = first character after the keyword
SPRCOLOR = $7190

SPRCOLOR_SECOND = $71A2

SPRCOLOR_DONE = $71B2

SPRCOLOR_ERROR = $71B3

;; Implements WIDTH n: n = 1 draws single-width lines, 2 double-width; stored as 0 or 1 in WIDTH.
SET_WIDTH = $71B6

SET_WIDTH_ERROR = $71C2

;; Implements VOL n (0-15): stores the volume in both FILTERS copies, so PLAY keeps it, and in SID register $D418. The
;; filter mode bits written with it come from FILTERS+4, so a pending FILTER change is not applied.
;; Also: VOL (M128)
VOLUME = $71C5

VOLUME_ERROR = $71E9

;; Implements SOUND voice, freq, duration [,direction [,minimum [,step [,waveform [,pulse]]]]]. Duration is 0-32767
;; jiffies; direction 0 sweeps up, 1 down, 2 oscillates; waveform 0-3 (default 2, pulse); pulse 0-4095 (default 2048).
;; It waits until PLAY and any earlier SOUND are done with the voice, copies the sweep parameters into the per-voice
;; tables the IRQ uses, programs the SID voice and starts its timer. A duration of 0 skips the setup and only zeroes
;; the timer, so the IRQ silences the voice on its next pass.
SOUND = $71EC

SOUND_ERROR = $71F4

SOUND_GET_FREQ = $71F7

SOUND_ERROR_IF_CARRY = $721B

SOUND_SAVE_STEP = $7240

SOUND_CHECK_PULSE = $7261

SOUND_WAIT_PLAY = $7279

SOUND_WAIT_SOUND = $727E

SOUND_COPY_PARAMS = $7285

SOUND_SET_SID = $72AD

SOUND_SET_TIME = $72B9

;; Implements WINDOW left, top, right, bottom [,clear]: checks the corners against the current screen (columns 0-39 or
;; 0-79, rows 0-24, right >= left, bottom >= top), sets them through the editor's _SET_WINDOW and then prints HOME, or
;; CLR when clear is 1.
WINDOW = $72CC

WINDOW_CHECK_LEFT = $72D7

WINDOW_CHECK_RIGHT = $72F1

WINDOW_PRINT_CODE = $732E

WINDOW_ERROR = $7332

;; Implements BOOT. With a file name it works like BLOAD and then calls the loaded file at its load address, in the
;; bank given with B or else the current BANK. Without one it calls the Kernal BOOT routine for the given drive and
;; unit. Load errors are reported through EREXIT.
BOOT = $7335

BOOT_SET_BANK = $7351

BOOT_DISK = $735E

BOOT_ERROR = $736F

;; Implements SPRDEF, the sprite editor. Sets up the bitmap screen, draws a 24 x 21 grid with a border, and then runs
;; the editor loop (DEFBEG). The grid cells are coloured through the bitmap's video matrix, so each cell shows a
;; pixel.
SPRDEF = $7372

SPRDEF_RIGHT_EDGE = $738F

SPRDEF_BOTTOM_EDGE = $7397

SPRDEF_GRID_ROW = $73AF

SPRDEF_GRID_COLUMN = $73B1

;; SPRDEF: prompts for a sprite number. RETURN leaves the editor and restores the text screen. A key 1-8 selects the
;; sprite: shows it beside the grid at x = 264, y = 74, stops any MOVSPR motion, draws it in the grid and saves a copy
;; in SAVRAM for cancelling.
DEFBEG = $73C4

DEFBEG_PROMPT = $73C8

DEFBEG_PROMPT_DONE = $73D3

DEFBEG_GET_KEY = $73D6

DEFBEG_CHECK_NUMBER = $73E7

DEFBEG_SET_MODE = $7401

DEFBEG_SET_POINTER = $7443

DEFBEG_SAVE_COPY = $744A

;; SPRDEF: moves the cursor to the top-left cell (the HOME key).
DOHOME = $7452

;; SPRDEF main loop: shows the cursor, waits for a key and dispatches it. CTRL and Commodore color keys set the sprite
;; color; the keys in CMDSTR run commands; anything else is ignored.
DFLOOP = $745A

DFLOOP_GET_KEY = $745D

;; SPRDEF: searches COLNUM for a color key.
DLOOP1 = $7469

DLOOP1_NEXT = $747B

DLOOP1_COMMAND_LOOP = $7480

DLOOP1_DISPATCH = $748A

;; SPRDEF keys 1-4: sets the pixel (pair) under the cursor to background, multicolor 1, sprite color or multicolor 2
;; (in hi-res mode 1 clears and 2-4 set), then advances the cursor unless auto-advance is off.
;; In: Y = key index 0-3
DEF040 = $7497

;; SPRDEF: sets or clears a single hi-res pixel.
DEF044 = $74E0

;; SPRDEF: stores the changed sprite byte and handles auto-advance.
DEF046 = $74EA

;; SPRDEF RUN/STOP: restores the sprite from SAVRAM and returns to the sprite-number prompt.
DEF050 = $74F4

DEF050_RESTORE = $74F6

;; SPRDEF SHIFT+RETURN: keeps the edited sprite, turns sprites off and returns to the sprite-number prompt.
DEF060 = $74FE

;; SPRDEF M key: toggles multicolor mode for the sprite and redraws it.
DEF070 = $7506

;; SPRDEF Y key: toggles the sprite's Y expansion.
DEF080 = $751C

;; SPRDEF X key: toggles the sprite's X expansion.
DEF090 = $751F

;; SPRDEF CLR key: erases the sprite and the grid and homes the cursor.
DEF100 = $7530

;; SPRDEF: loop that zeroes the sprite's 64 bytes.
DEF102 = $7534

;; SPRDEF cursor right (two cells in multicolor mode); past the right edge moves to the next row.
DEF110 = $753F

;; SPRDEF cursor left; past the left edge wraps to the end of the row above.
DEF120 = $7542

DEF120_ADD = $754A

DEF120_WRAP_LEFT = $7559

DEF120_SET_COLUMN = $7561

;; SPRDEF cursor up.
DEF140 = $7564

;; SPRDEF cursor down.
DEF130 = $7567

;; SPRDEF A key: toggles auto-advance (on when SPRDEF starts).
DEF150 = $7576

;; SPRDEF: back to the key loop.
DEF155 = $757E

;; SPRDEF RETURN: moves the cursor to the start of the next row.
DEF160 = $7581

;; SPRDEF C key: asks COPY FROM?, copies sprite 1-8 over the one being edited and redraws it; RETURN cancels. Then
;; wipes the prompt by zeroing $3E00-$3EFF of the bitmap (the first 32 columns of the bottom text row).
DEF_COPY = $7588

DEF_COPY_PROMPT = $758C

DEF_COPY_PROMPT_DONE = $7597

DEF_COPY_GET_KEY = $759A

DEF_COPY_SET_POINTER = $75B4

DEF_COPY_LOOP = $75B8

DEF_COPY_ERASE_PROMPT = $75C2

DEF_COPY_ERASE_LOOP = $75C5

;; SPRDEF: draws the 63 bytes at FORPNT into the 24 x 21 grid, one cell per pixel (two per pixel pair in multicolor
;; mode). On exit: Carry set.
SHOW_SPRITE = $75D1

SHOW_SPRITE_ROW = $75D6

SHOW_SPRITE_BYTE = $75DE

SHOW_SPRITE_PIXEL = $75EE

SHOW_SPRITE_PLOT = $75F6

;; SPRDEF: returns the video-matrix byte (same color in both nybbles) for a pixel value: in multicolor mode 0
;; background, 1 multicolor 1, 2 sprite color, 3 multicolor 2; in hi-res mode 0 gives the background and 1-3 the
;; sprite color.
;; In: A = pixel value in bits 0-1
;; Out: A = color byte
;; Keeps: X, Y
COLBYT = $7610

COLBYT_BACKGROUND = $7625

COLBYT_SPRITE_COLOR = $762A

;; Copies the low nybble of A into the high nybble.
;; In: A = color
;; Out: A = color in both nybbles, VTEMP1 = color
;; Keeps: X, Y
COLBYT_1 = $7634

;; SPRDEF: stores a color byte at (GRAPNT),Y, and at the next cell too in multicolor mode, advancing Y past it.
;; In: A = color byte, Y = column
SETCOL = $763F

SETCOL_DONE = $7649

;; SPRDEF: shows or hides the cursor by inverting bit 7 of the cell (two cells in multicolor mode) at ROWCNT, COLCNT.
TOGCUR = $764A

;; SPRDEF: inverts bit 7 of the video-matrix byte at (GRAPNT),Y and advances Y.
MAKCR1 = $765B

;; SPRDEF prompt text COPY FROM?, zero-terminated.
COPY_LINE = $7663

;; SPRDEF prompt text SPRITE NUMBER?, zero-terminated.
STLINE = $766E

;; SPRDEF command keys, matched with DEFJMP: 1-4, RUN/STOP, SHIFT+RETURN, X, Y, M, cursor left, right, up, down, CLR,
;; HOME, A, RETURN, C.
CMDSTR = $767F

;; End of CMDSTR, used for its length.
CMDEND = $7691

;; SPRDEF command addresses minus 1, high byte first, pushed for an RTS dispatch; one per CMDSTR key.
DEFJMP = $7691

;; The 16 color-key codes (CTRL 1-8, Commodore 1-8) in color order; the matching index is the new sprite color.
COLNUM = $76B5

;; End of COLNUM, used for its length.
COLEND = $76C5

;; SPRDEF: points GRAPNT at row X of the bitmap video matrix at $1C00.
;; In: X = text row
;; Keeps: X, Y
GETVM = $76C5

;; SPRDEF: fills the 24 x 21 grid area with the background color.
DEF_CLEAR = $76D4

DEF_CLEAR_ROW = $76DC

DEF_CLEAR_COLUMN = $76E3

;; Implements SPRSAV source, destination, where each side is a sprite number 1-8 or a string (the destination string
;; must be a variable). A sprite source is first turned into a 67-byte string: the 63 data bytes followed by an
;; SSHAPE-style size header (23, 0, 20, 0) so GSHAPE can draw it. A string source is copied into the sprite, at most
;; 63 bytes, from bank 1; a string destination gets the string through INPCOM.
SPRSAV = $76EC

SPRSAV_COPY_SPRITE = $76F7

SPRSAV_SOURCE_READY = $7720

SPRSAV_TO_SPRITE = $774B

SPRSAV_DONE = $775F

;; SPRSAV with a string destination: rereads the variable name and assigns the source string to it.
SAVS50 = $7760

;; Evaluates one SPRSAV argument.
;; Out: carry clear = sprite (A = low, Y = high byte of its 64-byte data block at SPRITE_BASE), carry set = string (as
;; DESC_FREE)
SAVINP = $777C

SAVINP_SPRITE = $7794

SAVINP_ERROR = $7796

;; Releases the temporary string descriptor at FACMO and returns the string it describes.
;; Out: X = length, A = address low byte, Y = address high byte, carry set
DESC_FREE = $7799

;; Implements FAST: blanks the 40-column (VIC) screen and switches the processor to 2 MHz.
FAST = $77B3

;; Implements SLOW: switches the processor back to 1 MHz and unblanks the VIC screen.
SLOW = $77C4

;; Evaluates the expression at TXTPTR with FRMEVL and then insists that the result is numeric, giving ?TYPE MISMATCH
;; ERROR for a string.
;; Out: FAC1 = value, VALTYP = 0, TXTPTR at the terminator
FRMNUM = $77D7

;; Gives ?TYPE MISMATCH ERROR unless the last value evaluated (VALTYP) is numeric.
;; In: VALTYP
;; Out: carry = clear
CHKNUM = $77DA

;; Gives ?TYPE MISMATCH ERROR unless the last value evaluated (VALTYP) is a string.
;; In: VALTYP
;; Out: carry = set
CHKSTR = $77DD

;; Common type check: carry says which type is wanted and VALTYP says which type was produced; a mismatch ends in
;; ?TYPE MISMATCH ERROR, otherwise it simply returns.
;; In: carry = set to require a string, clear to require a number, VALTYP
;; Out: carry = unchanged
CHKVAL = $77DE

CHKOK = $77E4

DOCSTR = $77E5

;; Reports ?TYPE MISMATCH ERROR. Also jumped to directly by statements that find the wrong type.
CHKERR = $77E7

;; Reports ?FORMULA TOO COMPLEX ERROR; LPOPER branches here when recursion has left too little system stack.
STERR = $77EA

;; The expression evaluator. Backs TXTPTR up one byte, pushes a dummy precedence of 0 and parses terms (through EVAL)
;; and binary and relational operators, using the precedence and dispatch addresses in OPTAB, until a character that
;; is not an operator ends the expression. Pending operators wait on the stack as their routine's address, the left
;; operand (sign and rounded FAC1) and the precedence/relation mask. Handles both numbers and strings.
;; In: TXTPTR = address of the first character of the expression
;; Out: FAC1 = numeric result, or FACMO/FACMO+1 = pointer to a string descriptor, VALTYP = $FF for a string or 0 for a
;; number, TXTPTR at the terminating character, A = FACEXP (not the terminator)
FRMEVL = $77EF

FRMEVL_DEC_TXTPTR_LO = $77F5

;; Pushes a relation mask and an operator precedence, checks that at least 44 bytes of system stack remain (else
;; ?FORMULA TOO COMPLEX ERROR), evaluates the next term with EVAL and then scans for operators. Relational characters
;; (greater, equal, less) are collected as the values 1, 2 and 4 (bits 0-2) of OPMASK; a repeated one is a syntax
;; error.
;; In: A = relation mask (not pushed when entered from FRMEVL), X = precedence of the pending operator
LPOPER = $77FA

;; Re-enters the operator scan after an operand has been produced, by re-reading the current character. String
;; concatenation (CAT) jumps here after joining two strings so that the rest of the expression is evaluated.
TSTOP = $7809

LOPREL = $780C

ENDREL = $7828

QPREC = $7841

DOPREC = $784A

;; Pushes the operator at OPTAB offset Y together with FAC1 (through DOPRE1), then pops precedences and applies
;; pending operators whose precedence is not lower. Used for binary operators and, from GONPRC, for unary minus and
;; NOT. On entry: Y = offset of the operator's OPTAB entry, stack = previous precedence.
NEGPRC = $784B

FINREL = $7858

FINRE2 = $7862

QPREC1 = $786A

;; Pushes the address (minus one) of the routine for the operator at OPTAB offset Y, saves FAC1 on the stack with
;; PUSHF1 and goes on to evaluate the right-hand operand through LPOPER. When that operand is complete, the final RTS
;; of the operator loop lands in the operator routine.
;; In: Y = OPTAB offset of the operator
DOPRE1 = $7871

SNERR5 = $7881

;; Pushes FAC1 on the stack below the caller's return address: it takes its own return address off the stack, pushes
;; FACSGN, rounds FAC1 and pushes FACLO, FACMO, FACMOH, FACHO and FACEXP, then jumps back to the caller.
;; In: Y = OPTAB offset (its precedence byte is loaded into X), FAC1
PUSHF1 = $7884

QOP = $78AC

QOPGO = $78AF

QCHNUM = $78B1

UNPSTK = $78B8

PULSTK = $78BA

QOPRTS = $78D4

;; Evaluates one term (a constant, variable, string literal, function call, unary operator or parenthesised
;; expression) by jumping through the IEVAL vector, normally to NEVAL.
;; Out: FAC1 = value or FACMO/FACMO+1 = string descriptor pointer, VALTYP
EVAL = $78D7

;; Default handler of the IEVAL vector. Reads the next character and dispatches: a digit or '.' goes to FIN (text
;; bank), a letter to IS_VARIABLE, the pi token loads PIVAL, unary minus and NOT go through the operator code, a
;; leading '+' is skipped, a quote makes a string literal, FN calls FNDOER, function tokens go to ISFUN and anything
;; else must be a parenthesised expression. On exit: FAC1 or string descriptor pointer in FACMO/FACMO+1, VALTYP.
NEVAL = $78DA

EVAL0 = $78DE

EVAL1 = $78E3

EVAL2 = $78E8

;; The constant pi as a five-byte packed float ($82 $49 $0F $DA $A1), loaded by the pi token.
PIVAL = $78FE

QDOT = $7903

;; Makes a string descriptor for a quoted literal in program text, then moves TXTPTR past it. Called from EVAL and
;; INPUT with TXTPTR on the opening quote.
;; In: TXTPTR = address of the opening quote, carry = set (adds one to skip the quote)
;; Out: FACMO/FACMO+1 = pointer to a temporary descriptor (through STRLIT), TXTPTR past the closing quote or at the
;; end of the line
STRTXT = $7913

STRTX2 = $791C

;; Sets TXTPTR to STRNG2, the end of the string just scanned by STRLIT or STRLT2.
;; In: STRNG2
;; Out: TXTPTR = STRNG2, X = its low byte, Y = its high byte
ST2TXT = $791F

EVAL3 = $7928

;; The NOT operator (dispatched from OPTAB): converts FAC1 to a signed 16-bit integer, complements both bytes and
;; floats the result back.
;; In: FAC1
;; Out: FAC1 = NOT of the value, VALTYP = 0
NOTOP = $7930

;; Converts a signed 16-bit integer to floating point in FAC1 (through STOINT and FLOATS). Also reached through the
;; BASIC jump table.
;; In: A = high byte, Y = low byte
;; Out: FAC1 = value, VALTYP = 0
GIVAYF = $793C

EVAL4 = $7942

;; Evaluates a parenthesised expression: requires '(', evaluates with FRMEVL, then requires ')'.
;; Out: FAC1 or string descriptor pointer, VALTYP, A = character after the ')', TXTPTR advanced past it
PARCHK = $7950

;; Requires ')' at TXTPTR and steps past it (SYNCHR), else ?SYNTAX ERROR.
;; Out: A = next character (from CHRGET)
CHKCLS = $7956

;; Requires '(' at TXTPTR and steps past it (SYNCHR), else ?SYNTAX ERROR.
;; Out: A = next character (from CHRGET)
CHKOPN = $7959

;; Requires ',' at TXTPTR and steps past it (SYNCHR), else ?SYNTAX ERROR.
;; Out: A = next character (from CHRGET)
CHKCOM = $795C

;; Compares the character at TXTPTR (read from the text bank) with A; if they differ it gives ?SYNTAX ERROR, otherwise
;; it advances with CHRGET.
;; In: A = required character, TXTPTR
;; Out: A = next character, carry = clear for a digit, zero = set at end of statement, Y = 0
SYNCHR = $795E

;; Reports ?SYNTAX ERROR.
SNERR = $796C

DOMIN = $7971

GONPRC = $7973

;; EVAL's handler for a name: finds the variable with PTRGET and loads its value. A string variable leaves its
;; descriptor pointer in FACMO; numbers are loaded into FAC1 (integers are floated). The reserved variables TI$, DS$,
;; TI, ST, DS, ER and EL are computed here instead: DS$ by its name alone, the others when PTRGET returned the pointer
;; to ZERO (an undefined name). On exit: FAC1 or FACMO/FACMO+1 = descriptor pointer, VALTYP.
IS_VARIABLE = $7978

;; The return point of IS_VARIABLE's PTRGET call; NOTFNS recognises EVAL as its caller by the return address on the
;; stack (NOTFNS_EVAL_RETURN = ISVRET-1). Saves the value pointer in FACMO and, for strings, builds TI$ (six digits
;; HHMMSS from the jiffy clock via FOUTIM and TIMSTR) when the name is TI$ and the pointer is ZERO.
;; In: A/Y = pointer from PTRGET, VARNAM, VALTYP
ISVRET = $797B

STRRTS_1 = $79B3

;; String-variable path for DS$: makes sure a disk status string exists (CHKDS), then copies it from bank 1 into a new
;; temporary string, measuring its length up to the terminating zero byte rather than trusting the descriptor.
;; Out: FACMO/FACMO+1 = pointer to the temporary descriptor (PUTNEW)
ISVDS = $79B4

ISVDS_COUNT_LEN = $79C1

ISVDS_COPY_CHAR = $79D2

ISVDS_PUSH_TEMP = $79E0

;; Makes sure the disk status string DS$ is present: if its length byte DSDESC is zero it jumps to ERRCHL to read the
;; drive's error channel.
;; In: DSDESC
CHKDS = $79E3

;; Numeric-variable path: an integer variable's two bytes (high, low) are read from bank 1 and floated with GIVAYF; a
;; floating one goes on to IS_FLOATING.
;; In: FACMO/FACMO+1 = pointer to the value, INTFLG
IS_NUMERIC = $79EA

;; Floating-variable path: if the pointer is not ZERO the five bytes are loaded with MOVFRM. Otherwise the name is
;; checked for TI (jiffy clock), ST (I/O status), DS (the number at the start of DS$), ER (last error number) and EL
;; (last error line); any other undefined name reads as 0.
;; In: FACMO/FACMO+1 = value pointer, X/Y = VARNAM
IS_FLOATING = $79FD

;; Reads the jiffy clock with the Kernal RDTIM call into the mantissa of FAC1 (FACMOH, FACMO, FACLO), with FACHO = 0.
;; Out: Y = 0
GETTIM = $7A1A

STRRTS = $7A27

;; Handles ST: reads the Kernal I/O status and floats it. In -02 this called READST ($FFB7) directly with BASIC's RAM
;; bank 1 configuration in context, so after RS-232 I/O ST was read wrongly and a zero was written to $0A14 of bank 1
;; (release note 3); -04 calls K_READST, which brings in the I/O and system bank first.
QSTATV = $7A28

QDSAV = $7A36

QERLIN = $7A60

QNUMER = $7A78

GOMOVF = $7A81

;; Loads FAC1 from a five-byte packed float in RAM bank 1 (exponent, sign/mantissa bytes), unpacking the sign into
;; FACSGN and clearing FACOV. Reached through the BASIC jump table (JMOVFRM).
;; In: A = address low, Y = address high
;; Out: FAC1 = value, INDEX1 = address
MOVFRM = $7A85

;; Reads a variable name at TXTPTR and finds it, creating it when needed. Only the first two characters count; '$'
;; marks a string (second name byte gets bit 7) and '%' an integer (both bytes get bit 7). A name followed by '(' goes
;; to IS_ARRAY; otherwise the scalar table from VARTAB to ARYTAB in bank 1 is searched in seven-byte steps and a new
;; entry is made by VAROK if necessary. On entry: TXTPTR at the first character of the name.
;; Out: A = low, Y = high of VARPNT (pointer to the value, two bytes past the name), VARNAM, VALTYP = $FF string or 0
;; numeric, INTFLG = $80 integer or 0, TXTPTR after the name; an undefined name looked up by EVAL or POINTER returns
;; A/Y = ZERO without creating anything
PTRGET = $7AAF

;; PTRGET entry with a caller-supplied DIMFLG; DIM passes the first letter of the name, whose bit 6 tells the array
;; code that it is dimensioning.
;; In: A = first character of the name (current character), X = DIMFLG value
PTRGT1 = $7AB4

;; PTRGET entry that keeps the current DIMFLG; used by FN definitions with SUBFLG set to forbid array and integer
;; names.
;; In: A = first character of the name (current character), SUBFLG
PTRGT2 = $7AB6

INTERR = $7AC0

PTRGT3 = $7AC3

ISSEC = $7AD3

EATEM = $7AD4

NOSEC = $7ADE

NOTSTR = $7AE8

TURNON = $7AF8

STRNAM = $7AFF

STRNAM_FIND_SCALAR = $7B0B

STXFND = $7B13

LOPFND = $7B15

LOPFN = $7B1F

LOPFN_NAME_MISMATCH = $7B31

NOTIT = $7B32

;; Tests whether A is an upper-case letter A-Z.
;; In: A = character
;; Out: carry = set for a letter, clear otherwise
;; Keeps: X, Y
ISLETC = $7B3C

ISLETC_DONE = $7B45

;; Reached when a scalar is not found. If PTRGET was called from EVAL (IS_VARIABLE) or from the POINTER function, it
;; returns a pointer to ZERO so that reading an undefined variable creates nothing. The caller is identified by
;; comparing only the high byte of the return address on the stack (page $79 for EVAL, page $83 for POINTER).
NOTFNS = $7B46

;; Returns the pointer to the shared zero constant ZERO in A (low) and Y (high).
LDZR = $7B52

QST001 = $7B57

QST004 = $7B61

QST002 = $7B6B

QST003 = $7B71

GOBADV = $7B79

;; Before a new scalar is created, rejects the reserved names TI, ST, ER, EL, DS and DS$ with ?SYNTAX ERROR; TI$ is
;; let through as the ZERO pointer, which the assignment code recognises.
NOTEVL = $7B7C

;; Creates a new scalar: moves the array table up seven bytes in bank 1 with BLTU, advances ARYTAB, adds 7 to the back
;; pointer of every string held in a string array (their descriptors moved), then stores the name and five zero bytes
;; in the gap.
VAROK = $7B90

NOTEVE = $7BA6

ARYVA2 = $7BBA

ARYVA3 = $7BBE

ARYVGO = $7BC8

ARYGET = $7BFE

GOGO = $7C08

DVARTS = $7C33

ARYDON = $7C40

ARYDON_ZERO_VALUE = $7C50

;; Sets VARPNT to the value of the variable entry at LOWTR (two bytes past the name).
;; In: LOWTR
;; Out: VARPNT, A = low, Y = high
FINPTR = $7C57

FINPTR_SET_VARPNT = $7C61

;; Block transfer upward in RAM bank 1: after checking room with REASON and setting STREND to A/Y, moves the bytes
;; from LOWTR up to HIGHTR-1 so that they end just below HIGHDS, copying from the top down.
;; In: LOWTR = start, HIGHTR = end + 1 of the block, HIGHDS = new end + 1, A/Y = new top of storage for REASON
;; Out: HIGHDS = new start - 256 (callers add one page back), STREND = A/Y
BLTU = $7C66

BLTU_ADJUST_DEST = $7C8A

BLTLP = $7C96

MOREN1 = $7C9B

DECBLT = $7CA3

;; Finds or creates an array element. Each subscript is evaluated with INTIDX and kept on the stack, the closing ')'
;; is checked, and the array table from ARYTAB to STREND in bank 1 is searched by name. A found array goes to GETDEF
;; (?REDIM'D ARRAY ERROR when dimensioning it again, ?BAD SUBSCRIPT ERROR when the number of subscripts differs); a
;; missing one is built at NOTFDD. On entry: VARNAM, VALTYP, INTFLG, DIMFLG from PTRGET, TXTPTR after the '('. On
;; exit: VARPNT and A/Y = address of the element, except under DIM.
IS_ARRAY = $7CAB

INDLOP = $7CB5

LOPFDA = $7CF8

LOPFDV = $7D04

NMARY1 = $7D15

;; Reports ?BAD SUBSCRIPT ERROR.
BSERR = $7D25

;; Reports ?ILLEGAL QUANTITY ERROR; used throughout BASIC.
FCERR = $7D28

ERRGO3 = $7D2A

GOTARY = $7D2D

;; Builds a new array at the end of the array table: name, total length, number of dimensions, and for each dimension
;; its size (the DIM bound plus one, or 11 by default) stored high byte first, then clears the elements (5 bytes each
;; for float, 2 for integer, 3 for string). Under DIM it returns; otherwise the element is located as for a found
;; array. Too large a size gives ?OUT OF MEMORY ERROR.
NOTFDD = $7D46

NOTFLT = $7D5C

STOMLT = $7D65

LOPPTA = $7D6E

NOTDIM = $7D7E

GREASE = $7DA1

ZERITA = $7DB0

DECCUR = $7DB5

;; Computes the address of an element: each subscript on the stack is checked against its dimension (?BAD SUBSCRIPT
;; ERROR if too large) and folded into a row-major index with UMULT, which is then multiplied by the element size and
;; added to ARYPNT.
;; In: LOWTR = array header, Y = offset of the dimension count, ARYPNT = first element, subscripts on the stack
;; Out: VARPNT and A = low, Y = high of the element address
GETDEF = $7DD2

INLPNM = $7DDB

BSERR7 = $7DFA

OMERR1 = $7DFD

INLPN2 = $7E00

INLPN1 = $7E01

ADDIND = $7E12

NOTFL1 = $7E23

NOTFL1_SET_ELEM_SIZE = $7E29

DIMRTS = $7E3D

;; Unsigned 16-bit multiply for array sizes: CURTOL times the dimension size stored in the array header at (LOWTR),Y
;; (low byte) and Y-1 (high byte). Overflow gives ?OUT OF MEMORY ERROR.
;; In: Y = header offset of the size's low byte, CURTOL
;; Out: X = product low, A = Y = product high, INDEX = Y on entry, CURTOL = 0
UMULT = $7E3E

;; Second entry of UMULT with the multiplier already in place.
;; In: A = multiplier high byte, ADDEND = multiplier low byte, CURTOL = multiplicand
;; Out: X = product low, A = Y = product high
UMULTD = $7E49

UMULTC = $7E53

UMLCNT = $7E6C

;; Sets ARYPNT to the first element of the array at LOWTR: LOWTR + 5 + 2 * COUNT (number of dimensions).
;; In: LOWTR, COUNT
;; Out: ARYPNT, A = low, Y = high
FMAPTR = $7E71

FMAPTR_SET_ARYPNT = $7E7D

;; -04 patch for CHAR on the 80-column screen: brings the I/O block in before the Kernal PLOT call. -02 called
;; K_JPLOT, which only switched to the RAM 0 configuration, so the VDC cursor writes landed in RAM at $D600-$D601 of
;; bank 0 (release note 4).
;; In: X = row, Y = column, carry = clear
CHAR_PATCH = $7E82

;; -04 patch for CHAR: prints a character through the Editor's PRINT routine with the I/O block in context. -02 called
;; _PRINT directly for the reverse-on and reverse-off codes (release note 4).
;; In: A = character
K_PRINT = $7E88

;; -04 patch for RENUMBER: runs pass 2 (P2CODE, the trial run that checks for room) and then re-reads the current text
;; character with CHRGOT, so the comma test that follows sees the program text. In -02 A was left holding whatever
;; P2CODE last loaded, which the release notes describe only as a flawed pass 2 (note 5).
;; Out: A = current character (CHRGOT)
P2CODE_PATCH = $7E8E

;; -04 patch for DELETE's move-down loop: advances the destination pointer INDEX2 and compares it with the new
;; TEXT_TOP. -02 copied whole pages until the destination page passed TEXT_TOP's, overrunning the end of text and
;; possibly reaching the MMU registers near the top of memory (release note 6).
;; In: INDEX2 = destination
;; Out: carry = set when the move is done, clear to continue
DELETE_PATCH = $7E94

DELETE_PATCH_CHECK_TOP = $7E9A

;; -04 patch for PLAY: fetches the SID frequency for note X. On NTSC it returns the SCALEH byte (the caller has
;; already stored the SCALEL byte in PITCH); on PAL (bit 7 of the Kernal's PAL_NTSC flag) it stores the low byte from
;; SCALELP in PITCH and returns the high byte from SCALEHP. -02 used the NTSC table only, with less exact values
;; (release note 7).
;; In: X = note number 0-11
;; Out: A = frequency high byte, PITCH = low byte
PLAY_PAL = $7EA6

PLAY_PAL_USE_PAL_TABLE = $7EAF

;; Low bytes of the PAL SID frequencies of the twelve notes C to B of PLAY's top octave (-04 only).
SCALELP = $7EB9

;; High bytes of the PAL SID frequencies of the twelve notes C to B of PLAY's top octave (-04 only).
SCALEHP = $7EC5

;; -04 patch for the error handler when TRAP takes an error: disables further traps (TRAPNO+1 = $FF) and discards
;; pending string temporaries by resetting TEMPPT to TEMPST. -02 only stored TRAPNO+1, so temporaries could pile up
;; over trapped errors (release note 8).
;; In: X = $FF
;; Out: X = TEMPST
ERROR_PATCH = $7ED1

;; FRE(n) function. FRE(0) returns the free bytes of bank 0 between the end of program text (TEXT_TOP) and MAX_MEM_0;
;; FRE(1) runs garbage collection and returns the free bytes of bank 1 between STREND and FRETOP. Any other argument
;; gives ILLEGAL QUANTITY.
;; In: FAC1 = argument
;; Out: FAC1 = free byte count (unsigned)
FRE = $8000

;; FRE(0) path. If the subtraction borrows (TEXT_TOP above MAX_MEM_0, which should never happen) it falls into the
;; hidden credits printer below instead of returning; with normal memory pointers it goes straight to
;; FRE_FLOAT_RESULT.
FRE_BANK0 = $800C

;; Inner loop of the hidden designers' credits printer, whose real entry is $8020 (the STA ARISGN eight bytes before
;; this label), reached by SYS 32800,123,45,6. With those register values it XOR-decodes ENCODED_MESSAGE (each byte
;; XORed with A=123 and a counter starting at Y-5=1, starting from $AE37+X=$AE64) and prints each character with BSOUT
;; ($FFD2) until a byte decodes to 0. The text is a clear screen, then "Brought to you by..." followed by the software
;; and hardware designers' names and "Link arms, don't make them." Other register values print garbage.
;; In: X = start offset from $AE37, ARISGN = XOR key, FACOV = running counter
FRE_CREDITS_LOOP = $8028

;; FRE(1) path: forces a garbage collection, then computes FRETOP - STREND.
FRE_BANK1 = $803A

FRE_FLOAT_RESULT = $8047

;; VAL(string) function: converts the string's text to a number. An empty string returns 0.
;; In: FAC1 = string descriptor
;; Out: FAC1 = value
VAL = $804A

;; Body of VAL, also reached through the JVAL_1 jump-table entry. It temporarily replaces the byte after the string
;; (in bank 1) with 0 so the number parser stops there, runs FIN on the text with the bank-1 flag, and then puts the
;; original byte back.
;; In: A = string length (nonzero), INDEX1 = string address in bank 1
;; Out: FAC1 = value
VAL_1 = $8052

;; Shared RTS; also the exit of the credits printer in FRE when a byte decodes to 0.
VAL_2 = $8075

;; DEC(string) function: converts a hex string of 1 to 4 digits (0-9, A-F, spaces ignored) to an unsigned number
;; 0-65535. A fifth digit or any other character gives ILLEGAL QUANTITY; an empty or all-space string gives 0.
;; In: FAC1 = string descriptor
;; Out: FAC1 = value
;; Also: DEC (M128)
DCML = $8076

;; Loop head of DEC: fetch the next string character, skipping spaces, until the whole length is used.
DEC010 = $8083

;; Converts the digit character to 0-15 and shifts it into the 16-bit result in STRNG2.
DEC030 = $80A9

;; Shifts one bit of the new digit into STRNG2/STRNG2+1 (four passes per digit).
DEC040 = $80B1

;; End of DEC: floats the 16-bit result.
DEC050 = $80BB

;; ILLEGAL QUANTITY exit for DEC.
DECBAD = $80C2

;; PEEK(address) function: reads one byte from the bank selected by the BANK statement (CURRENT_BANK) using the
;; kernal's fetch routine. POKER (also LINNUM) is saved and restored because a statement may be using it.
;; In: FAC1 = address 0-65535
;; Out: FAC1 = byte value
PEEK = $80C5

;; POKE address,value statement: writes the byte into the bank in CURRENT_BANK using the kernal's stash routine. On
;; entry: TXTPTR at the arguments.
POKE = $80E5

;; ERR$(n) function: returns the text of BASIC error message n (1 to ERRLST, 41). It counts the message's printable
;; characters, allocates a string, then copies them with the end-of-message bit stripped. Out-of-range n gives ILLEGAL
;; QUANTITY.
;; In: FAC1 = n
;; Out: FAC1 = string descriptor (returns past the caller's numeric type check)
ERRD = $80F6

ERRD_COUNT_CHAR = $8106

ERRD_COUNT_NEXT = $8107

ERRD_ALLOCATE = $8112

ERRD_COPY_CHAR = $811D

;; ILLEGAL QUANTITY exit for ERR$.
ERRERR = $8136

;; Exchanges X and Y, leaving A and the stack untouched. ERR$ uses it to switch between its source and destination
;; indexes; sprite code elsewhere calls it too.
;; In: X, Y
;; Out: X = old Y, Y = old X
;; Keeps: A
SWAPXY = $8139

;; HEX$(n) function: returns a 4-character uppercase hex string for n in 0-65535. POKER is saved and restored.
;; In: FAC1 = n
;; Out: FAC1 = string descriptor (returns past the caller's numeric type check)
HEXD = $8142

;; Stores a byte as two hex digit characters into the new string at (DSCTMP+1),Y, high nibble first.
;; In: A = byte, Y = index into the string
;; Out: Y = Y + 2
HEXIT = $816B

;; Stores the low nibble of A as one hex digit character at (DSCTMP+1),Y and advances Y.
;; In: A = value (low nibble used), Y = index
;; Out: Y = Y + 1
DOHEX = $8174

DOHEX_ADD_ZERO = $817C

;; RGR(x) function: returns the current GRAPHIC mode 0-9 (the argument is ignored).
;; Out: FAC1 = mode
RGR = $8182

;; Converts the packed graphic mode bits in _GRAPHM back to the GRAPHIC statement's mode number, adding 5 when the
;; 80-column screen is active. Also used by the graphics code.
;; Out: A = mode 0-9
UNPACK_GRAPHM = $818C

UNPACK_GRAPHM_DONE = $819A

;; RCLR(n) function: returns a color source as a color number 1-16. n = 0 VIC background, 1 graphic foreground, 2
;; multicolor 1, 3 multicolor 2, 4 VIC border, 5 text color of the current screen, 6 the 8563 background (register
;; 26). 80-column values are translated from 8563 RGBI codes through _8563_UNADJUST. Other n give ILLEGAL QUANTITY.
;; In: FAC1 = n
;; Out: FAC1 = color 1-16
RCLR = $819B

RCLR_VIC_BACKGROUND = $81B9

RCLR_FOREGROUND = $81C1

RCLR_MULTICOLOR_1 = $81C6

RCLR_MULTICOLOR_2 = $81CB

RCLR_VIC_BORDER = $81D0

RCLR_TEXT_COLOR = $81D6

RCLR_8563_BACKGROUND = $81DE

RCLR_UNADJUST_8563 = $81E6

RCLR_FLOAT_COLOR = $81EC

;; Table translating an 8563 RGBI color code (0-15) to the matching VIC color number (0-15), so 80-column colors
;; report the same numbers as 40-column ones.
_8563_UNADJUST = $81F3

;; JOY(n) function for joystick 1 or 2: returns 0 (centered) or a direction 1-8 (1 = up, counting clockwise), plus 128
;; when the fire button is pressed. Joystick 1 is read from the CIA 1 port B register and joystick 2 from port A, with
;; interrupts off and the keyboard lines set high while reading. A reading with opposite directions both active (low
;; nibble below 5) indexes the bytes before JOYTAB and returns a meaningless value.
;; In: FAC1 = n
;; Out: FAC1 = value
JOY = $8203

JOY_READ_PORT = $821D

JOY_FLOAT_RESULT = $823C

JOY_ERROR = $823F

;; Table mapping the joystick's 4 direction bits (values 5-15) to JOY's direction numbers 0-8.
JOYTAB = $8242

;; POT(n) function: reads a paddle through SID. n = 1/2 are the X/Y paddles on control port 1, 3/4 those on port 2.
;; Selects the paddle pair through CIA 1 port A, waits for SID to sample, then adds 256 when that paddle's fire button
;; is pressed. Other n give ILLEGAL QUANTITY.
;; In: FAC1 = n
;; Out: FAC1 = value 0-255, or 256-511 with the button pressed
POT = $824D

POT_SELECT_PORT = $8264

POT_SELECT_PADDLES = $8269

POT_SETTLE_DELAY = $8277

POT_READ_SID = $827A

POT_BUTTON_MASK = $828D

POT_TEST_BUTTON = $8293

POT_RESTORE_KEYBOARD = $829F

;; ILLEGAL QUANTITY exit shared by POT and PEN.
POT_ERROR = $82AB

;; PEN(n) function for the light pen. n = 0/1 return the VIC pen X/Y position from the copy the IRQ handler latched (X
;; is doubled to 0-511), then clear it so a later read returns 0 until the pen triggers again; n = 2/3 return the 8563
;; pen column/row (registers 17/16); n = 4 returns 1 if the 8563 status shows a pen trigger, else 0. Positions are not
;; scaled. Other n give ILLEGAL QUANTITY.
;; In: FAC1 = n
;; Out: FAC1 = value
PEN = $82AE

PEN_FLOAT_VIC = $82D0

PEN_8563 = $82D6

PEN_READ_8563_REG = $82E4

PEN_8563_TRIGGER = $82ED

PEN_FLOAT_TRIGGER = $82F7

;; POINTER(variable) function: returns the address in bank 1 of the variable's value (for a string, its descriptor). A
;; variable that does not exist is not created; the result is 0. PTRGET recognizes this caller by the return address
;; POINTER_RET and hands back the dummy pointer to ZERO. A name not starting with a letter gives SYNTAX ERROR.
;; Out: FAC1 = address or 0
POINTER = $82FA

POINTER_FLOAT_ADDRESS = $8318

;; SYNTAX ERROR exit for POINTER.
POINTER_ERR = $831B

;; RSPRITE(sprite,n) function, sprite 1-8. n = 0 enabled, 1 color (1-16), 2 background priority bit, 3 X expansion, 4
;; Y expansion, 5 multicolor; all but n = 1 return 0 or 1, read from the VIC register named in RSPMOD. In -02
;; (REVISION = 2) the range check accepted sprite numbers 1-16, reading registers and masks beyond sprite 8 (release
;; note 13).
;; Out: FAC1 = value
RSPRITE = $831E

RSPRITE_FLOAT_RESULT = $8354

RSPRITE_ERROR = $8358

;; Table of VIC register offsets RSPRITE reads for argument 0-5 (enable, color, priority, X expand, Y expand,
;; multicolor); the color entry is unused because n = 1 is handled separately.
RSPMOD = $835B

;; RSPCOLOR(n) function: returns sprite multicolor register 1 or 2 as a color 1-16; other n give ILLEGAL QUANTITY.
;; In: FAC1 = n
;; Out: FAC1 = color
RSPCOLOR = $8361

RSPCOLOR_ERROR = $8379

;; BUMP(n) function: returns the sprite collision bits gathered by the IRQ handler, n = 1 sprite-sprite, n = 2
;; sprite-background, and clears them so the next call reports only new collisions.
;; In: FAC1 = n
;; Out: FAC1 = bit mask 0-255
BUMP = $837C

BUMP_ERROR = $8394

;; RSPPOS(sprite,n) function, sprite 1-8: n = 0 X position (0-511, including the MSB bit), 1 Y position, 2 the MOVSPR
;; speed. Positions come from the VIC_SAVE copy and are not scaled. In -02 (REVISION = 2) sprite numbers 1-16 were
;; accepted (release note 13).
;; Out: FAC1 = value
RSPPOS = $8397

RSPPOS_POSITION = $83BD

RSPPOS_PUSH_X_MSB = $83C8

RSPPOS_READ_LOW = $83D5

RSPPOS_ERROR = $83DE

;; XOR(a,b) function: exclusive OR of two unsigned 16-bit values (0-65535 each). POKER is saved and restored.
;; In: FAC1 = first argument, TXTPTR at the comma
;; Out: FAC1 = result 0-65535
XOR = $83E1

;; RWINDOW(n) function: n = 0 returns the window's bottom row minus its top row, n = 1 its right column minus its left
;; column (so a full 40-column screen gives 24 and 39, one less than the line and column counts the manual describes),
;; n = 2 returns 40 or 80 for the active screen. Other n give ILLEGAL QUANTITY.
;; In: FAC1 = n
;; Out: FAC1 = value
RWINDOW = $8407

RWINDOW_WIDTH = $841E

RWINDOW_SCREEN_WIDTH = $8425

RWINDOW_FLOAT_RESULT = $842D

RWINDOW_ERROR = $8431

;; RND(x) function. x < 0 reseeds the generator from x itself, x > 0 returns the next pseudo-random number from the
;; seed in RNDX, and x = 0 builds the number from the CIA 1 timer A and B counters. The result is between 0 and 1 and
;; becomes the new seed.
;; In: FAC1 = x
;; Out: FAC1 = random number, RNDX = same value
RND = $8434

;; RND after the sign test; also reached through the JRND_0 jump-table entry. On entry: A and flags = sign of FAC1 as
;; returned by SIGN.
RND_0 = $8437

;; RND with a positive argument: loads the last seed and computes seed * RMULC + RADDC.
QSETNR = $8455

;; Scrambles FAC1 by swapping its first and last mantissa bytes and its two middle ones (used directly for a negative
;; argument).
RND1 = $846A

;; Common end of RND: makes FAC1 positive with exponent $80 (the old exponent is shifted in as the rounding byte),
;; normalizes it and stores it into RNDX.
STRNEX = $847A

;; RND multiplier constant, 11879546 in 5-byte floating point.
RMULC = $8490

;; RND addend constant, about 3.9276777E-8 in 5-byte floating point.
RADDC = $8495

;; Floating point -32768, the one value at or beyond 32768 in magnitude that AYINT accepts.
N32768 = $849A

;; Converts FAC1 to a signed 16-bit integer (-32768 to 32767, else ILLEGAL QUANTITY). Its address is installed in the
;; ADRAY1 vector for machine-language use.
;; In: FAC1
;; Out: A = high byte, Y = low byte
FLPINT = $849F

;; Advances TXTPTR, evaluates an expression and converts it to a non-negative integer; used for array subscripts.
;; Out: FACMO/FACLO = integer (high/low)
INTIDX = $84A7

;; Converts FAC1 to an integer 0-32767; a negative or string value gives an error (ILLEGAL QUANTITY or TYPE MISMATCH).
;; In: FAC1
;; Out: FACMO/FACLO = integer (high/low)
POSINT = $84AD

;; Converts FAC1 to a signed 16-bit integer, giving ILLEGAL QUANTITY outside -32768 to 32767. Also reached through the
;; JAYINT jump-table entry.
;; In: FAC1
;; Out: FACMO/FACLO = integer (high/low)
AYINT = $84B4

;; Error test shared by POSINT and AYINT: zero continues to QINT, otherwise ILLEGAL QUANTITY.
NONONO = $84C1

;; Tail jump to QINT.
QINTGO = $84C6

;; Floats an unsigned 16-bit integer into FAC1. Most numeric functions in this chunk return through it or SNGFLT.
;; In: A = high byte, Y = low byte
;; Out: FAC1 = value 0-65535
NOSFLT = $84C9

;; POS(x) function: returns the cursor column inside the current window, read with the kernal PLOT call; the argument
;; is ignored.
;; Out: FAC1 = column
POS = $84D0

;; Floats an unsigned byte into FAC1.
;; In: Y = value 0-255
;; Out: FAC1 = value
SNGFLT = $84D4

;; Checks that a program is running; in direct mode gives ILLEGAL DIRECT. Used by DEF, GET, INPUT, TRAP and RESUME.
;; In: RUNMOD
ERRDIR = $84D9

;; Gives UNDEF'D FUNCTION (FN called before its DEF).
ERRGUF = $84E0

;; Places a 16-bit integer in the FAC1 mantissa and marks the value numeric, as the first step of floating it.
;; In: A = high byte, Y = low byte
;; Out: X = $90 (exponent for FLOATC)
STOINT = $84E5

;; Shared RTS.
STORTS = $84EF

;; Checks that BASIC is in direct mode; inside a running program it gives the direct-mode-only error (ERROID). Used by
;; AUTO, RENUMBER and DELETE.
;; In: RUNMOD
ERRIND = $84F0

ERRIND_IN_PROGRAM = $84F5

;; DEF FNname(variable)=expression statement (program mode only). It finds or creates the function's entry and stores
;; five bytes in it: the text pointer to the formula, the pointer to the argument variable and the first formula
;; character; then it skips the rest of the statement like DATA. Only numeric functions with one numeric argument are
;; possible. On entry: TXTPTR at the FN token.
DEF = $84FA

;; Checks for the FN token and finds or creates the function's entry (a variable whose name has the high bit set)
;; through PTRGT2. A string function name gives TYPE MISMATCH.
;; Out: DEFPNT = address of the entry's value
GETFNM = $8528

;; Evaluates FNname(argument) inside an expression. It saves the argument variable's current value on the stack,
;; stores the argument in it, evaluates the stored formula with TXTPTR pointed at it, then restores TXTPTR and the
;; variable. A function that was never defined gives UNDEF'D FUNCTION; extra text after the formula gives SYNTAX
;; ERROR.
;; Out: FAC1 = result
;; Also: FN (M128)
FNDOER = $853B

;; Loop in FNDOER that pushes the argument variable's five value bytes from bank 1.
DEFSTF = $8561

FNDOER_RESTORE_TXTPTR = $859A

;; Pops five bytes from the stack and stores them at (DEFPNT) in bank 1: DEF uses it to store the definition, FNDOER
;; to restore the argument variable. On entry: DEFPNT = destination, stack = five bytes.
DEFFIN = $85A0

DEFFIN_STORE_BYTE = $85A5

;; STR$(n) function: formats the number as PRINT would (into the buffer at LOFBUF) and makes a string of it.
;; In: FAC1 = n
;; Out: FAC1 = string descriptor (returns past the caller's numeric type check)
STRD = $85AE

;; Makes a temporary string from the number text in the buffer at LOFBUF; used by STR$ and by TI$.
;; Out: FAC1 = string descriptor
TIMSTR = $85B8

;; CHR$(n) function: returns a one-character string with code n (0-255).
;; In: FAC1 = n
;; Out: FAC1 = string descriptor (returns past the caller's numeric type check)
CHRD = $85BF

;; Common exit of the string functions: drops the function dispatcher's return address, so the numeric type check
;; after the call is skipped, and makes the temporary descriptor from DSCTMP via PUTNEW.
CHRD1 = $85D1

;; LEFT$(string,n) function: the first n characters, or the whole string when n is at least its length.
;; Out: FAC1 = string descriptor
LEFTD = $85D6

;; Common part of LEFT$, RIGHT$ and MID$: with carry set it takes the whole source string, otherwise X characters
;; starting at offset A. It allocates the new string, frees the source, copies the characters and makes a temporary
;; descriptor.
;; In: carry, A = offset, X = length, DSCPNT = source descriptor
RLEFT = $85E3

RLEFT_PUSH_OFFSET = $85EA

;; Entry of RLEFT with the offset on the stack and the length in X.
RLEFT2 = $85EB

;; Entry of RLEFT with the offset on the stack and the length in A.
RLEFT3 = $85EC

RLEFT3_COPY = $8603

;; RIGHT$(string,n) function: the last n characters, or the whole string when n is at least its length.
;; Out: FAC1 = string descriptor
RIGHTD = $860A

;; MID$(string,start[,length]) function: up to length characters (default 255) from position start; a start beyond the
;; end gives an empty string and start 0 gives ILLEGAL QUANTITY.
;; Out: FAC1 = string descriptor
MIDD = $861C

MIDD_GOT_LENGTH = $862D

;; Parameter setup for LEFT$, RIGHT$ and MID$: checks the closing parenthesis, takes the string descriptor and byte
;; argument that the dispatcher pushed, and drops the dispatcher's return address so the function returns straight to
;; the expression evaluator.
;; Out: DSCPNT = string descriptor address, A = X = byte argument, Y = 0, zero = set when the argument is 0
PREAM = $864D

;; LEN(string) function.
;; In: FAC1 = string descriptor
;; Out: FAC1 = length
LEN = $8668

;; Frees the string in FAC1 and marks the result numeric.
;; In: FAC1 = string descriptor
;; Out: A = Y = length, zero = set for an empty string, INDEX = string address
LEN1 = $866E

;; ASC(string) function: code of the first character; an empty string returns 0 rather than an error.
;; In: FAC1 = string descriptor
;; Out: FAC1 = value
ASC = $8677

ASC_FLOAT_RESULT = $8682

;; ILLEGAL QUANTITY exit for MID$.
GOFUC = $8685

;; Saves FAC1's descriptor pointer in DSCPNT and allocates string space.
;; In: A = length, FACMO = current descriptor address
;; On exit: As STRSPA.
STRINI = $8688

;; Allocates string space in bank 1 (garbage collecting if needed, OUT OF MEMORY if impossible) and records it in
;; DSCTMP.
;; In: A = length
;; Out: DSCTMP = length, DSCTMP+1/+2 = address, X/Y = address (low/high)
STRSPA = $8690

;; Makes a temporary string from text in bank 0 that ends at a zero byte or a quote. The characters are always copied
;; into bank 1 string space.
;; In: A/Y = text address (low/high)
;; Out: FAC1 = string descriptor, STRNG2 = address of the terminator (past it when it was a quote)
STRLIT = $869A

;; STRLIT with caller-chosen terminators in CHARAC and ENDCHR (besides zero); used by the INPUT/READ data scanner.
;; In: A/Y = text address, CHARAC, ENDCHR = terminators
STRLT2 = $86A0

;; Scan loop of STRLIT that counts characters up to a terminator.
STRGET = $86AA

;; STRLIT found a terminator; a quote is stepped over.
STRFIN = $86B8

;; STRLIT ended at a zero byte or non-quote terminator.
STRFI1 = $86BC

;; Records the length and computes STRNG2.
STRFI2 = $86BD

;; Stores the high byte of STRNG2.
STRST2 = $86C9

;; Copies a string of known length from bank 0 into new string space and makes a temporary descriptor; used directly
;; by the sprite code.
;; In: A = length, STRNG1 = text address in bank 0
;; Out: FAC1 = string descriptor
STRLIT_1 = $86CC

STRLIT_COPY_CHAR = $86D3

;; Copies the descriptor in DSCTMP into the next free temporary descriptor and makes it FAC1's value. When all three
;; temporaries are in use it gives STRING TOO COMPLEX.
;; In: DSCTMP
;; Out: FACMO/FACMO+1 = descriptor address, VALTYP = $FF, LASTPT = this temporary
PUTNEW = $86E3

PUTNEW_STORE_TEMP = $86EE

;; String concatenation for +, entered from the evaluator with the left string in FAC1. It evaluates the right term,
;; checks the combined length (over 255 gives STRING TOO LONG), copies both strings into new space, frees both
;; operands and continues the expression at TSTOP.
CAT = $870D

;; CAT after the length check: allocates and copies.
SIZEOK = $8731

;; Copies the string whose descriptor is at STRNG1 (bank 1) to FRESPC and advances FRESPC.
;; In: STRNG1 = descriptor address
MOVINS = $874E

;; Copies A bytes from X/Y to FRESPC (falls into MOVDO).
;; In: A = length, X/Y = source (low/high)
MOVSTR = $875F

;; Copies A bytes from (INDEX) in bank 1 to (FRESPC) and advances FRESPC.
;; In: A = length, INDEX = source
MOVDO = $8763

;; Copy loop of MOVDO, last byte first.
MOVLP = $8767

;; Advances FRESPC by A.
;; In: A = byte count
MVDONE = $8771

;; Shared RTS.
MVSTRT = $877A

;; Evaluates an expression that must be a string and frees it. On exit: As FRETMP.
FRMSTR = $877B

;; Checks that FAC1 holds a string (TYPE MISMATCH otherwise) and frees it. On exit: As FRETMP.
FRESTR = $877E

;; Frees the string whose descriptor FAC1 points to. On exit: As FRETMP.
FREFAC = $8781

;; Frees a string: if the descriptor is the last temporary it is released, and the string's bytes in string space are
;; marked as garbage; if they are the lowest in string space FRETOP is raised past them at once.
;; In: A/Y = descriptor address (low/high)
;; Out: A = length, X/Y = string address (low/high), INDEX = string address
FRETMP = $8785

;; FRETMP: INDEX set back to the start of the freed string; checks whether it sits at FRETOP.
RES00 = $87AA

RES00_ADD_ONE = $87C2

;; Pulls the length into A and returns.
FREPLA = $87C8

;; Reads the descriptor at INDEX.
;; In: INDEX = descriptor address
;; Out: A = length, X/Y = string address, INDEX = string address
FRE02 = $87CA

;; If A/Y is the most recently allocated temporary descriptor (LASTPT), releases it by moving TEMPPT and LASTPT back.
;; In: A/Y = descriptor address
;; Out: zero = set (Y = 0) when released
FRETMS = $87E0

;; Shared RTS.
FRERTS = $87F0

;; Advances TXTPTR, then reads a byte expression (GETBYT). On exit: As GETBYT.
GTBYTC = $87F1

;; Evaluates a numeric expression that must be 0-255 (ILLEGAL QUANTITY otherwise).
;; Out: X = value, A = character at TXTPTR with flags as CHRGOT
GETBYT = $87F4

;; Converts FAC1 to a byte 0-255.
;; In: FAC1
;; Out: X = value, A = character at TXTPTR with flags as CHRGOT
CONINT = $87F7

;; Reads address,byte arguments as for POKE and WAIT.
;; Out: POKER = address, X = byte
GETNUM = $8803

;; Checks for a comma, then reads a byte expression. On exit: As GETBYT.
COMBYT = $8809

;; Checks for a comma, then reads a 16-bit expression. On exit: As GETADR.
COMWRD = $880F

;; Evaluates a numeric expression as an unsigned 16-bit value. On exit: As GETADR.
GETWRD = $8812

;; Converts FAC1 to an unsigned 16-bit integer 0-65535 (ILLEGAL QUANTITY otherwise). Also reached through the JGETADR
;; jump-table entry.
;; In: FAC1
;; Out: A = high byte, Y = low byte, POKER = value
GETADR = $8815

;; Converts FAC1 to a 16-bit value accepting -65535 to 65535; negative values come out in two's complement. Used for
;; graphics coordinates.
;; In: FAC1
;; Out: A = high byte, Y = low byte, POKER = value
GETSAD = $8819

;; ILLEGAL QUANTITY exit for the integer readers.
GO_FCERR = $882B

;; Subtracts FAC1 from the packed five-byte number at A/Y in RAM bank 1 (FAC1 = memory - FAC1). The operand is
;; unpacked into FAC2 by CONUPK.
;; In: A = address low, Y = address high
;; Out: FAC1 = difference
FSUB = $882E

;; Subtracts FAC1 from FAC2 (FAC1 = FAC2 - FAC1) by flipping FAC1's sign, recomputing ARISGN and adding. Used for the
;; binary minus operator.
;; In: FAC1, FAC2
;; Out: FAC1 = FAC2 - FAC1
FSUBT = $8831

FADD5 = $8840

;; Adds the packed five-byte number at A/Y in RAM bank 1 to FAC1, unpacking it into FAC2 first.
;; In: A = address low, Y = address high
;; Out: FAC1 = sum
FADD = $8845

;; Adds FAC2 to FAC1. If FAC1 is zero, FAC2 is simply copied into FAC1. The entry tests the zero flag, so it must
;; reflect FACEXP, as CONUPK and ROMUPK leave it; the operator dispatcher and the jump table also enter here.
;; In: FAC1, FAC2, ARISGN = FACSGN xor ARGSGN, zero flag = set if FACEXP is 0
;; Out: FAC1 = FAC1 + FAC2 (normalized)
FADDT = $8848

FADDT_FAC_NONZERO = $884D

;; Body of the addition once FAC1 is known to be non-zero: aligns the operand with the smaller exponent by shifting it
;; right, then adds or subtracts the mantissas according to ARISGN and normalizes. FINML6 enters here directly with an
;; exponent of its own for FAC2.
;; In: A = exponent to use for FAC2, X = #ARGEXP (the operand shifted when FAC2 is the smaller; FINML6 passes 0
;; because its FAC2 exponent is always the larger), ARISGN, OLDOV = FAC2 rounding byte
;; Out: FAC1 = sum
FADDC = $8855

FADDC_ALIGN = $8859

FADDA = $8872

FADD1 = $8876

FADD4 = $8882

SUBIT = $888E

;; Finishes building a number in FAC1 from a raw mantissa: when carry is clear the mantissa is a two's-complement
;; negative and is negated first (flipping FACSGN), then the value is normalized. Used by the integer-to-float
;; conversions and INT.
;; In: carry = set for a positive mantissa, clear for a two's-complement negative one; FACEXP, FACSGN, FACHO..FACLO,
;; FACOV
;; On exit: FAC1 normalized.
FADFLT = $88B1

;; Normalizes FAC1: shifts the mantissa and FACOV left (whole bytes first, then bits) until the top bit is set,
;; lowering the exponent to match. A zero mantissa or an exponent underflow leaves FAC1 = 0.
;; In: FACEXP, FACHO..FACLO, FACOV
;; On exit: FAC1 normalized.
NORMAL = $88B6

NORM3 = $88BA

;; Makes FAC1 zero by clearing FACEXP and FACSGN (the mantissa is left as it was).
;; Out: A = 0
ZEROFC = $88D6

;; Stores A in FACEXP and FACSGN; FPWRT jumps here with A = 0 to return zero.
;; In: A = value (0)
ZEROF1 = $88D8

;; Stores A in FACSGN; MULDIV jumps here with A = 0 when the result exponent is exactly zero.
;; In: A = value (0)
ZEROML = $88DA

FADD2 = $88DD

NORM2 = $88FC

NORM1 = $8908

;; After a mantissa addition: if it carried out of FACHO, shifts the mantissa right one bit with the carry entering at
;; the top and bumps the exponent (RNDSHF).
;; In: carry = set if the mantissa overflowed
SQUEEZ = $8915

;; Increments FACEXP and rotates the mantissa and FACOV right one bit, the carry entering bit 7 of FACHO. Gives
;; ?OVERFLOW ERROR if the exponent wraps to zero.
;; In: carry = bit to shift in at the top
RNDSHF = $8917

RNDRTS = $8925

;; Negates FAC1 in the raw form used during addition: flips FACSGN and replaces the mantissa and FACOV by their two's
;; complement.
NEGFAC = $8926

;; Replaces the mantissa FACHO..FACLO and FACOV by their two's complement, leaving FACSGN alone. QINT uses it to make
;; a negative integer.
NEGFCH = $892C

;; Adds one to the four-byte mantissa FACLO..FACHO.
;; Out: zero = set if the whole mantissa wrapped to zero
INCFAC = $894E

INCFRT = $895C

;; Reports ?OVERFLOW ERROR.
OVERR = $895D

;; Multiplication step for a zero multiplier byte: shifts the partial product (RESHO..RESLO into FACOV) right by a
;; whole byte, filling from BITS, then continues into SHIFTR. The shift is exactly eight bits only when carry is set
;; on entry; with carry clear one more bit is shifted (see MLTPLY).
;; In: A = 0, carry, BITS = fill byte (always 0 here)
MULSHF = $8962

SHFTR2 = $8964

;; Shifts the four-byte mantissa at X+1..X+4 right: whole bytes at a time while possible (the byte shifted out goes to
;; FACOV, BITS fills the top), then single bits with the sign of the top byte kept, the outgoing bits collecting in A.
;; Used to align operands for addition and by QINT.
;; In: X = zero-page address one below the mantissa (#FAC, #ARGEXP or #RESHO-1), A = minus the number of bits to
;; shift, BITS = fill byte, carry = clear
;; Out: A = extension byte holding the bits shifted out, Y = 0, carry = clear
SHIFTR = $8979

SHFTR3 = $8986

SHFTR4 = $898C

;; Inner part of SHIFTR's bit loop, entered after the top byte has been shifted: rotates the other three mantissa
;; bytes at X+2..X+4 and A right, then loops until Y counts up to zero.
;; In: X = mantissa base as for SHIFTR, A = extension byte, Y = minus the remaining bit count, carry = bit entering
;; X+2
ROLSHF = $8990

SHFTRT = $899A

;; The constant 1.0 in packed form.
FONE = $899C

;; Coefficient table for LOG's odd polynomial: a degree byte of 3 followed by four packed constants (about 0.4343,
;; 0.5766, 0.9618, 2.8854) that approximate log2((1+t)/(1-t)) in powers of t.
LOGCN2 = $89A1

;; The constant 0.7071 (the square root of 0.5) in packed form.
SQR05 = $89B6

;; The constant 1.4142 (the square root of 2) in packed form.
SQR20 = $89BB

;; The constant -0.5 in packed form.
NEGHLF = $89C0

;; The constant ln 2 = 0.6931 in packed form.
LOG2 = $89C5

;; LOG function: natural logarithm of FAC1. Reports ?ILLEGAL QUANTITY ERROR if FAC1 is zero or negative. The binary
;; exponent is set aside, the mantissa m (0.5 to 1) is mapped to t = (m - 0.7071)/(m + 0.7071), the LOGCN2 polynomial
;; and -0.5 give log2(m), the exponent is added and the sum is multiplied by ln 2.
;; In: FAC1
;; Out: FAC1 = ln(FAC1)
LOG = $89CA

LOGERR = $89D1

LOG1 = $89D4

;; Multiplies FAC1 by the packed number at A/Y, read in the current memory configuration (ROMUPK); used for ROM
;; constants.
;; In: A = address low, Y = address high
;; Out: FAC1 = FAC1 * constant
ROMMLT = $8A08

;; Adds 0.5 to FAC1 (used for rounding in FOUT and in SIN).
;; Out: FAC1 = FAC1 + 0.5
FADDH = $8A0E

;; Adds the packed number at A/Y, read in the current memory configuration, to FAC1.
;; In: A = address low, Y = address high
;; Out: FAC1 = constant + FAC1
ROMADD = $8A12

;; Subtracts FAC1 from the packed number at A/Y, read in the current memory configuration.
;; In: A = address low, Y = address high
;; Out: FAC1 = constant - FAC1
ROMSUB = $8A18

;; Divides the packed number at A/Y, read in the current memory configuration, by FAC1. ?DIVISION BY ZERO ERROR if
;; FAC1 is zero.
;; In: A = address low, Y = address high
;; Out: FAC1 = constant / FAC1
ROMDIV = $8A1E

;; Multiplies FAC1 by the packed five-byte number at A/Y in RAM bank 1, unpacking it into FAC2 first.
;; In: A = address low, Y = address high
;; Out: FAC1 = product
FMULT = $8A24

;; Multiplies FAC1 by FAC2. A zero FAC1 returns at once. Otherwise MULDIV forms the exponent and sign, the RES bytes
;; are cleared, and each byte of FAC1 from FACOV up to FACHO is fed as a multiplier byte to MLTPLY or MLTPL1, after
;; which MOVFR normalizes the product. In -02 FACOV and FACMOH went through MLTPLY (which skips zero bytes); -04 sends
;; them through MLTPL1 as part of the -04 multiply fix (release note 17). On entry: FAC1, FAC2, ARISGN, zero flag =
;; set if FACEXP is 0.
;; Out: FAC1 = FAC1 * FAC2
FMULTT = $8A27

FMULTT_MULTIPLY = $8A2C

;; Multiplies FAC2 into the partial product by one multiplier byte, taking the MULSHF byte-shift shortcut when the
;; byte is zero. -02 set carry before that shortcut so the shift was always exactly eight bits (its fix for the old
;; double-zero bug), which release note 17 says gave small errors such as 2^15 = 32768.0001. -04 removed the SEC (the
;; byte is a NOP) and routes FACOV and FACMOH around this routine instead. In -04 a nine-bit shift can still happen
;; when FACLO and FACMO are both zero, an error of under one unit in the last mantissa bit.
;; In: A = multiplier byte, carry (used by MULSHF when A = 0)
MLTPLY = $8A55

;; Multiplies FAC2 into the partial product by one multiplier byte bit by bit: for each of the eight bits it adds
;; FAC2's mantissa to RESHO..RESLO when the bit is set, then shifts the product and FACOV right.
;; In: A = multiplier byte
;; Out: carry = set
MLTPL1 = $8A5B

MLTPL2 = $8A5E

MLTPL3 = $8A7A

;; Return point of the multiply routines.
MULTRT = $8A88

;; Loads FAC2 with the packed five-byte number at A/Y, read with plain loads in the current memory configuration (ROM
;; constants, or RAM below the ROMs), and sets ARISGN.
;; In: A = address low, Y = address high
;; Out: FAC2 = value, ARISGN = ARGSGN xor FACSGN, A = FACEXP with the zero flag set if FAC1 is 0, Y = 0, INDEX1 =
;; address
ROMUPK = $8A89

;; Like ROMUPK but reads the number from RAM bank 1 (where BASIC keeps variables) through INDIN1_RAM1, saving and
;; restoring the MMU configuration around the reads.
;; In: A = address low, Y = address high
;; Out: FAC2 = value, ARISGN = ARGSGN xor FACSGN, A = FACEXP with the zero flag set if FAC1 is 0, Y = 0, INDEX1 =
;; address
CONUPK = $8AB4

;; Forms the exponent of a product or quotient: adds ARGEXP to FACEXP and removes the bias (FDIVT negates FACEXP
;; first), and sets FACSGN from ARISGN. If FAC2 is zero or the exponent underflows it drops its caller's return
;; address and jumps to ZEROFC, so FAC1 = 0 goes straight back to whoever called the multiply or divide. ?OVERFLOW
;; ERROR if the exponent is too large.
;; In: FACEXP, ARGEXP, ARISGN
;; On exit: FACEXP, FACSGN set.
MULDIV = $8AEC

;; MULDIV with the exponent to add supplied in A instead of ARGEXP; EXP uses it to scale its result by a power of two.
;; In: A = biased exponent to add, zero flag = set if A is 0, ARISGN
;; On exit: As MULDIV.
MLDEXP = $8AEE

TRYOFF = $8AF9

TRYOFF_SET_SIGN = $8B04

;; Handles an exponent that is too large in EXP: a positive argument gives ?OVERFLOW ERROR, a negative one drops the
;; caller's return address and returns zero through ZEROFC.
;; In: FACSGN
MLDVEX = $8B09

ZEREMV = $8B0F

GOOVER = $8B14

;; Multiplies FAC1 by ten: FAC1 is rounded and copied to FAC2, FAC2's exponent is raised by two (four times FAC1),
;; FAC1 is added and the sum doubled. ?OVERFLOW ERROR if the result is too large.
;; In: FAC1
;; Out: FAC1 = FAC1 * 10, FAC2 = copy of the original
MUL10 = $8B17

;; Second half of MUL10, entered with a different exponent for FAC2: adds FAC2 (with exponent A) to FAC1 and doubles
;; the sum. Assigning TI$ enters with A = FACEXP + 1 to multiply by six.
;; In: A = exponent for FAC2, FAC2 = copy of FAC1
;; Out: FAC1
FINML6 = $8B22

MUL10R = $8B2D

;; The constant 10 in packed form.
TENC = $8B2E

;; Reports ?DIVISION BY ZERO ERROR.
DOVERR = $8B33

;; Divides FAC1 by ten. The result sign comes from ARISGN, which is set to 0, so the result is always positive; FIN
;; and FOUT use it only on magnitudes.
;; In: FAC1
;; Out: FAC1 = |FAC1| / 10
DIV10 = $8B38

;; Loads FAC1 with the packed number at A/Y (current memory configuration) and divides FAC2 by it. SIN uses it to
;; divide by 2*pi.
;; In: A = address low, Y = address high, X = value for ARISGN (the result sign), FAC2 = dividend
;; Out: FAC1 = FAC2 / constant
FDIVF = $8B41

;; Divides the packed five-byte number at A/Y in RAM bank 1 by FAC1. ?DIVISION BY ZERO ERROR if FAC1 is zero.
;; In: A = address low, Y = address high
;; Out: FAC1 = memory / FAC1
FDIV = $8B49

;; Divides FAC2 by FAC1 by long division of the mantissas (FAC1 is rounded first). ?DIVISION BY ZERO ERROR if FAC1 is
;; zero, ?OVERFLOW ERROR if the quotient is too large.
;; In: FAC1 = divisor, FAC2 = dividend, ARISGN, zero flag = set if FACEXP is 0
;; Out: FAC1 = FAC2 / FAC1
FDIVT = $8B4C

DIVIDE = $8B63

SAVQUO = $8B79

QSHFT = $8B86

;; Long-division step: shifts FAC2's mantissa left one bit and goes on to the next quotient bit.
SHFARG = $8B89

DIVSUB = $8B97

LD100 = $8BB4

DIVNRM = $8BB8

;; Moves the product or quotient in RESHO..RESLO into FAC1's mantissa and normalizes it.
;; Out: FAC1
MOVFR = $8BC1

;; Loads FAC1 from the packed five-byte number at A/Y, read with plain loads in the current memory configuration, and
;; clears FACOV.
;; In: A = address low, Y = address high
;; Out: FAC1 = value, Y = 0, zero flag = set if the value is 0, INDEX1 = address
MOVFM = $8BD4

;; Rounds FAC1 and stores it packed in TEMPF2.
;; Out: Y = 0
MOV2F = $8BF9

;; Rounds FAC1 and stores it packed in TEMPF1.
;; Out: Y = 0
MOV1F = $8BFC

;; Rounds FAC1 and stores it in packed five-byte form at X/Y in the current memory configuration, then clears FACOV.
;; In: X = address low, Y = address high
;; Out: Y = 0, INDEX1 = address
MOVMF = $8C00

;; Copies FAC2 into FAC1, sign included, and clears FACOV.
;; Out: X = 0
MOVFA = $8C28

;; Copies FAC2's exponent and mantissa into FAC1 with the sign given in A, and clears FACOV.
;; In: A = new FACSGN
;; Out: X = 0
MOVFA1 = $8C2A

MOVFA1_COPY_LOOP = $8C2E

;; Rounds FAC1 and copies it, sign included, into FAC2, then clears FACOV.
;; Out: A = FACEXP, X = 0
MOVAF = $8C38

;; Copies FAC1 into FAC2 without rounding, and clears FACOV.
;; Out: A = FACEXP, X = 0
MOVEF = $8C3B

MOVAFL = $8C3D

MOVRTS = $8C46

;; Rounds FAC1 by its rounding byte: if FAC1 is non-zero and bit 7 of FACOV is set, the mantissa is incremented (and
;; renormalized if it overflows). FACOV is shifted in the process.
ROUND = $8C47

;; Adds one to FAC1's mantissa and, if it wraps, shifts it right and bumps the exponent. EXP enters here to round.
INCRND = $8C4F

;; Gives the sign of FAC1.
;; Out: A = 0 for zero, 1 for positive, $FF for negative (zero and negative flags to match)
SIGN = $8C57

FCSIGN = $8C5B

;; Converts bit 7 of A into a sign result.
;; In: A = byte whose bit 7 is the sign
;; Out: A = 1 if bit 7 was clear, $FF if set
FCOMPS = $8C5D

SIGNRT = $8C64

;; SGN function: FAC1 becomes -1, 0 or 1.
;; In: FAC1
;; Out: FAC1
SGN = $8C65

;; Converts the signed byte in A to floating point in FAC1.
;; In: A = value (-128 to 127)
;; Out: FAC1
FLOAT = $8C68

;; Converts the signed 16-bit integer in FACHO (high) and FACHO+1 (low) to floating point. GIVAYF jumps here.
;; In: FACHO, FACHO+1, X = exponent (#144 for a 16-bit integer)
;; Out: FAC1
FLOATS = $8C70

;; Converts the integer in FACHO (high) and FACHO+1 (low) to floating point, clearing the two lower mantissa bytes;
;; the carry says whether it is unsigned or a two's-complement negative.
;; In: FACHO, FACHO+1, X = exponent (#144 for a 16-bit integer), carry = set for a positive value, clear for a
;; negative one
;; Out: FAC1
FLOATC = $8C75

;; Converts a mantissa already in FACHO..FACLO to floating point with the exponent in X; the TI function uses it with
;; X = 160 for the jiffy count.
;; In: FACHO..FACLO, X = exponent, A = value for FACOV and FACSGN (0), carry = as FADFLT
;; Out: FAC1
FLOATB = $8C7B

;; ABS function: clears the sign bit of FACSGN.
;; Out: FAC1 = |FAC1|
ABS = $8C84

;; Compares FAC1 with the packed number at A/Y, read with plain loads in the current memory configuration (M128 says
;; bank 1, which is not what the code does). FAC1's rounding byte takes part in the last-byte comparison.
;; In: A = address low, Y = address high
;; Out: A = 0 if equal, 1 if FAC1 is greater, $FF if FAC1 is less (zero and negative flags to match)
FCOMP = $8C87

FCOMPC = $8CBE

FCOMPD = $8CC4

;; Converts FAC1 to a 32-bit two's-complement integer in FACHO..FACLO (FACHO most significant), rounding down toward
;; minus infinity; FACEXP is left as it was. No range check is made.
;; In: FAC1
;; Out: FACHO..FACLO = integer (BITS = 0 too, except for a zero FAC1)
QINT = $8CC7

QISHFT = $8CDC

QINTRT = $8CE8

QINT1 = $8CE9

;; INT function: replaces FAC1 by the largest whole number not above it. Values of 2^31 and up are already whole and
;; are left alone. The routine calls ROUND_QINT (which rounds by FACOV before QINT, the fix for INT(.9+.1) giving 0)
;; and floats the integer back.
;; In: FAC1
;; Out: FAC1, INTEGR = low byte of the integer
INT = $8CFB

;; Fills FAC1's four mantissa bytes with A (QINT uses it to give integer 0 for a zero FAC1).
;; In: A = fill value
;; Out: Y = A
CLRFAC = $8D18

INTRTS = $8D21

;; Converts the decimal number text that starts with A into FAC1, reading further characters either through CHRGET or,
;; for VAL, from RAM bank 1 at INDEX1. It accepts a leading + or -, digits, one decimal point and an E exponent with
;; an optional sign (as a character or as the plus and minus tokens). ?OVERFLOW ERROR for an exponent of 100 or more
;; (a negative one that large just gives 0).
;; In: A = first character, carry = clear if it is a digit (as CHRGET returns), X = 0 to read program text through
;; CHRGET or non-zero to read bank 1 at INDEX1
;; Out: FAC1 = value
FIN = $8D22

FIN_CLEAR_WORK = $8D29

QPLUS = $8D38

;; FIN's loop head: fetches the next character and dispatches on digit, point or E.
FINC = $8D3C

FINDGQ = $8D3F

FIN1 = $8D41

FINEC1 = $8D60

;; Fetches the next exponent character in FIN.
FINEC = $8D62

FNEDG1 = $8D65

FINEC2 = $8D67

FINDP = $8D73

FINE = $8D79

;; FIN's finish: scales FAC1 by ten to the power (exponent minus digits after the point) with MUL10 or DIV10, then
;; applies a leading minus sign.
;; In: A = decimal exponent from the E part
FINE1 = $8D7B

FINDIV = $8D84

FINMUL = $8D8D

FINQNG = $8D94

NEGXQS = $8D99

FINDIG = $8D9C

FINDG1 = $8DA3

;; Adds the signed byte in A to FAC1. FIN uses it to add each digit, LOG to add the binary exponent.
;; In: A = signed value
;; Out: FAC1 = FAC1 + A
FINLOG = $8DB0

FINEDG = $8DC3

MLEX10 = $8DD2

MLEX10_DIGIT_BANK1 = $8DE8

MLEX10_ADD_DIGIT = $8DEB

MLEXMI = $8DF0

;; Fetches FIN's next character with CHRGET's conventions: through CHRGET when FIN_BANK is 0, otherwise by advancing
;; INDEX1 and reading RAM bank 1, skipping spaces.
;; In: FIN_BANK, INDEX1
;; Out: A = character, carry = clear for a digit, zero = set for a colon or zero byte
FIN_CHRGET = $8DF5

FIN_CHRGET_1 = $8DFD

;; Reads the character at INDEX1 in RAM bank 1 without advancing and classifies it like CHRGET (skipping spaces). VAL
;; enters here to get the first character before calling FIN.
;; In: INDEX1
;; Out: A = character, carry = clear for a digit, zero = set for a colon or zero byte
FIN_CHRGET_2 = $8E03

FIN_CHRGET_DONE = $8E16

;; The constant 99999999.9 in packed form (FOUT's lower bound for nine-digit scaling).
N0999 = $8E17

;; The constant 999999999.25 in packed form (FOUT's upper bound for nine-digit scaling).
N9999 = $8E1C

;; The constant 1E9 in packed form; FOUT multiplies numbers below 1 by it first.
NMIL = $8E21

;; Prints " IN " and then the current line number, for error and BREAK messages.
;; In: CURLIN
INPRT = $8E26

;; Prints the current line number CURLIN.
;; In: CURLIN
CURPRT = $8E2E

;; Prints an unsigned 16-bit integer, such as a line number. FOUTC is entered with Y = 0, so the sign position falls
;; just below FBUFFR and the number is printed without a leading space.
;; In: A = high byte, X = low byte
LINPRT = $8E32

;; Converts FAC1 to text in FBUFFR ($0100), ending in a zero byte: a leading space or minus sign, then up to nine
;; significant digits, in fixed notation or with an E exponent when outside the range 0.01 to 999999999. FAC1 is
;; destroyed.
;; In: FAC1
;; Out: A = address low, Y = address high of the text (FBUFFR)
FOUT = $8E42

;; FOUT with the position of the sign character chosen by the caller: the sign goes at FBUFFR-1+Y and the digits
;; follow. STR$ and LINPRT use Y = 0.
;; In: Y = sign position + 1, FAC1
;; Out: A = address low, Y = address high of the text
FOUTC = $8E44

FOUT1 = $8E4C

FOUT37 = $8E65

FOUT7 = $8E6E

FOUT4 = $8E70

FOUT3 = $8E7B

FOUT38 = $8E86

FOUT9 = $8E8D

FOUT5 = $8E94

BIGGES = $8E97

FOUTPI = $8EAC

FOUT6 = $8EAD

FOUT39 = $8EB8

FOUT16 = $8EC9

FOUT8 = $8ECB

;; Entry into FOUT's digit loop used by the TI$ variable: converts the integer in FAC1 to digits using the time part
;; of FOUTBL (from FDCEND), giving hours, minutes and seconds as six digits.
;; In: FAC1 = integer from QINT, Y = FDCEND-FOUTBL, DECCNT, TENEXP, FBUFPT set by the caller
FOUTIM = $8ECD

FOUT2 = $8ECF

FOUT41 = $8EF3

FOUT40 = $8EF5

FOUTYP = $8EFC

STXBUF = $8F17

FOULDY = $8F29

FOUT11 = $8F2B

FOUT12 = $8F38

FOUT14 = $8F48

FOUT15 = $8F54

;; FOUT's case for a zero FAC1: stores "0" and ends the text.
FOUT19 = $8F69

FOUT17 = $8F6C

FOUT20 = $8F71

;; The constant 0.5 in packed form.
FHALF = $8F76

;; FOUT's table of 32-bit signed powers of ten with alternating signs (-10^8, 10^7 down to -1), used to extract digits
;; by repeated addition, followed (at FDCEND) by the time table.
FOUTBL = $8F7B

;; Time-of-day digit table used for TI$: -2160000, 216000, -36000, 3600, -600, 60 (jiffies per ten hours, hour, ten
;; minutes, minute, ten seconds, second). Also marks the end of the decimal table.
FDCEND = $8F9F

;; SQR function: square root of FAC1, computed as FAC1 raised to 0.5 through FPWR. A negative argument gives ?ILLEGAL
;; QUANTITY ERROR from LOG.
;; In: FAC1
;; Out: FAC1
SQR = $8FB7

;; Marks the end of the time table.
TIMEND = $8FB7

;; Raises FAC2 to the power of the packed number at A/Y (loaded into FAC1 in the current memory configuration).
;; In: A = address low, Y = address high, FAC2 = base
;; Out: FAC1
FPWR = $8FBE

;; The ^ operator: raises FAC2 to the power FAC1 as EXP(LOG(base) * exponent). A zero exponent gives 1 and a zero base
;; gives 0 (also for negative exponents). A negative base is allowed only with a whole-number exponent, the sign then
;; following its parity; otherwise ?ILLEGAL QUANTITY ERROR. Uses TEMPF3.
;; In: FAC1 = exponent, FAC2 = base, zero flag = set if FACEXP is 0
;; Out: FAC1
FPWRT = $8FC1

FPWRT1 = $8FCA

FPWR1 = $8FE4

;; Unary minus: flips the sign of FAC1 unless it is zero.
NEGOP = $8FFA

NEGRTS = $9004

;; The constant 1/ln 2 = 1.4427 in packed form.
LOGEB2 = $9005

;; Coefficient table for EXP's polynomial: a degree byte of 7 followed by eight packed constants (about 2.1E-5 up to
;; 0.6931 and 1) approximating 2 to a fractional power.
EXPCON = $900A

;; EXP function: e to the power FAC1. FAC1 is multiplied by 1/ln 2, split into a whole part and a fraction, the EXPCON
;; polynomial gives 2 to the fraction, and the whole part is added to the exponent through MLDEXP. Too large an
;; argument gives ?OVERFLOW ERROR; a very negative one gives 0. Uses FAC2 and OLDOV.
;; In: FAC1
;; Out: FAC1
EXP = $9033

STOLD = $9043

GOMLDV = $904E

EXP1 = $9051

SWAPLP = $9061

;; Evaluates an odd polynomial x*P(x^2) for x in FAC1 with the coefficient table at A/Y (degree byte, then packed
;; constants from the highest power down). Uses TEMPF1 for x and TEMPF2 for x^2.
;; In: A = table address low, Y = table address high, FAC1 = x
;; Out: FAC1
POLYX = $9086

;; Evaluates the polynomial whose table is at A/Y for x in FAC1 by Horner's rule; the table holds a degree byte n and
;; then n+1 packed constants, highest power first. Uses TEMPF2, POLYPT and DEGREE.
;; In: A = table address low, Y = table address high, FAC1 = x
;; Out: FAC1
POLY = $909C

;; POLY with the table address already in POLYPT.
;; In: POLYPT, FAC1 = x
;; Out: FAC1
POLY1 = $90A0

POLY3 = $90AF

POLY2 = $90B3

POLY4 = $90C0

;; Turns a Kernal error return into a BASIC error: A = 0 becomes BREAK, any other value is used as the error number.
;; In: A = Kernal error code
EREXIT = $90D0

;; Reports BREAK (the STOP key was pressed during a Kernal call).
BREAK_EXIT = $90D3

;; Jumps to ERROR with the error number in X.
;; In: X = error number
EREXIY = $90D5

;; Calls the Kernal OPEN with the I/O block mapped in.
;; Out: carry = set on error, A = Kernal error code
K_OPEN = $90D8

;; Sends A to the current output channel through BSOUT; a Kernal error becomes a BASIC error.
;; In: A = character
OUTCH = $90DF

;; Reads a character from the current input channel through BASIN; a Kernal error becomes a BASIC error.
;; Out: A = character
INCHR = $90E5

;; Makes logical file X the output channel (CHKOUT) and clears DS$ for disk devices; an error becomes a BASIC error. A
;; is preserved when there is no error.
;; In: X = logical file number
COOUT = $90EB

COOUT_OK = $90FC

;; Makes logical file X the input channel (CHKIN) and clears DS$ for disk devices; an error becomes a BASIC error.
;; In: X = logical file number
COIN = $90FD

;; Gets a character through the Kernal GETIN; if GETIN returns carry set (STOP key) it reports BREAK.
;; Out: A = character (0 if none)
CGETL = $9109

;; SAVE statement: parses the name, device and secondary address with PLSV and saves the program text from TXTTAB to
;; TEXT_TOP in bank 0.
SAVE = $9112

;; Saves the BASIC program with file parameters already set (DSAVE enters here).
SAVENP = $9115

;; Calls the Kernal SAVE with the I/O block mapped in, then checks for errors and clears DS$ for disk devices.
;; In: A = zero-page address of the start pointer, X = end address low, Y = end address high
SAVENB = $911D

VERIFY = $9129

;; LOAD statement: parses parameters with PLSV and loads a program to TXTTAB. In direct mode it then prints READY,
;; relinks, clears variables and returns to the main loop; in a running program it relinks and runs the new program
;; from its start through FLOAD, keeping the variables; with bit 6 of RUNMOD set (RUN "name") it just returns. ?LOAD
;; ERROR if the status shows a problem.
LOAD = $912C

;; Common LOAD/VERIFY code after the parameters are set; DLOAD and DVERIFY enter here.
;; In: VERCK = 0 to load, 1 to verify
CLD10 = $9133

CLD20 = $915F

CLD50 = $9160

;; Reports ?LOAD ERROR.
LOAD_ERROR = $9167

CLD55 = $9169

CLD60 = $916C

CLD70 = $9184

;; OPEN statement: parses logical file, device, secondary address and name with PAOC and opens the file.
OPEN = $918D

;; CLOSE statement: parses the logical file number with PAOC and closes it (carry clear asks for a real close).
CLOSE = $919A

JERXIT = $91AB

;; Parses the optional parameters of SAVE, LOAD and VERIFY: file name, device (default 1) and secondary address
;; (default 0), passing them to SETNAM and SETLFS. It sets the load bank to 0 and the file-name bank to 1. Missing
;; trailing parameters keep their defaults.
PLSV = $91AE

;; Requires a comma followed by something, then evaluates a byte expression.
;; Out: X = value
PLSV7 = $91DD

;; Returns to its caller's caller (dropping one return address) when the statement has ended, so a parser can stop at
;; the first missing parameter.
PAOC20 = $91E3

PAOCX = $91EA

;; Requires a comma followed by more text, else ?SYNTAX ERROR.
PAOC30 = $91EB

;; Reports ?SYNTAX ERROR if the statement ends here.
;; Out: A = current character
PAOC32 = $91EE

;; Parses OPEN and CLOSE parameters: logical file (required, kept in ANDMSK), device (default 1, kept in EORMSK),
;; secondary address (default 0, or $FF for device 3 and up) and file name, passing them to SETLFS and SETNAM with
;; both banks set for bank 0 data and bank 1 names.
PAOC = $91F6

PAOC5 = $9221

;; Evaluates a string expression and passes it to SETNAM as the file name.
PAOC15 = $9239

;; After a Kernal I/O call, clears DS$ (OLDCLR) if the current device is 4 or higher, so the disk status is read
;; afresh. The flags are also kept.
;; Keeps: A
DSCHK = $9243

DSCHK_DONE = $924E

;; Calls the Kernal READST with the I/O block mapped in.
;; Out: A = status
K_READST = $9251

;; Calls the Kernal SETLFS with the I/O block mapped in.
;; In: A = logical file, X = device, Y = secondary address
K_SETLFS = $9257

;; Calls the Kernal SETNAM with the I/O block mapped in.
;; In: A = name length, X = address low, Y = address high
K_SETNAM = $925D

;; Calls the Kernal BASIN with the I/O block mapped in.
;; Out: A = character, carry = set on error
K_BASIN = $9263

;; Calls the Kernal BSOUT with the I/O block mapped in.
;; In: A = character
K_BSOUT = $9269

;; Calls the Kernal CLRCH with the I/O block mapped in.
K_CLRCH = $926F

;; Calls the Kernal CLOSE with the I/O block mapped in.
;; In: A = logical file
K_CLOSE = $9275

;; Calls the Kernal CLALL with the I/O block mapped in.
K_CLALL = $927B

;; Calls the Kernal PRIMM with the I/O block mapped in; the zero-terminated text that follows the JSR is printed and
;; skipped.
K_PRIMM = $9281

;; Calls the Kernal SETBANK with the I/O block mapped in.
;; In: A = data bank, X = file-name bank
K_SETBANK = $9287

;; Calls the editor's PLOT with ROM and RAM bank 0 mapped but not the I/O block. Setting the cursor (carry clear) on
;; the 80-column screen needs I/O, so in -02 CHAR corrupted RAM at $D600-$D601; -04 makes CHAR call CHAR_PATCH instead
;; (release note 4). SCNCLR still sets the cursor through here in both revisions.
;; In: carry = set to read the cursor position, clear to set it; X = row, Y = column
;; Out: X = row, Y = column
K_JPLOT = $928D

;; Calls the Kernal STOP with the I/O block mapped in.
;; Out: zero = set if the STOP key is pressed
K_STOP = $9293

;; Allocates A bytes of string space in RAM bank 1 below FRETOP, plus two bytes after the string for its back-link,
;; which is set to (length, $FF) to mark it unused until a descriptor claims it. If there is no room it runs GARBA2
;; once and tries again, then gives ?OUT OF MEMORY ERROR.
;; In: A = length
;; Out: X = address low, Y = address high (also in FRESPC), A = length
GETSPA = $9299

TRYAG2 = $929B

TRYAG3 = $92A9

TRYAG4 = $92B6

STRFRE = $92C0

GETRTS = $92D9

;; GETSPA's fallback: collects garbage and retries, or reports ?OUT OF MEMORY ERROR if a collection was already done.
GARBAG = $92DA

GRBG99 = $92E7

;; Garbage collection of string space in RAM bank 1. Temporary strings first get back-links to their descriptors; the
;; collector then walks the strings from the top of memory (MAX_MEM_1) down to FRETOP, moving each string still in use
;; up over the unused ones and fixing its descriptor through the back-link. FRETOP is then updated. Called by GETSPA
;; (through GARBAG), FRE, REASON (the memory check) and PAINT, and through the JGARBA2 jump table entry.
;; Out: FRETOP = new bottom of string space
GARBA2 = $92EA

GARB1 = $92EC

GARB2 = $9303

;; GARBA2's loop over the strings, one per pass.
GLOOP = $9318

COL00A = $931D

COL01 = $9329

COL02 = $9333

GLOP1 = $9351

COL02B = $935C

COL03 = $936F

;; GARBA2 step: if the scan pointer has reached FRETOP it restores the marks of the temporary strings, sets FRETOP
;; from FRESPC and returns to GARBA2's caller (dropping one return address). Otherwise it moves the pointers past the
;; next back-link and says whether that string is unused.
;; In: A = GRBPNT low, Y = GRBPNT high
;; Out: zero = set if the string is unused, else INDEX1 = address of its descriptor
CHKGRB = $9383

CFRE1 = $938F

CFRE2 = $9398

CFRE3 = $93A7

CFRE4 = $93B1

CFRE4A = $93B3

CFRE4B = $93C7

;; Lowers the collector's scan pointer GRBPNT by A.
;; In: A = amount
;; Out: A = new GRBPNT low, Y = new GRBPNT high
MOVPNT = $93D2

MOVPNT_STORE = $93DC

;; Lowers the collector's destination pointer GRBTOP by A.
;; In: A = amount
;; Out: A = new GRBTOP low, Y = new GRBTOP high
MOVTOP = $93E1

MOVTOP_STORE = $93EB

;; Reads the temporary string descriptor below zero-page offset X and points TEMPF2 at that string's back-link (string
;; address plus length).
;; In: X = offset just past the descriptor
;; Out: X = offset of the descriptor, A = string length, zero = set if the length is 0, TEMPF2 = back-link address
SLR1 = $93F0

SLR2 = $9407

;; COS function: computes SIN(FAC1 + pi/2).
;; In: FAC1 = angle in radians
;; Out: FAC1
COS = $9409

;; SIN function: divides FAC1 by 2*pi, keeps the fractional part, folds it into the quarter turn around zero and
;; evaluates the SINCON odd polynomial. Uses FAC2, TEMPF1, TEMPF2 and TANSGN.
;; In: FAC1 = angle in radians
;; Out: FAC1
SIN = $9410

;; Point in SIN where the reduced argument is negated; COSC enters here.
SIN1 = $9442

SIN2 = $9445

SIN3 = $9452

;; TAN function: computes the sine with SIN, then reuses the reduced argument that SIN left in TEMPF1 to get the
;; cosine through COSC, and divides. ?DIVISION BY ZERO ERROR where the cosine is exactly zero. Uses TEMPF1, TEMPF3 and
;; TANSGN.
;; In: FAC1 = angle in radians
;; Out: FAC1
TAN = $9459

;; TAN's helper: pushes A (the TANSGN flag) as SIN's saved sign and finishes SIN from SIN1, which turns the reduced
;; argument into its cosine.
;; In: A = TANSGN, FAC1 = reduced argument
COSC = $9481

;; The constant pi/2 in packed form.
PI2 = $9485

;; The constant 2*pi in packed form.
TWOPI = $948A

;; The constant 0.25 in packed form.
FR4 = $948F

;; Coefficient table for SIN's odd polynomial in turns: a degree byte of 5 followed by six packed constants (about
;; -14.38, 42.01, -76.70, 81.61, -41.34, 2*pi).
SINCON = $9494

;; ATN function: arctangent of FAC1 in radians. A negative argument is made positive and the sign restored at the end;
;; for an argument above 1 the reciprocal is used and the result taken from pi/2. The ATNCON odd polynomial does the
;; rest.
;; In: FAC1
;; Out: FAC1
ATN = $94B3

ATN1 = $94BB

ATN2 = $94C9

ATN3 = $94DC

ATN4 = $94E2

;; Coefficient table for ATN's odd polynomial: a degree byte of 11 followed by twelve packed constants (about -0.00068
;; up to -0.3333 and 1).
ATNCON = $94E3

;; PRINT USING (entered from PRINT at the USING token): evaluates the format string, which must contain at least one #
;; (?SYNTAX ERROR otherwise), then after a semicolon prints each expression of the comma-separated list in the next
;; field of the format, reusing it from the start when it runs out. Strings are placed in the field (centred with =,
;; right-justified with >); numbers are converted with FOUT and laid out by FFORM. The text after the last field is
;; printed too, and a final semicolon suppresses the carriage return.
USING = $9520

LDFORM = $9536

CNCJ = $9548

SER = $9553

CSCOL = $9556

EEX2 = $9558

SCHS1 = $9586

PRCHA = $9587

CHX = $9589

OBLK = $958D

CPEF = $9591

OUTC = $9599

CONV = $95A0

USING_CONV_MEASURE = $95A5

USING_CONV_COPY = $95B4

CONV4 = $95BE

REAY = $95C7

NOCR = $95E4

;; Prints one number through the current format field: takes the FOUT text (length in HULP), collects its digits,
;; decimal point position, sign and exponent, analyses the field with ANAF, shifts and rounds to fit, and prints it
;; with CHOUT. If it cannot fit, the field is filled with asterisks. The fill character comes from PUFILL.
;; In: FBUFFR = FOUT text, HULP = its length, X = Y = 0 (from INI)
FFORM = $95E7

ANA = $95F2

STP = $95F8

;; FFORM's loop over the characters of the number text.
INSY = $95FA

LSG = $9623

NOMN = $962D

EOA = $9631

RTTS = $9637

ETE = $965D

ERST = $966A

RSPA = $9676

SSWE = $9679

;; FFORM's exit to CHOUT, which prints the number.
HUP = $9682

CFF = $9685

NO4 = $969D

FTF = $96A0

;; FFORM step that rounds the digits before checking the field size.
RNDD = $96A9

DEVN = $96AF

;; FFORM step that compares the digits before the point with the room in the field.
DEVN2 = $96B2

;; Fills the rest of the field with asterisks (number does not fit).
ERRF = $96D6

STOUT = $96D8

AHP = $96DE

LDVN = $96E1

;; Moves the decimal point so the number of digits before it matches the format field (VF against VN), adjusting the
;; exponent digits for each place moved.
SHPN = $96EE

INCY = $96FD

ITY = $9704

NOS1 = $9705

;; Moves the decimal point one place right, lowering the exponent.
NOS4 = $9708

PNTL = $9711

DECY = $9717

INZ = $9723

;; Moves the decimal point one place left, raising the exponent.
INZ2 = $9725

;; Adjusts the exponent by the direction in A and continues moving the point left.
;; In: A = $80
NOS3 = $9727

POIT = $972E

RDY = $9730

;; Exponent digit carry helper for EADJ: when the digit just changed wrapped (zero flag set) it puts back 0 or 9 and
;; steps to the higher digit; otherwise it returns straight to EADJ's caller.
;; In: zero = set if the digit wrapped, X = digit index
;; Out: carry = set if another digit must be adjusted
SEXP = $9731

;; Lowers the exponent of the number being formatted by one.
EADO = $973D

;; Changes the two-digit exponent kept after UEXP in FBUFFR by one, up or down according to A and the exponent sign
;; USGN (always decrementing the digits while ETOF is set, when E notation is being turned into fixed notation);
;; ?OVERFLOW ERROR past 99. When the exponent passes zero the sign is flipped and the exponent becomes 01, except
;; while ETOF is set: then it stores the point in POINT and returns to its caller's caller.
;; In: A = 0 to lower the value of the exponent, $80 to raise it
EADJ = $973F

TAG1 = $974D

TAG2 = $9758

RETRN = $976C

ET3 = $976F

;; Sets the exponent sign to A and the exponent digits to "01" after position X.
;; In: A = sign for USGN, X = index of the exponent position
ET2 = $9774

;; Increments the exponent digit at FBUFFR,X.
;; In: X = digit index
;; Out: zero = set if the digit was 9 (it now needs a carry)
TAG3 = $9782

;; Fetches the next character of the format string (from bank 1). At the end of the format it wraps to the first
;; character, unless the end-of-list flag Z_P_TEMP_1 is set, in which case it returns to its caller's caller.
;; In: Y = index of the previous character
;; Out: A = character, Y = its index, carry = set when the end was reached, CFORM incremented
ANSUB = $978B

ANS010 = $9794

ANS020 = $9798

;; Frees the temporary string in FAC1 (the value to print), keeps its length in HULP and clears the PRINT USING work
;; bytes SWE..CFORM, setting FLAG, POINT and DOLR to $FF.
;; Out: HULP = length, A = 0, X = 0, Y = 0
INI = $979F

STZ = $97A8

;; Rounds the digit string in FBUFFR at the last digit the format can show (by the digit after it being 5 or more),
;; carrying into earlier digits and adding a leading 1 if every digit carries.
UROUND = $97B9

CBN = $97CD

CON1 = $97DA

ADD1 = $97E9

RRTS = $97FA

;; With POINT = 0, skips the leading zeros of the number, moving the point and exponent to match; otherwise it only
;; tests the first digit (CHO), leaving the zero flag for its caller's BEQ HUP.
ALG = $97FB

;; Tests the first digit of the number.
;; Out: A = FBUFFR,BNR, zero = set if it is "0"
CHO = $97FF

;; Tests the digit at Y.
;; In: Y = index
;; Out: A = FBUFFR,Y, zero = set if it is "0"
CMO = $9802

NBR = $9808

SZER = $9816

;; Prints the formatted number by walking the format field: each # gets a digit, a leading zero, a fill character or a
;; floating $ or sign; commas, points, + or - and ^^^^ are replaced by the comma and point characters from PUCOMA and
;; PUDOT, the sign and the exponent.
CHOUT = $981C

CHOU = $9823

;; CHOUT's loop over the format field.
AFRM = $982A

;; Prints the fill character (PUFILL, a blank unless PUDEF changed it) in the field.
BOUT = $9840

PUNT = $9846

AFPLUS = $9853

MINT = $9872

POST = $9879

MOUT = $987B

ISPL1 = $988D

ISPL = $9892

ZEROT = $9898

;; Prints the next digit of the number.
TELX = $98A1

ZOUT = $98A6

;; Clears the comma flag and prints A.
;; In: A = character
OUTS = $98A8

;; Prints A in the field and goes on with the next format character until the field is used up.
;; In: A = character
OUT = $98AB

USING_OUT_FIELD_DONE = $98B3

;; Prints a leading position of the field before the number. When a floating dollar sign is pending it prints the
;; PUMONY character. -04 calls USING_PATCH here, which prints a fill character instead when the $ would be followed by
;; a comma (release note 14, "#,##$.##" printing "$,123.45"); -02 only set the dollar flag's bit 7 (SEC, ROR DOLR).
ZEROT1 = $98B4

PNDD = $98C8

PNDX = $98D0

;; Prints fill characters for commas that come before the sign in the field, then the sign.
TAT = $98DA

;; Prints A through OUTDO and counts down the field width CFORM.
;; In: A = character
;; Out: zero = set when CFORM reaches 0
CDOUT = $98EB

;; Analyses the next field of the format: prints the literal characters before it, then finds where the field begins
;; and ends (BEGFD, ENDFD) and counts its parts: digits before and after the point (VF, NF), a + or - (POSP, SNO),
;; ^^^^ (FESP), a floating $ (DOLR), = or > (CHSN), and its width CFORM. ?SYNTAX ERROR for two points, a second sign
;; or fewer than four ^. With the end-of-list flag set it only prints the remaining literal text.
ANAF = $98F2

;; ANAF's loop printing literal characters until a field starts.
GFOR = $98F5

SFUR = $9903

NONO = $990D

PCHAR = $9911

FOUN1 = $9917

FFOUN = $991C

HYO2 = $9924

;; ANAF's loop over the characters of a field.
HYO = $9927

ERO = $993E

AVF1 = $9941

;; Counts a digit position before or after the point (VF or NF, by X).
HYO1 = $994B

LLAR = $9951

EXPO = $9964

CHKK = $996A

;; Checks for a + or - in the format field and records it (POSP, SNO, ENDFD); a second sign is ?SYNTAX ERROR.
;; In: A = format character
;; Out: carry = clear if it was + or -
ISP = $997E

SPOS = $998C

TRTS = $999A

CHOM = $999B

EFO = $99A0

;; Tests A against the characters that can start a format field: + - . = > #.
;; In: A = character
;; Out: zero = set on a match, carry = clear on a match of #
COMP = $99A7

;; Tests A against . = > #.
;; In: A = character
;; Out: zero = set on a match, carry = clear on a match of #
COM1 = $99AF

;; Tests A against = > #.
;; In: A = character
;; Out: zero = set on a match, carry = clear on a match of #
COM2 = $99B3

RT = $99C0

;; INSTR function, entered after the first string and its comma have been evaluated: evaluates the second string and
;; an optional start position (default 1, ?ILLEGAL QUANTITY ERROR for 0), then searches the first string for the
;; second from that position. Both temporary strings are freed.
;; In: FAC1 = descriptor of the string to search
;; Out: FAC1 = position of the first match (1-based), or 0 if not found or the second string is empty
INSTR = $99C1

INSTR_CLOSE_PAREN = $99E9

INSTR_START_OK = $99F3

INSTR_COPY_DESC_PTRS = $99F8

INSTR_FETCH_DESCS = $9A02

INST5 = $9A19

INST6 = $9A2A

INST7 = $9A4B

INSTFD = $9A4F

INSTNF = $9A54

;; Loads a 2-byte angle in degrees from VWORK and computes its sine and cosine magnitudes with GTANG1. Used by CIRCLE,
;; MOVSPR and the angle forms of the graphics statements.
;; In: Y = offset in VWORK of the angle (low byte first)
;; Out: SINVAL, COSVAL = magnitudes of sine and cosine as fractions of 65536 ($FFFF stands for 1), ANGSGN = quadrant
;; 0-3 (only the low two bits matter for large angles)
GETANG = $9A74

;; Entry to GETANG with the angle already in registers. It divides the angle by 90 to get the quadrant and remainder
;; r, then stores sin(r) and sin(90-r) into SINVAL and COSVAL, swapped in the odd quadrants; the signs are applied
;; later by ANGMLT from ANGSGN.
;; In: A = angle low byte, Y = angle high byte (degrees, 0-33023: the loop treats the high byte as signed, so larger
;; angles come out wrong)
;; On exit: SINVAL, COSVAL, ANGSGN as for GETANG.
GTANG1 = $9A77

GETAN1 = $9A79

;; Looks up the sine of an angle of 0 to 90 degrees: the ANGVAL entry for the tens digit plus the units digit times
;; the matching INCVAL step (linear interpolation). Stores the result in SINVAL when ANGSGN is odd, else in COSVAL.
;; In: A = angle 0-90, ANGSGN
GETAN2 = $9A94

GETAN3 = $9A96

GETAN4 = $9AA9

GETAN5 = $9ABA

GETAN6 = $9AC5

;; Multiplies a signed 2-byte integer by the sine or cosine of the angle set up by GETANG, giving the result its sign
;; from the quadrant in ANGSGN. A trig value of $FF00 or more is treated as exactly 1 and the integer is returned
;; unchanged.
;; In: carry = clear for sine, set for cosine, X = offset in VWORK of the integer, SINVAL, COSVAL, ANGSGN
;; Out: Y/A = signed product (Y high), VWORK+X = absolute value of the integer unless the factor was 1
;; Keeps: X
ANGMLT = $9ACE

ANGM10 = $9AD4

ANGM20 = $9AEA

ANGM30 = $9AED

;; Multiplies the four distances XDIST1, YDIST1, XDIST2, YDIST2 in place by the sine or cosine of the current angle,
;; choosing for each one from the next high bit of A (0 = sine, 1 = cosine). Used by CIRCLE to rotate its radii.
;; In: A = selector bits 7-4 for the four distances, SINVAL, COSVAL, ANGSGN
ANGDST = $9AF3

ANGD10 = $9AF8

ANGD20 = $9B0B

;; The RDOT(n) function: n = 0 returns the pixel cursor's x coordinate (XPOS), 1 its y coordinate (YPOS), 2 the color
;; source of the pixel there (0-1 in hires, 0-3 in multicolor, 0 if the cursor is off the screen). Any other n is an
;; illegal quantity error.
;; In: FAC1 = n
;; Out: FAC1 = result
RDOT = $9B0C

RDOT_COLOR = $9B18

RDOT_FLOAT_COLOR = $9B20

RDOT_POSITION = $9B23

;; Draws a line from XPOS/YPOS to XDEST/YDEST with the Bresenham method, plotting every point with GPLOT in the color
;; source COLSEL. Called by DRAW, BOX and CIRCLE, and through the jump table entry JDRAWLN.
;; In: XPOS, YPOS, XDEST, YDEST, COLSEL
;; Out: XPOS/YPOS = XDEST/YDEST (the last point plotted)
DRAWLN = $9B30

DRW01 = $9B34

DRW02 = $9B49

DRW03 = $9B51

DRW04 = $9B54

;; Main loop of DRAWLN: plot the current point, count down the steps along the major axis, step the minor axis when
;; the error term is not negative, and step the major axis.
DLOOP = $9BA5

DRW05 = $9BC1

DRW06 = $9BCF

;; Adds the step direction (0, 1 or -1, from XYSGN) to the x or y coordinate of the pixel cursor.
;; In: X = 0 for XPOS, 2 for YPOS
;; Out: Y = 0, zero = set
DRWINC = $9BEA

DRWIN1 = $9BED

;; Plots the point at XPOS/YPOS in the color source COLSEL. When WIDTH or FILFLG is nonzero the point to its right is
;; plotted too, for double-width lines; XPOS is left unchanged. Also reached through the jump table entry JGPLOT.
;; In: XPOS, YPOS, COLSEL, WIDTH, FILFLG
GPLOT = $9BFB

GPLOT_PLOT_RIGHT = $9C0B

GPLOT_UNDO_XPOS_LOW = $9C16

;; Plots one point at XPOS/YPOS, ignoring the line width. Points off the screen are skipped. It first sets the color
;; of the 8x8 cell with DOCOLR, then sets or clears the pixel's bit (hires) or bit pair (multicolor, pair value =
;; COLSEL, using COLVAL). On entry: XPOS, YPOS, COLSEL, _GRAPHM bit 7 = multicolor.
PLOT01 = $9C19

PLOT10 = $9C3D

PLOT20 = $9C40

PLOTGO = $9C42

PLOT30 = $9C43

;; Reads the pixel at XPOS/YPOS and compares it with a color source, for PAINT and RDOT. With STOPNB bit 7 clear the
;; test is against COLSEL; with it set the test is whether the pixel differs from the background.
;; In: XPOS, YPOS, COLSEL, STOPNB
;; Out: carry = set if the point is off the screen, otherwise clear with A = pixel value (0-1 hires, 0-3 multicolor)
;; and zero = set when it matches COLSEL (STOPNB clear) or when it is not background (STOPNB set)
READPT = $9C49

READLP = $9C56

READL1 = $9C65

READL3 = $9C6D

READGO = $9C6F

;; Gives the 8x8 cell at a row and column the color of the current color source: background (hires only) and
;; foreground go into the low and high nybble of the video matrix at $1C00, multicolor 1 into its low nybble from
;; FG_MC1, and multicolor 2 into color RAM at $D800 from MULTICOLOR_2. For the color RAM write it selects bank 15 in
;; the MMU (left that way) and clears bit 0 of the 8502 port around the store with interrupts off. With source 0 in
;; multicolor mode nothing is written.
;; In: X = row, Y = column, COLSEL, FG_BG, FG_MC1, MULTICOLOR_2, _GRAPHM
;; Out: GRAPNT = start of the row in the video matrix (or in color RAM for source 3)
;; Keeps: X, Y
DOCOLR = $9C70

DOCOLR_NOT_BACKGROUND = $9C86

DOCOLR_SET_LOW_NYBBLE = $9C8D

DOCOLR_FOREGROUND = $9C9A

DOCOLR_MULTICOLOR_2 = $9CAC

;; High bytes of the start addresses of the 25 rows of the graphics video matrix at $1C00, 40 bytes per row. The low
;; bytes come from the screen editor's _LDTB2, which are the same because both matrices start on a page boundary.
GRAPHIC_LDTB1 = $9CCA

;; Converts XPOS/YPOS into a bit-map address and bit mask with DIVPOS and GETPS1.
;; In: XPOS, YPOS, _GRAPHM
;; Out: carry = set if off the screen, otherwise clear with GRAPNT = address of the cell's top byte in the bit map at
;; $2000, Y = line within the cell (0-7), A = mask of the pixel's bit (hires) or bit pair (multicolor), X = index of
;; the pixel's last bit (0-7)
GETPOS = $9CE3

;; Entry to GETPOS for a row and column already found by DIVPOS: computes the bit-map address as 8 times the matching
;; text screen address, then the line in the cell and the bit mask.
;; In: X = row, Y = column, XPOS, YPOS, _GRAPHM
;; On exit: As for GETPOS.
GETPS1 = $9CE8

GRPOS3 = $9D0E

GRPRTS = $9D1B

;; Masks for the eight pixels of a bit-map byte, leftmost ($80) first. Also used by SPRDEF and PLAY.
RBITS = $9D1C

;; Converts XPOS/YPOS into a cell row and column: column = x / 8 in hires (x / 4 in multicolor), row = y / 8. On
;; entry: XPOS, YPOS, _GRAPHM bit 7 = multicolor.
;; Out: carry = set if the point is off the screen, otherwise clear with X = row (0-24), Y = column (0-39)
DIVPOS = $9D24

DIVPOS_CHECK_COLUMN = $9D34

DIVPOS_OUT_OF_RANGE = $9D48

;; Applies the SCALE factors to a coordinate pair when scaling is on: the x value is multiplied by SCALE_X and the y
;; value by SCALE_Y, both fractions of 65536.
;; In: X = offset in VWORK of the x,y pair, SCALEM
;; Out: VWORK+X..+3 = scaled pair, X = advanced by 4 if scaling is on, unchanged if off
SCALXY = $9D4A

;; Multiplies one 2-byte coordinate in VWORK by a scale fraction with TWOBYT and stores it back.
;; In: Y/A = fraction (Y high), X = offset in VWORK
;; Out: X = X + 2
DOSCAL = $9D5A

SCLRTS = $9D66

;; Adds or subtracts a VWORK word to or from Y/A.
;; In: carry = clear to add, set to subtract, Y/A = first value (Y high), X = offset in VWORK of the second
;; Out: Y/A = result
DOTWO2 = $9D67

;; Adds two VWORK words with ADDTWO when carry is clear, or subtracts them with SUBTWO when carry is set.
;; In: carry, Y = offset of the first value, X = offset of the second
;; Out: Y/A = result
DOTWO = $9D6B

;; Adds the VWORK word at offset Y to the one at offset X.
;; In: Y, X = offsets in VWORK
;; Out: Y/A = sum (Y high)
;; Keeps: X
ADDTWO = $9D6D

;; Adds the VWORK word at offset X to Y/A.
;; In: Y/A = value (Y high), X = offset in VWORK
;; Out: Y/A = sum
;; Keeps: X
ADDTW2 = $9D70

;; Subtracts the VWORK word at offset X from the one at offset Y.
;; In: Y, X = offsets in VWORK
;; Out: Y/A = difference (Y high), carry = set if no borrow, negative = sign of the result
;; Keeps: X
SUBTWO = $9D7C

;; Subtracts the VWORK word at offset X from Y/A.
;; In: Y/A = value (Y high), X = offset in VWORK
;; On exit: As for SUBTWO.
;; Keeps: X
SUBTW2 = $9D7F

;; Loads the VWORK word at offset Y.
;; In: Y = offset in VWORK
;; Out: Y/A = the word (Y high)
;; Keeps: X
SETTWO = $9D8F

;; Absolute difference of two VWORK words (word at Y minus word at X).
;; In: Y, X = offsets in VWORK
;; Out: Y/A = absolute value, negative = set if the difference was negative, carry = set if no borrow
;; Keeps: X
ABSTWO = $9D99

;; Makes Y/A positive when the negative flag is set on entry.
;; In: Y/A = value, negative = its sign
;; Out: Y/A = absolute value, flags as on entry
;; Keeps: X
ABSTW2 = $9D9C

;; Negates the 2-byte value in Y/A (two's complement), keeping the processor status.
;; In: Y/A = value (Y high)
;; Out: Y/A = negated value
;; Keeps: X
INVERT = $9D9E

ABSRTS = $9DAD

;; Multiplies a signed 2-byte integer in VWORK by an unsigned 2-byte fraction of 65536, rounding the result. Used for
;; scaling and for the trig products.
;; In: Y/A = fraction (Y high), X = offset in VWORK of the integer
;; Out: Y/A = signed product, VWORK+X = absolute value of the integer
;; Keeps: X
TWOBYT = $9DAE

TWOBY1 = $9DCA

TWOBY2 = $9DDF

TWORTS = $9DEE

;; Moves the destination point XDEST/YDEST to the pixel cursor XPOS/YPOS.
DSTPOS = $9DF2

;; Copies one coordinate of XDEST/YDEST to XPOS/YPOS.
;; In: Y = 0 for x, 2 for y
DSTMOV = $9DF9

;; Reads an optional 2-byte parameter. At the end of the statement, or when the comma is followed by another comma, it
;; returns 0 and flags the default; otherwise it skips the comma (syntax error if there is none) and evaluates the
;; value. On entry: TXTPTR at the comma or the end of the statement.
;; Out: carry = set if a value was given, Y = low byte, A = high byte (both 0 for the default)
OPTWRD = $9E06

OPTWRD_DEFAULT = $9E17

OPTW99 = $9E1A

;; OPTBYT with a default of 0. On exit: As for OPTBYT.
OPTZER = $9E1C

;; Reads an optional 1-byte parameter, keeping the default in X when the statement ends here or the comma is followed
;; by another comma; otherwise it skips the comma (syntax error if there is none) and evaluates a byte.
;; In: X = default, TXTPTR at the comma or the end of the statement
;; Out: X = value, carry = set if a value was given
OPTBYT = $9E1E

;; Checks that the graphics area is allocated (ISGRAP), then reads the color source with INCOLR.
;; Out: COLSEL
GRPCOL = $9E2F

;; Reads the optional color source parameter of a graphics statement into COLSEL: default 1 (foreground), 0-3 in
;; multicolor mode, 0-1 in hires mode, illegal quantity error otherwise. The comma before it must already have been
;; skipped. On entry: TXTPTR at the parameter, _GRAPHM.
;; Out: COLSEL, X = the same value
INCOLR = $9E32

INCOL1 = $9E37

INCOL2 = $9E4C

;; Illegal quantity error exit for INCOLR.
ILLVAL = $9E4F

;; Reads an optional coordinate pair. When the statement ends or the comma is followed by another comma, the current
;; pixel cursor is copied in as the default; otherwise it skips the comma and reads the pair with INCORD.
;; In: X = offset in VWORK for the pair, TXTPTR at the comma or the end of the statement
;; Out: VWORK+X..+3 = x,y pair
INCOR2 = $9E52

INCR2A = $9E5E

INCR2C = $9E60

;; Skips a required comma and reads a coordinate pair with INCORD.
;; In: X = offset in VWORK for the pair
INCOR3 = $9E6D

;; Reads a coordinate pair for a graphics statement and turns it into an absolute, scaled position. It accepts x,y
;; with either value made relative to the pixel cursor by a leading + or -, or distance;angle, a point at that
;; distance from the cursor in the direction of the angle (0 degrees is up, angles go clockwise). Any other separator
;; is a syntax error.
;; In: X = offset in VWORK for the pair, TXTPTR at the first value
;; Out: VWORK+X..+3 = x,y pair, carry = clear
INCORD = $9E70

;; The distance;angle form of INCORD: x = XPOS + distance * sin(angle), y = YPOS - distance * cos(angle), with the
;; distance scaled separately for each axis.
DOCRD1 = $9E84

DOANG1 = $9EAD

DOANG2 = $9EC0

;; The x,y form of INCORD: reads y, scales both values, then adds XPOS or YPOS to each value that was marked relative.
DOCORD = $9ED3

DOCOR1 = $9EEE

DOCOR2 = $9EFF

;; Reads one coordinate value, noting in the next low bit of VTEMP5 whether it starts with a plus or minus sign
;; (relative), and stores it at VWORK+VTEMP4. In -04 the value is read through CORDSB_PATCH, which accepts -32768 to
;; 65535; -02 used GETWRD, which rejects negative values, so negative relative coordinates gave an illegal quantity
;; error (release note 15).
;; In: VTEMP4 = offset in VWORK, TXTPTR at the value
;; Out: VWORK+VTEMP4 = value, X = VTEMP4, VTEMP5 = shifted left with the relative flag in bit 0
CORDSB = $9F08

CRDSB1 = $9F14

;; For each color source 0-3, the bits PLOT01 clears in a multicolor byte after setting both bits of a pixel pair,
;; leaving the pair equal to the source. Also used by SPRDEF.
COLVAL = $9F25

;; Sines of 0, 10, ..., 90 degrees as fractions of 65536, stored high byte first; 90 degrees is $FFFF.
ANGVAL = $9F29

;; Sine increase per degree within each 10-degree step of ANGVAL, as fractions of 65536, high byte first.
INCVAL = $9F3D

;; Allocates the graphics area for GRAPHIC 1-4 and SPRDEF, if it is not allocated already: moves the BASIC program
;; from $1C00 up by $2400 bytes to $4000, freeing the video matrix at $1C00 and the bit map at $2000. It raises
;; TXTTAB, TEXT_TOP and DATPTR, then falls into SETH30. Out of memory error if the moved program would pass MAX_MEM_0.
;; The low-byte part of that test compares Y, which nothing sets to the program's end, so the test is not exact when
;; the high bytes are equal.
;; In: MVDFLG
;; Out: MVDFLG = $FF
SETHIR = $9F4F

SETHIR_CHECK_ROOM = $9F54

SETHIR_NO_ROOM = $9F6A

SETHIR_MOVE_TEXT = $9F6D

SETHIR_MOVE_LOOP = $9F92

SETHIR_DEC_POINTERS = $9F9A

SETHIR_DEC_DEST_LOW = $9FA0

SETHIR_DEC_SOURCE_LOW = $9FA8

SETHIR_RAISE_POINTERS = $9FB2

;; Common tail of SETHIR and CLRHIR: relinks the program and, when a program is running, moves TXTPTR, OLDTXT, ERRTXT
;; and the text pointers in the FOR, DO and GOSUB entries of the run-time stack by $2400 up or down to follow the
;; moved text.
;; In: MVDFLG = $FF after allocation, 0 after release
SETH30 = $9FC7

SETH30_ADJUST_TXTPTRS = $9FD9

SETH40 = $9FF2

SETH45 = $9FFE

SETH50 = $9FFF

SETH60 = $A010

SETH70 = $A017

;; Releases the graphics area (GRAPHIC CLR) if it is allocated: moves the program from $4000 back down to $1C00 a page
;; at a time, lowers TXTTAB, TEXT_TOP and DATPTR by $2400, and goes to SETH30 to fix the remaining pointers.
;; In: MVDFLG
;; Out: MVDFLG = 0
CLRHIR = $A022

CLRHIR_MOVE_TEXT = $A027

CLRHIR_MOVE_LOOP = $A037

;; Moves one text pointer in a run-time stack entry by $2400: adds $24 to its high byte when the graphics area has
;; just been allocated, subtracts it after release. The choice is made with BIT MVDFLG, which also ANDs in the pointer
;; byte, so it relies on that byte never being 0.
;; In: FNDPNT = stack entry, Y = offset of the pointer's high byte, MVDFLG
ADDOFF = $A062

ADDOFF_ADD = $A06E

;; Gives a NO GRAPHICS AREA error unless the graphics area is allocated.
;; In: MVDFLG
ISGRAP = $A074

;; NO GRAPHICS AREA error exit.
ISGRER = $A079

;; Runs the CATALOG and DIRECTORY statements (both keywords dispatch here). It accepts only a file pattern, a drive
;; and a unit, opens the directory as a program file (logical file DOSLFN, secondary address $60, name "$", "$d" or
;; "$d:pattern") and prints each entry as its block count followed by the rest of the line, until the drive reports an
;; end or STOP is pressed.
CATALOG = $A07E

;; Picks the length of the "$" template: 1 item with no drive or pattern, 2 with a drive only, 4 with a pattern.
CATALOG_PARMS_OK = $A08A

DCAT1 = $A099

DCAT2 = $A09A

;; The directory file is open: makes it the input channel and starts reading.
DCAT_OPENED = $A0BD

;; Reads Y little-endian words and keeps the last in T4: 3 for the first entry (load address, link, and the line
;; number, the drive number in the disk header), 2 for each later one (link, block count).
DCAT3 = $A0C7

DCAT_READ_WORD = $A0CA

;; Copies the entry's text to the screen up to its zero terminator.
DCAT4 = $A0F3

;; Ends a printed entry with a carriage return and goes on to the next one unless STOP is pressed.
DCAT5 = $A105

DCAT9 = $A113

;; Restores the default channels and closes the directory file.
DCAT10 = $A114

;; Runs DOPEN #lfn,"name"[,Ddrive][,Uunit][,Lreclen or W]. The file number and name are required; it takes a free
;; secondary address from FNDSCA and sends "[@]d:name" (sequential read), or with W or L the longer form "d:name,W,S"
;; or "d:name,L,"+length.
DOPEN = $A11D

;; Runs APPEND #lfn,"name"[,Ddrive][,Uunit]: like DOPEN without the record or replace options, it opens the file with
;; the "d:name,A" template so that writes go to its end.
APPEND = $A134

;; Shared tail of DOPEN and APPEND: builds the name and file parameters with SENDP and opens the file. In -04 an error
;; from the open is reported through DOPEN_PATCH. In -02 the code was SEC and JMP K_CLOSE, which never reported an
;; open error such as FILE OPEN for a file number already in use, and called CLOSE with whatever OPEN left in A
;; (release note 16).
;; In: X = number of template items, Y = template offset (FOPN or FAPN)
DOP2 = $A143

;; Finds the lowest secondary address from $62 to $6E that no open file uses, through the Kernal LKUPSA call, and
;; stores it in DOSSA. Raises TOO MANY FILES when all are in use.
;; Out: Y = DOSSA = the free secondary address
FNDSCA = $A157

FSCA10 = $A159

FSCA20 = $A16A

;; Runs DCLOSE [#lfn][,Uunit]: clears the cached disk status, then closes the one logical file given, or every file
;; open on the unit (default 8). If both are given the file number wins and the unit is ignored.
DCLOSE = $A16F

;; Closes every file open on the device in DOSFA with the Kernal CLOSE_ALL call. Also used by DCLEAR and BACKUP.
;; In: DOSFA = device number
DCLALL = $A183

;; Runs DSAVE "[@]name"[,Ddrive][,Uunit]: saves the BASIC program text from bank 0 to disk, through SAVE's code.
DSAVE = $A18C

;; Runs DVERIFY: sets the verify flag and shares DLOAD's code.
DVERIFY = $A1A4

;; Runs DLOAD "name"[,Ddrive][,Uunit]: loads a program to the start of BASIC text with secondary address 0, through
;; LOAD's code (CLD10). DVERIFY enters here with VERCK = 1.
DLOAD = $A1A7

;; Runs BSAVE "[@]name"[,Ddrive][,Uunit][,Bbank],Pstart TO Pend: saves memory from start up to but not including end
;; in the given bank (default the BANK setting). Both addresses are required (SYNTAX ERROR without them), and end must
;; be above start (ILLEGAL QUANTITY).
BSAVE = $A1C8

;; Both addresses were given: compares end with start.
BSAVE_CHECK_RANGE = $A1DD

;; Sets up the save name, the bank and the start pointer in HIGHDS, then saves through SAVENB.
BSAVE_RANGE_OK = $A1F1

;; End is not above start: ILLEGAL QUANTITY.
BSAVE_BAD_RANGE = $A215

;; Runs BLOAD "name"[,Ddrive][,Uunit][,Bbank][,Pstart]: loads a file into the given bank, at its own load address or
;; at start when P is given.
BLOAD = $A218

;; The load part of BLOAD, also called by BOOT with a filename. Uses secondary address 0 (load at DOSOFL) when a start
;; address was given, else $FF (load where the file says). Kernal and I/O errors are reported as BASIC errors.
;; In: DOSOFL = start address or $FFFF, DOSBNK = bank, file parameters from DOSPRX
;; Out: carry = clear (on error it does not return)
BLOAD_1 = $A21F

;; Stores the secondary address chosen for the load (0 relocates, $FF uses the file's own address).
BLOAD_SET_SA = $A234

;; The load did not fail outright: any status bit other than end of file gives LOAD ERROR.
BLOAD_CHECK_STATUS = $A25B

BLOAD_OK = $A265

;; Runs HEADER "name"[,Iid][,Ddrive][,Uunit]: closes all files, asks ARE YOU SURE? in direct mode, and sends "Nd:name"
;; (a quick clear of a formatted disk) or "Nd:name,id" (a full format). It then reads the drive's status, and in
;; direct mode a status of 20 or more gives BAD DISK.
HEADER = $A267

;; Sends the format command and reads the status back.
HEADER_SEND = $A286

;; Common exit: the user answered no, a program is running, or the status was fine.
HEADER_DONE = $A2A0

;; Runs SCRATCH "pattern"[,Ddrive][,Uunit]: asks ARE YOU SURE? in direct mode, sends "Sd:pattern", reads the status
;; back and, in direct mode, prints it (for example 01, FILES SCRATCHED,01,00).
;; Also: SCRATCH (M128)
SCRATC = $A2A1

;; Prints the status string from bank 1 up to its zero terminator.
SCRATC_PRINT_STATUS = $A2C1

SCRATC_STATUS_END = $A2CE

;; Exit of SCRATCH.
SCRATC_DONE = $A2D3

;; Shared SYNTAX ERROR exit (used by HEADER).
REC5 = $A2D4

;; Runs RECORD #lfn,record[,byte]: positions a relative file opened as lfn. It looks the file up to find its secondary
;; address and device, then sends "P"+chr(sa)+record low+record high+byte over the command channel (secondary address
;; 15) with TRANS. The byte position defaults to 1 and must be 1 to 254. The file number and position must not be 0,
;; and a file number that is not open gives FILE NOT FOUND (not FILE NOT OPEN).
RECORD = $A2D7

;; ILLEGAL QUANTITY exit of RECORD.
REC4 = $A31A

;; FILE NOT FOUND exit of RECORD, taken when the file number is not open.
REC6 = $A31D

;; Runs DCLEAR [Ddrive][,Uunit]: sends the initialize command "Id" to the drive and then closes every file open on
;; that unit. It accepts the other parameters without checking them; bank and address parameters give SYNTAX ERROR
;; (DOSPAR forbids them).
DCLEAR = $A322

;; Runs COLLECT [Ddrive][,Uunit]: closes all files and sends the validate command "V" or "Vd".
COLLECT = $A32F

;; Sends the validate command.
COLLECT_SEND = $A343

;; Runs COPY [Dsrc,]"src" TO [Ddst,]"dst" and COPY Dsrc TO Ddst: copies one file, or with two drives and no names
;; every file, using "Cd2:dst=d1:src". With empty names SENDP drops the colons, giving "Cd2=d1".
DCOPY = $A346

;; Names were given: both names are required.
DCOPY_FILES = $A355

;; Sends the copy command.
DCOPY_SEND = $A35C

;; Runs CONCAT "src" TO "dst": appends the first file to the second with "Cd2:dst=d2:dst,d1:src".
CONCAT = $A362

;; Runs RENAME "old" TO "new"[,Ddrive][,Uunit]: sends "Rd:new=d:old".
RENAME = $A36E

;; Runs BACKUP Dsrc TO Ddst[,Uunit]: both drives are required. After ARE YOU SURE? in direct mode it closes the unit's
;; files and sends the duplicate command "Ddst=src" (for dual drives).
BACKUP = $A37C

;; Both drives given: asks for confirmation.
BACKUP_CONFIRM = $A38A

;; Confirmed: closes the unit's files and builds the duplicate command.
BACKUP_SEND = $A390

;; Builds a disk command with SENDP and sends it as the name of an OPEN to the command channel (logical file DOSLA,
;; secondary address DOSSA, normally 15). The file is then closed with carry set, the C128 Kernal's special close that
;; drops it from the tables without sending a close to the drive. An error from the open is reported as a BASIC error.
;; In: A = number of template items, Y = template offset
TRANS = $A397

;; The -04 fix for DOPEN and APPEND (release note 16), also the tail of TRANS: returns if the open worked, else
;; reports the Kernal error.
;; In: carry = set if OPEN failed, A = Kernal error number
DOPEN_PATCH = $A3B2

;; Reports the Kernal error in A through EREXIT.
DOPEN_PATCH_ERROR = $A3B5

;; Default values copied to DOSOFL..DOSSA before each parse: start and end addresses $FFFF (not given), logical file
;; DOSLFN, unit 8 and secondary address $6F (the command channel).
DOSTBL = $A3B8

;; Disk parameter parser entry that forbids the bank, start and end address parameters (it goes on into DOSPRS's LDX
;; #$FF); callers check the rest with the CHK routines.
DOSPAR = $A3BF

;; Disk parameter parser entry that forbids every extended parameter (bank, start and end address).
;; In: A = PARSTS bits to forbid
DOSPRS = $A3C1

;; The disk command parser. It clears the DOS work area, loads the defaults from DOSTBL and the bank from
;; CURRENT_BANK, then parses the statement's parameters: #lfn, W, L reclen, R (ignored), D drive, U unit, ON U/ON B, B
;; bank, P start, I id, a filename in quotes or parentheses, and after TO a second drive, unit and filename or the end
;; address P. Each parameter sets a bit in PARSTS (1 name 1, 2 name 2, 4 lfn, 8 unit, $10 drive 1, $20 drive 2, $40
;; record length, $80 "@" replace) or PARSTX (1 bank, 2 start, 4 end). A repeated parameter (other than U, where the
;; last one wins) or one in the forbidden masks gives SYNTAX ERROR.
;; In: A = PARSTS bits to forbid, X = PARSTX bits to forbid
;; Out: A = PARSTS, X = PARSTX
DOSPRX = $A3C3

DOS01 = $A3CE

DOS02 = $A3D6

;; End of the parameter list: checks the two forbidden masks pushed on entry against PARSTX and PARSTS.
;; Out: A = PARSTS, X = PARSTX
DONE = $A3EA

;; Dispatches on the first character of a parameter in the first part of the list (before TO).
;; In: A = current character
PARSE1 = $A3F8

PARSE1_NOT_START = $A41F

;; A quote or parenthesis starts the first filename.
PARSE1_NAME = $A42E

;; "R" is accepted and skipped (reading is the default anyway).
GO_DELIM1 = $A431

ON1 = $A437

SAV60 = $A43A

UNIT1 = $A43D

DBANK1 = $A442

;; Handles #lfn: a file number from 1 to 255 into DOSLA.
LOGADR = $A447

DN20 = $A45A

;; Handles W (write a sequential file) and L reclen (relative file, length 1 to 254 into DOSRCL). Both set PARSTS bit
;; $40.
;; In: A = "W" or "L"
RECLEN = $A45D

RECLEN_GET_LENGTH = $A46D

RECON = $A47B

;; Handles D drive: drive 0 or 1 into both DOSDS1 and DOSDS2.
DRV1 = $A47F

TACKY1 = $A493

QTYER2 = $A495

;; Handles I followed by two characters taken raw from the program text as the disk ID for HEADER. It may appear only
;; once.
IDENT = $A498

;; Handles P start: a 16-bit start address into DOSOFL.
DOFFL = $A4B4

DLIMX1 = $A4C4

;; Handles P end after TO: a 16-bit end address into DOSOFH.
DOFFH = $A4CA

;; Handles the first filename: stores its length in DOSF1L and copies the text from bank 1 into SAVRAM, where RSFN
;; reads it.
NAME1 = $A4DC

NAME1_COPY = $A4E6

;; Records a parsed first-part parameter in PARSTS and looks for what follows.
;; In: A = PARSTS bit to set
DEL1 = $A4F7

;; After a first-part parameter: end of statement finishes, a comma starts another first-part parameter, ON starts ON
;; U/ON B, TO starts the second part.
DELIM1 = $A4FB

DONE1 = $A500

NEXT6 = $A503

NEXT6A = $A50A

;; After TO: P starts the end address, anything else is parsed by PARS22.
NEXT6B = $A510

NXXX = $A519

;; Parses the next parameter of the second part (after TO).
PARSE2 = $A523

;; Second-part dispatch: D drive, ON, U unit, a quoted or parenthesized second filename. Any other character falls
;; into DRV2, so it is skipped and treated as if it were D.
;; In: A = current character
PARS22 = $A526

;; Handles a second drive number (0 or 1) into DOSDS2.
DRV2 = $A53A

ON2 = $A54D

UNIT2 = $A553

;; Handles the second filename: length in DOSF2L and address in DOSF2A (in bank 1, read later by RDFN).
NAME2 = $A558

;; Records a second-part parameter in PARSTS and looks for a comma, ON or U, or the end of the statement.
;; In: A = PARSTS bit to set
DEL2 = $A568

SAV61 = $A57D

QTYERR = $A57F

;; Handles the ON keyword in a disk statement: ON B bank or ON U unit.
;; Out: A = PARSTS bit to set (8 for a unit, 0 for a bank)
ON = $A582

;; Reads a unit number from 4 to 30 into DOSFA, else ILLEGAL DEVICE NUMBER.
;; Out: A = 8 (the unit bit for PARSTS), zero = clear
UNIT = $A58D

;; Reads a bank number from 0 to 15 into DOSBNK and sets PARSTX bit 0 ($01).
;; Out: A = 0, zero = set
DBANK = $A59E

;; SYNTAX ERROR exit for the parser.
SNER = $A5B6

;; Evaluates a filename string expression. An empty string gives MISSING FILE NAME. A leading "@" is removed and sets
;; PARSTS bit $80. A name longer than 16 characters gives STRING TOO LONG, even when the extra characters are a file
;; type suffix such as ",P" that the drive would accept.
;; In: A = PARSTS bit for this name (1 or 2), for the repeat check
;; Out: A = length, X = address low, Y = address high (the string is in bank 1)
NEWNAM = $A5B9

;; Checks the name length and returns its address.
;; In: X = length
LENCHK = $A5DD

;; MISSING FILE NAME error.
ERR_MFN = $A5E7

;; ILLEGAL DEVICE NUMBER error.
ERR_ILD = $A5EA

;; STRING TOO LONG error for a filename over 16 characters.
ERRLEN = $A5ED

;; Skips the parameter's letter and reads a byte value, either a plain number or a parenthesized expression.
;; Out: X = value
GETVAL = $A5F2

;; GETVAL without the skip: the value starts at the current character.
;; In: A = current character, flags as CHRGOT left them
;; Out: X = value
GTVL2 = $A5F5

GTVL2_NUMBER = $A602

;; Skips the parameter's letter and reads a 16-bit address, either a plain number or a parenthesized expression.
;; Out: Y = low byte, A = high byte, POKER = value
GETOFF = $A605

GETOFF_NUMBER = $A61A

;; Gives SYNTAX ERROR if any of the given bits is already set in PARSTS, which catches a parameter given twice.
;; In: A = bits to test
PRMRPT = $A61D

;; Like PRMRPT for the extended parameters in PARSTX.
;; In: A = bits to test
PRXRPT = $A622

;; Templates for the disk command strings. Plain bytes are copied; the X codes stand for the drive numbers, filenames,
;; "@", the ID, the record type and length, and the RECORD bytes. Each command's F constant is the offset of the byte
;; before its first item, and some commands share items (APPEND ends CONCAT's template).
TABLD = $A627

;; Builds a disk command or filename from a TABLD template into DOSSTR, then sets it as the Kernal file name and sets
;; the logical file, unit and secondary address from DOSLA, DOSFA and DOSSA. It first clears the cached disk status.
;; In: A = number of template items, Y = template offset (one before the first item)
;; Out: A = length of the built string
SENDP = $A667

;; Gets the next template item and expands it.
SDP1 = $A671

SDP2 = $A6A5

SDP3 = $A6AE

;; Turns a drive number into its digit.
SDP4 = $A6B5

;; Stores one byte of the built string.
SDP5 = $A6B7

;; Branch-range step to RDFN.
GORDFN = $A6BD

;; All items done: passes the string to SETNAM and the file parameters to SETLFS.
TRANR = $A6BF

;; Template item: the secondary address of the RECORD file. A secondary address of 0 is not sent; the code then falls
;; into RFAT.
RSCA = $A6D6

;; Template item: "@" when the name had the replace prefix, else nothing.
RFAT = $A6DB

RFATA = $A6E1

;; Template item: the two disk ID characters.
RID = $A6E5

;; Template item for DOPEN's mode: "L" for a relative file, else "W" with DOSRCL set to "S" so that the next item
;; gives the sequential type.
RWRT = $A6F1

RWRT_SEQUENTIAL = $A6FA

;; Template item: the RECORD record number, low byte then high byte.
RDCN = $A703

;; Template item: the first filename from SAVRAM. An empty name also removes the character before it (the colon).
RSFN = $A70D

RSFN_COPY = $A714

;; Template item: the second filename, read from bank 1. An empty name also removes the colon before it.
RDFN = $A723

RDFN_COPY = $A734

;; Removes the last stored byte (the colon before an empty name).
RDRT0 = $A745

RDRT1 = $A746

;; Checks that only name 1, unit and drive 1 were given and that name 1 is present.
;; In: A = PARSTS
;; Out: A = PARSTS
CHK1 = $A749

;; SYNTAX ERROR exit of the CHK routines.
CHKER1 = $A74D

;; Checks that name 1 is present.
;; Out: A = PARSTS
CHK2 = $A750

;; Checks that only a unit and drive 1 were given.
;; In: A = PARSTS
;; Out: A = 0
CHK3 = $A75B

;; Checks that no "@", record length or file number was given, then that both names are present.
;; In: A = PARSTS
;; Out: A = PARSTS
CHK4 = $A760

;; Checks that both names are present.
;; In: A = PARSTS
;; Out: A = PARSTS
CHK5 = $A766

;; Checks that name 1 and a file number are present.
;; In: A = PARSTS
;; Out: A = PARSTS
CHK6 = $A76F

;; Reads the drive's status into the DS$ buffer. If DS$ has no string yet it takes 40 bytes of string space in bank 1
;; and marks them as owned by DSDESC. It then opens the command channel of DOSFA (unit 8 if none), reads characters up
;; to the carriage return and ends them with a zero. The zero terminator goes after the last character, so a status of
;; 40 or more characters would overwrite the low byte of the string's back pointer (then set to the zero terminator);
;; real drive messages are shorter. Called by DS and DS$ through CHKDS, and by HEADER and SCRATCH.
;; In: DOSFA = unit
ERRCHL = $A778

ECHKS = $A795

EREAD = $A79F

LOOP1 = $A7B7

;; Ends the status string with a zero, restores the default channels and closes the command channel with carry set
;; (dropped from the tables without a close sent to the drive).
ERREND = $A7C8

;; CHKIN to the command channel failed: closes it, clears DS$ and reports the Kernal error.
;; In: A = Kernal error number
ERRBAD = $A7D5

;; In direct mode prints ARE YOU SURE?, reads the typed line and tests its first character. In a running program it
;; does not ask.
;; Out: zero = set to go ahead (answer starting with Y, or a program is running)
ARE_YOU_SURE = $A7E1

ANS1 = $A7FD

ANS2 = $A806

ANS3 = $A80A

;; Forgets the cached disk status: if DS$ holds a string, marks its 40-byte area in bank 1 as garbage for the
;; collector, then sets the DS$ length to 0 so that the next DS or DS$ reads the drive again.
;; Keeps: X, Y
OLDCLR = $A80D

OLDCLR_RESET = $A820

;; The text "KEY n," stored backwards, printed by the KEY listing with the key digit put in.
PREAMB = $A82A

;; Prints A as a decimal number; used by the KEY listing.
;; In: A = value
;; Keeps: Y
PRTDEC = $A830

;; Patch used by RETURN and LOOP when they restore the line number from the stack: stores the high byte and, when it
;; is $FF (the GOSUB or DO was in direct mode), also clears RUNMOD so that BASIC is back in direct mode.
;; In: A = saved CURLIN high byte, Y = stack index
;; Out: Y = Y - 1
RETPAT = $A83B

RETPA1 = $A844

;; Selects the BASIC system configuration (bank 15: RAM 0, BASIC and Kernal ROMs, I/O) in the MMU before calls to the
;; Kernal or I/O accesses.
;; Keeps: A, X, Y
PUT_IO_IN_MAP = $A845

;; BASIC's part of the IRQ, reached from the Kernal through the jump at the start of BASIC. A nested call returns at
;; once. It copies the saved sprite positions into the VIC, moves the sprites set moving by MOVSPR, then handles
;; collisions and the light pen, PLAY note durations and SOUND sweeps.
BASIC_IRQ = $A84D

BASIC_IRQ_ENTER = $A853

;; Copies the 17 sprite position bytes from VIC_SAVE into the VIC.
BASIC_IRQ_COPY_VIC = $A858

;; Checks whether sprite Y is enabled and moving; its speed is the number of steps taken in this interrupt.
BASIC_IRQ_NEXT_SPRITE = $A863

;; One step of a moving sprite: updates the Y and then the X position, and flips the sprite's X high bit when X wraps.
BASIC_IRQ_MOVE_STEP = $A876

BASIC_IRQ_STEP_DONE = $A89E

BASIC_IRQ_SPRITE_DONE = $A8A3

;; Acknowledges the VIC interrupt and, for sprite-background and sprite-sprite collisions, adds the VIC collision bits
;; to VIC_SAVE+18 and +17 and sets the trip flag for COLLISION 2 or 1 when BASIC has a handler for it. For a light pen
;; interrupt it latches the pen position into VIC_SAVE+19 and +20 and sets the COLLISION 3 trip flag when enabled.
COLLISION_IRQ = $A8A6

COLLISION_IRQ_NEXT_TYPE = $A8B3

;; Tests the INTVAL bit for this collision type (bit 0 sprite-sprite, bit 1 sprite-background).
COLLISION_IRQ_TEST_ENABLE = $A8CD

COLLISION_IRQ_TYPE_DONE = $A8D5

COLLISION_IRQ_SKIP_TYPE = $A8D6

;; Counts down the duration of the note on each of the three PLAY voices by TEMPO_RATE, and when a count runs out
;; turns the voice's gate off.
MUSIC_IRQ = $A8F4

MUSIC_IRQ_NEXT_VOICE = $A8F6

MUSIC_IRQ_VOICE_DONE = $A922

;; Runs the SOUND statement's sweeps on the three voices: adds the step to the frequency, and when it passes the
;; maximum or minimum either restarts from the other end or, in oscillate mode, reverses the step. It writes the
;; frequency to the SID and turns the voice off when its duration runs out.
SOUND_IRQ = $A928

SOUND_IRQ_NEXT_VOICE = $A92A

SOUND_IRQ_VOICE_DONE = $A92F

SOUND_IRQ_STEP = $A935

;; A downward sweep went below its minimum: reverses in oscillate mode, else restarts at the maximum.
SOUND_IRQ_BELOW_MIN = $A961

SOUND_IRQ_SET_MAX = $A96F

;; An upward sweep: checks the frequency against the maximum.
SOUND_IRQ_GOING_UP = $A97E

;; An upward sweep passed its maximum: reverses in oscillate mode, else restarts at the minimum.
SOUND_IRQ_ABOVE_MAX = $A994

SOUND_IRQ_SET_MIN = $A9A2

;; Writes the frequency to the voice's SID registers and counts down its duration.
SOUND_IRQ_SET_FREQ = $A9AE

SOUND_IRQ_TIME_LO = $A9C7

SOUND_IRQ_TIME_LEFT = $A9D7

;; Negates the 16-bit sweep step of SOUND voice Y.
;; In: Y = voice
;; Keeps: X, Y
NEGATE_STEP = $A9DA

;; Common exit of the BASIC IRQ: allows the next BASIC IRQ in.
BASIC_IRQ_END = $A9F0

;; Advances one axis of a moving sprite: adds the axis rate to its accumulator in SPRITE_DATA, and on a carry moves
;; the position in VIC_SAVE up or down by one.
;; In: A = direction (bit 1 set to decrease), X = offset into SPRITE_DATA of the sprite (plus 2 for the Y axis), Y =
;; VIC_SAVE position index
;; Out: carry = set when the position wrapped past 0 or 255
;; Keeps: X, Y
SPRSUB = $A9F4

SPRSUB_DECREMENT = $AA17

SPRSUB_STORE = $AA1B

SPRSUB_DONE = $AA1E

;; Runs STASH bytes,intsa,expsa,expb: copies bytes from the BANK bank to RAM expansion bank expb, through the Kernal
;; DMA call.
STASH = $AA1F

;; Runs FETCH bytes,intsa,expsa,expb: copies from the RAM expansion to memory.
FETCH = $AA24

;; Runs SWAP bytes,intsa,expsa,expb: exchanges memory with the RAM expansion.
SWAP = $AA29

;; Shared code of STASH, FETCH and SWAP: writes the length, computer address, expansion address and expansion bank (0
;; to 15, else ILLEGAL QUANTITY) to the DMA controller and calls the Kernal DO_DMA routine with the command and the
;; current BANK.
;; In: A = DMA command ($84 stash, $85 fetch, $86 swap)
SWAP_01 = $AA2B

SWAP_01_BAD_BANK = $AA65

;; Patch for INT: rounds FAC1 by its rounding byte before taking the integer part, so INT(.9+.1) gives 1. Present in
;; both revisions.
ROUND_QINT = $AA68

;; -04 patch for PRINT USING (release note 14): when a floating "$" is followed by a comma in the format, prints the
;; fill character instead and skips the comma, so "#,##$.##" no longer prints "$,". Then sets DOLR bit 7 to mark the
;; dollar as handled. In -02 the call site only set DOLR, and this area was all $FF.
;; In: Y = format string index
;; Out: Y = index past the comma when there was one
USING_PATCH = $AA6E

USING_PATCH_RESUME = $AA7C

;; An encrypted credits text from the C128's designers. SYS 32800,123,45,6 enters a hidden loop inside FRE at $8020
;; with A = 123 as the key, X = 45 and Y = 6: each byte from $AE37+X ($AE64) on is printed after XOR with the key and
;; with a count that starts at Y - 5 and goes up by one per byte, until one decodes to 0 (the last byte, $AEFF). The
;; first byte, $AE63, holds the key 123 and is not decoded. The text credits the BASIC and Kernal software (Fred
;; Bowen, Terry Ryan, Von Ertwine) and the hardware (Bil Herd, Dave Haynie, Frank Palaia) and ends with "Link arms,
;; don't make them."
ENCODED_MESSAGE = $AE63

;; Jump table entry for AYINT: converts FAC1 to a signed 16-bit integer in FACMO (high) and FACLO, with ILLEGAL
;; QUANTITY outside -32768 to 32767.
JAYINT = $AF00

;; Jump table entry for GIVAYF: converts the signed integer in A (high) and Y (low) to a float in FAC1.
JGIVAYF = $AF03

;; Jump table entry for FOUT: converts FAC1 to a zero-terminated string at FBUFFR ($0100).
JFOUT = $AF06

;; Jump table entry for VAL_1: converts a string in bank 1 to a float in FAC1.
JVAL_1 = $AF09

;; Jump table entry for GETADR: converts FAC1 to an unsigned 16-bit value in POKER, with ILLEGAL QUANTITY outside 0 to
;; 65535.
JGETADR = $AF0C

;; Jump table entry for FLOATC: makes a float in FAC1 from the integer in FACHO (high) and FACMOH (low).
;; In: X = exponent ($90 for a 16-bit integer), carry = set for a positive value
JFLOATC = $AF0F

;; Jump table entry for FSUB: FAC1 = the bank 1 value at A (low), Y (high) minus FAC1.
JFSUB = $AF12

;; Jump table entry for FSUBT: FAC1 = ARG - FAC1.
JFSUBT = $AF15

;; Jump table entry for FADD: FAC1 = the bank 1 value at A (low), Y (high) plus FAC1.
JFADD = $AF18

;; Jump table entry for FADDT: FAC1 = ARG + FAC1.
JFADDT = $AF1B

;; Jump table entry for FMULT: FAC1 = the bank 1 value at A (low), Y (high) times FAC1.
JFMULT = $AF1E

;; Jump table entry for FMULTT: FAC1 = ARG * FAC1.
JFMULTT = $AF21

;; Jump table entry for FDIV: FAC1 = the bank 1 value at A (low), Y (high) divided by FAC1.
JFDIV = $AF24

;; Jump table entry for FDIVT: FAC1 = ARG / FAC1.
JFDIVT = $AF27

;; Jump table entry for LOG: natural logarithm of FAC1.
JLOG = $AF2A

;; Jump table entry for INT: FAC1 = INT(FAC1), still a float.
JINT = $AF2D

;; Jump table entry for SQR: square root of FAC1.
JSQR = $AF30

;; Jump table entry for NEGOP: negates FAC1.
JNEGOP = $AF33

;; Jump table entry for FPWR: loads FAC1 from A (low), Y (high) in the memory currently mapped in, then FAC1 = ARG
;; raised to FAC1.
JFPWR = $AF36

;; Jump table entry for FPWRT: FAC1 = ARG raised to FAC1.
JFPWRT = $AF39

;; Jump table entry for EXP: e raised to FAC1.
JEXP = $AF3C

;; Jump table entry for COS: cosine of FAC1 in radians.
JCOS = $AF3F

;; Jump table entry for SIN: sine of FAC1 in radians.
JSIN = $AF42

;; Jump table entry for TAN: tangent of FAC1 in radians.
JTAN = $AF45

;; Jump table entry for ATN: arctangent of FAC1.
JATN = $AF48

;; Jump table entry for ROUND: rounds FAC1 using its rounding byte FACOV.
JROUND = $AF4B

;; Jump table entry for ABS: clears the sign of FAC1.
JABS = $AF4E

;; Jump table entry for SIGN: A = 0, 1 or $FF for FAC1 zero, positive or negative.
JSIGN = $AF51

;; Jump table entry for FCOMP: compares FAC1 with the value at A (low), Y (high), read from the memory currently
;; mapped in (not bank 1); A = 0, 1 or $FF for equal, FAC1 greater or FAC1 smaller.
JFCOMP = $AF54

;; Jump table entry for RND_0: a new random number in FAC1. The negative and zero flags on entry choose the seed:
;; negative uses FAC1, zero uses the CIA 1 timers, otherwise the last random number.
JRND_0 = $AF57

;; Jump table entry for CONUPK: loads ARG from the bank 1 address in A (low), Y (high).
JCONUPK = $AF5A

;; Jump table entry for ROMUPK: loads ARG from the address in A (low), Y (high) in the memory currently mapped in.
JROMUPK = $AF5D

;; Jump table entry for MOVFRM: loads FAC1 from the bank 1 address in A (low), Y (high).
JMOVFRM = $AF60

;; Jump table entry for MOVFM: loads FAC1 from the address in A (low), Y (high) in the memory currently mapped in.
JMOVFM = $AF63

;; Jump table entry for MOVMF: rounds FAC1 and stores it at the address in X (low), Y (high).
JMOVMF = $AF66

;; Jump table entry for MOVFA: copies ARG to FAC1.
JMOVFA = $AF69

;; Jump table entry for MOVAF: copies FAC1 (rounded) to ARG.
JMOVAF = $AF6C

;; Not a callable entry: its operand gives programs the address of OPTAB, the operator priority and dispatch table.
JOPTAB = $AF6F

;; Jump table entry for DRAWLN: draws a bitmap line.
JDRAWLN = $AF72

;; Jump table entry for GPLOT: plots a bitmap point.
JGPLOT = $AF75

;; Jump table entry for CIRSUB: the circle drawing helper.
JCIRSUB = $AF78

;; Jump table entry for RUN, the statement handler.
JRUN = $AF7B

;; Jump table entry for RUNC: resets the text pointer to the start of the program and does CLR.
JRUNC = $AF7E

;; Jump table entry for CLEAR, the CLR statement handler.
;; Also: JCLR (M128)
JCLEAR = $AF81

;; Jump table entry for NEW, the statement handler.
JNEW = $AF84

;; Jump table entry for LNKPRG: rebuilds the line links of the program.
JLNKPRG = $AF87

;; Jump table entry for CRUNCH: tokenizes the line in the input buffer.
JCRUNCH = $AF8A

;; Jump table entry for FNDLIN: finds the program line numbered LINNUM.
;; Out: carry = set if the line exists
;; Also: JFNDLN (M128)
JFNDLIN = $AF8D

;; Jump table entry for NEWSTT: goes on to the next statement.
JNEWSTT = $AF90

;; Jump table entry for EVAL: evaluates one term of an expression.
JEVAL = $AF93

;; Jump table entry for FRMEVL: evaluates an expression.
JFRMEVL = $AF96

;; Jump table entry for RUN_A_PROGRAM: the part of RUN that relinks and starts a freshly loaded program.
JRUN_A_PROGRAM = $AF99

;; Jump table entry for SETEXC: marks BASIC as running a program.
JSETEXC = $AF9C

;; Jump table entry for LINGET: reads a line number from the text into LINNUM.
JLINGET = $AF9F

;; Jump table entry for GARBA2: string garbage collection.
JGARBA2 = $AFA2

;; Jump table entry for EXECUTE_A_LINE: BASIC's direct mode main loop.
JEXECUTE_A_LINE = $AFA5

;; Screen editor's character output routine (prints the character in A to the screen).
;; Also: JPRINT (M128)
_PRINT = $C00C

;; Screen editor's routine that sets the window margins, called by WINDOW.
;; Also: JWINDOW (M128)
_SET_WINDOW = $C02D

;; Screen editor's table of low bytes of the 40-column screen line addresses.
_LDTB2 = $C033

;; Screen editor's table of high bytes of the 40-column screen line addresses.
_LDTB1 = $C04C

VIC = $D000

;; VIC border color register.
VIC_BORDER = $D020

;; VIC background color register.
VIC_BACKGROUND = $D021

SID = $D400

;; First of the MMU's four preconfiguration registers (PCRA-PCRD, $D501-$D504), which BASIC loads at startup with its
;; four bank configurations.
MMU_PRECONFIG_A = $D501

;; Address (register select) port of the 8563 80-column video chip.
_8563_ADDR = $D600

;; Data port of the 8563 80-column video chip.
_8563_DATA = $D601

;; Port A of CIA 1 (keyboard columns, joystick port 2, paddle select); JOY, POT and RND(0) reach CIA 1 registers
;; through it.
D1PRA = $DC00

;; MMU configuration register, visible in every bank, which selects the current memory configuration.
;; Also: MMUCR (M128)
MMU_CONFIG_REG = $FF00

;; MMU load register A: a write switches to the configuration in PCRA, all RAM of bank 0.
SW_RAM0 = $FF01

;; MMU load register B: a write switches to the configuration in PCRB, all RAM of bank 1.
SW_RAM1 = $FF02

;; MMU load register C: a write switches to the configuration in PCRC, BASIC's normal ROM configuration over bank 0.
SW_ROM_RAM0 = $FF03

;; MMU load register D: a write switches to the configuration in PCRD, the ROM configuration over bank 1.
SW_ROM_RAM1 = $FF04

;; Kernal CLOSE_ALL: close all files on the device in A.
;; Also: JCLOSE_ALL (M128)
_CLOSE_ALL = $FF4A

;; Kernal C64_MODE: switch to C64 mode (used by GO 64).
;; Also: JC64_MODE (M128)
_GO_64 = $FF4D

;; Kernal DMA_CALL: start a RAM expansion transfer (used by FETCH, STASH and SWAP).
;; Also: JDMA_CALL (M128)
_DO_DMA = $FF50

;; Kernal BOOT_CALL: boot from a disk, used by BOOT.
;; Also: JBOOT_CALL (M128)
_BOOT_CALL = $FF53

;; Kernal PHOENIX: start function ROMs and try a disk boot, called at the end of BASIC's cold start.
;; Also: JPHOENIX (M128)
_PHENIX = $FF56

;; Kernal LKUPLA: look up an open file by logical file number.
;; Also: JLKUPLA (M128)
_LKUPLA = $FF59

;; Kernal LKUPSA: look up an open file by secondary address.
;; Also: JLKUPSA (M128)
_LKUPSA = $FF5C

;; Kernal SWAPPER: switch the active display between 40 and 80 columns.
;; Also: JSWAPPER (M128)
_SWAPPER = $FF5F

;; Kernal PFKEY: set the definition of a programmable function key, used by KEY.
;; Also: JPFKEY (M128)
_DOAKEY = $FF65

;; Kernal SETBNK: set the banks for LOAD/SAVE data (A) and filename (X).
;; Also: JSETBNK (M128)
_SET_BANK = $FF68

;; Kernal JSRFAR: call a routine in any bank, with the bank, address and registers in $02-$08; used by SYS.
;; Also: JJSRFAR (M128)
_JJSR = $FF6E

;; Kernal INDFET: read a byte from any bank through a zero-page pointer.
;; Also: JINDFET (M128)
_FETCH = $FF74

;; Kernal INDSTA: store a byte in any bank through the zero-page pointer named in _STASH_VECTOR.
;; Also: JINDSTA (M128)
_STASH = $FF77

;; Kernal PRIMM: print the zero-terminated text that follows the JSR, then return after it.
;; Also: JPRIMM (M128)
_PRIMM = $FF7D

;; Kernal SETMSG: set which kernal messages are displayed.
;; Also: JSETMSG (M128)
_SETMSG = $FF90

;; Kernal READST: read the I/O status byte.
;; Also: JREADSS (M128)
_READST = $FFB7

;; Kernal SETLFS: set logical file number, device and secondary address.
;; Also: JSETLFS (M128)
_SETLFS = $FFBA

;; Kernal SETNAM: set the filename length and address.
;; Also: JSETNAM (M128)
_SETNAM = $FFBD

;; Kernal OPEN: open a logical file.
;; Also: JOPEN (M128)
_OPEN = $FFC0

;; Kernal CLOSE: close a logical file.
;; Also: JCLOSE (M128)
_CLOSE = $FFC3

;; Kernal CHKIN: make a logical file the input channel.
;; Also: JCHKIN (M128)
_CHKIN = $FFC6

;; Kernal CKOUT: make a logical file the output channel.
;; Also: JCKOUT (M128)
_CHKOUT = $FFC9

;; Kernal CLRCH: restore the default input and output channels.
;; Also: JCLRCH (M128)
_CLRCH = $FFCC

;; Kernal BASIN: read a character from the input channel.
;; Also: JBASIN (M128)
_BASIN = $FFCF

;; Kernal BSOUT: write a character to the output channel.
;; Also: JBSOUT (M128)
_BSOUT = $FFD2

;; Kernal LOAD: load or verify a file.
;; Also: JLOAD (M128)
_LOADSP = $FFD5

;; Kernal SAVE: save memory to a file.
;; Also: JSAVE (M128)
_SAVESP = $FFD8

;; Kernal SETTIM: set the jiffy clock (used by TI$ assignment).
;; Also: JSETTIM (M128)
_SETTIM = $FFDB

;; Kernal RDTIM: read the jiffy clock.
;; Also: JRDTIM (M128)
_RDTIM = $FFDE

;; Kernal STOP: test the STOP key.
;; Also: JSTOP (M128)
_STOP = $FFE1

;; Kernal GETIN: get a character from the keyboard queue or input channel.
;; Also: JGETIN (M128)
_GETIN = $FFE4

;; Kernal CLALL: forget all open files and restore the default channels.
;; Also: JCLALL (M128)
_CLALL = $FFE7

;; Kernal SCRORG: return the size of the current window (columns and rows).
;; Also: JSCRORG (M128)
_SCREEN_ORG = $FFED

;; Kernal PLOT: read or set the cursor position.
;; Also: JPLOT (M128)
_JPLOT = $FFF0

