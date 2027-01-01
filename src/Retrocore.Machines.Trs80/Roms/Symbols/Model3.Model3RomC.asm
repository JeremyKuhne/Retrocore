; rom: $0000-$37FF sha256=010fd04e1a7b48583685a5554f12ecff8db681c926caa1814f148d552ca53708
; rom: $0000-$37FF sha256=2b3aab007c784128941b71ad72e2fa669fe9584ec9e93c432de46c306649ede5
; data: $0105-$012C
; data: $0134-$0134
; data: $0137-$0137
; data: $013C-$013C
; data: $0147-$0147
; data: $018D-$018D
; data: $0202-$020F
; data: $0266-$0283
; data: $0469-$046A
; data: $05D1-$05D3
; data: $07F8-$0808
; data: $08D8-$08D8
; data: $0909-$0909
; data: $095D-$095D
; data: $0AEE-$0AEE
; data: $0C25-$0C25
; data: $0DD4-$0DDB
; data: $0E11-$0E11
; data: $0E6B-$0E6B
; data: $0FA1-$0FA1
; data: $10F8-$10F8
; data: $11AF-$11AF
; data: $1364-$13E1
; data: $1479-$1499
; data: $14B1-$14B1
; data: $158B-$15A7
; data: $15E3-$18F6
; data: $1905-$1909
; data: $1910-$1935
; data: $196B-$196B
; data: $1999-$1999
; data: $199C-$199C
; data: $199F-$199F
; data: $1A17-$1A17
; data: $1B1E-$1B1E
; data: $1CC6-$1CC6
; data: $1DBD-$1DBD
; data: $1DF7-$1DF7
; data: $1E02-$1E02
; data: $1E05-$1E05
; data: $1E08-$1E08
; data: $1F03-$1F03
; data: $1F05-$1F07
; data: $1F25-$1F25
; data: $1F59-$1F59
; data: $1F72-$1F72
; data: $1F9F-$1F9F
; data: $2017-$2017
; data: $20A2-$20A2
; data: $213E-$213E
; data: $2178-$217E
; data: $21D4-$21D4
; data: $21F3-$21F3
; data: $21FC-$21FC
; data: $2286-$2295
; data: $2336-$2336
; data: $23C3-$23C3
; data: $24ED-$24ED
; data: $24F2-$24F2
; data: $2530-$2530
; data: $255D-$255D
; data: $2607-$2607
; data: $260C-$260C
; data: $2685-$2685
; data: $2702-$2702
; data: $270E-$270E
; data: $2726-$2726
; data: $2799-$2799
; data: $2A31-$2A31
; data: $2A37-$2A37
; data: $2A3C-$2A3C
; data: $2A67-$2A67
; data: $2A6F-$2A6F
; data: $2AAC-$2AAC
; data: $2AB1-$2AB1
; data: $2AE1-$2AE1
; data: $2B18-$2B18
; data: $2C24-$2C24
; data: $2CA5-$2CA9
; data: $2CB6-$2CB6
; data: $2CC4-$2CC4
; data: $2D44-$2D44
; data: $2E16-$2E16
; data: $2FFB-$2FFF
; data: $3045-$305F
; data: $3065-$307C
; data: $3085-$309F
; data: $30A3-$30BC
; data: $30C5-$30DF
; data: $30E5-$30FC
; data: $3105-$311F
; data: $3125-$313C
; data: $3145-$31A4
; data: $3201-$3201
; data: $36BF-$36D6
; data: $36E0-$36E6
; data: $36F6-$3716
; data: $3720-$3738
; data: $376C-$377A
; data: $37E5-$37EA
; data: $37F6-$37FF
; equate: CASSETTE_SELECT
; equate: DRIVE_SELECT
; equate: FDC_DATA
; equate: FDC_SECTOR
; equate: FDC_STATUS
; equate: FDC_TRACK
; equate: INTERRUPT_LATCH
; equate: PRINTER_STATUS
;; The names of the TRS-80 Model III's ROM, $0000-$37FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; Power-up and reset: interrupts off, then the cold start at INIT.
RESET = $00

;; RST $08: the character at HL must be the byte after the RST; returns past it with the next character,
;; or it is a syntax error.
RST_SYNCHK = $08

WHERE = $0B

;; RST $10: steps HL to the next nonblank character of the line and returns it in A, with carry for a
;; digit and Z at the end of a statement.
RST_CHRGTR = $10

;; Reads a byte from the device whose control block DE addresses.
GET = $13

;; RST $18: compares HL with DE, setting Z and C as for CP.
RST_DCOMPR = $18

;; Writes the byte in A to the device whose control block DE addresses.
PUT = $1B

;; RST $20: tests VALTYP: M for an integer, Z for a string, PO for single and NC for double precision.
RST_GETYPR = $20

;; Sends a control request to the device whose control block DE addresses.
CTL = $23

;; RST $28: a request to the disk operating system, through RST28_VECTOR.
RST_DOS = $28

;; Scans the keyboard: the character of a newly pressed key in A, or zero.
KBD_SCAN = $2B

;; RST $30: a debugger breakpoint, through RST30_VECTOR.
RST_DEBUG = $30

;; Shows the character in A at the cursor, acting on control codes.
DISPLAY_CHAR = $33

;; RST $38: the maskable interrupt, through RST38_VECTOR.
RST_INTERRUPT = $38

;; Sends the character in A to the printer.
PRINTER_CHAR = $3B

;; Reads a line of at most B characters into the buffer at HL; carry when BREAK ends it.
KBLINE = $40

CIOJ = $46

;; Waits for a key and returns its character in A.
KBWAIT = $49

;; Reads a byte from the RS-232 port into A, through its device control block.
RSI = $50

;; Sends the byte in A to the RS-232 port.
RSO = $55

;; Sets the RS-232 port up from its set-up block's baud rate, UART control and wait settings.
RSN = $5A

;; Waits for BC passes of a loop of about 14.7 us. The loop is PAUSE1 now; the end of Level II's loop stays here,
;; never reached.
DELAY = $60

;; The nonmaskable interrupt: the reset button or the disk controller, which DOSIT tells apart.
NMI = $66

;; Puts every device control block back as it was at power-up.
SET1 = $69

;; Routes one device's input or output to another's, as the route block's letters name them.
RO = $6C

INIT2 = $75

ERLOPS = $96

LOPRTS = $A1

MEMGET = $B5

LOOPMM = $C7

TYPMEM = $D6

USEDEF = $E7

;; Holds the zero-terminated MEMORY SIZE prompt shown at power-up (shortened to MEM SIZE in 1.3).
MEMMSG = $0105

;; The Model III's banner, ended by a carriage return for VDLINE.
HDGMSG = $0111

;; Raises the ?L3 ERROR that a Disk BASIC keyword gives when no DOS is loaded.
NAVERR = $012D

;; Runs the POINT(x,y) function, leaving -1 in FAC when the graphics block is lit and 0 when not.
;; Shared with SET and RESET, which enter with their own mode in A.
POINT = $0132

;; Runs the SET(x,y) statement, lighting the graphics block at column x (0-127), row y (0-47).
ST_SET = $0135

;; Runs the RESET(x,y) statement, turning off the graphics block at column x, row y.
ST_RESET = $0138

;; Enters the SET/RESET/POINT loop that divides y by 3, giving the screen row in D and the
;; block's row within the cell in A.
LOPMD3 = $0152

;; Enters the SET/RESET/POINT loop that shifts DE right to form the screen offset of the cell.
SHFTW = $015F

;; Enters the SET/RESET/POINT loop that builds the bit mask for the block within its cell.
PWR2 = $016D

;; Enters SET/RESET/POINT with the cell's contents, a non-graphics character reading as blank,
;; and sets, clears or tests the block according to the saved mode.
FND4 = $017C

FINSTB = $018B

;; Ends SET, RESET and POINT by requiring the closing parenthesis.
FINPTB = $018C

;; Lights the block for SET by ORing the mask in C into the cell, then stores it.
SBIT = $018F

;; Tests the block for POINT and returns -1 or 0 in FAC as an integer through <CONIA>.
TBIT = $0192

;; Runs the INKEY$ function, returning the key just pressed as a one-character string, or an
;; empty string when no key is waiting.
INKEY = $019D

;; Enters INKEY$ at the keyboard scan, used when no key was held over in CHARC.
MRCHRI = $01A5

;; Builds INKEY$'s one-character string from the key in A and clears CHARC.
BUFCIN = $01AB

;; Returns the empty string from INKEY$ by pointing FAC at a null string descriptor.
NULRT = $01BC

;; Clears the screen and homes the cursor.
CLS = $01C9

;; Runs the RANDOM statement, reseeding the random number generator from the R register.
ST_RANDOM = $01D3

;; Prints the screen on the printer, a row to a line, with each graphics character as a period. Control-*
;; calls it from the keyboard driver.
SCRPRT = $01D9

SCRLP1 = $01DC

OKAY1 = $01E3

;; Waits B passes of a 13 T-state loop, where Level II's pulse writer ended.
CT3 = $01F5

;; Stops the cassette motor.
CASSETTE_OFF = $01F8

;; Waits for BC passes of a 30 T-state loop, about 14.8 us each: DELAY's loop.
;; In:    BC = the passes
;; Out:   A = 0, BC = 0
PAUSE1 = $01FB

;; The copyright message PRTNAM prints after the banner.
COPRIG = $0202

;; Returns with A zero and zero set. BCASIN comes here, as the Model III's tape readers blink the asterisk
;; themselves.
RETURN = $0212

;; Ends a printed line of SCRPRT's.
;; Out:   A = 0, zero = set
SCREND = $0214

;; Shows a message on the screen up to its $03, or through its carriage return.
;; In:    HL = the message
;; Out:   HL = past the message
VDLINE = $021B

;; Jumps to the 500 baud routine whose ROM C vector is on the stack, or to the 1500 baud one after it, as CASDCB
;; sets the speed. After a # (PRINT #-1 and INPUT #-1) it takes the number and comma and goes to the 500 baud
;; routine.
;; In:    HL = the vector, the caller's HL on the stack
SWITCH = $0228

;; Level II's tape blinker, which does nothing here.
;; Out:   A = 0, zero = set
BCASIN = $022C

;; Restarts BASIC at READY with interrupts on, as BREAK during a tape or RS-232 transfer does through
;; BREAK_VECTOR.
BASIC = $022E

;; Reads a byte from the tape into A, at the speed chosen, through REDLOC's reader.
;; Out:   A = the byte
;; Keeps: BC, DE, HL
CASSETTE_READ = $0235

;; Writes the leader and sync byte, at the speed chosen.
CASS1 = $023D

;; Starts the motor and waits for the leader and sync byte, at the speed chosen.
CASS2 = $0243

;; Writes the byte in A to the tape, at the speed chosen.
;; In:    A = the byte
CASS3 = $024D

;; Continues SWITCH: the vector in HL for 500 baud, or the next one for 1500 baud.
SWTC1 = $0253

SW500 = $025D

;; Writes the byte in A to the tape twice.
TWOCSO = $0261

;; Writes the byte in A to the tape.
;; In:    A = the byte
CASSETTE_WRITE = $0264

;; The clock's limits: 60 seconds, 60 minutes and 24 hours, then each month's days from January, then a zero word.
MAXTIM = $0266

;; The message the boot shows while it waits for a disk: home, clear the screen, Diskette?
DSKMSG = $0277

;; Writes the leader and sync byte: Level II's entry, which took a #-n first. The Model III has one cassette.
CWRTON = $0284

;; Starts the motor and writes the leader and sync byte, at the speed chosen.
CASSETTE_WRITE_LEADER = $0287

;; Tests BREAK.
;; Out:   A = 4 and zero = clear when it is down, else A = 0 and zero = set
BRKCHK = $028D

;; Starts the motor and waits for the leader and sync byte: Level II's entry, which took a #-n first.
CSRDON = $0293

;; Starts the motor and waits for the leader and sync byte.
CASSETTE_READ_LEADER = $0296

;; Shows the clock at the top right of the screen, as it ticks.
CLOCKN = $0298

CLOCKE = $029D

;; Stops showing the clock.
CLOCKF = $02A1

;; Ends a SYSTEM tape load: reads the entry address into TEMP, stops the motor and returns to
;; the *? prompt.
ENBLK = $02A9

;; Runs the SYSTEM command, loading a machine-language tape by name at the *? prompt, or running
;; code at an address given as /address.
ST_SYSTEM = $02B2

;; Enters the SYSTEM loader's search for the $55 header byte that begins a tape's file name.
LOPHD = $02D1

;; Enters the SYSTEM loader's comparison of the tape's file name with the one typed, up to six
;; characters; a mismatch resumes the header search.
CHKBYT = $02DA

GETDT = $02E7

;; Enters the SYSTEM loader's block loop, reading a $3C data block into memory or ending at the
;; $78 entry-address block.
GETDT2 = $02EA

;; Enters the SYSTEM loader's loop that stores a data block and checks its checksum, showing a C
;; on the screen when it fails.
LDATIN = $02FE

;; Reads a two-byte address from the tape into HL, low byte first.
CADRIN = $0314

;; Handles /address at the SYSTEM prompt, jumping to the given address or, with none, to the entry
;; address of the last tape loaded.
GODO = $031D

;; Prints the character in A on the current output device (PRTFLG), tracking TTYPOS.
OUTDO = $032A

;; Shows the character in A on the screen and updates TTYPOS from the cursor column.
OUT2D = $033A

;; Returns in A the cursor column, halved in 32-character mode.
DSPPOS = $0348

NT32PS = $0355

;; Scans the keyboard, returning the character of a newly pressed key in A, or zero.
ISCHAR = $0358

;; Reads a line from the keyboard into the input buffer at BUFPNT, ending it with a zero byte.
;; Out:   HL = the buffer address minus one, carry = BREAK was pressed
INLIN = $0361

;; Waits for a key and returns its character in A.
INCHR = $0384

;; Sends output back to the screen and ends a pending printer line with a carriage return.
FINLPT = $038B

;; Prints the character in A, turning LF into CR and tracking the printer column at $409B.
OUTLPT = $039C

LZRNOT = $03AD

LZRPOS = $03B6

;; The printer driver: prints the character in C through PRINTER_PORT, keeping its control block's count of lines
;; on the page and characters on the line. A form feed ($0C) feeds to the next page, a carriage return at the
;; start of a line prints as a line feed, a line longer than the block's width is broken, and codes $20-$7F go
;; through the translation table VDTAB.
;; In:    C = the character, IX = the printer's control block: +3 lines a page, +4 the line, +5 the column,
;;        +6 the width or $FF for none
;; Out:   A = the character, zero = set
PRINTZ = $03C2

;; Feeds to the top of the next page.
PRTVT = $03CF

