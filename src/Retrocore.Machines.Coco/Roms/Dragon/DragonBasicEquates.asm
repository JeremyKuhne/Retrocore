;; DRAGON BASIC EQUATES: ITS HARDWARE, RAM AND TOKENS
;;
;; What the Dragon does differently from the Color Computer. Its BASIC is Color BASIC and Extended Color BASIC in
;; one, so ColorBasicEquates.asm and ExtendedBasicEquates.asm give most of its names; where DRAGON is defined they
;; leave out the ones whose addresses or values differ, and this file defines those and adds the Dragon's own.
;;
;; The addresses are those of Inside the Dragon (Smeed and Sommerville, 1983) and the Dragon 64's supplement.

; ----------------------------------------------------------------------------------------------------------------
; Hardware
; ----------------------------------------------------------------------------------------------------------------

;; The Dragon 64's serial port, a 6551 ACIA: its data register.
;;
;; <SERIN> reads it and <SEROUT> writes it.
;; See: <ACIASTAT>, <ACIACMD>, <ACIACTL>
SERACIA = $FF04
;; The ACIA's status: bit 3 a byte received, bit 4 the transmitter empty, bit 7 an interrupt.
;;
;; See: <SERACIA>, `IRQ64`
ACIASTAT = $FF05
;; The ACIA's command register: bit 0 sets DTR and lets the receiver work.
;;
;; <SERIN> sets bit 0 while it waits for a byte.
;; See: <SERACIA>, <HWINIT>
ACIACMD = $FF06
;; The ACIA's control register: the speed in bits 0-3, and the length of a byte and its stop bits.
;;
;; See: <SERACIA>, <SERSET>
ACIACTL = $FF07

; ----------------------------------------------------------------------------------------------------------------
; The direct page
; ----------------------------------------------------------------------------------------------------------------

;; The time of a cassette cycle, counted in samples.
;;
;; <CASIN> counts each sample here, and <RDBIT> and <PERCMP> compare it with the limits.
;; See: <CASIN>, <RDBIT>, <CMPMID>
CPERTM = $82

;; A counter for <RDBYTE> and <CASON>.
;;
;; <RDBYTE> counts the bits of a byte here, and <CASON> the pattern of a leader found so far.
;; See: <RDBYTE>, <CASON>
CPULWD = $83

;; The cursor's blink countdown.
;;
;; <BLINK> counts it down from 50 and inverts the cursor when it reaches zero.
;; See: <BLINK>
BLKCNT = $8F

;; The length of a cassette leader in $55 bytes: 128 on a Dragon 32, and 256 on the others.
;;
;; See: <WRLDR>
SYNCLN = $90

;; The cassette time between a 1 and a 0: a shorter cycle is a 1.
;;
;; See: <RDBIT>
CMPMID = $92

;; The longest half cycle that is 2400 Hz while <CASON> looks for a leader.
;;
;; See: <PERCMP>, <CMP0>
CMP1 = $93

;; The longest half cycle that is 1200 Hz while <CASON> looks for a leader: a longer one starts the count again.
;;
;; See: <PERCMP>, <CMP1>
CMP0 = $94

;; How long the cassette motor takes to come up to speed, in <WAITX>'s loops, two bytes.
;;
;; See: <MOTORGO>
MOTDLY = $95

;; How long a key must stay down to count, in <WAITX>'s loops, two bytes.
;;
;; See: <KEYIN>
KEYDLY = $97

;; The character set the Spanish Dragon 200-E shows text in: 0 its own, or $10 the VDG's.
;;
;; It is bit 4 of PIA 1's port B, the VDG's mode; CLS with a number past 8 changes it.
;; See: `SWAPSET`, <TEXTSCREEN>
CHRSET = $77

.if RAM64K
;; Holds $67 once an accent is typed on the Spanish Dragon 200-E's keyboard.
;;
;; `ACCENTED` stores what follows in <CURCHR> instead, a mistake, so this stays set in the 64K mode.
;; See: <KEYIN>, `ACCENTED`
ACCKEY = $F8
.else
;; Holds $67 after an accent on the Spanish Dragon 200-E's keyboard, until `ACCENTED` stores what followed it.
;;
;; It is also <CURCHR>, which `CURSWAP` changes when the cursor moves.
;; See: <KEYIN>, `ACCENTED`
ACCKEY = $FA
.endif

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
;; See: `CURSWAP`, <CLS>
CURBLK = $FD

