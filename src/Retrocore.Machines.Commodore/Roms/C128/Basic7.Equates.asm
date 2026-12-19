; COMMODORE 128 BASIC 7.0: THE EQUATES

; The constants, the zero page and storage BASIC uses, the I/O registers, and the kernal and editor entries it calls.

;; Logical file number (0) that the DOS support statements use for the files they open to the drive, such as the
;; directory read by CATALOG.
DOSLFN = $00
;; Error number 1, TOO MANY FILES.
ERRTMF = $01
;; Offset (minus one) of the CATALOG/DIRECTORY template in the DOS command template table TABLD: "$", drive, ":",
;; filename 1.
FCAT = $01
;; Processor port data register of the 8502 at $01 (cassette lines and the CAPS LOCK key sense bit on the 128).
;; Also: R8502 (M128)
_6510_DATA_REG = $01
;; Lowest second-byte value of an escaped statement token ($FE xx): 2, BANK.
LOWEST_ESC_CMD_TK = $02
;; Lowest second-byte value of an escaped function token ($CE xx): 2, POT.
LOWEST_ESC_FN_TK = $02
;; Token that the run-time stack search looks for (FOR, GOSUB or DO); SYS also uses this byte as the bank number for
;; the kernal's JSRFAR.
SRCHTK = $02
;; Bank number for the kernal's JSRFAR/JMPFAR; SYS stores the target bank here.
_BANK = $02
;; Size in bytes of a string descriptor (length plus two-byte address): 3.
STRSIZ = $03
;; High byte of the target address for the kernal's JSRFAR/JMPFAR (used by SYS).
_PCHI = $03
;; Error number 4, FILE NOT FOUND.
ERRFNF = $04
;; Low byte of the target address for the kernal's JSRFAR/JMPFAR (used by SYS).
_PCLO = $04
;; Offset (minus one) of the DOPEN template in TABLD: optional "@", drive, ":", filename 1, ",", W or L, ",", file
;; type or record length.
FOPN = $05
;; Number of bytes a GOSUB entry takes on BASIC's run-time stack: 5.
LENGOS = $05
;; Status register passed to and returned from a SYS call (via JSRFAR); RREG reads it.
;; Also: S_REG (M128)
_S_REG = $05
;; Accumulator passed to and returned from a SYS call; RREG reads it.
;; Also: A_REG (M128)
_A_REG = $06
;; X register passed to and returned from a SYS call; RREG reads it.
;; Also: X_REG (M128)
_X_REG = $07
;; Error number 8, MISSING FILE NAME.
ERR_MISSING_FNAME = $08
;; Y register passed to and returned from a SYS call; RREG reads it.
;; Also: Y_REG (M128)
_Y_REG = $08
;; Scan delimiter character used while searching text (for example the character that ends a DATA item or string);
;; shares its byte with INTEGR.
CHARAC = $09
;; Error number 9, ILLEGAL DEVICE NUMBER.
ERR_ILLEGAL_DEVICE = $09
;; One-byte integer work location, the same byte as CHARAC.
INTEGR = $09
;; Width of a PRINT comma zone in characters: 10.
COLUMN_WIDTH = $0A
;; Second scan delimiter, used together with CHARAC when scanning strings and statements (for example the closing
;; quote).
ENDCHR = $0A
;; Error number 10, NEXT WITHOUT FOR.
ERRNF = $0A
;; Highest second-byte value of an escaped function token: POINTER_TK (10).
HIGHEST_ESC_FN_TK = $0A
;; ASCII line feed, $0A.
LF = $0A
;; Second byte of the escaped function token for POINTER: 10.
POINTER_TK = $0A
;; Error number 11, SYNTAX.
ERRSN = $0B
;; Screen column saved for the TAB and SPC calculations of PRINT.
TRMPOS = $0B
;; Error number 12, RETURN WITHOUT GOSUB.
ERRRG = $0C
;; LOAD/VERIFY flag passed to the kernal: 0 for load, nonzero for verify.
VERCK = $0C
;; General counter, for example the buffer index during tokenizing and the dimension count when an array is located.
COUNT = $0D
;; ASCII carriage return, $0D.
CR = $0D
;; Error number 13, OUT OF DATA.
ERROD = $0D
;; Offset (minus one) of the CONCAT template in TABLD: "C", drive 2, ":", filename 2, "=", drive 2, ":", filename 2,
;; ",", followed by the source file.
FCONC = $0D
;; Flag set while a DIM statement is creating an array, so the variable lookup creates rather than complains.
DIMFLG = $0E
;; Error number 14, ILLEGAL QUANTITY.
ERRFC = $0E
;; Error number 15, OVERFLOW.
ERROV = $0F
;; Type of the last expression evaluated: $FF for a string, $00 for a number.
VALTYP = $0F
;; Error number 16, OUT OF MEMORY.
ERROM = $10
;; Numeric type of the last expression: $80 for an integer, $00 for floating point.
INTFLG = $10
;; Quote-mode flag while LIST prints a line: toggled at each quote so tokens inside strings are not expanded. Shares
;; its byte with GARBFL.
DORES = $11
;; Error number 17, UNDEF'D STATEMENT.
ERRUS = $11
;; Garbage-collection flag: GETSPA uses it to try string garbage collection only once before reporting OUT OF MEMORY.
;; The DS function also uses this byte as a temporary while it converts the status digits. Same byte as DORES.
GARBFL = $11
;; Error number 18, BAD SUBSCRIPT.
ERRBS = $12
;; Number of bytes a FOR entry takes on BASIC's run-time stack: 18.
LENFOR = $12
;; Flag that forbids subscripted and integer variables where they are not allowed, such as FN names and FOR loop
;; variables.
SUBFLG = $12
;; Error number 19, REDIM'D ARRAY.
ERRDD = $13
;; Kind of input in progress, telling INPUT, GET and READ apart in their shared code.
INPFLG = $13
;; Mask of the relational comparisons wanted (less, equal, greater) while evaluating a comparison operator; shares its
;; byte with TANSGN.
DOMASK = $14
;; Error number 20, DIVISION BY ZERO.
ERRDVO = $14
;; Sign flag used by the TAN and trigonometric routines; the same byte as DOMASK.
TANSGN = $14
;; Logical file number of the current input/output channel used by BASIC (0 for screen and keyboard).
CHANNL = $15
;; Error number 21, ILLEGAL DIRECT.
ERRID = $15
;; Offset in the operator table of the entry for unary minus (NEGTAB-OPTAB), used when an expression starts with a
;; minus sign.
NEGOFF = $15
;; Error number 22, TYPE MISMATCH.
ERRTM = $16
;; Offset (minus one) of the APPEND template in TABLD: drive, ":", filename 1, ",A".
FAPN = $16
;; Two-byte integer result: a line number being searched for, or the address for PEEK, POKE, SYS and WAIT. Same bytes
;; as POKER.
LINNUM = $16
;; Address for POKE, PEEK and similar statements; the same two bytes as LINNUM.
POKER = $16
;; Second byte of the escaped statement token for COLLISION: 23.
COLLISION_TK = $17
;; Error number 23, STRING TOO LONG.
ERRLS = $17
;; Second byte of the escaped statement token for BEGIN: 24.
BEGINTK = $18
;; Error number 24, FILE DATA.
ERRBD = $18
;; Offset of the next free entry in the temporary string descriptor stack TEMPST.
TEMPPT = $18
;; Second byte of the escaped statement token for BEND: 25.
BENDTK = $19
;; Error number 25, FORMULA TOO COMPLEX.
ERRST = $19
;; Pointer to the most recently used entry of the temporary string descriptor stack.
LASTPT = $19
;; Number of text rows on the 40-column screen: 25.
NLINES = $19
;; Error number 26, CAN'T CONTINUE.
ERRCN = $1A
;; Error number 27, UNDEF'D FUNCTION.
ERRUF = $1B
;; Offset (minus one) of the HEADER template in TABLD: "N", drive, ":", filename 1, ",", disk ID.
FHED = $1B
;; Temporary string descriptor stack: room for three descriptors of three bytes each.
TEMPST = $1B
;; Error number 28, VERIFY.
ERVFY = $1C
;; Error number 29, LOAD.
ERLOAD = $1D
;; Error number 30, BREAK.
ERBRK = $1E
;; Error number 31, CAN'T RESUME.
ERRCR = $1F
;; Error number 32, LOOP NOT FOUND.
ERRLNF = $20
;; Error number 33, LOOP WITHOUT DO.
ERRLWD = $21
;; Offset (minus one) of the COLLECT template in TABLD: "V", drive.
FCOLL = $21
;; Error number 34, DIRECT MODE ONLY.
ERROID = $22
;; Number of bytes of DOS work storage from FBUFFR through DIDCHK, cleared before each DOS command is parsed.
DOSSPC = $23
;; Error number 35, NO GRAPHICS AREA.
ERRNG = $23
;; Offset (minus one) of the BACKUP template in TABLD: "D", drive 2, "=", drive 1.
FBAK = $23
;; Error number 36, BAD DISK.
ERRBDK = $24
;; General-purpose two-byte pointer; the same location as INDEX1.
INDEX = $24
;; General-purpose two-byte pointer, used for indirect loads through INDIN1_RAM1 and by many string routines.
INDEX1 = $24
;; Second byte of the escaped statement token for OFF, a keyword that is reserved but not implemented: 36.
OFF_TK = $24
;; Error number 37, BEND NOT FOUND.
ERR_NO_BEND = $25
;; Error number 38, LINE NUMBER TOO LARGE.
ERR_TOO_LARGE = $26
;; Highest second-byte value of an escaped statement token: 38, SLOW.
HIGHEST_ESC_CMD_TK = $26
;; Second general-purpose two-byte pointer, read through INDIN2.
INDEX2 = $26
;; Error number 39, UNRESOLVED REFERENCE (RENUMBER found a GOTO or GOSUB to a missing line).
ERR_REF = $27
;; Offset (minus one) of the COPY template in TABLD: "C", drive 2, ":", filename 2, "=", drive 1, ":", filename 1.
FCOPY = $27
;; Error number 40, UNIMPLEMENTED COMMAND.
ERR_BAD_COMMAND = $28
;; Number of text columns on the 40-column screen: 40.
LLEN = $28
;; High byte of the product built by the integer multiply (UMULT) used for array indexing; RESHO..RESLO hold the
;; result.
RESHO = $28
;; Number of the last error message (41, FILE READ); ERR$ rejects numbers above it.
ERRLST = $29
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
;; Offset (minus one) of the RENAME template in TABLD: "R", drive, ":", filename 2, "=", drive, ":", filename 1.
FREN = $2F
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
;; Offset (minus one) of the SCRATCH template in TABLD: "S", drive, ":", filename 1.
FSCR = $37
;; Pointer to the top of memory available for variables and strings in bank 1.
MAX_MEM_1 = $39
;; Line number of the BASIC line being executed; the high byte is $FF in direct mode.
CURLIN = $3B
;; Offset (minus one) of the RECORD template in TABLD: "P", channel, record number, position.
FREC = $3B
;; Pointer to the current character of BASIC text, advanced by CHRGET.
TXTPTR = $3D
;; Pointer to the entry found by the run-time stack search (FOR, GOSUB or DO); the same bytes as FORM.
FNDPNT = $3F
;; Pointer to the PRINT USING format string (read from bank 1 through INDSUB_RAM1); the same bytes as FNDPNT.
FORM = $3F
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
;; Saved text pointer while INPUT and READ assign values; the same bytes as OPPTR.
VARTXT = $4D
;; Mask of the relational operators found so far in an expression.
OPMASK = $4F
;; Pointer to the FN definition being evaluated; the same location as GRBPNT and TEMPF3.
DEFPNT = $50
;; Pointer used by string garbage collection; shares the bytes of DEFPNT and TEMPF3.
GRBPNT = $50
;; Five-byte temporary floating-point register at $50, overlapping DEFPNT and DSCPNT.
TEMPF3 = $50
;; Pointer to a string descriptor being worked on.
DSCPNT = $52
;; Flags for LIST: bit 7 is set while HELP lists the line, until HELPSB clears it on switching the error highlight on.
HELPER = $55
;; JMP opcode followed by a two-byte address ($57-$58), built at run time to dispatch to a function routine.
JMPER = $56
;; Overflow (rounding) byte kept between steps of floating-point multiply; the same byte as the high byte of JMPER's
;; address.
OLDOV = $58
;; INSTR: pointer to the first (searched) string; overlaps TEMPF1.
PTARG1 = $59
;; Temporary floating-point register at $59; INSTR reuses it for its pointers and counters.
TEMPF1 = $59
;; Pointer into an array during DIM and array setup; the same bytes as HIGHDS.
;; Also: ARRYPNT (M128)
ARYPNT = $5A
;; Destination end pointer for the block move routine BLTU.
HIGHDS = $5A
;; INSTR: pointer to the second (target) string.
PTARG2 = $5B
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
;; Count of bytes cleared at cold start in SPRITE_DATA and VIC_SAVE, less one (a constant, not a location).
INIT_AS_0 = $6C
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
;; Token of END, $80, the first keyword token.
ENDTK = $80
;; Status bits of the DOS command parser, one bit for each parameter found; also POINT.
;; Also: PARST (M128)
PARSTS = $80
; PRINT USING: position of the decimal point in the field.
POINT = $80
;; Token of FOR, $81.
FORTK = $81
;; Second status byte of the DOS command parser.
PARSTX = $81
;; Token of NEXT, $82.
NEXTTK = $82
;; Stack pointer saved by NEWSTT at the start of each statement.
OLDSTK = $82
;; Current color source selected for drawing (0 background, 1 foreground, 2 and 3 multicolor).
COLSEL = $83
;; Token of DATA, $83.
DATATK = $83
;; Color for multicolor source 2 in multicolor bitmap mode.
MULTICOLOR_1 = $84
;; Color for multicolor source 3 in multicolor bitmap mode.
MULTICOLOR_2 = $85
;; Current foreground drawing color for the bitmap screen.
FOREGROUND = $86
;; Scale factor for X coordinates (two bytes).
SCALE_X = $87
;; Token of GOTO, $89.
GOTOTK = $89
;; Scale factor for Y coordinates (two bytes).
SCALE_Y = $89
;; Token of RUN, $8A.
RUNTK = $8A
;; PAINT mode: stop at any non-background pixel, or only at pixels of the fill color.
STOPNB = $8B
;; Pointer into the bitmap or color memory, set by the pixel address routines.
GRAPNT = $8C
;; Token of RESTORE, $8C.
RESTTK = $8C
;; Token of GOSUB, $8D.
GOSUTK = $8D
;; Temporary for the graphics and sprite routines.
;; Also: VTEMP (M128)
VTEMP1 = $8E
;; Token of REM, $8F.
REMTK = $8F
;; Second temporary for the graphics and sprite routines.
VTEMP2 = $8F
;; Token of ON, $91.
ONTK = $91
;; Token of PRINT, $99.
PRINTK = $99
;; Token of CLR, $9C.
CLRTK = $9C
;; Size of the input buffer BUF: 161 bytes.
BUFLEN = $A1
;; Token of NEW, $A2 (the old SCRATCH name).
SCRATK = $A2
;; Token of TAB(, $A3.
TABTK = $A3
;; Token of TO, $A4.
TOTK = $A4
;; Token of FN, $A5.
FNTK = $A5
;; Token of SPC(, $A6.
SPCTK = $A6
;; Token of THEN, $A7.
THENTK = $A7
;; Token of NOT, $A8.
NOTTK = $A8
;; Token of STEP, $A9.
STEPTK = $A9
;; Token of +, $AA.
PLUSTK = $AA
;; Token of -, $AB.
MINUTK = $AB
;; Kernal's load start address ($AC-$AD); after BLOAD it holds the address the file was loaded to.
;; Also: SAL (M128)
_STARTING_ADDR = $AC
;; Token of the greater-than sign, $B1.
GREATK = $B1
;; Token of the equals sign, $B2.
EQULTK = $B2
;; Token of the less-than sign, $B3.
LESSTK = $B3
;; Token of SGN, $B4, the first function token.
ONEFUN = $B4
;; Kernal's current device number.
;; Also: FA (M128)
_FA = $BA
;; TABLD template code $C2: send the secondary address (channel) in DOSSA_TEMP.
XSCA = $C2
;; Token of LEFT$, $C8.
LEFTTK = $C8
;; Token of MID$, $CA.
MIDDTK = $CA
;; Token of GO, $CB.
GOTK = $CB
;; Token of RGR, $CC.
RGRTK = $CC
;; Escape token $CE that precedes the second byte of an extended function.
ESC_FN_TK = $CE
;; TABLD template code $D0: send the disk ID.
XID = $D0
;; Kernal's count of characters waiting in the keyboard buffer.
;; Also: NDX (M128)
_NDX = $D0
;; TABLD template code $D1: send drive number 1.
XD1 = $D1
;; TABLD template code $D2: send drive number 2.
XD2 = $D2
;; Highest one-byte function token: INSTR, $D4.
HIGHEST_OLD_FN_TK = $D4
;; Token of INSTR, $D4.
INSTTK = $D4
;; Token of ELSE, $D5.
ELSETK = $D5
;; Token of RESUME, $D6.
RESUTK = $D6
;; Token of TRAP, $D7.
TRAPTK = $D7
;; Screen editor's active-display flag: bit 7 set when the 80-column screen is active.
;; Also: MODE (M128)
_MODE = $D7
;; Screen editor's graphics mode byte for the VIC: bit 7 multicolor, bit 6 split screen, bit 5 bitmap; BASIC sets it
;; in GRAPHIC.
;; Also: GRAPHM (M128)
_GRAPHM = $D8
;; TABLD template code $E0: send the file type (S, P, ...) or the record length.
XREC = $E0
;; TABLD template code $E1: send W or L.
XWRT = $E1
;; TABLD template code $E2: send the record number (from POKER).
XRCL = $E2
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
;; Token of DO, $EB.
DOTK = $EB
;; Token of LOOP, $EC.
LOOPTK = $EC
;; TABLD template code $F0: send "@" when the replace option was given.
XFAT = $F0
;; TABLD template code $F1: send filename 1.
XFN1 = $F1
;; Screen editor's current character color (attribute).
_TEXT_COLOR = $F1
;; TABLD template code $F2: send filename 2.
XFN2 = $F2
;; Screen editor's auto-insert mode flag.
;; Also: INSFLG (M128)
_AUTOINSERT = $F6
;; Token of KEY, $F9.
KEYTK = $F9
;; Token of MONITOR, $FA.
MONTK = $FA
;; Token of USING, $FB.
USETK = $FB
;; Token of UNTIL, $FC.
UNTLTK = $FC
;; Token of WHILE, $FD.
WHILTK = $FD
;; Escape token $FE that precedes the second byte of an extended statement.
ESC_CMD_TK = $FE
;; Offset (minus one, so $FF) of the DCLEAR template at the start of TABLD: "I", drive.
FCLR = $FF
;; Start of the text produced by number-to-text conversion, one byte below FBUFFR; STR$ and TI$ make their result
;; string from here.
LOFBUF = $FF
;; Token of the pi character, $FF, which evaluates as the constant pi.
PI = $FF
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
; PRINT USING: comma flag. PLAY also uses it as a work flag.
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
;; End of the work areas at the bottom of page 1; the expression evaluator reports FORMULA TOO COMPLEX when the stack
;; pointer comes within 44 bytes of it.
SYSSTK = $0137
;; Value the stack pointer is reset to (low byte $FB) when BASIC starts or clears its stack.
STKEND = $01FB
;; BUF-1: INPUT returns this as the text pointer to the line it read, so the first CHRGET fetches BUF.
ZZ4 = $01FF
;; BUF-1: returned in X and Y by the line-input routine (FININL) as the pointer to the line just read.
ZZ5 = $01FF
;; BASIC and monitor input buffer (161 bytes).
BUF = $0200
;; BUF+1: low byte of the pointer GET hands to the shared INPUT/READ code (the character read is put in BUF, with
;; BUF+1 cleared).
ZZ2 = $0201
;; BUF+2: used by GET only for its high byte (the page of BUF).
ZZ3 = $0202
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
;; $0400, the initial start of variables in bank 1 (VARTAB): the bottom 1K is common RAM shared by all banks.
COMMON_TOP = $0400
;; Start of the 40-column text screen; its last 8 bytes ($07F8) are the sprite pointers.
SCREEN_START = $0400
;; Note-length base for PLAY: a whole note lasts BEATS units, halved for each shorter note; the default note length is
;; BEATS/4.
BEATS = $0480
;; Lower limit ($0800) of BASIC's run-time stack; pushing below it gives OUT OF MEMORY.
STKTOP = $0800
;; Base ($09FF) of BASIC's run-time stack for FOR, GOSUB and DO entries, which grows downward toward STKTOP.
STKBOT = $09FF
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
;; Start of the sprite definition area ($0E00-$0FFF), 64 bytes per sprite.
SPRITE_BASE = $0E00
;; Table of the lengths of the ten programmable key definitions.
_PKY_LENGTHS = $1000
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
;; Line drawing: absolute X distance.
XABS = $1139
;; Line drawing: absolute X and Y distances, the same address as XABS.
XYABS = $1139
;; Line drawing: absolute Y distance.
YABS = $113B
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
;; CIRCLE: center X coordinate.
XCIRCL = $1150
;; BOX: X coordinate of corner 1.
XCORD1 = $1150
;; General graphics parameter: center Y.
YCENTR = $1152
;; BOX: Y coordinate of corner 1.
YCORD1 = $1152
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
;; BOX: Y count.
YCOUNT = $1158
;; SSHAPE/GSHAPE: shape width (two bytes).
XSIZE = $1159
;; BOX: length of a side.
BXLENG = $115A
;; SSHAPE/GSHAPE: shape height (two bytes).
YSIZE = $115B
;; CIRCLE: starting arc angle.
ANGBEG = $115C
;; End of the general distance parameters.
DISEND = $115C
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
;; Bitmap color memory used by the VIC in bitmap mode ($1C00-$1FFF), the same RAM as the start of BASIC text when no
;; graphics area is allocated.
COLOR_RAM_LO = $1C00
;; Address of row 0 of the bitmap color memory COLOR_RAM_LO; only its high byte is used, in the GRAPHIC_LDTB1 table.
GRAPHIC_LDTB1_ROW_0 = $1C00
;; Start of BASIC program text with no graphics area ($1C01), loaded into TXTTAB at cold start.
BASWRK = $1C01
;; Address of row 1 of the bitmap color memory (COLOR_RAM_LO + 40); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_1 = $1C28
;; Address of row 2 of the bitmap color memory (COLOR_RAM_LO + 80); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_2 = $1C50
;; Address of row 3 of the bitmap color memory (COLOR_RAM_LO + 120); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_3 = $1C78
;; Address of row 4 of the bitmap color memory (COLOR_RAM_LO + 160); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_4 = $1CA0
;; Address of row 5 of the bitmap color memory (COLOR_RAM_LO + 200); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_5 = $1CC8
;; Address of row 6 of the bitmap color memory (COLOR_RAM_LO + 240); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_6 = $1CF0
;; Address of row 7 of the bitmap color memory (COLOR_RAM_LO + 280); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_7 = $1D18
;; Address of row 8 of the bitmap color memory (COLOR_RAM_LO + 320); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_8 = $1D40
;; Address of row 9 of the bitmap color memory (COLOR_RAM_LO + 360); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_9 = $1D68
;; Address of row 10 of the bitmap color memory (COLOR_RAM_LO + 400); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_10 = $1D90
;; Address of row 11 of the bitmap color memory (COLOR_RAM_LO + 440); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_11 = $1DB8
;; Address of row 12 of the bitmap color memory (COLOR_RAM_LO + 480); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_12 = $1DE0
;; Address of row 13 of the bitmap color memory (COLOR_RAM_LO + 520); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_13 = $1E08
;; Address of row 14 of the bitmap color memory (COLOR_RAM_LO + 560); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_14 = $1E30
;; Address of row 15 of the bitmap color memory (COLOR_RAM_LO + 600); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_15 = $1E58
;; Address of row 16 of the bitmap color memory (COLOR_RAM_LO + 640); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_16 = $1E80
;; Address of row 17 of the bitmap color memory (COLOR_RAM_LO + 680); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_17 = $1EA8
;; Address of row 18 of the bitmap color memory (COLOR_RAM_LO + 720); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_18 = $1ED0
;; Address of row 19 of the bitmap color memory (COLOR_RAM_LO + 760); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_19 = $1EF8
;; Address of row 20 of the bitmap color memory (COLOR_RAM_LO + 800); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_20 = $1F20
;; Address of row 21 of the bitmap color memory (COLOR_RAM_LO + 840); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_21 = $1F48
;; Address of row 22 of the bitmap color memory (COLOR_RAM_LO + 880); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_22 = $1F70
;; Address of row 23 of the bitmap color memory (COLOR_RAM_LO + 920); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_23 = $1F98
;; Address of row 24 of the bitmap color memory (COLOR_RAM_LO + 960); only its high byte is used, in the GRAPHIC_LDTB1
;; table.
GRAPHIC_LDTB1_ROW_24 = $1FC0
;; Start of the 8K bitmap ($2000-$3FFF) used by the graphics modes.
GRAPHIC_BASE = $2000
;; MIDD2-1, pushed as a return address so that the RTS after CHRGET continues at the MID$ assignment statement
;; (MIDD2).
MIDWRK = $5900
;; ISVRET-1, the return address that EVAL's call to PTRGET leaves on the stack. NOTFNS compares its high byte with the
;; stacked return address to tell whether EVAL called it.
NOTFNS_EVAL_RETURN = $797A
;; Return address (last byte of the JSR PTRGET) inside the POINTER function. NOTFNS compares its high byte with the
;; stacked return address to give POINTER a pointer to ZERO for an undefined variable.
POINTER_RET = $8307
;; Machine language monitor entry (cold start), called by MONITOR.
;; Also: JMONINIT (M128)
_MONITOR = $B000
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
; Base address of the VIC-IIe video chip registers.
VIC = $D000
;; VIC border color register.
VIC_BORDER = $D020
;; VIC background color register.
VIC_BACKGROUND = $D021
; Base address of the SID sound chip registers.
SID = $D400
;; First of the MMU's four preconfiguration registers (PCRA-PCRD, $D501-$D504), which BASIC loads at startup with its
;; four bank configurations.
MMU_PRECONFIG_A = $D501
;; Address (register select) port of the 8563 80-column video chip.
_8563_ADDR = $D600
;; Data port of the 8563 80-column video chip.
_8563_DATA = $D601
;; Color RAM for the 40-column text screen at $D800.
COLOR_RAM_HI = $D800
;; Port A of CIA 1 (keyboard columns, joystick port 2, paddle select); JOY, POT and RND(0) reach CIA 1 registers
;; through it.
D1PRA = $DC00
;; Base address of the RAM expansion controller registers, used by FETCH, STASH and SWAP.
_DMA = $DF00
;; $FF00, the initial top of program text memory in bank 0 (MAX_MEM_0).
BANK_0_TOP = $FF00
;; $FF00, the initial top of variable memory in bank 1 (MAX_MEM_1).
BANK_1_TOP = $FF00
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