PRTVT1 = $03D6

;; Prints graphics as they are, and translates other printable characters through VDTAB.
PRTCHG = $03E5

;; Prints a carriage return, or a line feed when the line is empty.
PRTCR1 = $03F5

PRTIT = $03FF

PRTIT7 = $0403

PRTIT0 = $0419

;; Starts a new line, and a new page when the page is full.
CRLF = $042A

PRTIT1 = $0439

PRTEXT = $043D

;; Waits until the printer is ready. BREAK gives up, returning from the printer driver.
PRTAVL = $0440

;; Tests the printer status: zero when the printer is ready for a character.
PRTSTA = $044B

;; Puts the keyboard, video and printer control blocks, and the RS-232 ones, back as they were at power-up.
SETDCB = $0452

;; Turns scroll protection off as a program runs.
;; Out:   HL = TXTTAB
NEWX = $046B

;; The video driver: shows the character in C at the cursor, acting on control codes, and moves the cursor. The
;; cursor blinks under the clock interrupt, so interrupts are off while the driver works.
;; In:    C = the character, IX = the video's control block: +3 the cursor's address, +5 the character under
;;        the cursor or zero when it is off, +6 the cursor's character, +7 bit 0 set when codes $C0-$FF show as
;;        characters rather than spaces
;; Out:   A = the character, zero = set
VIDEOZ = $0473

DSPGRP = $0481

DSPCHR = $048B

;; Puts the cursor at HL, wrapped onto the screen.
DSPSKP = $048E

DSPSK1 = $04A7

DSPRTN = $04A8

;; Moves HL to the start of its line.
DSPBOL = $04B2

;; Shows codes $C0-$FF as that many spaces less $C0, or as characters when CURSWT's bit is set.
DSPGSC = $04B7

DSPSPC = $04C3

;; Turns the cursor on ($0E).
DSPCON = $04CC

DSPCN2 = $04CD

;; Turns the cursor off ($0F).
DSPCOF = $04D1

;; Homes the cursor ($1C), below any protected lines, and returns to 64 characters a line.
DSPHOM = $04D4

DSPHO1 = $04E4

;; Backspaces and erases ($08).
DSPBSP = $04EB

DSPBS2 = $04F4

;; Moves the cursor left ($18), wrapping within the line.
DSPLFT = $04F7

DSPLF2 = $04FF

;; Moves the cursor down a line ($1A).
DSPDWN = $0504

;; Moves the cursor right ($19), wrapping within the line.
DSPRHT = $0509

;; Moves the cursor up a line ($1B).
DSPUP = $050E

;; Turns wide characters on ($17), on an even column.
DSPETB = $0513

;; Acts on a control code, returning through DSPSKP.
DSPCTL = $0521

;; Switches codes $C0-$FF between spaces and characters ($15).
SETBIT = $0560

;; Switches codes $C0-$FF between the special and the alternate characters ($16): Japanese Katakana on some
;; machines.
JAPAN = $056B

;; Writes OPTIONS_PORT and its copy in IOSTAT.
;; In:    A = the value
SETIT1 = $0570

;; Stores a character at HL and steps past it, scrolling when the cursor leaves the screen.
DSPOUT = $0576

DSPOT2 = $0580

;; Scrolls the screen up a line, below the protected lines, and erases the last line.
DSPROL = $0588

DSPLO1 = $0598

;; Starts a new line ($0A and $0D), scrolling at the bottom.
DSPCR = $05AF

DSPALF = $05B2

;; Erases to the end of the line.
DSPEOL = $05BC

;; Erases to the end of the screen.
DSPEOF = $05C5

DSPERF = $05C6

DSPERA = $05C9

;; The line editor behind KBLINE: backspace, line delete, TAB and BREAK.
KEYIN = $05D9

;; Enters KEYIN's loop that waits for a key and stores it or carries out its editing action.
KLNNXT = $05E0

;; Stores the character in A in the line buffer and echoes it, unless the buffer is full.
KLNCHR = $060C

;; Clears the screen and starts the line over with an empty buffer (the CLEAR key).
KLNCLR = $0619

;; Enters KEYIN's line delete loop, backspacing over each character typed.
KLNCNL = $0622

;; Deletes the line typed so far, stopping at its start or at a line feed (shift-left arrow).
KLNCAN = $062B

;; Removes the last character typed into the KBLINE buffer and backspaces the screen.
KLNBSP = $0630

;; Switches the screen to 32-character mode (shift-right arrow).
KLNETB = $0641

;; Moves to the next multiple of eight columns by storing spaces (the right arrow).
KLNHT = $0646

;; Enters KEYIN's tab loop, storing and echoing the E spaces that remain while there is room.
KLNHTL = $0650

;; Ends the line for the BREAK key, returning with carry set.
KLNBRK = $0661

;; Ends the line with a carriage return and turns the cursor off.
;; Out:   HL = the buffer, B = the line's length, carry = BREAK was pressed
KLNCR = $0662

;; Calls the driver of the control block DE addresses for the request in B (1 get, 2 put, 4 control). A disk
;; device's block (type bit 7) whose type lacks the request goes to DCB_REQUEST_HOOK.
;; In:    A = the byte to put, B = the request, DE = the control block, BC on the stack
;; Out:   A = the byte got, or as the driver returns it
;; Keeps: DE, HL, IX
CIO = $0674

CIO2 = $068A

CIORTN = $0694

;; Starts PLOOP's copy of a line with quotes, DATA and REM unseen.
CPATC1 = $069A

;; Leaves DATA when CPATCH meets a colon outside quotes.
CPATC2 = $06A3

QTCOLN = $06A8

;; Copies a character PLOOP read, watching for DATA and REM so that a word inside them is not taken for an apostrophe
;; remark, and so that :REM before an apostrophe is dropped as Level II drops it.
;; In:    A = the character, HL = where it came from, BC = where it was stored, D = room left
NTEMBL = $06AA

RESETR = $06CC

NOSNGQ = $06DF

PLOOP3 = $06E2

;; Notes that a DATA statement started.
;; Out:   A = 0
DATSET = $06E5

SETDRS = $06EA

;; Notes that a remark started.
REMSET = $06EF

;; Copies a token outside a remark, noting DATA and REM.
CHKDRS = $06F6

RESEXP = $0704

;; Adds one half, the constant at $1380, to FAC.
FADDH = $0708

;; Adds the single-precision number at HL to FAC.
;; In:    HL = the address of the number
FADDS = $070B

;; Subtracts FAC from the single-precision number at HL, leaving the difference in FAC.
;; In:    HL = the address of the number
FSUBS = $0710

;; Subtracts FAC from BCDE, leaving the difference in FAC.
FSUB = $0713

;; Adds BCDE to FAC, leaving the sum in FAC.
FADD = $0716

;; Enters FADD with the smaller operand in BCDE and the exponent difference in A, aligning and
;; combining the mantissas.
FADD1 = $072F

;; Subtracts the mantissa CDEB from the one at HL for FADD, then normalizes and rounds the result.
FADD3 = $0754

;; Negates the mantissa when carry is set, then normalizes and rounds it (NORMAL at _1).
FADFLT = $0762

;; Normalizes the mantissa CDEB and rounds it into FAC, making FAC zero on underflow.
NORMAL = $0765

;; Enters NORMAL's loop that shifts the mantissa left a byte at a time while its top byte is zero.
NORM1 = $0768

;; Makes FAC zero by clearing its exponent.
ZERO = $0778

;; Stores A as FAC's exponent; entered with zero, it makes FAC zero.
ZERO0 = $0779

;; Enters NORMAL's loop that shifts the mantissa left a bit at a time, then adjusts the exponent.
NORM2 = $077D

NORM3 = $0785

;; Rounds the mantissa CDE by the top bit of B and stores the number in FAC with its sign.
ROUND = $0796

ROUNDB = $0797

;; Increments the mantissa CDE for rounding, bumping the exponent at HL; OV on overflow.
ROUNDA = $07A8

;; Raises an ?OV ERROR.
OVERR = $07B2

;; Adds the mantissa at HL to CDE.
FADDA = $07B7

;; Negates the mantissa CDEB and complements the result sign at $4125.
NEGR = $07C3

;; Shifts the mantissa CDEB right by A bits.
SHIFTR = $07D7

SHFTR1 = $07D9

;; Finishes a right shift of CDEB one bit at a time, with A + 9 giving the leftover bit count plus one.
SHFTR2 = $07E4

SHFTR3 = $07E7

;; Rotates the carry and mantissa CDEB right one bit, repeating while L counts down.
SHRADD = $07EB

;; Holds the single-precision constant 1.0.
FONE = $07F8

;; Holds the LOG polynomial's coefficient table: a count of 3 followed by three single-precision values.
LOGCN2 = $07FC

;; Replaces the FAC with its natural logarithm (the LOG function); FC error unless it is positive.
FN_LOG = $0809

;; Multiplies the single-precision accumulator by ln 2.
MULLN2 = $0841

;; Multiplies BCDE by the single-precision FAC, leaving the product in the FAC.
FMULT = $0847

FMULT2 = $0869

;; Runs FMULT's bit loop on the multiplier byte in A, adding the multiplicand into CDEB for each set
;; bit and shifting the product right; L counts the bits.
FMULT4 = $0871

FMULT5 = $0881

POPHRT = $0890

;; Shifts the product CDEB right one whole byte with A entering C, for a zero multiplier byte.
FMULT3 = $0892

;; Divides the single-precision accumulator by 10 (FDIVT at _1 pops the dividend first).
DIV10 = $0897

;; Pops the dividend into BCDE and falls into FDIV to divide it by the FAC.
FDIVT = $08A0

;; Divides BCDE by the single-precision accumulator, leaving the quotient in it.
FDIV = $08A2

;; Enters FDIV's loop, trying a subtraction of the divisor from the remainder for the next quotient bit.
FDIV1 = $08C7

;; Continues FDIV's loop: rounds once the quotient is full, else shifts the quotient and remainder left
;; and repeats (OV error if the exponent runs out).
FDIV2 = $08D9

;; Sets up the double-precision exponent and sign for a divide, then falls into MULDIV.
MULDVS = $0907

;; Sets up the double-precision exponent and sign for a multiply, then falls into MULDIV.
MULDVA = $090A

;; Combines the exponents of BCDE and the accumulator for a multiply (L=0) or divide (L=$FF).
MULDIV = $0914

;; Decrements HL and returns; the multiply/divide overflow and underflow exits follow.
DCXHRT = $092F

;; Drops two stack entries, then zeroes the FAC if it was negative or gives an OV error otherwise.
MLDVEX = $0931

MULDV1 = $0936

MULDV2 = $0937

;; Multiplies the single-precision accumulator by 10.
MUL10 = $093E

;; Returns in A the sign of the single-precision FAC: 1, 0 or -1, with the flags set to match.
SIGN = $0955

SIGNC = $095A

FCOMPS = $095E

ICOMPS = $095F

SIGNS = $0960

INRART = $0962

;; Converts the signed byte in A to single precision in the accumulator (FLOATR at _1).
FLOAT = $0964

;; Normalizes the signed mantissa in A, D, E with exponent B into the single-precision FAC.
FLOATR = $0969

;; Replaces the FAC with its absolute value for any numeric type (the ABS function).
FN_ABS = $0977

;; Negates the FAC whatever its numeric type, giving a TM error for a string.
VNEG = $097B

;; Flips the sign bit of the single- or double-precision FAC.
NEG = $0982

;; Replaces the FAC with the integer -1, 0 or 1 according to its sign (the SGN function).
FN_SGN = $098A

;; Sign-extends A into HL and stores it as an integer in the accumulator.
CONIA = $098D

;; Returns in A the sign of the FAC of any numeric type: 1, 0 or -1; TM error for a string.
VSIGN = $0994

;; Returns in A the sign of the integer in HL: 1, 0 or -1.
ISIGN = $099E

;; Pushes the single-precision accumulator.
PUSHF = $09A4

;; Loads the single-precision FAC from the four bytes at HL.
MOVFM = $09B1

;; Copies BCDE into the single-precision FAC.
MOVFR = $09B4

;; Loads BCDE from the single-precision FAC.
MOVRF = $09BF

;; Loads BCDE from the four bytes at HL, leaving HL just past them.
MOVRM = $09C2

;; Loads D, C and B from the bytes at HL, advancing HL past them.
GETBCD = $09C4

;; Increments HL and returns.
INXHRT = $09C9

;; Copies the single-precision accumulator to the four bytes at HL.
MOVMF = $09CB

;; Copies four bytes from DE to HL.
MOVE = $09CE

;; Copies a value sized by VALTYP from HL to DE.
MOVVFM = $09D2

;; Copies a value sized by VALTYP from DE to HL.
VMOVE = $09D3

;; Copies B bytes from DE to HL.
MOVE1 = $09D7

;; Sets the implied leading 1 bits of the FAC and of C, saving the FAC's complemented sign at FAC+1;
;; A's bit 7 is set when the two signs agree.
UNPACK = $09DF

;; Copies ARG into the FAC, sized by VALTYP.
VMOVFA = $09F4

;; Copies the value at HL into the accumulator, sized by VALTYP.
VMOVFM = $09F7

;; Copies the accumulator into ARG, sized by VALTYP.
VMOVAF = $09FC

;; Copies the FAC to the bytes at HL, sized by VALTYP.
VMOVMF = $09FF

;; Pushes the copy routine in DE as the return address, then points DE at the FAC value for its type.
VMVVFM = $0A02

;; Returns in DE where the accumulator value starts for its type (FACLO, or $411D if double).
VDFACS = $0A03

;; Compares the single-precision FAC with BCDE, returning A = 1, 0 or -1 as the FAC is larger, equal
;; or smaller.
FCOMP = $0A0C

FCOMPD = $0A23

;; Compares the magnitude of BCDE with the accumulator at HL, returning from FCOMP if equal.
FCOMP2 = $0A26

;; Compares the integers HL and DE, returning A=1, 0 or -1 for HL above, equal or below.
ICOMP = $0A39

;; Copies the double at DE into ARG and compares it with the accumulator: A=1, 0 or -1.
DCOMPD = $0A49

;; Compares the double-precision FAC with ARG, returning A = 1, 0 or -1 as the FAC is larger, equal
;; or smaller.
XDCOMP = $0A4F

DCOMP1 = $0A6C

;; Compares the double-precision FAC with ARG like <XDCOMP>, but with the sense of the result reversed.
DCOMP = $0A78

;; Converts the accumulator to an integer in HL.
FRCINT = $0A7F

;; Converts the single-precision accumulator to an integer, or raises OV if out of range.
CONIS = $0A8E

CONIS1 = $0A99

;; Stores HL in the accumulator as an integer.
MAKINT = $0A9A