; ----------------------------------------------------------------------------------------------------------------
; Pages 1 to 3
; ----------------------------------------------------------------------------------------------------------------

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

;; The last key <KEYIN> found, on a Dragon 64; zero once no key is down.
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

;; The addresses USR0 to USR9 call, ten of two bytes.
;;
;; <COLDST> sets them all to ?FC ERROR, <DEFUSR> sets one, and <USRADR> points here.
;; See: <USRADR>, <DEFUSR>
USR0 = $0134

;; Nonzero when the printer goes to a new line by itself after <LPTWID> characters, so <PRINTR> sends no end of
;; line then.
;;
;; See: <PRINTR>
LPTAUTO = $0148

;; The keyboard's case: nonzero for upper case, zero for lower case without SHIFT.
;;
;; <KEYIN> complements it for SHIFT-0, or SHIFT-ENTER on the 200-E.
;; See: <KEYIN>
CASFLG = $0149

;; The bytes that end a line on the printer: how many in the first, then up to six, to $0150.
;;
;; <LPTNL> sends them. One is sent, a carriage return, until a program changes the count.
;; See: <LPTNL>
LPTEOLN = $014A

;; The keyboard's rows with every column strobed, as the last scan with a change read them.
;;
;; <KEYIN> stops at once when they have not changed.
;; See: <KEYIN>, <KEYBUF>
KEYROW = $0151

;; How long the Dragon 64 waits after a line on the printer, two bytes: zero, or a number of <BLINK_WAIT>'s waits.
;;
;; See: `LPTNL_NEXT`
LPTDLY = $03FD

;; The Dragon 64's printer port: zero for the parallel port, and anything else for the serial port.
;;
;; See: <LPTSND>
LPTPORT = $03FF

; ----------------------------------------------------------------------------------------------------------------
; Tokens
; ----------------------------------------------------------------------------------------------------------------