;; Sets VALTYP to integer (2).
VALINT = $0A9D

;; Stores A as the value type in VALTYP.
CONISD = $0A9F

;; Accepts -32768, the one single value with exponent $90 that fits an integer.
CONIS2 = $0AA3

;; Converts the FAC to single precision (the CSNG function), giving a TM error for a string.
FRCSNG = $0AB1

;; Converts the double-precision accumulator to single precision, rounding.
CONSD = $0AB9

;; Converts the integer accumulator to single precision.
CONSI = $0ACC

;; Converts the integer in HL to single precision in the accumulator.
CONSIH = $0ACF

;; Converts the FAC to double precision (the CDBL function), giving a TM error for a string.
FRCDBL = $0ADB

;; Converts the single-precision accumulator to double by clearing the low bytes.
CONDS = $0AE3

;; Sets VALTYP to double precision (8).
VALDBL = $0AEC

;; Sets VALTYP to single precision (4).
VALSNG = $0AEF

;; Returns if the FAC holds a string, otherwise gives a TM error.
CHKSTR = $0AF4

;; Raises the TM (type mismatch) error.
TMERR = $0AF6

;; Truncates the single-precision accumulator (exponent in A) to a signed integer in CDE.
QINT = $0AFB

;; Decrements DE, and BC on a borrow, adjusting a negative mantissa before truncation.
QINTA = $0B1F

;; Decrements BC and returns.
DCXBRT = $0B24

;; Truncates the FAC toward zero (the FIX function).
FN_FIX = $0B26

;; Replaces the FAC with the largest whole number not above it (the INT function), for any numeric type.
FN_INT = $0B37

;; Takes the integer part of the single-precision accumulator; the double case follows at _1.
INT = $0B40

;; Applies INT to the double-precision FAC, converting to an integer when the result fits.
DINT = $0B59

DINT1 = $0B6B

DINT2 = $0B78

;; Truncates the double-precision accumulator to its integer part, unnormalized at exponent $B8.
DINTFO = $0B7B

;; Decrements the multi-byte mantissa starting at $411D, propagating the borrow.
DINTA = $0BA0

DINTA1 = $0BA3

;; Multiplies BC by DE unsigned into DE, raising BS on overflow (array subscripts).
UMULT = $0BAA

;; Enters the unsigned multiply loop, shifting the product and multiplier left and adding BC for each
;; set bit; BS error on overflow.
UMULT1 = $0BB4

;; Counts down the unsigned multiply's remaining bits in A, looping until all are done.
UMULT2 = $0BC1

;; Ends the unsigned multiply, returning the product in DE and restoring HL from the stack.
MULRET = $0BC4

;; Subtracts the integer HL from DE into the FAC, going to single precision on overflow.
ISUB = $0BC7

;; Adds the integers HL and DE, going to single precision on overflow.
IADD = $0BD2

IADDS = $0BD5

;; Multiplies the integers DE and HL into the integer FAC, going to single precision on overflow.
IMULT = $0BF2

IMULT1 = $0C04

IMULT2 = $0C10

;; Finishes an integer multiply or divide, applying the result sign in B or handling a value of 32768 up.
IMLDIV = $0C15

;; Handles a product with bit 15 set: exactly 32768 goes to <IMULT4>, anything larger is redone in
;; single precision.
IMULT3 = $0C1F

IMULT5 = $0C26

FMULTT = $0C32

;; Returns a product of 32768 as the integer -32768 if negative, else as +32768 in single precision.
IMULT4 = $0C37

;; Makes DE and HL positive for an integer multiply or divide, leaving the result's sign in B bit 7.
IMULDV = $0C45

;; Stores the absolute value of the integer in HL as the integer FAC.
INEGH = $0C4C

INEGA = $0C4D

;; Negates the integer in HL and stores it as the integer accumulator.
INEGHL = $0C51

;; Negates the integer FAC, turning the one overflow case (-32768) into single-precision 32768.
INEG = $0C5B

;; Converts the unsigned 16-bit value in HL to single precision in the accumulator.
INEG2 = $0C66

;; Converts the signed 24-bit value in A:D:E to single precision in the accumulator.
INEGAD = $0C6B

;; Subtracts the double-precision ARG from the double-precision FAC.
DSUB = $0C70

;; Adds the double-precision ARG to the double accumulator (DSUB negates ARG and falls in).
DADD = $0C77

DADD1 = $0C92

DADD2 = $0CA1

;; Subtracts the mantissas when the double add's signs differ, negating a negative result, then normalizes.
DADD3 = $0CCF

;; Normalizes the double-precision FAC, shifting out leading zero bytes and bits, then rounds it.
DNORML = $0CD8

DNORM1 = $0CD9

DNORM2 = $0CE5

;; Enters the double normalize's bit loop, shifting the mantissa left until its top bit is set.
DNORM3 = $0CF6

DNORM5 = $0CFE

;; Rounds the double-precision FAC using its extra low byte and restores the sign bit.
DROUND = $0D0E

DROUNB = $0D11

;; Increments the double mantissa at $411D, carrying into the exponent (OV error on overflow).
DROUNA = $0D20

DRONA1 = $0D25

;; Adds the ARG mantissa to the double accumulator's 7-byte mantissa; carry out in CF.
DMANT_ADD_ARG = $0D33

;; Adds the 7-byte mantissa at HL to the double accumulator's mantissa; carry out in CF.
DADDFO = $0D36

;; Adds the 7-byte number at HL to the one at DE, low byte first; carry out in CF.
DADDS = $0D39

;; Enters the mantissa add loop, adding C bytes at HL into those at DE with carry.
DADDL = $0D3C

;; Adds the byte at HL with carry to A and continues the mantissa add loop.
DADDOP = $0D3D

;; Subtracts the ARG mantissa from the double accumulator's 7-byte mantissa; borrow in CF.
DADDAS = $0D45

;; Subtracts the 7-byte mantissa at HL from the double accumulator's mantissa; borrow in CF.
DADDFS = $0D48

;; Subtracts the 7-byte number at HL from the one at DE, low byte first; borrow in CF.
DADDSS = $0D4B

;; Enters the mantissa subtract loop, subtracting C bytes at HL from those at DE with borrow.
DADDLS = $0D4E

;; Complements the sign byte at HL and negates the 8-byte double mantissa at $411C.
DNEGR = $0D57

DNEGR1 = $0D61

;; Stores C at HL, then shifts the 8-byte number ending at HL right by A bits.
DSHFTR = $0D69

DSHFR1 = $0D6B

;; Shifts the 8-byte number ending at HL right one byte, then continues the A-bit shift.
DSHFRM = $0D70

DSHFR2 = $0D74

;; Finishes a double mantissa right shift one bit at a time, with A + 9 giving the bit count plus one.
DSHFR3 = $0D7D

DSHFR4 = $0D80

DSHFRA = $0D84

DSHFR5 = $0D87

;; Shifts the double accumulator's mantissa right one bit.
DSHFRB = $0D90

;; Rotates the 8-byte number at HL left one bit through carry, low byte first.
DSHFLC = $0D97

;; Rotates the C bytes at HL left one bit through carry, low byte first.
DSHFTL = $0D99

;; Multiplies the double accumulator by the double-precision ARG.
DMULT = $0DA1

;; Enters the double multiply's outer loop on the next ARG byte at DE, shifting a whole byte if it is zero.
DMULT2 = $0DAF

;; Runs the double multiply's bit loop, adding the multiplicand for each set bit and shifting right.
DMULT3 = $0DB7

;; Ends one multiplier byte of the double multiply, looping for the rest and then normalizing.
DMULT4 = $0DC5

;; Shifts the double product right one whole byte for a zero multiplier byte.
DMULT5 = $0DCC

;; Holds the double-precision constant 10.0, whose high half is the single-precision 10.0 at <FTEN>.
DTEN = $0DD4

;; Holds the single-precision constant 10.0, which is also the high half of the double 10.0.
FTEN = $0DD8

;; Divides the double accumulator by 10; the general double divide starts inside at $0DE5.
DDIV10 = $0DDC

;; Divides the double-precision FAC by ARG, leaving the quotient in the FAC; /0 error if ARG is zero.
DDIV = $0DE5

DDIV1 = $0DF9

DDIV2 = $0E12

;; Saves C as ARG's sign, moves the 7-byte mantissa below HL to $414A and zeroes it.
DMULDV = $0E39

DMLDV1 = $0E44

;; Multiplies the double accumulator by 10 (x4 by exponent, add original, double).
DMUL10 = $0E4D

;; Converts the number text at HL into the accumulator as double precision.
FINDBL = $0E65

;; Converts the number at HL into the accumulator.
FIN = $0E6C

FINCHR = $0E6D

;; Reads the next character of a number being parsed and dispatches on a digit, decimal point,
;; exponent letter or type suffix.
FIN_1 = $0E83

FINEX1 = $0EA3

FINEX = $0EA4

FINEC = $0EBD

FINE = $0EC7

;; Scales the parsed number by the power of ten in A, applies its sign, and finishes the conversion.
FINE2 = $0ECA

;; Handles a decimal point while parsing a number, ending the number at a second one.
FINDP = $0EE4

FININT = $0EEE

INFINE = $0EF2

FINDBF = $0EF5

FINSNF = $0EF6

;; Forces the accumulator to single (Z) or double (NZ) precision, preserving all registers.
FINFRC = $0EFB

;; Returns if Z; otherwise multiplies the accumulator by 10 and decrements A.
FINMUL = $0F0A

;; Multiplies the single or double accumulator by 10 and decrements A.
FINMLT = $0F0B

;; Decrements A and returns.
DCRART = $0F16

;; Divides the single or double accumulator by 10 and increments A, preserving DE and HL.
FINDIV = $0F18

;; Adds the next digit at HL into the number being parsed, as an integer while it fits, else as a
;; single or double.
FINDIG = $0F29

FINDGE = $0F51

;; Handles an integer that overflowed while taking a digit, redoing the step in single precision.
FINDG1 = $0F57

;; Converts the parsed integer to single precision and continues adding the digit there.
FINDG2 = $0F59

;; Adds the digit in single precision while the value is under 1E6, otherwise in double precision.
FINDGV = $0F5D

;; Converts the parsed number to double precision and adds the digit there.
FINDG3 = $0F74

;; Multiplies the double-precision value by 10 and adds the digit.
FINDGD = $0F77

;; Adds the signed byte in A to the single-precision accumulator.
FINLOG = $0F89

FADDT = $0F8F

;; Adds a digit into the exponent being parsed in E, capping the exponent at 50 past two digits.
FINEDG = $0F94

FINEDO = $0FA2

;; Prints " IN " and then the line number in HL.
INPRT = $0FA7

;; Prints the integer in HL as a decimal number.
LINPRT = $0FAF

;; Converts the accumulator to text, returning its address in HL.
FOUT = $0FBD

;; Converts the accumulator to text under PRINT USING format flags in A; HL at the text.
PUFOUT = $0FBE

FOUT1 = $0FC7

;; Writes the accumulator's digits after the sign at HL, dispatching on type and format.
FOUT2 = $0FD9

;; Blanks (or star-fills) leading zeros and commas, adding $ and sign as formatted.
FOUTZS = $0FF5

FOTZS1 = $100A

FOTZS4 = $1022

FOTZS2 = $1025

FOTZS3 = $102D

;; Stores the format flags in A and puts a space (sign) at the start of the output buffer.
FOUINI = $1034

;; Formats a single- or double-precision FAC in free format, choosing plain or E/D notation.
FOUFRV = $103D

FOFRS1 = $1057

;; Strips trailing zeros and a bare decimal point from the formatted number, then adds any exponent.
FOFRS2 = $1066

;; Writes an E or D exponent with sign and two digits for the power of ten in A at HL.
FOFLDN = $1074

;; Writes the exponent in A as two decimal digits after HL and ends the text.
FOUCE1 = $1085

FOUCE2 = $1087

FOUTZR = $1092

;; Ends the formatted text at HL with a zero byte and returns its start in HL.
FOUTDN = $1093

;; Formats the FAC as a fixed-point number for PRINT USING.
FOUTFX = $109A

FOUTTD = $10B6

;; Finishes a fixed-format number, adding any trailing sign and then tidying its leading characters.
FOUTTS = $10BF

FFXIX1 = $10C8

FOUBE1 = $10CD

FOUBE5 = $10CE

;; Tries to drop the zero before the decimal point so the number fits, skipping a sign or dollar sign.
FOUBE2 = $10DF

;; Moves the saved characters back one place over the dropped zero, then continues at <FOUBE5>.
FOUBE3 = $10F9

;; Discards the saved characters and puts a % before the field, since the number does not fit.
FOUBE4 = $1102

;; Formats a single or double value for PRINT USING, choosing exponential or fixed-point layout.
FOUFXV = $1109

;; Formats a value too large for fixed point in free format with <FOUT>, preceded by a %.
FFXSDO = $111B

;; Formats a single-precision value in fixed point, falling back to % free format at 10^16 or more.
FFXSFX = $1124

;; Formats a single or double value in fixed point with D significant digits, padding with zeros
;; and finishing at <FOUTTD>.
FFXSDC = $1132

;; Formats a fixed-point value that has digits after the decimal point, rounding off digits that
;; do not fit.
FFXXVS = $1157

FFXXV8 = $1162

FFXXV2 = $1164

;; Formats a fixed-point value with no digits before the decimal point: zeros, the point, then digits.
FFXXV3 = $117F

FFXXV6 = $1190

;; Writes any trailing zeros the field still needs, then finishes at <FOUTTS>.
FFXXV7 = $119A

;; Formats an integer in PRINT USING exponential layout by converting it to single precision first.
FFXIFL = $11A3

;; Formats a single or double value in PRINT USING exponential layout, with 6 or 16 digits.
FFXFLV = $11AA

FFXSFL = $11B0

FFXLV1 = $11D0

FFXLV3 = $11DE

FFXLV2 = $11F8

;; Scales the accumulator by powers of ten into the 6- or 16-digit range; A gets the count.
FOUTNV = $1201

FORBIG = $1208

;; Scales the FAC with <FOUNVC>, then for single precision compares it with 99999.95 before
;; continuing the scaling.
FOUNDB = $1222

FOUNV1 = $1225

FOUT_SCALE_4 = $1233

FOUT_SCALE_5 = $1239

FOUT_SCALE_6 = $1243

FOUT_SCALE_6_1 = $124B

;; Divides the accumulator by 10 until it is below the single or double output bound.
FOUNVC = $124F

FONVC1 = $125E

FONVC2 = $1264

;; Writes A '0' characters at HL, advancing HL.
FOTZER = $1269

FOTZR1 = $126A

;; Returns if Z; otherwise writes A zeros at HL with point or comma separators.
FOTZNC = $1271

FOTZRC = $1273

;; Writes A zeros at HL, inserting the point or commas between them as counted.
FOTZEC = $1277

;; Sets B to the digits before the point (E+D+1) and C to the comma-group counter.
FOUTCD = $127D

FOTCD1 = $1282

FOUTCC = $1288

;; Clears the comma counter in C unless the format flags ask for commas.
FOUICC = $1289

;; Counts a digit off B, writing the decimal point or a comma at HL when one is due.
FOUTED = $1291

;; Writes the decimal point at HL and records its address at $40F3.
FOUTDP = $1294

;; Counts down C to the next thousands separator, writing a comma at HL every third digit.
FOUED1 = $129C

;; Writes the single or double accumulator's integer value as decimal digits at HL.
FOUTCV = $12A4

;; Enters the double-precision digit loop: writes A digits at HL by subtracting powers of ten from
;; the table at DE, then converts the rest as single precision.
FOUCD1 = $12C2

FOUCD2 = $12CB

;; Rounds the single-precision FAC to an integer and writes its decimal digits at HL.
FOUTCS = $12EA

FOUCDC = $12F6

;; Enters the loop that writes the two highest digits of a 24-bit integer at HL, using the table at DE.
FOUCS1 = $12FC

;; Subtracts the power of ten at HL from CDE until it goes negative, counting the digit in B.
FOUCS2 = $130A

;; Writes the integer in FACLO as five decimal digits at HL, with separators.
FOUTCI = $132F

;; Enters the integer digit loop: writes A digits of FACLO at HL using the power-of-ten table at DE.
FOUCI1 = $1335

;; Subtracts the power of ten in DE from HL until it goes negative, counting the digit in B.
FOUCI2 = $1348

;; Holds the double-precision constants number output uses: 10^10, digit range bounds and one half.
TENTEN = $1364

FOUTDL = $136C

FOUTDU = $1374

DHALF = $137C

FHALF = $1380

FFXDXM = $1384

;; Holds the powers of ten from 10^15 down to 10^6 as 7-byte integers, for double-precision output.
FODTBL = $138C

;; Holds 100000 and 10000 as 3-byte integers, for single-precision output.
FOSTBL = $13D2

;; Holds the powers of ten from 10000 down to 1 as 16-bit integers, for integer output.
FOITBL = $13D8

;; Makes the caller's return go through NEG, then resumes the caller.
PSHNEG = $13E2

;; Computes SQR: the square root of the FAC, as the FAC raised to the power 0.5.
FN_SQR = $13E7

;; Applies the ^ operator: raises the number on the stack to the power in the FAC, as single precision.
FPWRQ = $13F2

;; Pops the base from the stack into BCDE and raises it to the power in the FAC (<FPWR>).
FPWRT = $13F5

;; Raises BCDE to the power in the FAC, leaving the result in the FAC; zero to a negative power is
;; a ?/0 error.
FPWR = $13F7

;; Continues the power routine with a nonzero exponent: a zero base gives 0, and a negative base
;; needs an integer exponent.
POSEXP = $1404

;; Computes the power as EXP(exponent * LOG(base)), fixing the sign for a negative base.
FPWR1 = $1421

;; Computes EXP: e raised to the FAC, leaving the result in the FAC; too large a result overflows.
FN_EXP = $1439

;; Holds the count and coefficients of the polynomial EXP uses.
EXPCON = $1479

;; Evaluates the odd polynomial x*P(x^2) for the accumulator, coefficient table at HL.
POLYX = $149A

;; Evaluates the polynomial whose count and coefficients are at HL for the accumulator.
POLY = $14A9

POLY1 = $14B2

;; Computes RND(n): a random integer from 1 to n, or a fraction below 1 for RND(0); n < 0 is an
;; ?FC error.
FN_RND = $14C9

;; Advances the random seed and returns the next random number between 0 and 1.
RND0 = $14F0

;; Enters the random seed multiply for the next seed byte, with eight bits to process.
RNDO0 = $14FA

;; Enters the random seed multiply's bit loop: shifts CDE left and adds the multiplier for a set bit.
RND1 = $14FC

;; Ends one bit of the random seed multiply; after the last byte, stores the new seed and normalizes
;; it into the FAC as a fraction.
RND2 = $1516

;; Computes COS of the FAC in radians, as the sine of the FAC plus pi/2.
FN_COS = $1541

;; Computes SIN of the FAC in radians, reducing the angle by 2*pi before evaluating a polynomial.
FN_SIN = $1547

SIN1 = $1577

;; Holds the constants SIN and COS use: pi/2, 1/4 and the sine polynomial's coefficients.
PI2 = $158B

FR4 = $158F

SINCON = $1593

;; Computes TAN of the FAC in radians, as its sine divided by its cosine.
FN_TAN = $15A8

;; Computes ATN of the FAC in radians, using pi/2 - ATN(1/x) for arguments of 1 or more.
FN_ATN = $15BD

ATN2 = $15D9

;; Holds the count and coefficients of the polynomial ATN uses.
ATNCON = $15E3

;; Lists the addresses of the BASIC function handlers in token order, starting with SGN.
FUNDSP = $1608

SQRFIX = $1614

RNDFIX = $1616

COSFIX = $161C

SINFIX = $161E

TANFIX = $1620

ATNFIX = $1622

;; Lists the BASIC reserved words in token order, starting with END; a word's position is its token.
KEYWORDS = $1650

FOR = $1653

NEXT = $166A

DATA = $166E

INPUT = $1672

GOTO = $1681

IF = $1688

GOSUB = $1691

REM = $169C

ELSE = $16A3

PRINT = $1724

NEW = $174F

TABTK = $1752

TO = $1756

FNTK = $1758

USINTK = $175A

VARPTR = $175F

USRTK = $1765

ERLTK = $1768

ERCTK = $176B

STRING = $176E

INSRTK = $1775

TIME = $177F

THENTK = $178D

NOTTK = $1791

STEPTK = $1794

PLUSTK = $1798

MINUTK = $1799

MULTK = $179A

GREATK = $17A2

EQULTK = $17A3

LESSTK = $17A4

ONEFUN = $17A5

SQRTK = $17B7

ATNTK = $17CC

LASNUM = $180D

MIDTK = $181C

SNGQTK = $1820

;; Lists the addresses of the BASIC statement handlers in token order, starting with END.
STMDSP = $1822

IOGOR = $184C

;; Holds the precedence of the operators +, -, *, /, ^, AND and OR, in that order.
OPTAB = $189A

;; Holds the addresses of the routines that convert a value to a variable's type on assignment.
FRCTBL = $18A1

;; Holds the addresses of the double-precision add, subtract, multiply, divide and compare routines.
DBLDSP = $18AB

;; Holds the addresses of the single-precision add, subtract, multiply, divide and compare routines.
SNGDSP = $18B5

;; Holds the addresses of the integer add, subtract, multiply, divide and compare routines.
INTDSP = $18BF

;; Holds the two-letter error codes, in error number order, starting with NF.
ERROR_CODES = $18C9

ERRSN = $18CB

ERRRG = $18CD

ERROD = $18CF

ERRFC = $18D1

ERROV = $18D3

ERROM = $18D5

ERRUS = $18D7

ERRBS = $18D9

ERRDD = $18DB

ERRDV0 = $18DD

ERRID = $18DF

ERRTM = $18E1

ERRSO = $18E3

ERRLS = $18E5

ERRST = $18E7

ERRCN = $18E9

ERRNR = $18EB

ERRRE = $18ED

ERRUE = $18EF

ERRMO = $18F1

ERRFD = $18F3

ERRL3 = $18F5

;; Holds the error and status message texts: " Error", " in ", READY and Break.
ERR = $191D

INTXT = $1924

READY_MSG = $1929

BREAK_MSG = $1930

;; Searches the stack for the FOR entry of the loop variable at DE, or of any loop when DE is 0.
;; In:    DE = address of the loop variable, or 0
;; Out:   zero = set when found, HL = the entry past its variable address
FNDFOR = $1936

LOOPER = $193A

POPGOF = $194D

;; Checks memory room (REASON), then moves a block up in memory (BLTUC).
BLTU = $1955

;; Copies bytes downward from HL to BC until HL reaches DE (moves a block up in memory).
BLTUC = $1958

BLTLOP = $195B

;; Checks that 2*C more bytes fit above the arrays, with an ?OM error otherwise.
;; In:    C = the number of two-byte entries needed
GETSTK = $1963

;; Checks that HL is far enough below the stack, with an ?OM error otherwise.
;; In:    HL = the highest address that will be used
REASON = $196C

;; Reports an ?OM (out of memory) error through <ERROR>.
OMERR = $197A

;; Ends a run at the end of the program text, with an ?NR error if an error handler never resumed.
PRGEND = $197E

;; Jumps to <ENDCON> to end the run.
ENDCNJ = $198E

;; Reports a ?SN error in a DATA statement, making the DATA line the current line.
DATSNE = $1991

;; Reports a ?SN (syntax) error through <ERROR>.
SNERR = $1997

;; Reports a ?/0 (division by zero) error through <ERROR>.
DV0ERR = $199A

;; Reports an ?NF (NEXT without FOR) error through <ERROR>.
NFERR = $199D

REERR = $19A0

;; Reports the error whose code is in E: an ON ERROR handler takes it if one is set; otherwise prints ?xx
;; ERROR, the line, and READY.
ERROR = $19A2

;; Enters the error handler after the error line is recorded, resetting the stack before going on.
ERRESM = $19AB

;; Resets the stack from SAVSTK through <STKERR>, then resumes at the address in BC.
ERESET = $19AE

;; Records the error code, line and text position, then jumps to an ON ERROR GOTO line if one is set
;; and no handler is running.
ERRMOR = $19B4

NTMDCN = $19D0

;; Prints the error as ?xx ERROR, with the line number in a program, then returns to READY.
NOTRAP = $19E3

;; Prints the message at HL and, unless in direct mode, " in " and the line number, then READY.
ERRFIN = $1A06

;; Discards one stack entry, then prints READY and enters the command loop.
STPRDY = $1A18

;; Prints READY and falls into MAIN.
READY = $1A19

;; Prints the message at HL, starts EDIT on the line after a syntax error, then enters MAIN.
REPINI = $1A28

;; The command loop: reads a line, stores it when it has a number, or runs it.
MAIN = $1A33

;; Prints the character in A after the AUTO line number, then reads the line typed.
AUTELN = $1A51

;; Turns AUTO off and returns to READY.
AUTRES = $1A5A

;; Advances the AUTO line number by its increment, ending AUTO past 65529, then stores the line.
AUTGOD = $1A60

;; Prompts with > and reads a command line, ignoring BREAK and empty lines, then parses its line number.
NTAUTO = $1A76

;; Backs HL up over the spaces before it, then skips one space after the line number.
BAKSP = $1A8B

;; Tokenizes the input line, running it at once when it has no line number, else finding its place.
EDENT = $1A98

;; Deletes the program line with the same number when one exists.
LEXIST = $1AB8

;; Opens room in the program text for the new line and writes its link and line number, unless it is
;; empty.
NODEL = $1ABC

;; Copies the tokenized line from the buffer into the program text, up to its zero byte.
MLOOPR = $1AE1

;; Relinks the program lines, clears the variables and returns to the command loop.
FINI = $1AE8

;; Rebuilds the link of every program line, starting at the beginning of the program text.
LINKER = $1AF8

;; Rebuilds the program's line links starting at the line at DE.
CHEAD = $1AFC

;; Finds the end of the current line and stores the next line's address in its link.
CZLOOP = $1B06

;; Parses a line range (n, n-, -m, n-m) for LIST or DELETE and finds its first line.
SCNLIN = $1B10

;; Takes 65530 as the end of a line range unless a line number follows, with a ?SN error for anything
;; else.
ALLLST = $1B1F

;; Moves the range end to HL and the start to DE, then finds the first line (<FNDLN1>).
SNGLIN = $1B28

;; Leaves HL on the stack under the return address, then finds line DE (FNDLIN).
FNDLN1 = $1B2A

;; Finds the line whose number is in DE: carry and BC at it when found, else BC at the next line.
FNDLIN = $1B2C

;; Finds line DE searching from the line at HL; carry and BC at it when found.
LOOP = $1B2F

;; Executes NEW: clears the screen, erases the program and clears all variables.
ST_NEW = $1B49

;; Erases the program (NEW): turns off trace, empties the text and clears variables.
ERASE_PROGRAM = $1B4D

;; Clears variables, strings and the DATA pointer to run from the program's start.
RUNC = $1B5D

;; Clears the variables, arrays, strings and ON ERROR state, makes every letter single precision,
;; and resets the DATA pointer and the stack.
CLEARC = $1B61

;; Enters CLEARC's loop that sets each letter's default type to single precision.
LOPDFT = $1B69

;; Resets the stack and string temporaries, keeping the caller's return address.
STKINI = $1B8F

;; Sets SP to HL, resets the string temporaries and the output device, and rebuilds the stack base.
;; Out:   HL = the pointer saved in TEMP
STKERR = $1B9A

;; Stores A in SUBFLG and pushes HL and the return address in BC onto the new stack, then exits.
WASDIR = $1BAA

;; Loads HL from TEMP and returns: the exit of the stack reset.
GTMPRT = $1BAF

;; Prints a question mark and a space, then reads a line from the keyboard through <INLIN>.
QINLIN = $1BB3

;; Crunches the line at HL into tokens in the input buffer.
CRUNCH = $1BC0

;; Takes the next character of the line being crunched and stores it, a string or a keyword token.
;; Characters in DATA statements, digits and some punctuation are copied unchanged.
KLOOP = $1BCC

;; Starts the reserved word search for the text at HL, folding a lowercase letter to uppercase.
MUSTCR = $1BF5

;; Retries the reserved word search at the same text position against the next word in the list.
TRYAGA = $1C0C

;; Skips to the next word in the reserved word list, counting tokens in B; returns at the list's end.
LOPSKP = $1C0E

;; Compares the rest of a reserved word with the text, letting GOTO match with spaces after GO.
LOPPSI = $1C1D

;; Advances to the next text character, uppercases it, and continues the reserved word comparison.
NTGOTO = $1C2B

;; Continues the reserved word match if A equals C, else restores the text pointer and tries the next word.
NOTLW1 = $1C33

;; Ends the reserved word search with a match: the token number in C, the text after the word in DE.
FOUND = $1C39

;; Handles the result of the reserved word search, putting a colon before ELSE in the crunched line.
NOTRES = $1C3D

;; Replaces an apostrophe remark with a colon and REM token, then copies the rest of the line unchanged.
CKSNGQ = $1C4A

;; Stores a byte in the crunched line and tracks colons and DATA; after REM copies the rest of the line.
NTSNGT = $1C5A