; Tokens: a reserved word in a program line is stored as one byte, $80 plus its place in <COMWRD>.
TK_FOR = $80                        ;; FOR
TK_GO = $81                         ;; GO, as in GOTO and GOSUB
TK_REM = $82                        ;; REM
TK_APOS = $83                       ;; ', short for REM
TK_ELSE = $84                       ;; ELSE
TK_IF = $85                         ;; IF
TK_DATA = $86                       ;; DATA
TK_PRINT = $87                      ;; PRINT
TK_ON = $88                         ;; ON
TK_INPUT = $89                      ;; INPUT
TK_END = $8A                        ;; END
TK_NEXT = $8B                       ;; NEXT
TK_DIM = $8C                        ;; DIM
TK_READ = $8D                       ;; READ
TK_LET = $8E                        ;; LET
TK_RUN = $8F                        ;; RUN
TK_RESTORE = $90                    ;; RESTORE
TK_RETURN = $91                     ;; RETURN
TK_STOP = $92                       ;; STOP
TK_POKE = $93                       ;; POKE
TK_CONT = $94                       ;; CONT
TK_LIST = $95                       ;; LIST
TK_CLEAR = $96                      ;; CLEAR
TK_NEW = $97                        ;; NEW
TK_DEF = $98                        ;; DEF
TK_CLOAD = $99                      ;; CLOAD
TK_CSAVE = $9A                      ;; CSAVE
TK_OPEN = $9B                       ;; OPEN
TK_CLOSE = $9C                      ;; CLOSE
TK_LLIST = $9D                      ;; LLIST
TK_SET = $9E                        ;; SET
TK_RESET = $9F                      ;; RESET
TK_CLS = $A0                        ;; CLS
TK_MOTOR = $A1                      ;; MOTOR
TK_SOUND = $A2                      ;; SOUND
TK_AUDIO = $A3                      ;; AUDIO
TK_EXEC = $A4                       ;; EXEC
TK_SKIPF = $A5                      ;; SKIPF
TK_DEL = $A6                        ;; DEL
TK_EDIT = $A7                       ;; EDIT
TK_TRON = $A8                       ;; TRON
TK_TROFF = $A9                      ;; TROFF
TK_LINE = $AA                       ;; LINE
TK_PCLS = $AB                       ;; PCLS
TK_PSET = $AC                       ;; PSET
TK_PRESET = $AD                     ;; PRESET
TK_SCREEN = $AE                     ;; SCREEN
TK_PCLEAR = $AF                     ;; PCLEAR
TK_COLOR = $B0                      ;; COLOR
TK_CIRCLE = $B1                     ;; CIRCLE
TK_PAINT = $B2                      ;; PAINT
TK_GET = $B3                        ;; GET
TK_PUT = $B4                        ;; PUT
TK_DRAW = $B5                       ;; DRAW
TK_PCOPY = $B6                      ;; PCOPY
TK_PMODE = $B7                      ;; PMODE
TK_PLAY = $B8                       ;; PLAY
TK_DLOAD = $B9                      ;; DLOAD
TK_RENUM = $BA                      ;; RENUM
TK_TAB = $BB                        ;; TAB(
TK_TO = $BC                         ;; TO
TK_SUB = $BD                        ;; SUB, as in GOSUB
TK_FN = $BE                         ;; FN
TK_THEN = $BF                       ;; THEN
TK_NOT = $C0                        ;; NOT
TK_STEP = $C1                       ;; STEP
TK_OFF = $C2                        ;; OFF
TK_PLUS = $C3                       ;; +
TK_MINUS = $C4                      ;; -
TK_TIMES = $C5                      ;; *
TK_DIVIDE = $C6                     ;; /
TK_POWER = $C7                      ;; ^
TK_AND = $C8                        ;; AND
TK_OR = $C9                         ;; OR
TK_GREATER = $CA                    ;; >
TK_EQUAL = $CB                      ;; =
TK_LESS = $CC                       ;; <
TK_USING = $CD                      ;; USING

; Function tokens: $FF, then $80 plus the function's place in <FUNWRD>.
TK_SGN = $80                        ;; SGN
TK_INT = $81                        ;; INT
TK_ABS = $82                        ;; ABS
TK_POS = $83                        ;; POS
TK_RND = $84                        ;; RND
TK_SQR = $85                        ;; SQR
TK_LOG = $86                        ;; LOG
TK_EXP = $87                        ;; EXP
TK_SIN = $88                        ;; SIN
TK_COS = $89                        ;; COS
TK_TAN = $8A                        ;; TAN
TK_ATN = $8B                        ;; ATN
TK_PEEK = $8C                       ;; PEEK
TK_LEN = $8D                        ;; LEN
TK_STR = $8E                        ;; STR$
TK_VAL = $8F                        ;; VAL
TK_ASC = $90                        ;; ASC
TK_CHR = $91                        ;; CHR$
TK_EOF = $92                        ;; EOF
TK_JOYSTK = $93                     ;; JOYSTK
TK_FIX = $94                        ;; FIX
TK_HEX = $95                        ;; HEX$
TK_LEFT = $96                       ;; LEFT$
TK_RIGHT = $97                      ;; RIGHT$
TK_MID = $98                        ;; MID$
TK_POINT = $99                      ;; POINT
TK_INKEY = $9A                      ;; INKEY$
TK_MEM = $9B                        ;; MEM
TK_VARPTR = $9C                     ;; VARPTR
TK_INSTR = $9D                      ;; INSTR
TK_TIMER = $9E                      ;; TIMER
TK_PPOINT = $9F                     ;; PPOINT
TK_STRING = $A0                     ;; STRING$
TK_USR = $A1                        ;; USR

; Error codes after ERR_CN: twice the error's place in <ERRTAB>. Extended BASIC's UF comes before Color BASIC's last.
ERR_UF = 34                         ;; UF: undefined function
ERR_FD = 36                         ;; FD: bad file data
ERR_AO = 38                         ;; AO: file already open
ERR_DN = 40                         ;; DN: device number error
ERR_IO = 42                         ;; IO: input or output error
ERR_FM = 44                         ;; FM: bad file mode
ERR_NO = 46                         ;; NO: file not open
ERR_IE = 48                         ;; IE: input past the end of a file
ERR_DS = 50                         ;; DS: direct statement in a file
ERR_NE = 52                         ;; NE: file not found, which DLOAD has code for but never gets to