STUFFH = $1C5B

COLIS = $1C67

NODATT = $1C6A

STR1 = $1C70

KRUNCH_15 = $1C77

;; Ends a crunched line with three zero bytes and returns its length plus 5 in BC.
CRDONE = $1C7D

;; The routine behind RST $18.
DCOMPR = $1C90

;; The routine behind RST $08.
SYNCHK = $1C96

;; Runs FOR: assigns the start value, drops any loop on the same variable and pushes a FOR entry.
;; Integer loops are handled here; strings give a TM error.
ST_FOR = $1CA1

NOTOL = $1CB5

;; Builds the single-precision FOR entry from the limit and optional STEP, then starts the next statement.
SNGFOR = $1CEC

STPSGN = $1D0E

ONEON = $1D0F

NXTCON = $1D1A

;; Runs the next statement: checks for BREAK, moves to the next line at its end and traces with TRON.
;; Ends the program when it runs off the last line.
NEWSTT = $1D1E

GONE4 = $1D36

;; Restores the text pointer after the TRON line number and executes the statement.
NOTTRC = $1D59

;; Gets the first character of a statement and executes it, returning to <NEWSTT> afterwards.
GONE = $1D5A

;; Executes the statement starting with the character in A, or returns if it ends the statement.
GONE3 = $1D5F

;; Dispatches the statement token in A through STMDSP; other characters start an implied LET.
;; Tokens past the statement range go to <ISMID> for MID$ assignment.
GONE2 = $1D60

;; The routine behind RST $10.
CHRGTR = $1D78

CHRGT2 = $1D79

;; Skips spaces, tabs and line feeds, then sets carry for a digit and Z for a zero byte.
;; Finishes the RST $10 character fetch.
CHRCON = $1D7D

NOTLFT = $1D8B

;; Runs RESTORE: points the DATA pointer at the start of the program so READ starts over.
ST_RESTORE = $1D91

RESFIN = $1D96

;; Scans the keyboard and handles BREAK or the shift-@ pause if a key is down.
ISCNTC = $1D9B

;; Pauses on shift-@ for a key, saves the key at $4099, and stops on BREAK.
CNTCCN = $1DA0

;; Runs STOP: stops the program with the Break message, ready for CONT.
ST_STOP = $1DA9

;; Runs END: lets a disk system close its files and stops the program without a message.
ST_END = $1DAE

;; Saves the text pointer for CONT and resets the string temporaries, then stops the program.
CONSTP = $1DB4

;; Stops the program with the Break message, discarding the return address to <NEWSTT>.
STPEND = $1DBE

;; Stops the program, remembering the line and statement for CONT unless in direct mode.
ENDCON = $1DC1

;; Ends a stop by printing Break in the stopped line if A is not zero, else returning to Ready.
DIRIS = $1DD4

;; Runs CONT: resumes the program at the statement where it stopped, or gives a CN error.
ST_CONT = $1DE4

RESERR = $1DE9

;; Runs TRON: turns on the trace of line numbers.
ST_TRON = $1DF7

;; Runs TROFF: turns off the trace of line numbers.
ST_TROFF = $1DF8

;; Discards the word on top of the stack, restores HL from the next one and returns.
POPAHT = $1DFD

;; Runs DEFSTR: makes variables starting with the given letters strings by default.
ST_DEFSTR = $1E00

;; Runs DEFINT: makes variables starting with the given letters integers by default.
ST_DEFINT = $1E03

;; Runs DEFSNG: makes variables starting with the given letters single precision by default.
ST_DEFSNG = $1E06

;; Runs DEFDBL: makes variables starting with the given letters double precision by default.
ST_DEFDBL = $1E09

;; Sets the default type of each letter or letter range in the list to the type code in E.
;; In:    E = the type code (2 integer, 3 string, 4 single, 8 double)
DEFCON = $1E0B

;; Stores the type code in E for the letters from C to B in the default type table.
NOTRNG = $1E25

;; Stores E in A entries of the default type table, then moves on to the next letter range after a comma.
LPDCHG = $1E30

;; Tests whether the character at HL is an uppercase letter.
;; Out:   A = the character, carry = clear for A-Z
ISLET = $1E3D

;; Tests whether A is an uppercase letter, clearing carry for A-Z.
ISLET2 = $1E3E

;; Gets the next character and evaluates a non-negative integer into DE, else FC error.
INTIDX = $1E45

;; Evaluates a non-negative integer expression into DE, else FC error.
INTID2 = $1E46

;; Reports an FC (illegal function call) error.
FCERR = $1E4A

;; Reads a line number at HL into DE, accepting a period for the current line.
LINSPC = $1E4F

;; Reads a line number at HL into DE.
LINGET = $1E5A

;; Reads a line number starting at the character after HL into DE (SN error if too big).
LINGT2 = $1E5B

MORLIN = $1E5E

;; Runs CLEAR: clears the variables, setting the size of the string space first if one is given.
ST_CLEAR = $1E7A

;; Runs RUN: starts the program from the beginning, or clears the variables and goes to a line number.
ST_RUN = $1EA3

;; Runs GOSUB: pushes a return entry with the text pointer and line number, then goes to the line.
ST_GOSUB = $1EB1

;; Pushes the return address in BC and goes to the line number in the program text.
RUNC2 = $1EC1

;; Runs GOTO: reads a line number and continues the program at that line.
ST_GOTO = $1EC2

;; Goes to the line numbered DE, searching from the current line when it lies ahead.
;; In:    DE = the line number
GOTO2 = $1EC5

;; Reports a UL (undefined line number) error.
USERR = $1ED9

;; Runs RETURN: pops the stack to the latest GOSUB entry and continues after that GOSUB.
;; Gives an RG error if there is none.
ST_RETURN = $1EDE

RGERR = $1EEA

;; Continues after a GOSUB by skipping the rest of its statement, returning to <NEWSTT>.
GOBACK = $1EFF

;; Pops the text pointer into HL and skips to the end of the statement.
DATAH = $1F04

;; Runs DATA: skips to the end of the statement, passing over quoted strings.
ST_DATA = $1F05

;; Runs REM: skips to the end of the line, passing over quoted strings.
ST_REM = $1F07

EXCHQT = $1F0B

REMER = $1F0E

;; Runs LET: evaluates the expression after the equals sign and assigns it to the variable.
;; In:    HL = the variable name in the program text
ST_LET = $1F21

REDINP = $1F2B

LETCN3 = $1F2E

LETCON = $1F31

LETCN2 = $1F32

INPCOM = $1F33

INBUFC = $1F5A

DNTCPY = $1F62

COPNUM = $1F66

;; Runs ON: sets the error trap line for ON ERROR GOTO, or dispatches ON n GOTO and ON n GOSUB.
ST_ON = $1F6C

;; Stores the error trap line; turning the trap off inside a trap reports the pending error.
RESTRP = $1F83

;; Runs ON n GOTO or ON n GOSUB: picks the nth line number, or continues if there is none.
NTOERR = $1F95

ISGOSU = $1FA1

LOOPON = $1FA2

;; Runs RESUME: leaves an error trap, continuing at the failing statement, the next one or a line.
;; Gives an RW error outside a trap.
ST_RESUME = $1FAF

;; Runs RESUME NEXT: continues after the statement that caused the error.
RESNXT = $1FCD

;; Restores the line and text pointer of the error, then retries or skips the failing statement.
RESTXT = $1FCF

;; Skips the failing statement to resume after it, stopping if the error happened in a direct command.
NOTBGL = $1FE3

;; Runs ERROR: simulates the error with the given code, using the UE error for unknown codes.
ST_ERROR = $1FF4

;; Reports the error whose code is in E.
GOERR = $2005

;; Runs AUTO: numbers new lines automatically from a starting line by an increment.
ST_AUTO = $2008

SNGAUT = $2025

SNGAU1 = $2026

;; Runs IF: evaluates the condition and runs the THEN part if it is true, else the ELSE part.
ST_IF = $2039

OKGOTO = $2048

;; Runs the chosen part of an IF: goes to a line number, or executes the statement.
DOCOND = $204F

;; Skips a false IF's THEN part to its matching ELSE, counting nested IFs, or to the line's end.
FALSIF = $2056

SKPMRF = $2058

;; Runs LPRINT: sends the PRINT output to the printer.
ST_LPRINT = $2067

ST_LPRINT_1 = $206C

;; Runs PRINT: handles PRINT @ and PRINT # for the cassette, then prints the list of items.
ST_PRINT = $206F

ST_PRINT_8 = $207C

ST_PRINT_9 = $2081

ST_PRINT_10 = $20A5

LPTCD2 = $20D5

;; Starts a new display line if the item at HL will not fit on the current one, then prints it.
ISTTY = $20DD

;; Prints a carriage return if carry is clear, then prints the item and a space.
LINCHK = $20E6

;; Prints a number's string and a space, then continues with the next PRINT item.
LINCH2 = $20E9

;; Prints the string if Z is set, then continues with the next PRINT item.
STRDON = $20F2

;; Prints a carriage return unless the cursor is already at the start of a line (TTYPOS zero).
CRDONZ = $20F9

;; Prints a carriage return.
CRDO = $20FE

;; Finishes a carriage return through the $41D0 hook and returns A zero.
CRFIN = $2103

;; Moves PRINT output to the next 16-column zone for a comma, or writes a comma to the cassette.
COMPRT = $2108

FINISH_CR_HOOK_1_1 = $2117

;; Moves to the next print zone on the display or the printer.
NTCCAS = $2119

;; Moves to the next print zone on the printer, from the printer's column.
LPTCD3 = $211B

;; Moves to the next print zone on the display, or starts a new line past the last zone.
ISCTTY = $2123

;; Starts a new line if carry is clear, else prints the spaces to the next print zone.
CHKCOM = $212B

;; Works out the spaces from the column in A to the next 16-column zone and prints them.
MORCOM = $2130

;; Runs TAB( in PRINT: prints spaces up to the given column on the display or printer.
;; Gives an FC error for the cassette.
TABER = $2137

;; Prints spaces from the display's cursor column up to the TAB column in E.
TTYIST = $2153

;; Prints the spaces that move from the current column to the TAB column in E, or none if already past it.
;; In:    A = current column, E = TAB column
DOSIZT = $2156

ASPA2 = $215A

;; Prints A spaces through <OUTDO>, then resumes the PRINT statement.
;; In:    A = number of spaces (1-255)
ASPAC = $215B

REPOUT = $215E

NOTABR = $2164

;; Ends output to the printer or cassette: turns the cassette off if it was on and makes the video current.
FINPRT = $2169

;; Holds the "?REDO" message shown when keyboard INPUT data is not valid.
TRYAGN = $2178

;; Handles badly formed INPUT or READ data: ?SN for READ, ?FD for cassette INPUT, else ?REDO and a retry.
TRMNOK = $217F

;; Prints ?REDO and returns with HL back at the INPUT statement so it runs again.
RDOINP = $2190

;; Runs INPUT: reads a cassette record for INPUT #-1, or prints the prompt and reads a keyboard line,
;; then assigns the values to the listed variables.
ST_INPUT = $219A

;; Copies cassette bytes into the input buffer until a carriage return or 250 bytes.
FILBUF = $21B2

;; Ends a cassette INPUT record with a zero byte, stops the cassette and joins the shared assignment code.
ENDREC = $21BD

;; Prints any quoted INPUT prompt, then goes on to read a keyboard line at $21DB.
INTCAS = $21C9

;; Prints the quoted prompt at HL and its semicolon, or returns at once if HL is not at a quote.
;; In:    A = character at HL
QTINP = $21CD

;; Prints "? " and reads a keyboard line for INPUT; BREAK stops the program and an empty line skips it.
NOTQTI = $21DB

GETAGN = $21DC

;; Stores a comma before the input text and enters the shared INPUT and READ assignment loop.
INPCN3 = $21EB

;; Runs READ, assigning values from DATA statements starting at the saved DATA position.
ST_READ = $21EF

;; Enters the INPUT and READ assignment loop for INPUT, with HL at the data to read.
INPCON = $21F4

;; Requires a comma, then assigns the next variable in the INPUT or READ list.
LOPDT2 = $21FB

;; Finds the next listed variable and the data for it, moving on to the next DATA statement for READ
;; or asking for more input with "?" when keyboard data runs out.
LOPDAT = $21FD

;; Reads one value from the data at HL into the current variable, as a string or a number by its type.
DATBK = $222D

;; Makes a string from the data at HL, ending at the terminator in B or D, and assigns it.
;; In:    B, D = terminating characters (a quote, or a comma and a colon)
NOWGET = $2240

;; Stores the value read into the variable through <INPCOM>, then checks what follows the value.
DOASIG = $2243

;; Converts the numeric data at HL into the FAC, in double precision for a double variable, and assigns it.
NUMINS = $224D

;; Checks that a value read ends at a comma or the end of the data, else reports bad data via <TRMNOK>.
STRDN2 = $225A

;; Moves to the next listed variable, or at the end of the list saves the DATA position for READ
;; or warns ?Extra ignored when INPUT data is left over.
TRMOK = $2263

;; Restores the text pointer and ends INPUT or READ through <FINPRT>.
FINPRG = $2282

;; Holds the "?Extra ignored" warning shown when INPUT gets more values than variables.
EXIGNT = $2286

;; Skips ahead to the next DATA statement in the program text for READ, giving ?OD at the program's end
;; and noting each line number passed in DATLIN.
DATLOP = $2296

DATFND = $2299

;; Starts reading values if the statement at HL is DATA, else keeps looking for one.
NOWLIN = $22AE

;; Runs NEXT: adds the STEP to the loop variable and loops back to the FOR unless it passed the limit,
;; then does the same for each further variable in a comma list.
ST_NEXT = $22B6

;; Steps one NEXT loop variable (DE) and loops or pops the FOR entry; repeats for a comma list.
NEXTC = $22B9

;; Steps an integer FOR variable with <IADD>, giving ?OV on overflow, and compares it with the limit.
INTNXT = $22EA

;; Ends the loop if the variable passed its limit, else continues after the FOR statement on its line.
FINNXT = $2313

;; Drops the finished FOR entry and runs the next statement, or steps the next variable after a comma.
LOOPDN = $2324

;; Checks for an opening parenthesis and evaluates the expression that follows.
FRMPRN = $2335

;; Evaluates the expression at HL into the accumulator.
FRMEVL = $2337

;; Evaluates the expression at HL starting at the lowest operator precedence (D zero).
FRMCHK = $2338

;; Evaluates an expression with operators above precedence D, the core of FRMEVL.
LPOPER = $233A

RETAOP = $2346

;; Gathers the relational operators (less than, equals, greater than) after an operand into a mask in D, giving ?SN for repeats.
TSTOP = $2349

NOTSTV = $234A

LOPREL = $234D

;; Applies the operator at HL: relationals go to <FINREL>, string + to <CAT>, and an arithmetic
;; operator that binds tighter than B saves the left operand and evaluates the right one.
ENDREL = $2364

;; Pushes the FAC as the left operand of a numeric operator, giving ?TM for a string, then evaluates
;; the right operand.
NUMREL = $2395

PUSVAL = $2399

PUSDVR = $23BA

VPSHD1 = $23C4

VPUSHD = $23C5

FINTMP = $23CD

;; Sets up ^: pushes the left operand as single precision and evaluates the right operand.
EXPSTK = $23D4

;; Sets up AND or OR: pushes the left operand as an integer and evaluates the right operand.
ANDORD = $23E1

;; Sets up a relational operator: saves the left operand, number or string, and evaluates the right one.
FINREL = $23EC

;; Applies a pending operator to the stacked left operand and the FAC, bringing both to one type first
;; and calling the routine for that type.
APPLOP = $2406

;; Applies an operator whose left operand is double precision, converting the FAC to double to match.
STKDBL = $2438

SNGDBL = $2446

SETDBL = $244B

DODSP = $2451

;; Applies an operator to a double FAC and an integer or single left operand, which becomes double.
FACDBL = $2460

;; Applies an operator whose left operand is single precision, converting the FAC to single to match.
STKSNG = $2472

SNGDO = $2477

;; Applies an operator to a single FAC and an integer left operand, which becomes single.
FACSNG = $247C

;; Divides the integer in DE by the integer in HL in single precision, leaving the quotient in the FAC.
INTDIV = $2490

;; Evaluates one operand at HL into the FAC: a number, variable, string, unary minus, NOT or a function.
;; Gives ?MO if the operand is missing.
EVAL = $249F

MOERR = $24A0

NTDERC = $24D3

NTERC = $24D9

;; Handles VARPTR, returning a variable's address as an integer, or ?FC if it doesn't exist.
NTERL = $24E7

VARRET = $24F1

;; Dispatches USR, INSTR, MEM, TIME$, POINT, INKEY$, STRING$, FN and the other built-in functions.
NTVARP = $24FF

;; Evaluates a parenthesized expression at HL, checking both parentheses.
PARCHK = $252C

;; Evaluates a unary minus, evaluating its operand and negating the FAC with <VNEG>.
DOMIN = $2532

;; Restores the text pointer to HL and returns, the shared exit of functions and unary minus.
LABBCK = $253E

;; Loads the variable named at HL into the FAC; a string leaves its descriptor address in the FAC.
ISVAR = $2540

;; Loads the variable at DE into the FAC, entered once its address is known.
RETVAR = $2543

;; Calls a built-in function, first evaluating the string and number arguments for the string functions
;; that take them.
;; In:    A = function token minus $D7
ISFUN = $254E

;; Evaluates a function's argument in parentheses, as single precision where needed, and calls it.
OKNORM = $256F

;; Calls the built-in function whose doubled number is in HL through FUNDSP, returning through $253E.
NOTFRF = $257F

FINGO = $2583

;; Jumps to the address stored at HL+BC, dispatching through a table of addresses.
DISPAT = $2586

;; Compares the string on the stack with the string in the FAC, leaving the result in A for DOCMP.
STRCMP = $258C

;; Compares two strings in memory a byte at a time, the shorter one being less when they match.
;; In:    BC, E = first string's address and length; HL, D = second string's
CSLOOP = $25A1

;; Turns a comparison result in A into -1 (true) or 0 (false) in the FAC by the relational mask.
DOCMP = $25B8

;; Evaluates NOT, complementing every bit of its operand as an integer.
NOTER = $25C4

;; Goes back to <RETAOP> to continue evaluating the expression.
RETAPG = $25D6

;; The routine behind RST $20.
GETYPR = $25D9

;; Sets the type flags from VALTYP in A after its CP 8: carry clear for double, else Z for a string
;; and minus for an integer.
CGETYP = $25DE

;; Returns the flags for double precision: carry, zero and sign all clear.
NCASE = $25E5

;; Applies AND or OR to the stacked integer and the FAC as 16-bit integers, leaving an integer result.
DANDOR = $25E9

;; ANDs DE with HL, the high byte in A and the low byte in L, for the AND operator.
NOTOR = $25FD

;; Continues a DIM list: returns at the end of the statement, else requires a comma and goes on.
DIMCON = $2603

;; Runs DIM, creating each array in the list with the sizes given.
ST_DIM = $2608

;; Finds the variable named at HL, creating it if needed, and returns the address of its value in DE.
PTRGET = $260D

;; Enters PTRGET with DIMFLG already set, parsing the name whose first character is in B.
PTRGT2 = $2612

ISSEC = $2622

EATEM = $2623

;; Finds a variable's type from its suffix (%, $, ! or #) or from the DEF type table.
NOSEC = $262B

;; Records the variable's type and sends a name followed by ( to the array code, else searches
;; the simple variables.
HAVTYP = $2652

NOARYS = $2664

;; Searches the simple variable table for an entry with the type and name being looked up.
LOPFND = $266D

NOTIT1 = $2686

;; Handles a simple variable not found: returns zero for VARPTR or a read, else adds a zeroed entry.
NOTFNS = $268E

ZEROER = $26BE

;; Returns the address of the found variable's value in DE.
FINPTR = $26CC

;; Returns DE = 0 when VARPTR names a variable that doesn't exist.
VARNOT = $26CF

;; Returns zero, or an empty string, in the FAC for a variable that doesn't exist yet.
FINZER = $26D5

POPHR2 = $26E7

;; Evaluates an array reference's subscripts, then looks the array up in the array table.
ISARY = $26E9

INDLOP = $26EF

SUBSOK = $2703

;; Searches the array table for the array, giving ?DD if DIM finds it and ?BS for the wrong number
;; of subscripts.
LOPFDA = $270F

NMARY2 = $2727

NMARY1 = $2728

;; Raises ?BS ERROR, a subscript out of range.
BSERR = $273D

;; Creates a new array at the end of the array table, 11 elements per dimension unless DIMmed,
;; and zeroes it.
NOTFDD = $2742

LOPPTA = $275C

NOTDIM = $2763

ZERITA = $277C

;; Works out an array element's address from its subscripts, giving ?BS if one is out of range.
GETDEF = $2795

INLPNM = $279A

SMLVAL = $27BD

DONMUL = $27C2

FINNOW = $27C5

;; Runs MEM, returning the number of free bytes of memory in the FAC.
MEM = $27C9

;; Runs FRE: free string space after compacting for a string argument, else the free bytes in memory.
FN_FRE = $27D4

;; Returns HL - DE as an unsigned number in the FAC, through <INEG2>.
GIVDBL = $27EC

;; Runs POS, returning the current print column as an integer.
FN_POS = $27F5

;; Returns the unsigned byte in A as an integer in the FAC.
;; In:    A = value
SNGFLT = $27F8

GIVINT = $27FA

;; Runs USR, calling the machine-language routine whose address is in USRTAB with the argument in the FAC.
USRFN = $27FE

;; Converts the accumulator to the type in A (VALTYP-style) through the conversion table at $18A1.
DOCNVF = $2819

;; Gives an ID error if BASIC is in direct mode (CURLIN $FFFF); otherwise returns.
ERRDIR = $2828

;; Raises ?ID ERROR, a statement not allowed in direct mode.
IDERR = $2831

;; Runs STR$, converting the number in the FAC to text and making it a temporary string.
FN_STR = $2836

;; Copies the string of descriptor HL into new string space; DE points at the new descriptor.
STRCPY = $2843

;; Allocates A bytes of string space and builds a descriptor for them in DSCTMP.
;; In:    A = the string's length
;; Out:   DE = the allocated space, HL = DSCTMP
STRINI = $2857

;; Writes the length in A and address in DE into the descriptor at DSCTMP.
;; In:    A = length, DE = string address
;; Out:   HL = DSCTMP
STRAD2 = $285A

STRAD1 = $285D

PUTDEI = $285F

;; Builds a temporary string from the text at HL, ending at a quotation mark or zero.
STRLIT = $2865

;; Builds a temporary string from the literal after HL, ending at a quotation mark or zero.
STRLTI = $2866

STRLT3 = $2868

;; Builds a temporary string from the text after HL, ending at zero or the delimiters in B and D.
STRLT2 = $2869

;; Enters STRLT2's scan loop, counting characters in C until zero or the delimiter in B or D.
STRGET = $286C

;; Ends a literal scan: skips a closing quotation mark, then makes the counted text a temporary string.
STRFIN = $2878

;; Copies the descriptor in DSCTMP to a new temporary and points FAC at it as a string result.
;; Gives an ST error when the temporary descriptors are all in use.
PUTNEW = $2884

;; Prints the string that starts at HL+1, ending at zero or a quotation mark.
STROUI = $28A6

;; Prints the string at HL through a zero or a quotation mark.
STROUT = $28A7

;; Prints the string in FAC, freeing it if it is a temporary.
STRPRT = $28AA

;; Enters STRPRT's loop, printing D-1 characters from BC.
STRPR2 = $28B1

;; Allocates A bytes of string space, collecting garbage or giving OS error; DE points at it.
GETSPA = $28BF

PPSWRT = $28D8

;; Handles a string-space shortage: gives OS error if garbage was already collected,
;; otherwise collects it and retries the allocation.
GETSPA_2 = $28DA

;; Compacts string space, moving every live string up to the top of memory.
GARBAG = $28E6

FNDVAR = $28E9

;; Enters the garbage collector's scan of the temporary string descriptors, then the simple variables.
TVAR = $28F7

;; Enters the garbage collector's scan of the simple variables, checking each string one.
SVARS = $2903

SVAR = $2906

SKPVAR = $291A

ARYVA2 = $2920

;; Enters the garbage collector's scan of the arrays, checking each element of string arrays.
ARYVAR = $2921

ARYSTR = $293F

DVAR2 = $294A

;; Checks the string descriptor at HL during garbage collection, keeping the highest one found.
GC_CHECK_STRING = $294B

;; Ends a garbage collection pass: moves the highest string found up to FRETOP and starts another pass,
;; or returns when no string remains to move.
GRBPAS = $296B

;; Concatenates the string in FAC with the string expression after the plus sign at HL.
;; Gives an LS error when the result would exceed 255 characters.
CAT = $298F

LSERR = $29A3

;; Copies the string of the descriptor on the stack to DE.
MOVINS = $29C6

;; Copies L bytes from BC to DE.
MOVSTR = $29CE

;; Enters MOVSTR's copy loop: copies bytes from BC to DE, decrementing L, until L is zero.
MOVLP = $29CF

;; Checks the accumulator holds a string and frees it if temporary; HL points at its descriptor.
FRESTR = $29D7

;; Frees the string in FAC if it is a temporary.
;; Out:   HL = its descriptor
FREFAC = $29DA

;; Frees the temporary string whose descriptor HL points at; returns the descriptor in HL.
FRETM2 = $29DD

;; Frees the temporary string whose descriptor DE points at, reclaiming its space if it is lowest.
;; In:    DE = the descriptor
;; Out:   HL = the descriptor
FRETMP = $29DE

;; Exits FRETMP without reclaiming string space, restoring HL to the descriptor.
NOTLST = $29F3

;; Releases the descriptor at DE if it is the most recent temporary.
;; In:    DE = the descriptor
;; Out:   zero = it was released, BC = the last temporary's string address
FRETMS = $29F5

;; Returns the length of the string argument for LEN.
FN_LEN = $2A03

;; Frees the string argument and returns its length in A, with Z set when it is empty.
LEN1 = $2A07

;; Returns the code of the string argument's first character for ASC; FC error if it is empty.
FN_ASC = $2A0F

;; Returns the first character of the string argument in A; FC error if it is empty.
ASC2 = $2A13

;; Returns a one-character string of the code argument for CHR$.
FN_CHR = $2A1F

;; Stores E as the character of the new one-character string and returns it as a temporary.
SETSTR = $2A27

;; Drops a stacked value and returns the string in DSCTMP as a temporary result.
FINBCK = $2A2B

;; Parses STRING$(count, character) and returns the repeated-character string.
STRNG = $2A2F

;; Takes STRING$'s character from the first character of its string argument.
STRSTR = $2A47

;; Pops the count into E and builds a string of E copies of the character in A.
CALSPA = $2A4A

SPACE2 = $2A4C

;; Enters the fill loop of STRING$, storing A at HL for each of the E characters.
SPLP = $2A5A

;; Returns the leftmost characters of a string for LEFT$.
FN_LEFT = $2A61

;; Enters LEFT$'s substring code with the start offset in A and the count in B.
LEFT3 = $2A65

;; Returns up to B characters of the string at descriptor HL, from offset C, for PRINT USING.
;; In:    HL = the descriptor, B = count, C = start offset
LEFTUS = $2A68

;; Makes a temporary of up to B characters from offset C of the string whose descriptor HL points at.
LEFT2 = $2A69

;; Takes the whole string for a substring whose count is not less than the length.
ALLSTR = $2A70

;; Returns the rightmost characters of a string for RIGHT$.
FN_RIGHT = $2A91

;; Returns a substring from a given position, with an optional length, for the MID$ function.
;; Gives an FC error when the position is zero.
FN_MID = $2A9A

;; Finishes MID$'s arguments and computes its offset and count, returning into LEFT2's code.
MID2 = $2AB0

;; Converts the leading number in the string argument to a value for VAL.
FN_VAL = $2AC5

;; Checks the closing parenthesis of LEFT$ or RIGHT$ and pops the descriptor and count (B).
PREAM = $2ADF

;; Pops a string function's descriptor (DE) and byte argument (B) from under the return address.
PREAM2 = $2AE2

;; Passes a MID$ assignment to Disk BASIC's hook; SN error for any other token in A.
ISMID = $2AE7

;; Reads the port given by the argument for INP and returns the byte.
FN_INP = $2AEF

;; Executes OUT, writing a byte value to a port.
ST_OUT = $2AFB

;; Skips to the next character and evaluates an integer expression into DE.
;; Out:   DE = the value, A = D
GETINT = $2B01

;; Evaluates the expression at HL as an integer in DE; sign flag from the high byte.
GETIN2 = $2B02

;; Converts the accumulator to an integer in DE, keeping HL; A and flags from D.
INTFR2 = $2B05

;; Reads a port number and, after a comma, a byte value for OUT; stores the port for the I/O stubs.
SETIO = $2B0E

;; Skips to the next character and evaluates a byte expression into A and E.
GTBYTC = $2B1B

;; Evaluates the expression at HL as a byte in A and E; FC error outside 0-255.
GETBYT = $2B1C

;; Converts FAC to a byte in A and E and rereads the current character; FC error outside 0-255.
CONINT = $2B1F

;; Executes LLIST, listing the program to the printer.
ST_LLIST = $2B29

;; Executes LIST, displaying the program or a range of its line numbers.
ST_LIST = $2B2E

;; Enters LIST's loop, which prints each line up to the end of the range, checking for BREAK.
LIST4 = $2B33

;; Prints the zero-terminated string at HL.
LISPRT = $2B75

;; Expands the crunched line at HL into the input buffer, spelling out its reserved words.
BUFLIN = $2B7E

PLOOP = $2B89

PLOOP2 = $2B8C

;; Expands a keyword token into its keyword text while detokenizing a line, dropping ELSE's colon.
NTQTTK = $2BA0

LOPRES = $2BAC

MORPUR = $2BB7

;; Executes DELETE, removing a range of program lines; FC error if the range is invalid.
ST_DELETE = $2BC6

;; Gives DELETE's FC error when carry is clear, otherwise prints Ready and removes the lines.
FCERRG = $2BD6

;; Moves program text from DE up to VARTAB down to BC and sets VARTAB to the new end.
DEL = $2BE4

MLOOP = $2BE8

;; Executes CSAVE, writing a header, the one-character file name and the program text to tape.
ST_CSAVE = $2BF5

;; Enters CSAVE's loop, writing each byte of the program text to tape, then stops the cassette.
LOPCSO = $2C12

;; Executes CLOAD, loading a program from tape, or CLOAD?, comparing the tape with the program.
ST_CLOAD = $2C1F

ST_CLOAD_12 = $2C25

;; Saves CLOAD's file name and verify flag, clears the program for a plain CLOAD, and reads the tape.
ST_CLOAD_13 = $2C33

;; Waits for CLOAD's three header bytes, then checks the tape's file name against the one asked for.
LOPCLK = $2C47

LOPCL2 = $2C49

;; Starts reading the tape's program into memory at the start of the program text.
NONAMC = $2C5C

;; Enters CLOAD's read loop, storing or comparing each byte until three zeros end the program.
DOCRS = $2C5F

DOCSMR = $2C61

OKCASS = $2C7A

;; Prints BAD when CLOAD? finds a difference, and returns to the command level.
NOGOOD = $2C8A

SKPFIL = $2C93

ZERSRF = $2C96

GETCHZ = $2C98

;; Holds the message BAD and a carriage return, printed when CLOAD? finds a difference.
NOOKCS = $2CA5

;; Returns the byte at the address argument for PEEK.
FN_PEEK = $2CAA

;; Executes POKE, storing a byte value at an address.
ST_POKE = $2CB1

;; Executes the USING part of PRINT, formatting the values that follow by the format string.
PRINUS = $2CBD

REUSST = $2CCB

INIUS = $2CD3

FCERR3 = $2CDD

BGSTRF = $2CE7

LPSTRF = $2CEB

;; Prints the percent sign of an unfinished string field as plain text and resumes the format scan.
NOSTRF = $2CF9

;; Prints the format character in A as text, then scans the format string for the next field.
NEWUCH = $2CFD

PRCCHR = $2D03

PLSFIN = $2D06

NOTSPC = $2D3E

DOLRNM = $2D45

SPCNUM = $2D49

NUMNUM = $2D4C

;; Starts a numeric field at a period in the format string if a number sign follows it.
DOTNUM = $2D66

AFTDOT = $2D70

;; Checks a numeric field for the four exponent marks that request scientific notation.
FINNUM = $2D7A

ENDNUS = $2D99

SGNTRL = $2DB0

;; Evaluates the next value and prints it in the numeric field just scanned.
;; Gives an FC error when the field has more than 24 digits.
ENDNUM = $2DB5

FNSTRF = $2DD3

SEMUSN = $2DE5

;; Recomputes the position in the format string after evaluating a value, then continues the scan.
CRDNUS = $2DE6

;; Prints the last format character as text and ends the format string, reusing it if values remain.
REUSIN = $2DFE

FINUSI = $2E04

FLDFIN = $2E09

;; Handles a one-character string field marked by an exclamation point.
SMSTRF = $2E14

ISSTRF = $2E17

;; Pads a string field with B-1 spaces, then moves to the next value.
UPRTSP = $2E40

;; Prints a plus sign when D is nonzero, for PRINT USING; keeps A.
PLSPRT = $2E49

;; Stores the error code in A and, after a syntax error in a program line, edits that line.
ERREDT = $2E53

;; Executes EDIT, letting the user change a program line with the editing commands; UL error if missing.
ST_EDIT = $2E60

EREDIT = $2E64

EEDITS = $2E65

LLED = $2E7C

INLED = $2E7D

LENLP = $2E91

DISPED = $2E99

DISPI = $2E9B

DISP = $2E9E

;; Dispatches an EDIT command key, after any repeat count in D, to its handler.
NOTDGI = $2EB0

NTZERD = $2EBB

NOTLW4 = $2ECF

;; In EDIT, prints and moves past up to D characters of the line at HL, counting B.
SPED = $2F0A

;; Handles the EDIT K command, deleting characters up to the D-th occurrence of a typed character.
KED = $2F16

SED = $2F1C

SRCALP = $2F26

NOTSRC = $2F37

POPART = $2F3E

;; Handles the EDIT L command, printing the rest of the line and restarting at its beginning.
LED = $2F40

;; Handles the EDIT D command, deleting D characters and showing them between exclamation marks.
DED = $2F4A

DELLP = $2F52

;; Prints the exclamation mark that brackets characters deleted in EDIT.
TYPSLH = $2F5F

;; Handles the EDIT C command, replacing D characters with typed ones.
CED = $2F65

;; Handles the EDIT H command, removing the rest of the line and entering insert mode.
HED = $2F75

XED = $2F78

;; Handles the EDIT I command, inserting typed characters until Enter or ESC.
IED = $2F7D

;; Handles backspace in EDIT's insert mode, deleting the character before the cursor.
TYPARW = $2F92

TYPAR1 = $2F94

;; In EDIT, deletes the character at HL by shifting the rest of the line left; decrements C.
DELCHR = $2FA1

CMPRSS = $2FA3

;; Inserts the typed character in A when the line has room, otherwise ignores it.
NTARRW = $2FB0

DINGI = $2FB7

OKINS = $2FB9

;; Handles backspace in EDIT's command mode, moving the cursor back D characters.
DELED = $2FD2

CRED = $2FE0

EED = $2FE3

EDITRT = $2FEB

;; Handles the EDIT Q command, abandoning the changes and returning to the command level.
QED = $2FF6

;; Writes the leader and sync byte at 500 baud.
WSYNCZ = $3000

;; Writes the leader and sync byte at 1500 baud.
SYNCWZ = $3003

;; Waits for the leader and sync byte at 500 baud.
RSYNCZ = $3006

;; Waits for the leader and sync byte at 1500 baud.
SYNCRZ = $3009

;; Stops the cassette motor.
CASOFF = $300C

;; Starts the cassette motor and waits for it to come up to speed.
CTONZ = $300F

;; Boots the disk in drive 0.
BOOT = $3012

;; Starts the machine at power-up and reset.
INIT = $3015

;; Finds which device interrupted, through RST $38.
POLLZ = $3018

;; The RS-232 set-up driver.
RSINIZ = $301B

;; The RS-232 input driver.
RSINZ = $301E

;; The RS-232 output driver.
RSOUTZ = $3021

;; The keyboard driver.
KEYBDZ = $3024

;; The router's driver; the Model 4 has no router.
DOROTZ = $3027

;; Takes a PRINT #-n or INPUT #-n's number for SWITCH.
LKSEE = $302A

;; Watches quotes and colons as PLOOP copies a line.
KANA = $302D

;; The TIME$ function: the date and time as a string.
DOTIME = $3030

;; Writes the date at HL, as MM/DD/YY.
RTDATZ = $3033

;; Writes the time at HL, as HH:MM:SS.
RTCLKZ = $3036

;; The nonmaskable interrupt, through NMI at $0066: the reset button restarts the machine; otherwise the disk
;; controller interrupted, and the DOS's handler at NMI_VECTOR takes it.
DOSIT = $3039

;; Asks for the cassette's speed.
CPRMPZ = $3042

;; The keyboard's translation table, indexed by key number: the row times eight plus the column, plus 64 with
;; shift and 128 with shift lock. Rows 0-3 are @ and the letters, 4 and 5 the digits and punctuation, 6 ENTER,
;; CLEAR, BREAK, the arrows and space; row 7 is the shift keys, which never index it. The Model III fills the slots
;; no key uses with routines, and the Model 4 with zeros; the Model 4's shift cancels shift lock, so its last
;; quarter, for both, holds the cassette prompt instead.
KBTAB = $3045

;; Tests whether the two shift keys are one key, as SHFEQU says: Z when they work separately, the right one being
;; shift lock.
CHKEQU = $3060

;; No key is down: the next one repeats only after the full delay.
;; Out:   A = 0
NOKEY = $307D

;; Stores the shift lock flag, and returns no key.
FLP1 = $30A0

EXITNK = $30A1

;; Turns shift lock on or off.
FLPFLP = $30BD

;; Control-*: prints the screen, and returns no key.
GOSCRP = $30E0

;; Finishes a key: control-* prints the screen and BREAK makes a DOS request through RST $28.
;; In:    A = the key, zero = set for control-*, HL = CNTFLG
;; Out:   A = the key
CHKBRK = $30FD

;; Moves the scan to the next row.
BUMP = $3120

;; Gets the key last pressed, to see whether it is still down.
;; Out:   L = its row's place in KEYBOARD_IMAGE, A = its bit
GETRC = $313D

;; The printer's translation of the printable characters, $20-$7F: each as itself, except that revision B prints
;; ` as @.
VDTAB = $3145

;; Writes a 500 baud pulse: positive, then negative, then back to rest, and waits out the rest of half a cell.
CTPULS = $31A5

CTPULS_1 = $31AB

CTPULS_2 = $31B3

CTPULS_3 = $31BA

;; Stops the motor after CLOAD? finds a difference.
;; Out:   HL = the BAD message
CTOFFX = $31BD

;; Stops the motor, and puts back the interrupts the tape turned off.
CASOFZ = $31C0

;; Starts the motor, clears the tape's marks from the screen, and waits half a second for the tape to come up to
;; speed.
;; Keeps: BC, DE, HL
CTON = $31D1

;; Starts the motor.
CTON0 = $31E8

;; Writes OPTIONS_PORT and its copy in IOSTAT.
;; In:    A = the value
CASET = $31ED

;; Puts the cassette output at rest, which also clears the 500 baud input latch.
CTSTAT = $31F3

CTCHG = $31F4

;; Takes the #-n and comma of PRINT #-n and INPUT #-n, which go to the 500 baud routine whatever the speed; without
;; a #, SWTC1 chooses the speed.
;; In:    HL = the text, the routine's vector on the stack
LK = $31F7

;; Reads a byte at 500 baud.
;; Out:   A = the byte
RDATA = $3203

CTBO = $3205

;; Blinks the asterisk at the top right every 32 bytes.
;; In:    D = the byte
;; Out:   A = the byte
CTB1 = $320A

CTB2 = $321D

;; Reads a 500 baud bit into D: waits for the clock pulse, then looks for a data pulse a half cell later. BREAK
;; gives up.
;; In:    D = the bits so far
;; Out:   D = shifted left, with the bit at the bottom
CTBIT = $3220

CB0 = $3221

CB1 = $322E

CB2 = $3230

CB3 = $3237

CB4 = $323B

;; Writes the byte in A at 500 baud: a clock pulse for each bit, and a data pulse after it for a 1.
;; In:    A = the byte
;; Keeps: AF, BC, DE
WDATA = $3241

BYT0 = $3247

BYT1 = $3251

EXITD = $3254

EXITB = $3255

BYT2 = $3258

BYT3 = $325A

;; Writes the 500 baud leader of zero bytes and the $A5 sync byte, and makes WDATA the tape writer.
;; Keeps: HL
WSYNC = $325E

CSAV1 = $3268

;; Waits for a 500 baud leader of 64 zero bits and the $A5 sync byte, shows ** at the top right, and makes RDATA the
;; tape reader.
;; Keeps: HL
RSYNC = $3274

HEADR = $327B

HEADR1 = $327F

CLOD1 = $3288

CLOD2 = $3290

EXITH = $3297

EXITBC = $3298

;; Writes the 1500 baud leader of 256 $55 bytes and the $7F sync byte, and makes DATAW the tape writer. The $A5 in
;; A on return is the 500 baud sync byte, which CLOAD then writes, as a 500 baud tape has it.
;; Keeps: HL
SYNCW = $329B

SYNLP1 = $32A4

;; Writes a byte at 1500 baud without its start bit, for the leader.
DATAWA = $32B4

;; Writes the byte in A at 1500 baud: a 0 start bit, then the bits from the top.
;; In:    A = the byte
;; Keeps: AF, BC, DE
DATAW = $32BA

DATAW1 = $32C1

DATAW2 = $32C3

;; Reads a byte at 1500 baud: its start bit, then eight.
;; Out:   A = the byte
DATAR = $32CA

DATAR1 = $32CF

;; Waits for a 1500 baud leader and the $7F sync byte, shows ** at the top right, and makes DATAR the tape reader.
;; The leader's cycles tell which edge to time from: the edge whose intervals are steady.
;; Keeps: HL
SYNCR = $32DA

BAD = $32E5

LOOK = $32E7

EDGE = $32F5

EDGE1 = $32FA

EDGE2 = $330A

INCH = $330E

INCL = $3313

CHEZK = $3316

SETF = $331E

SETFR = $3325

FDSYNC = $3327

;; Writes the top bit of C at 1500 baud: one cycle, high then low, short for a 1 and long for a 0.
;; In:    C = the bits
;; Out:   C = rotated left
BITOUT = $3335

BIT1 = $3339

BIT0 = $333E

BIT3 = $3341

BIT4 = $3348

;; Counts until the tape's next edge interrupts: RCASIN or FCASIN then returns past SEEK's caller's call. BREAK
;; gives up.
;; Out:   C = the count, which CONVRT turns into a bit
SEEK = $3350

SEEK1 = $3353

;; Gives up a tape on BREAK: shows BK at the top right and goes to BREAK_VECTOR.
ABORT = $335C

;; The tape's signal rose, through POLL.
RCASIN = $3365

;; The tape's signal fell, through POLL.
FCASIN = $3369

;; Ends SEEK's count when the level matches the edge, returning to SEEK's caller; a glitch lets SEEK go on.
;; In:    E = the level the edge leaves, C = SEEK's count, AF and SEEK's return on the stack
CASINT = $336B

EXTRA = $3379

;; Shifts the bit a count stands for into D: a short cycle is a 1. A count out of range shows D at the top right.
;; In:    C = the count, D = the bits so far
;; Out:   D = shifted left, with the bit at the bottom
CONVRT = $337C

ERROR1 = $3388

;; The keyboard driver: returns the character of a newly pressed key, or of a held key when it repeats. Pressing
;; the right shift key alone, on machines whose shift keys work separately, turns shift lock on or off. Shift and
;; the down arrow is control.
;; Out:   A = the character, or zero for none
KEYBD = $338E

KEYBD1 = $33A3

NOCTRL = $33B4

KLOOP1 = $33BF

;; A key is held: counts the scans, and repeats it when they reach TDELAY, faster after the first time.
REPKEY = $33DA

;; A key went down: debounces it and finds its number.
;; In:    A = its bit, BC = its row, D = the row's first key, L = its place in KEYBOARD_IMAGE
KEYDWN = $33F8

NEWKEY = $340B

KLOOP2 = $3411

;; Adds shift and shift lock to the key number, and translates it through KBTAB.
CHKSHF = $3417

EQU = $3421

CHSHLK = $3427

DONE = $342F

DONE1 = $3447

DONE2 = $3452

;; Starts the machine: sets up the hardware, copies the RAM image, clears the screen, and boots a disk unless BREAK
;; is held or there is no disk controller, or else asks for the cassette's speed and starts BASIC. The Model 4 first
;; clears the 6845's registers, so the display starts at the top of video RAM.
;; In:    A = 0
INITZ = $3455

;; Waits up to about a second for the head to reach track 0, or starts BASIC.
DOBOOT = $3498

INIT1 = $349B

;; Boots drive 0: waits for five index holes, showing Diskette? while none come, then reads sector 1 of track 0 to
;; BOOT_BUFFER and runs it. The read takes each byte with INI, the drive select's wait holding the Z80 until the
;; byte is ready, until the controller's NMI ends it at INTUPT.
BOOTZZ = $34AB

BOOTZX = $34AD

BOOTZY = $34B0

BOOTZW = $34C7

RETRY = $34CA

VLOOP = $34EE

BOOTLP = $34F7

;; The read ended: runs the boot sector, or reads it again after an error.
INTUPT = $3502

;; Waits a few microseconds for the disk controller.
STALL = $3518

;; DOSIT's ending: a disk NMI goes to NMI_VECTOR, and reset waits for the button to be let go and restarts.
;; In:    zero = set for reset
DOINIT = $351C

DOINI1 = $351F

;; The real-time clock's interrupt, 30 times a second through CLOCK_VECTOR (60 on a Model 4 at 4 MHz, where the
;; count of 30 makes two seconds for each real second): blinks the cursor every seven ticks, counts the time and date
;; each second, and shows the time at the top right when CLOCKN has turned it on.
CLOCKZ = $3529

CLOCK4 = $3554

CLOCK3 = $3556

CLOCK5 = $3557

TIMLOP = $3564

DAYRST = $3583

;; Shows the time at the top right when a second has passed, if CLOCKN turned it on.
CLKOUT = $3591

CLKTRA = $359D

;; Writes the time as HH:MM:SS.
;; In:    HL = where
;; Out:   HL = past it
RTCLK = $35A0

RTCLK1 = $35A5

RTLOOP = $35A7

RTLOP1 = $35AB

;; Writes the date as MM/DD/YY.
;; In:    HL = where
;; Out:   HL = past it
RTDAT = $35BB

;; The maskable interrupt, through RST $38: reads which devices interrupted and goes to the first one's routine.
;; The cassette's edges go straight to RCASIN and FCASIN; the others return through POLDON.
POLL = $35C2

NOPOLL = $35F0

POLDON = $35F1

POLOUT = $35FA

;; The RS-232 set-up driver: sets the baud rate and the UART's control from the set-up block, and turns the input
;; and output drivers on, waiting for each byte or not. A zero control, or no RS-232 board, turns them off.
;; In:    IX = RS232_INIT_DCB: +3 the baud rate, +4 the UART's control, +5 nonzero to wait
RSINIT = $35FB

RSINI0 = $3602

RSN00 = $3623

RSN01 = $3632

RSN02 = $3636

;; Turns the RS-232 port and its drivers off.
RSOFF = $363A

RSOFF0 = $363F

;; Clears the RS-232 input and output blocks' buffer, flags and error.
CLEAN = $3644

RSOFF1 = $3649

RSOFF2 = $3653

;; The RS-232 input driver: a byte received, or zero, waiting for one if the block says to. BREAK gives up.
;; Out:   A = the byte, also left in the block's buffer
RSIN = $365A

RSINLP = $3667

RSINL1 = $367A

;; The RS-232 output driver: sends the block's buffer, or the byte in C when it is empty, waiting for the UART if
;; the block says to. BREAK gives up.
;; In:    C = the byte
RSOUT = $3680

RSLOOP = $3689

RSLOP1 = $369C

RSLOP2 = $36A3

;; The RAM image INITZ copies to $4000: the RST vectors, the keyboard, video and printer control blocks, and the DOS
;; and interrupt vectors.
RAM_VECTORS = $36AA

RT2 = $36AD

RT3 = $36B0

RT4 = $36B3

RT5 = $36B6

RT6 = $36B9

RT7 = $36BC

;; The keyboard, video and printer control blocks, which SETDCB also restores.
RAM_DCBS = $36BF

;; DOS vectors.
RAM_DOS_VECTORS = $36D7

ABORTZ = $36DA

CIOEX = $36DD

IODRVZ = $36E7

POL6ZZ = $36EA

POL7ZZ = $36ED

CLKZZ = $36F0

DOS = $36F3

RAM_VECTORS_END = $36F6

;; The RAM image INITZ copies to $41E5: the RS-232 control blocks, the keyboard's repeat, the vectors for BREAK and
;; the UART, the tape's routines and state, the clock and the router.
RAM_RS232 = $36F9

RAM_RS232_DCBS_END = $3711

;; The router's driver, from ROUTE (RO at $006C): copies the type and driver of the device the route block's
;; second letter names (I, O or another device's letter) over those of the one its first letter names, so that
;; the first device's input or output goes to the second.
;; In:    IX = ROUTE_DCB: +3 the source's letters, +5 the destination's
DOROT = $3739

RAM_RS232_END = $3739

ROUTE1 = $3743

ROUTE2 = $3752

;; Finds a device's control block by its letter.
;; In:    A = the letter
;; Out:   HL = the block, zero = set when found
CHECK = $375E

GETADD = $3767

;; The devices the router knows, by letter.
ROTTAB = $376C

;; Watches the character PLOOP copied: a quote turns RUBSW's quote bit over, and a colon outside quotes ends DATA.
;; In:    A = the character
CPATCH = $377B

TABEND = $377B

BFCHKC = $3789

;; The TIME$ function: the date and time, as MM/DD/YY HH:MM:SS.
ZTIME = $3799

;; Asks for the cassette's speed, and goes on starting BASIC.
CASMSG = $37AF

;; Asks Cass? until H (or ENTER) chooses 1500 baud or L chooses 500.
CPRMPT = $37B5

CASMS1 = $37D4

;; Shows a carriage return.
CR = $37D7

;; Points BASIC's TIME$ at DOTIME, and goes to READY.
SETTIM = $37DC

INTERRUPT_LATCH = $37E0

DRIVE_SELECT = $37E1

CASSETTE_SELECT = $37E4

PRINTER_STATUS = $37E8

;; Nonzero when the two shift keys are one key and shift and 0 is shift lock; zero when they work separately, the
;; right one being shift lock. The Model 4 has CAPS instead.
SHFEQU = $37EA

;; Prints the banner at HL and the copyright, and sets up TIME$.
;; In:    HL = the banner
PRTNAM = $37EB

FDC_STATUS = $37EC

FDC_TRACK = $37ED

FDC_SECTOR = $37EE

FDC_DATA = $37EF

;; The cassette prompt: the cursor on, then Cass?.
CASSMG = $37F6

KEYBOARD = $3800

KBROW = $3801

KEYBOARD_ROW0 = $3801

DNAROW = $3840

KEYBOARD_ROW6 = $3840

KEYBOARD_ROW7 = $3880

SHFKEY = $3880

VIDEO = $3C00

CASSETTE_STATUS_CHAR = $3C3E

CASSETTE_BLINK_CHAR = $3C3F

RST08_VECTOR = $4000

RST10_VECTOR = $4003

RST18_VECTOR = $4006

RST20_VECTOR = $4009

RST28_VECTOR = $400C

RST30_VECTOR = $400F

RST38_VECTOR = $4012

KEYBOARD_DCB = $4015

SKROB = $4018

SHFLCK = $4019

BLKCNT = $401A

BLKFLG = $401B

BLKON = $401C

VIDEO_DCB = $401D

CURSOR_ADDRESS = $4020

CURCAR = $4022

CURSOR_CHAR = $4023

CURSWT = $4024

PRINTER_DCB = $4025

DOS_EXIT_VECTOR = $402D

DOS_ABORT_VECTOR = $4030

DCB_REQUEST_HOOK = $4033

KEYBOARD_IMAGE = $4036

IO_BUS_VECTOR = $403D

PORT_FF_IMAGE = $403D

RS232_ERROR_VECTOR = $4040

INTERRUPT7_VECTOR = $4043

CLOCK_VECTOR = $4046

NMI_VECTOR = $4049

MSTACK = $407D

FDIVC = $4080

DIVIDE_SUB_LO = $4081

DIVIDE_SUB_MID = $4085

DIVIDE_SUB_HI = $4089

DIVIDE_EXTRA_BYTE = $408C

USRTAB = $408E

STAINP = $4093

INP_PORT = $4094

OUTWRD = $4096

OUT_PORT = $4097

CHARC = $4099

ERRFLG = $409A

LPTPOS = $409B

PRTFLG = $409C

LINLEN = $409D

CLMLST = $409E

RUBSW = $409F

STKTOP = $40A0

CURLIN = $40A2

TXTTAB = $40A4

TTYPOS = $40A6

BUFPNT = $40A7

CASFLG = $40A9

RNDX = $40AA

RND_SEED_MID = $40AB

RND_SEED_HIGH = $40AC

DIMFLG = $40AE

VALTYP = $40AF

DORES = $40B0

MEMSIZ = $40B1

TEMPPT = $40B3

DSCTMP = $40D3

DSCTMP_PTR = $40D4

FRETOP = $40D6

TEMP3 = $40D8

DATLIN = $40DA

SUBFLG = $40DC

BFKLFL = $40DD

READ_INPUT_FLAG = $40DE

TEMP = $40DF

AUTFLG = $40E1

AUTLIN = $40E2

AUTINC = $40E4

SAVTXT = $40E6

SAVSTK = $40E8

ERRLIN = $40EA

DOT = $40EC

ERRTXT = $40EE

ONELIN = $40F0

ONEFLG = $40F2

TEMP2 = $40F3

OLDLIN = $40F5

OLDTXT = $40F7

VARTAB = $40F9

ARYTAB = $40FB

STREND = $40FD

DATPTR = $40FF

DEFTBL = $4101

TRCFLG = $411B

FAC_ROUND_BYTE = $411C

DFACLO = $411D

DFAC_MID = $411F

FACLO = $4121

FACHI = $4123

FAC = $4124

FAC_SIGN_TEMP = $4126

ARGLO = $4127

ARGHI = $412D

ARG = $412E

FMLTT1 = $414F

FMLTT2 = $4150

HOOK_CVI = $4152

HOOK_FN = $4155

HOOK_CVS = $4158

HOOK_DEF = $415B

HOOK_CVD = $415E

HOOK_EOF = $4161

HOOK_LOC = $4164

HOOK_LOF = $4167

HOOK_MKI = $416A

HOOK_MKS = $416D

HOOK_MKD = $4170

HOOK_CMD = $4173

HOOK_TIME = $4176

HOOK_OPEN = $4179

HOOK_FIELD = $417C

HOOK_GET = $417F

HOOK_PUT = $4182

HOOK_CLOSE = $4185

HOOK_LOAD = $4188

HOOK_MERGE = $418B

HOOK_NAME = $418E

HOOK_KILL = $4191

HOOK_AMPERSAND = $4194

HOOK_LSET = $4197

HOOK_RSET = $419A

HOOK_INSTR = $419D

HOOK_SAVE = $41A0

HOOK_LINE = $41A3

HOOK_ERROR_MSG = $41A6

HOOK_USR = $41A9

HOOK_READY = $41AC

HOOK_INLIN = $41AF

HOOK_LINE_ENTERED = $41B2

HOOK_LINE_INSERTED = $41B5

HOOK_LINE_CLEARED = $41B8

HOOK_CLEAR = $41BB

HOOK_FINPRT = $41BE

HOOK_OUTDO = $41C1

HOOK_KEY_SCAN = $41C4

HOOK_RUN = $41C7

HOOK_PRINT = $41CA

HOOK_PRINT_NUMBER = $41CD

HOOK_CRDO = $41D0

HOOK_PRINT_POSITION = $41D3

HOOK_INPUT = $41D6

HOOK_MID_STATEMENT = $41D9

HOOK_READ_ITEM = $41DC

HOOK_READ_LIST = $41DF

HOOK_SYSTEM = $41E2

RS232_INPUT_DCB = $41E5

RS232_INPUT_BUFFER = $41E8

FKEY1 = $41EB

FKEY2 = $41EC

RS232_OUTPUT_DCB = $41ED

RS232_OUTPUT_BUFFER = $41F0

FKEY3 = $41F3

FKEYS = $41F4

RS232_INIT_DCB = $41F5

LROW = $41FD

LCOL = $41FE

TDELAY = $41FF

BOOT_SECTOR = $4200

TCOUNT = $4201

BREAK_VECTOR = $4203

RS232_RECEIVE_VECTOR = $4206

RS232_TRANSMIT_VECTOR = $4209

WRILOC = $420C

REDLOC = $420E

IOSTAT = $4210

CASDCB = $4211

BLINK = $4212

MSKSTA = $4213

SCRLCT = $4214

MSKSAV = $4215

TICKIT = $4216

SECOND = $4217

MINUTE = $4218

HOUR = $4219

YEAR = $421A

DAY = $421B

MONTH = $421C

ROUTE_DCB = $421D

ROUTE_SOURCE = $4220

ROUTE_DESTINATION = $4222

CNTFLG = $4224

INPUT_PREFIX = $42E5

INIT_STACK = $42F8

BOOT_BUFFER = $4300

TEXT_START = $43E9

INITIAL_STKTOP = $444C

MINIMUM_MEMORY = $4514

DOS_EXIT_DEFAULT = $5000

USING_SKIP_OPERAND = $D1EB

