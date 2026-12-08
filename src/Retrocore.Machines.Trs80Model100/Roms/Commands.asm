;; MODEL 100 ROM: THE MODEL 100'S OWN STATEMENTS AND FUNCTIONS: TIME$, DATE$, DAY$, IPL, COM, MDM, KEY, THE 4 MS
;; INTERRUPT, PSET, PRESET, LINE, PRINT @, CSRLIN, MAX, HIMEM, WIDTH, SOUND, MOTOR, CALL, SCREEN, LCOPY, FILES,
;; KILL, NAME AND NEW
;;
;; Tandy's statements, with no Microsoft code to follow:
;;
;; - TIME$, DATE$ and DAY$ set the clock through its buffer at $F923; TIME$, COM, MDM and KEY turn their traps on,
;;   off or stopped; TRPSEL and TRPLIN are ON ... GOSUB's. TICK is the 4 ms interrupt: the clock, the alarm and
;;   the power-off timer.
;; - KEY sets and lists the function keys; PSET, PRESET and LINE draw; PRINT @, CSRLIN, MAXFILES, MAXRAM and
;;   HIMEM; WIDTH, SOUND, MOTOR, CALL, SCREEN and LCOPY.
;; - The RAM files: LOAD's and SAVE's part (LODRAM, SAVRAM), FILES, KILL (with Tandy's KILASC), NAME and NEW,
;;   and the directory's routines: FNDFIL and its kinds, NXTDIR, FREDIR, and LNKFIL, which relinks the directory
;;   after files move.
;;
;; Runs at $19AB-$220E. Model100.asm describes the ROM as a whole and how it is named.

;; TIME$ = "hh:mm:ss": sets the clock; or TIME$ ON, OFF or STOP, for ON TIME$ GOSUB's trap (TIMCMD).
;;
;; Remarks: The clock's buffer at $F923 (CLKBUF) holds, a digit a byte from the bottom, the seconds, minutes and
;; hours, the day of the month, the day of the week ($F92B, 0 for Sunday), the month ($F92C, 1 to 12) and the year's
;; two digits ($F92D and $F92E, ones first). GETCLK reads the clock chip into it first, so the fields a statement does
;; not set keep their values.
;;
;; In:    HL = the text after TIME$, A = the character there
;; Errors: Syntax error for a time not of the form hh:mm:ss, or a first digit above 2 for the hour or above 5 for
;;   the minutes and seconds (25:00:00 is taken)
ST_TIME:
    CPI TK_EQUAL                        ; TIME$ =
    JNZ TIMCMD                          ; or TIME$ ON, OFF or STOP
    CALL TIMARG                         ; the time into the buffer

;; Writes the clock's buffer to the clock chip (CLKWR), with the 4 ms tick masked (INTOFF), and returns to the
;; statement's caller with the text pointer stacked by CLKARG.
SETTIM:
    LXI H,CLKBUF                         ; the clock's buffer
    DI
    CALL CLKWR                          ; write it to the clock chip
    EI
    POP H                               ; HL = the text, stacked by CLKARG
    RET

;; DATE$ = "mm/dd/yy": sets the clock's month, day and year.
;;
;; Remarks: The month is read as a number (GETBYT, on the string's text), 1 to 12; the day's first digit must be
;; below 4. LSTMON, the month the Model 100's TICK last saw, is cleared.
;;
;; In:    HL = the text after DATE$
;; Errors: Syntax error for a date not of the form mm/dd/yy
ST_DATE:
    CALL CLKARG
    JNZ SNERR                           ; 8 characters
    CALL GETBYT                         ; the month, read as a number
    DCR A
    CPI $0C                             ; 1 to 12
    JNC SNERR
    INR A
    LXI D,CLKBUF+9                         ; the month's byte
    STAX D
    RST 1
    .byte '/'                           ; SYNCHR
    DCX D
    CALL CLKDIG                         ; the day's first digit
    CPI $04                             ; below 4
    JNC SNERR
    CALL CLKDIG
    RST 1
    .byte '/'                           ; SYNCHR
    LXI D,TICKCN                         ; above the year's two digits
    CALL CLKDIG
    CALL CLKDIG
    XRA A                               ; the month TICK last saw
    STA LSTMON
    JMP SETTIM

;; DAY$ = "ddd": sets the day of the week from its name, Sun to Sat in any case (DAYNAM).
;;
;; In:    HL = the text after DAY$
;; Errors: Syntax error for a string not 3 characters or not a day's name
ST_DAY:
    CALL CLKARG
    CPI $03                             ; 3 characters
    JNZ SNERR
    LXI D,DAYNAM                        ; the days' names, Sun to Sat
    MVI C,$07                           ; seven of them

ST_DAY_1:
    PUSH H
    MVI B,$03

ST_DAY_2:
    LDAX D
    PUSH D
    CALL MAKUPS                         ; the name's letter, in capitals
    MOV E,A
    CALL MAKUPL                         ; and the string's
    CMP E
    POP D
    JNZ ST_DAY_3
    INX D
    INX H
    DCR B
    JNZ ST_DAY_2
    POP H
    MVI A,$07
    SUB C                               ; the day: 0 for Sunday
    STA CLKBUF+8                          ; the day of the week
    JMP SETTIM

ST_DAY_3:
    INX D
    DCR B
    JNZ ST_DAY_3
    POP H
    DCR C
    JNZ ST_DAY_1
    JMP SNERR                           ; none matched

;; Reads = and a string for TIME$, DATE$ or DAY$, then reads the clock into its buffer.
;;
;; Remarks: The text pointer after the expression is stacked under the return address, for SETTIM's POP H.
;;
;; In:    HL = the text, at the =
;; Out:   HL = the string's characters, A = its length, zero = set if it is 8 characters
;; Entry: CLKAR2 = without the =, for IPL
;; Errors: Syntax error without the =, Type mismatch for a number
CLKARG:
    RST 1
    .byte TK_EQUAL                      ; SYNCHR

CLKAR2:
    CALL FRMEVL                         ; the string
    XTHL                                ; stack the text under the return address
    PUSH H
    CALL GETCLK                         ; the clock into its buffer
    CALL FRESTR
    MOV A,M
    INX H
    MOV E,M
    INX H
    MOV H,M
    MOV L,E
    CPI 8                               ; zero for 8 characters
    RET

;; Reads = "hh:mm:ss" into the clock's buffer, at $F923 to $F928, for TIME$ and ON TIME$.
;;
;; Remarks: The digits are stored downward from $F928, a digit a byte, the hour's first below 3 and each minute's
;; and second's first below 6.
;;
;; In:    HL = the text, at the =
;; Out:   DE = $F923; the text after the string is stacked under the return address
;; Errors: Syntax error for a string not of the form hh:mm:ss
TIMARG:
    CALL CLKARG
    JNZ SNERR                           ; 8 characters: hh:mm:ss
    XCHG                                ; DE = the characters
    POP H
    XTHL                                ; the text back under the return address
    PUSH H
    XCHG
    LXI D,CLKBUF+6                         ; above the hours
    CALL CLKDIG
    CPI $03                             ; the hour's first digit below 3
    JNC SNERR
    CALL CLKDIG
    RST 1
    .byte ':'                           ; SYNCHR
    CALL TIMPAR
    RST 1
    .byte ':'                           ; SYNCHR

;; Reads two digits, the first below 6, storing them down from DE.
;;
;; In:    HL = the characters, DE = one above where they go
TIMPAR:
    CALL CLKDIG
    CPI $06                             ; below 6
    JNC SNERR

;; Reads one digit at HL into the byte below DE.
;;
;; In:    HL = the character, DE = one above where it goes
;; Out:   A = the digit, HL = past it, DE = where it went
;; Errors: Syntax error for a character that is not a digit
CLKDIG:
    DCX D
    MOV A,M                             ; the character
    INX H
    SUI '0'
    CPI $0A                             ; a digit?
    JNC SNERR
    ANI $0F
    STAX D                              ; store it
    RET

;; IPL "name": sets the program the menu runs at power on; IPL alone, or an empty name, forgets it.
;;
;; Remarks: The name, at most 9 characters, goes to $FAAF (IPLTXT) with a carriage return and a zero after it.
;;
;; In:    HL = the text after IPL, zero = set at the end of the statement
;; Errors: Illegal function call for a name of 10 or more characters
;; Entry: ST_IPL_2 = forgets it, returning A = 0, which Startup.asm's cold start stores at PWRDUE
ST_IPL:
    JZ ST_IPL_2                         ; IPL alone forgets it
    CALL CLKAR2                         ; the name
    ANA A
    JZ ST_IPL_1                         ; an empty name forgets it too
    CPI 10
    JNC FCERR
    MOV B,A
    XCHG
    LXI H,IPLTXT                         ; the name's buffer
    CALL MOVE1                          ; copy B characters from DE
    MVI M,Ascii::CR                     ; a carriage return after it
    INX H
    MOV M,B                             ; and a zero
    POP H                               ; HL = the text
    RET

ST_IPL_1:
    POP H                               ; HL = the text

ST_IPL_2:
    XRA A
    STA IPLTXT
    STA IPLTXT+1
    RET

;; COM ON, COM OFF or COM STOP (and MDM's, the same statement): sets ON COM GOSUB's trap.
;;
;; In:    HL = the text after COM, A = the ON, OFF or STOP token
ST_COM:
    PUSH H
    LXI H,TRPTBL                        ; COM's state
    JMP TRPSET

;; TIME$ ON, OFF or STOP: sets ON TIME$ GOSUB's trap.
TIMCMD:
    PUSH H
    LXI H,TRPTBL+3                      ; TIME$'s state

;; Turns the trap at HL on, off or stopped, then goes on at NEWSTT_1, past NEWSTT's trap checks, so no trap runs
;; before the next statement.
;;
;; In:    HL = the trap's state, A = the ON, OFF or STOP token; the text on the stack, then NEWSTT's return
;; Entry: TRPSET_1 = with the trap already set, for KEYCMD and KEYALL
TRPSET:
    CALL TRPCMD                         ; on, off or stopped

TRPSET_1:
    POP H                               ; HL = the text
    POP PSW                             ; drop NEWSTT's return
    RST 2                               ; past the token
    JMP NEWSTT_1                        ; go on, past the trap checks

;; KEY(n) ON, OFF or STOP: sets function key n's trap.
;;
;; Remarks: GETBYT reads the parenthesized expression (n), leaving HL at the ON, OFF or STOP token.
;;
;; In:    HL = the text, at the (
;; Errors: Illegal function call for a key not 1 to 8
KEYCMD:
    CALL GETBYT                         ; (n), with HL left at the token
    DCR A
    CPI 8                               ; 1 to 8
    JNC FCERR
    MOV A,M                             ; A = the ON, OFF or STOP token
    PUSH H
    CALL KEYTRS                         ; key E's trap
    JMP TRPSET_1

;; KEY ON, OFF or STOP: sets all eight function keys' traps.
;;
;; In:    A = the ON, OFF or STOP token
KEYALL:
    PUSH H
    MVI E,$08                           ; all eight keys

KEYALL_1:
    PUSH D
    PUSH PSW
    CALL KEYTRS
    POP PSW
    POP D
    DCR E
    JNZ KEYALL_1
    JMP TRPSET_1

;; Sets the trap of function key E, and its ON flag in KEYTRP.
;;
;; In:    E = the key, 1 to 8, A = the ON, OFF or STOP token
KEYTRS:
    MVI D,$00
    LXI H,KEYTRP-1                      ; the keys' ON flags, from key 1
    DAD D
    PUSH H
    LXI H,TRPTBL+3                      ; TIME$'s state, then the keys'
    DAD D                               ; HL = key E's state
    DAD D
    DAD D
    CALL TRPCMD                         ; on, off or stopped
    MOV A,M
    ANI $01                             ; bit 0: on
    POP H
    MOV M,A                             ; the key's ON flag
    RET

;; Turns the trap whose state is at HL on, off or stopped, by the token in A.
;;
;; In:    HL = the trap's state, A = the token
;; Errors: Syntax error for any other token
TRPCMD:
    CPI TK_ON
    JZ TRPON
    CPI TK_OFF
    JZ TRPOFF
    CPI TK_STOP
    JZ TRPSTP
    JMP SNERR

;; Reads the event an ON ... GOSUB names: COM or MDM, KEY, or TIME$ = "hh:mm:ss", the time stored as the alarm.
;;
;; In:    A = the token after ON, HL = the text there
;; Out:   B = the first trap's number, C = how many there are, carry = set for none of them; HL = the text, at
;;   the token, or for TIME$ the byte before the text after the string, for CHRGTR
TRPSEL:
    CPI TK_COM
    LXI B,$0001                         ; trap 0, one of them
    RZ
    CPI TK_MDM                          ; MDM is COM's trap
    RZ
    CPI TK_KEY
    LXI B,$0208                         ; traps 2 to 9, eight of them
    RZ
    CPI TK_TIME
    STC                                 ; none of them
    RNZ
    INX H
    CALL TIMARG                         ; the alarm's time into the buffer
    LXI H,ALARM                         ; the alarm
    MVI B,$06                           ; its 6 digits
    CALL MOVE1
    POP H
    DCX H
    LXI B,$0101                         ; trap 1, one of it
    ANA A                               ; carry clear
    RET

;; Stores the GOSUB line of trap A.
;;
;; In:    A = the trap's number, DE = the line
;; Keeps: DE, HL
TRPLIN:
    PUSH H
    MOV B,A
    ADD A                               ; A times 3
    ADD B
    MOV L,A
    MVI H,$00
    LXI B,TRPTBL+1                      ; the traps' lines
    DAD B
    MOV M,E
    INX H
    MOV M,D
    POP H
    RET

;; The RST 7.5 interrupt, every 4 ms: counts the half seconds, the power-off timer and the alarm, then goes on to
;; the cursor's blink and the keyboard's scan.
;;
;; Remarks: Every 125 ticks, half a second, it reads the clock into $F933 (CLKNOW) and compares it with the alarm at
;; $F93D (ALARM), recording ON TIME$'s event once (ALMFLG); every 12 of those, 6 seconds, it counts the power-off
;; timer at $F931 down, setting $F932 to $FF when it runs out, but reloads it from PWRSET while a program runs. On the
;; Model 100 a new month below the last one (LSTMON) counts the year up. Every tick goes on at CSRBLK, the cursor's
;; blink, which returns through KEYSCN, the keyboard's scan; each half second first calls IOCPOL, LcdDriver.asm's
;; routine for the device on ports $80-$83. R75HK is a hook in RAM, called first.
TICK:
    CALL R75HK                         ; the RAM hook
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    MVI A,$0D                           ; the interrupt masks for the tick
    SIM
    EI
    LXI H,TICKCN                         ; ticks to the half second
    DCR M
    JNZ TICK_6
    MVI M,$7D                           ; 125 ticks: half a second
    INX H
    DCR M                               ; half seconds to 6 seconds
    JNZ TICK_1
    MVI M,$0C                           ; 12: 6 seconds
    INX H                               ; the power-off timer
    PUSH H
    LHLD CURLIN                         ; a running program keeps the machine on
    INX H
    MOV A,H
    ORA L
    POP H
    CNZ PWRRLD
    MOV A,M                             ; 0: never off
    ANA A
    JZ TICK_1
    DCR M                               ; count down
    JNZ TICK_1
    INX H
    MVI M,$FF                           ; run out: power off

TICK_1:
    LXI H,CLKNOW                         ; the clock's time, for the alarm
    PUSH H
    CALL CLKRD                          ; read the clock
    POP D
    LXI H,ALARM                         ; the alarm
    MVI B,$06

TICK_2:
    LDAX D
    SUB M
    JNZ TICK_3                          ; not the alarm's time
    INX D
    INX H
    DCR B
    JNZ TICK_2
    ORA M
    JNZ TICK_4                          ; already recorded
    LXI H,TRPTBL+3                      ; TIME$'s state
    CALL TRPREQ                         ; the alarm's event
    .byte $3E                           ; MVI A,$AF: skips the XRA

TICK_3:
    XRA A
    STA ALMFLG                          ; nonzero: recorded

.if MODEL = 100
TICK_4:
    LDA CLKNOW+9                          ; the clock's month
    LXI H,LSTMON
    CMP M
    MOV M,A
    JNC TICK_5                          ; not below the last: the same year
    LXI H,CLKBUF+10                         ; the year's ones digit
    INR M
    MOV A,M
    SUI $0A                             ; past 9?
    JNZ TICK_5
    MOV M,A
    INX H
    INR M                               ; the tens
    MOV A,M
    SUI $0A
    JNZ TICK_5
    MOV M,A
.else
TICK_4:
    JMP TICK_5

;; The Tandy 102's step to the next directory entry: as NXTDIR, but an entry whose flags are $F0 reads as $F1.
NXTDR2:
    CALL NXTDIR
    RZ
    CPI $F0
    RNZ
    INR A
    RET

;; The Tandy 102's start of TEXT's FIND (Control-N, TXTFND): keeps the cursor in TXTPOS, makes TXTRES the error
;; routine (ERRVEC), and goes on at BOTFRE.
FNDENT:
    LHLD CSRY
    SHLD TXTPOS
    LXI H,TXTRES
    SHLD ERRVEC
    JMP BOTFRE

;; The Tandy 102's reset: enters COLD with A = 0, so that COLD's first loop runs 256 times.
RSTENT:
    XRA A

COLDLP:
    JMP COLD
.endif

TICK_5:
    CALL IOCPOL                         ; the device on ports $80-$83

TICK_6:
    JMP CSRBLK

;; Reloads the power-off timer from the POWER setting (PWRSET).
PWRRLD:
    LDA PWRSET
    STA PWRCNT                          ; the power-off timer
    RET

;; KEY LIST, KEY(n) ON/OFF/STOP, KEY ON/OFF/STOP, or KEY n, "text": lists or sets the function keys.
;;
;; Remarks: The keys' texts are 16 bytes each at $F789; a longer text than 15 characters is cut short, a zero
;; after it.
;;
;; In:    HL = the text after KEY, A = the character there
;; Errors: Illegal function call for a key not 1 to 8 or a text with a zero byte
ST_KEY:
    CPI TK_LIST                         ; KEY LIST
    JNZ ST_KEY_2
    RST 2
    PUSH H
    LXI H,FNKTXT                        ; the keys' texts
    MVI C,$04                           ; four lines of two

ST_KEY_1:
    CALL KEYPRT
    CALL KEYPRT
    CALL CRLF
    DCR C
    JNZ ST_KEY_1
    POP H
    RET

;; Prints a key's 16 characters and 3 spaces.
;;
;; In:    HL = the key's text
;; Out:   HL = past it, B = 0
KEYPRT:
    MVI B,$10                           ; 16 characters
    CALL KEYTXT
    MVI B,$03                           ; and 3 spaces

KEYPRT_1:
    RST 4                               ; OUTDO
    DCR B
    JNZ KEYPRT_1
    RET

;; Prints B characters at HL, each control character and DEL as a space, for KEY LIST and the function keys' line.
;;
;; Out:   A = a space, B = 0, HL = past them
KEYTXT:
    MOV A,M
    CPI $7F
    JZ KEYTXT_1
    CPI ' '
    JNC KEYTXT_2

KEYTXT_1:
    MVI A,' '

KEYTXT_2:
    RST 4                               ; OUTDO
    INX H
    DCR B
    JNZ KEYTXT
    MVI A,' '
    RET

;; KEY(n) and KEY ON, OFF or STOP go to KEYCMD and KEYALL; KEY n, "text" stores the text, then shows the function
;; keys' line (FNKSB, when it is on) and calls FNKSAV, which copies the 128 bytes at $F789 to $F80A.
ST_KEY_2:
    CPI '('                             ; KEY(n)
    JZ KEYCMD
    CPI TK_ON                           ; KEY ON, OFF or STOP
    JZ KEYALL
    CPI TK_OFF
    JZ KEYALL
    CPI TK_STOP
    JZ KEYALL
    CALL GETBYT                         ; KEY n
    DCR A
    CPI 8                               ; 1 to 8
    JNC FCERR
    XCHG
    MOV L,A
    MVI H,$00
    DAD H                               ; times 16
    DAD H
    DAD H
    DAD H
    LXI B,FNKTXT                        ; the keys' texts
    DAD B
    PUSH H
    XCHG
    RST 1
    .byte ','                           ; SYNCHR
    CALL FRMEVL                         ; the text
    PUSH H
    CALL FRESTR
    MOV B,M                             ; B = its length
    INX H
    MOV E,M                             ; DE = its characters
    INX H
    MOV D,M
    POP H
    XTHL
    MVI C,$0F                           ; at most 15
    MOV A,B
    ANA A
    JZ ST_KEY_4

ST_KEY_3:
    LDAX D
    ANA A
    JZ FCERR                            ; a zero can't be in it
    MOV M,A
    INX D
    INX H
    DCR C
    JZ ST_KEY_5
    DCR B
    JNZ ST_KEY_3

ST_KEY_4:
    MOV M,B                             ; pad with zeros
    INX H
    DCR C
    JNZ ST_KEY_4

ST_KEY_5:
    MOV M,C                             ; the zero after it
    CALL FNKSB                          ; show the keys' line
    CALL FNKSAV                         ; and copy the texts
    POP H
    RET

;; PSET (x, y[, c]): sets the point, or clears it for an even c.
;;
;; In:    HL = the text after PSET
ST_PSET:
    CALL GETXY

;; Sets the point at D, E if bit 0 of A is set, else clears it.
;;
;; In:    D = x, E = y, A = the colour
PSETC:
    RRC                                 ; carry = bit 0, the colour
    PUSH H
    PUSH PSW
    CC PLOT                             ; set it
    POP PSW
    CNC UNPLOT                          ; or clear it
    POP H
    RET

;; PRESET (x, y[, c]): clears the point, or sets it for an even c.
ST_PRESET:
    CALL GETXY
    CMA                                 ; the colour inverted
    JMP PSETC

;; LINE [(x1, y1)]-(x2, y2)[, c[, B[F]]]: draws a line, a box or a filled box, from the last point by default.
;;
;; Remarks: The routine for each point, PLOT or UNPLOT by c's bit 0, goes in the JMP at EXEJMP that DRWLIN calls.
;; LSTPNT keeps the last point.
;;
;; In:    HL = the text after LINE, A = the character there
GLINE:
    CPI TK_MINUS                        ; no first point: from the last
    XCHG
    LHLD LSTPNT
    XCHG
    CNZ GETXY                           ; the first point
    PUSH D
    RST 1
    .byte TK_MINUS                      ; SYNCHR
    CALL GETXY                          ; the second
    PUSH D
    LXI D,PLOT                          ; PLOT for each point
    JZ GLINE_2                          ; nothing more
    PUSH D
    RST 1
    .byte ','                           ; SYNCHR
    CALL GETBYT                         ; the colour
    POP D
    RRC                                 ; an odd colour: PLOT
    JC GLINE_1
    LXI D,UNPLOT                        ; an even one: UNPLOT

GLINE_1:
    DCX H
    RST 2

GLINE_2:
    XCHG
    SHLD EXEJMP+1                       ; the routine for each point
    XCHG
    JZ GLINE_6                          ; just the line
    RST 1
    .byte ','                           ; SYNCHR
    RST 1
    .byte 'B'                           ; SYNCHR
    JZ GLINE_5                          ; B alone: a box
    RST 1
    .byte 'F'                           ; SYNCHR
    POP D
    XTHL
    MOV A,E                             ; the two rows' distance
    SUB L
    JNC GLINE_3
    CMA
    INR A
    MOV L,E                             ; from the smaller y, the upper row

GLINE_3:
    MOV B,A
    INR B                               ; B = the rows

GLINE_4:
    MOV E,L                             ; a row from the first x to the second
    CALL DRWLIN
    INR L
    DCR B
    JNZ GLINE_4
    POP H
    RET

;; Draws a box: its four sides.
GLINE_5:
    POP D
    XTHL
    PUSH D
    MOV E,L
    CALL DRWLIN
    POP D
    PUSH D
    MOV D,H
    CALL DRWLIN
    POP D
    PUSH H
    MOV H,D
    CALL DRWLIN
    POP H
    MOV L,E
    .byte $01                           ; LXI B,$E3D1: skips the next two bytes

GLINE_6:
    POP D
    XTHL
    CALL DRWLIN
    POP H
    RET

;; Draws the line from H, L to D, E, a point at a time through EXEJMP.
;;
;; Remarks: Bresenham's way: the step along the shorter axis and the one along the longer are INR or DCR opcodes
;; stored in the RAM routines at STPSHR and STPLNG.
;;
;; In:    H = x1, L = y1, D = x2, E = y2
;; Keeps: BC, DE, HL
DRWLIN:
    PUSH H
    PUSH D
    PUSH B
    MOV A,L
    SUB E
    JNC DRWLIN_1                        ; y1 not below y2: no swap
    XCHG                                ; otherwise swap the points
    CMA
    INR A

DRWLIN_1:
    MOV B,A
    MVI C,$14                           ; INR D, the step along x
    MOV A,H
    SUB D
    JNC DRWLIN_2
    CMA
    INR A
    INR C                               ; DCR D for x going left

DRWLIN_2:
    CMP B
    JC DRWLIN_3
    MOV H,A
    MOV L,B
    MVI A,$1C                           ; INR E
    JMP DRWLIN_4

DRWLIN_3:
    MOV L,A
    MOV H,B
    MOV A,C
    MVI C,$1C

DRWLIN_4:
    STA STPSHR                          ; the step along the shorter axis
    MOV A,C
    STA STPLNG                          ; along the longer
    MOV B,H
    INR B
    MOV A,H
    ANA A
    RAR
    MOV C,A

DRWLIN_5:
    PUSH H
    PUSH D
    PUSH B
    CALL EXEJMP                         ; the point
    POP B
    POP D
    POP H
    CALL STPLNG                         ; a step along the longer axis
    MOV A,C
    ADD L
    MOV C,A
    JC DRWLIN_6
    CMP H
    JC DRWLIN_7

DRWLIN_6:
    SUB H
    MOV C,A
    CALL STPSHR                         ; a step along the shorter

DRWLIN_7:
    DCR B
    JNZ DRWLIN_5
    JMP POPBDH                          ; POP B, D, H and return

;; Reads (x, y[, c]): x below 240 and y below 64, and the colour, 1 if not given.
;;
;; Remarks: The point is kept in LSTPNT, as LINE's next start.
;;
;; In:    HL = the text, at the (
;; Out:   D = x, E = y, A = the colour, HL = the text after the ), zero = set at the end of the statement
;; Errors: Illegal function call for a point off the screen
GETXY:
    RST 1
    .byte '('                           ; SYNCHR
    CALL GETBYT                         ; x
    CPI 240
    JNC FCERR
    PUSH PSW
    RST 1
    .byte ','                           ; SYNCHR
    CALL GETBYT                         ; y
    CPI 64
    JNC FCERR
    POP PSW
    MOV D,A
    XCHG
    SHLD LSTPNT                         ; the last point
    XCHG
    MOV A,M
    CPI ')'
    JNZ GETXY_1
    RST 2
    MVI A,$01                           ; colour 1
    RET

GETXY_1:
    PUSH D
    RST 1
    .byte ','                           ; SYNCHR
    CALL GETBYT                         ; the colour
    RST 1
    .byte ')'                           ; SYNCHR
    MOV A,E
    POP D
    RET

;; Moves the cursor for PRINT @: the position is the row times the line's length plus the column.
;;
;; In:    HL = the text at the @
;; Out:   HL = the text after the comma
;; Errors: Illegal function call for a column or row off the screen; the row is
;;   counted in 8 bits, so one of 256 or more wraps
PRTAT:
    CALL GETINT                         ; the position
    RST 1
    .byte ','                           ; SYNCHR
    PUSH H
    XCHG
    LDA LINLEN                          ; -LINLEN
    CMA
    INR A
    MOV C,A
    MVI B,$FF
    MOV E,B

PRTAT_1:
    INR E                               ; E counts the rows
    MOV D,L
    DAD B                               ; less a line's length
    JC PRTAT_1
    LDA LINLEN
    INR D
    CMP D
    JC FCERR                            ; the column within the line
    LDA SCRLIN                          ; the screen's rows
    INR E
    CMP E
    JC FCERR
    XCHG
    CALL POSIT                          ; move the cursor
    MOV A,H
    DCR A
    STA TTYPOS                          ; PRINT's column
    POP H
    RET

;; CSRLIN: the cursor's row, from 0.
FN_CSRLIN:
    PUSH H
    LDA CSRY
    DCR A                               ; from 0

;; Returns A as an integer in the FAC, with HL past the function's last token.
CSRLN1:
    CALL CONIA                          ; A as an integer
    POP H
    RST 2
    RET

;; MAXFILES, the highest file number, or MAXRAM, the top of RAM ($F5F0).
;;
;; In:    HL = the text at the MAX token
FN_MAX:
    RST 2
    CPI TK_FILES                        ; MAXFILES
    JZ FN_MAX_1
    RST 1
    .byte 'R'                           ; SYNCHR
    RST 1
    .byte 'A'                           ; SYNCHR
    RST 1
    .byte 'M'                           ; SYNCHR
    PUSH H
    RST 7                               ; MAXRAM's hook
    .byte $02                           ; the hook's offset in the table at $FADA
    LXI H,$F5F0                         ; the top of RAM
    CALL INEG2                          ; HL as an unsigned number
    POP H
    RET

FN_MAX_1:
    PUSH H
    LDA MAXFIL
    JMP CSRLN1

;; HIMEM: the top of BASIC's memory.
FN_HIMEM:
    PUSH H
    LHLD HIMEM
    CALL INEG2
    POP H
    RST 2
    RET

;; WIDTH: only RST 7's hook $3A, for a display that has one. The cold start points hooks $3A to $5E at FCERR, so
;; WIDTH is an Illegal function call until a program sets the hook; a hook that returns goes on into ST_SOUND.
;;
;; Errors: Illegal function call
ST_WIDTH:
    RST 7
    .byte $3A                           ; the hook's offset in the table at $FADA

;; SOUND pitch, length: plays a note; or SOUND ON or OFF, which sets SNDOFF, which the cassette's and modem's routines
;; test before BUZZ.
;;
;; Remarks: The pitch is below $4000; a length of 0 plays nothing. MUSIC plays the note.
;;
;; In:    HL = the text after SOUND, A = the character there
;; Errors: Illegal function call for a pitch too high
ST_SOUND:
    CPI TK_ON
    JZ ST_SOUND_2
    CPI TK_OFF
    JZ ST_SOUND_1
    CALL FRMQNT                         ; the pitch
    MOV A,D
    ANI $C0                             ; below $4000
    JNZ FCERR
    PUSH D
    RST 1
    .byte ','                           ; SYNCHR
    CALL GETBYT                         ; the length
    ANA A
    MOV B,A
    POP D
    JNZ MUSIC                           ; play it
    RET

ST_SOUND_1:
    .byte $3E                           ; MVI A,$AF: skips the XRA; A nonzero: off

ST_SOUND_2:
    XRA A                               ; 0: on
    STA SNDOFF                          ; 0 for ON
    RST 2
    RET

;; MOTOR ON or MOTOR OFF: the cassette's motor.
;;
;; In:    A = the token after MOTOR
ST_MOTOR:
    SUI TK_OFF                          ; E = 0 for OFF
    JZ ST_MOTOR_1
    RST 1
    .byte TK_ON                         ; or ON: E nonzero
    DCX H
    MOV A,H

ST_MOTOR_1:
    MOV E,A
    RST 2
    JMP CASMTR                          ; the motor's bit

;; CALL address[, A[, HL]]: calls the machine-code routine with A and HL set.
;;
;; Remarks: The address goes in the JMP at EXEJMP.
;;
;; In:    HL = the text after CALL
ST_CALL:
    CALL FRMQNT                         ; the address
    XCHG
    SHLD EXEJMP+1                       ; in the JMP at EXEJMP
    XCHG
    DCX H
    RST 2
    JZ ST_CALL_2
    RST 1
    .byte ','                           ; SYNCHR
    CPI ','                             ; no A follows
    JZ ST_CALL_1
    CALL GETBYT                         ; A
    JZ ST_CALL_2

ST_CALL_1:
    PUSH PSW
    RST 1
    .byte ','                           ; SYNCHR
    CALL FRMQNT                         ; HL
    POP PSW

ST_CALL_2:
    PUSH H
    XCHG
    CALL EXEJMP                         ; the routine
    POP H
    RET

;; SCREEN [mode][, keys]: picks the screen, 0 for the LCD, and shows or hides the function keys' line.
;;
;; In:    HL = the text after SCREEN, A = the character there
;; Errors: Illegal function call for a mode other than 0, through SETSCR's hook, until a program sets it
ST_SCREEN:
    CPI ','                             ; no mode
    LDA SCRNUM                          ; the screen as it is
    CNZ GETBYT
    CALL SETSCR
    DCX H
    RST 2
    RZ
    RST 1
    .byte ','                           ; SYNCHR
    CALL GETBYT                         ; the keys' line: 0 hides it
    PUSH H
    ANA A
    CALL LBLSET
    POP H
    RET

;; Sets the screen: 0, the LCD, 40 by 8 with the cursor where it was (LCDCSR). Any other is set back to 0 and
;; goes to RST 7's hook $3E, for an external screen; by default the hook is FCERR. A hook that returns has it
;; set to 40 by 8, with CLMLST the A it leaves, 0 on entry.
;;
;; In:    A = the screen
;; Keeps: HL
SETSCR:
    PUSH H
    STA SCRNUM                          ; the screen
    ANA A
    LXI D,$2808                         ; 40 by 8
    LHLD LCDCSR                         ; the LCD's cursor
    MVI A,$0E                           ; CLMLST for 40 columns
    JZ SETSCR_1
    XRA A
    STA SCRNUM
    RST 7
    .byte $3E                           ; the external screen's hook

SETSCR_1:
    SHLD CSRY                           ; the cursor
    XCHG
    SHLD SCRLIN                         ; the rows and LINLEN
    STA CLMLST
    POP H
    RET

;; LCOPY: prints the screen's 8 lines of 40 characters on the printer; a special key's code
;; from KYREAD comes here too (Devices.asm).
;;
;; Keeps: HL
PRTLCD:
    PUSH H
    CALL FINLPT_1                       ; a carriage return to the printer
    LXI H,BEGLCD                        ; the screen's text
    MVI E,$08                           ; 8 lines

PRTLCD_1:
    MVI D,$28                           ; of 40

PRTLCD_2:
    MOV A,M
    CALL PNOTAB                         ; to the printer
    INX H
    DCR D
    JNZ PRTLCD_2
    CALL FINLPT_1                       ; a carriage return
    DCR E
    JNZ PRTLCD_1
    POP H
    RET

;; LOAD "RAM:name" for Disk.asm's LOAD: makes a BA file the program, or loads a DO file as text.
;;
;; Remarks: A name without an extension, or with BA, is looked for as a BA file; found, it becomes the program
;; where it is (PRGDIR, TXTTAB). LOAD ...,R runs it with the files kept open (LODFLG = $80), and RUN "name", which
;; comes here with carry set, runs it with them closed. MERGE of a BA file is an Illegal function call. Otherwise
;; the file is read as text (LODTXT), with its extension as given, or blank.
;;
;; In:    HL = the text after the name, FILNAM = the name; on the stack, LOAD's flags (zero for MERGE, carry for
;;   RUN)
;; Errors: Illegal function call for MERGE of a BA file, and LODTXT's
LODRAM:
    PUSH H
    CALL LNKFIL                         ; relink the directory
    LHLD FILNAM+6                       ; the extension
    LXI D,$2020                         ; blank: none given
    RST 3
    PUSH PSW                            ; zero for none
    JZ LODRAM_1
    LXI D,$4142                         ; BA
    RST 3
    JNZ LODRAM_3                        ; another: text

LODRAM_1:
    CALL FNDBA                          ; the BA file
    JZ LODRAM_3                         ; none: text
    POP PSW                             ; drop the extension's flags
    POP B                               ; BC = the text
    POP PSW                             ; LOAD's flags
    JZ FCERR                            ; MERGE of a BA file
    MVI A,$00
    PUSH PSW
    PUSH B
    SHLD PRGDIR                         ; the running program's entry
    XCHG
    SHLD TXTTAB                         ; the program is the file
    CALL LINKER                         ; its links
    POP H                               ; HL = the text
    MOV A,M
    CPI ','
    JNZ LODRAM_2
    RST 2
    RST 1
    .byte 'R'                           ; SYNCHR
    POP PSW
    MVI A,$80                           ; LODFLG negative: the files stay open
    STC
    PUSH PSW

LODRAM_2:
    POP PSW
    STA LODFLG
    JC RUNC                             ; run it
    CALL RUNC
    JMP READY

;; Loads the file as text through LODTXT, with RAM:'s code in D.
LODRAM_3:
    POP PSW
    POP H
    MVI D,$F8                           ; RAM:'s code
    JNZ LODTXT                          ; with an extension: as given
    PUSH H
    LXI H,$2020                         ; blank again, as FNDBA set BA
    SHLD FILNAM+6
    POP H
    JMP LODTXT

;; SAVE "RAM:name" for Disk.asm's SAVE: saves the program as a BA file, or as text with ,A or a DO name.
;;
;; Remarks: The extension picks the form: DO is text; BA, or none, is the program, unless ,A follows, which makes
;; it text. Text is LIST's output to the file, through SAVLST.
;;
;; In:    HL = the text after the name, FILNAM = the name
;; Errors: Bad file name for another extension or ,A with BA, Syntax error for anything but ,A
SAVRAM:
    PUSH H
    LHLD FILNAM+6                       ; the extension
    LXI D,$4F44                         ; DO: text
    RST 3
    MVI B,$00
    JZ SAVRAM_1
    LXI D,$4142                         ; BA: the program
    RST 3
    MVI B,$01
    JZ SAVRAM_1
    LXI D,$2020                         ; blank: the program
    RST 3
    MVI B,$02
    JNZ NMERR

SAVRAM_1:
    POP H
    PUSH B
    DCX H
    RST 2
    JZ SAVBA                            ; nothing more
    RST 1
    .byte ','                           ; SYNCHR
    RST 1
    .byte 'A'                           ; SYNCHR
    POP B
    DCR B                               ; ,A with DO is fine
    JZ NMERR                            ; with BA it isn't

;; Saves the program as text: opens the RAM file for output and LISTs to it (SAVLST, which ends in ST_LIST).
SAVASC:
    XRA A
    LXI D,$F802                         ; RAM:'s code and output
    PUSH PSW
    JMP SAVLST

;; Saves the program as a BA file: replaces any BA file of the name, makes it a directory entry at the
;; program's place, and makes a new, empty unsaved program after it (NEWBAS); the saved file stays the one
;; running.
;;
;; Remarks: Only the unsaved program ($F999's entry) can be saved so; a program loaded from a BA file is already
;; one.
;;
;; Errors: Illegal function call for a program loaded from a BA file, Directory full
SAVBA:
    POP B
    DCR B
    JM SAVASC                           ; DO: text
    CALL ISUNSV                         ; the unsaved program?
    JNZ FCERR
    CALL FNDBA                          ; a BA file of the name
    CNZ DELBA                           ; is replaced
    CALL LNKFIL
    CALL FREDIR                         ; HL = a free entry
    SHLD PRGDIR                         ; the running program's entry
    MVI A,$80                           ; BA's flags
    XCHG
    LHLD TXTTAB
    XCHG
    CALL DIRSET                         ; fill the entry
    CALL NEWBAS                         ; a new unsaved program
    JMP READY

;; FILES: lists the RAM files.
;;
;; Keeps: HL
ST_FILES:
    PUSH H
    CALL DIRLST
    POP H
    JMP CRDONZ

;; Lists the directory's visible files, three or six to a line by the screen's width, with a * after the
;; program that is running.
;;
;; Remarks: The entries with bits 3 or 4 set (invisible, ROM) are left out. BREAK stops it and Control-S pauses
;; it, after each line (ISCNTC).
DIRLST:
    LXI H,$F957                         ; before the first entry

DIRLST_1:
    MVI C,$03                           ; three to a line
    LDA LINLEN
    CPI 40
    JZ DIRLST_2
    MVI C,$06                           ; six on a wider screen

DIRLST_2:
    CALL NXTDIR
    RZ
    ANI $18                             ; invisible or ROM
    JNZ DIRLST_2
    PUSH H
    INX H
    MOV E,M
    INX H
    MOV D,M
    INX H
    PUSH D
    MVI B,$06                           ; the name's 6 characters

DIRLST_3:
    MOV A,M
    RST 4
    INX H
    DCR B
    JNZ DIRLST_3
    MVI A,'.'
    RST 4
    MOV A,M
    RST 4
    INX H
    MOV A,M
    RST 4
    POP D
    LHLD TXTTAB                         ; the running program?
    RST 3
    MVI A,'*'
    MVI B,' '
    JZ DIRLST_4
    MOV A,B

DIRLST_4:
    RST 4
    MOV A,B
    RST 4
    RST 4
    POP H
    DCR C
    JNZ DIRLST_2
    CALL CRLF
    CALL ISCNTC                         ; BREAK stops, Control-S pauses
    JMP DIRLST_1

;; KILL "name": deletes a RAM file, closing the files first.
;;
;; Remarks: A DO file goes through KILASC, a CO file through KILCO, and a BA file through KILBA, which can't kill
;; the program that is running. Another device goes to RST 7's hook $58, FCERR unless a program sets it.
;;
;; In:    HL = the text after KILL
;; Errors: File not found, Bad file name, Illegal function call for the running program or another device,
;;   Syntax error
ST_KILL:
    CALL FILARG                         ; D = the device
    DCX H
    RST 2                               ; nothing may follow
    JNZ SNERR
    MOV A,D
    CPI $F8                             ; RAM:
    JZ ST_KILL_1
    RST 7
    .byte $58                           ; the hook's offset in the table at $FADA: another device

ST_KILL_1:
    PUSH H
    XRA A
    STA LODFLG                          ; zero: CLSALL closes the files
    CALL CLSALL                         ; close the files
    CALL LNKFIL
    CALL FNDFIL                         ; A = the flags
    JZ FFERR
    MOV B,A
    ANI $20                             ; bit 5: CO
    JNZ KILCO_1
    MOV A,B
    ANI $40                             ; bit 6: DO; neither: BA
    JZ KILBA

;; Deletes a DO file: clears its directory entry, deletes its text up to and with its $1A, moves the FOR entries'
;; loop-variable addresses down with the variables (STKADJ), and relinks the directory (LNKFIL). Tandy's KILASC
;; (M100TR).
;;
;; Remarks: It ends with POP H and RET, so the word its POP H takes must be on top of the stack, with the return
;; under it: ST_KILL's text, or KILASC_1's push of HL. KILASC itself pushes nothing, so a CALL KILASC returns to its
;; caller's caller, with HL = the return into the caller.
;;
;; In:    HL = the directory entry, DE = the file's start
;; Entry: KILASC_1 = pushes HL first, KILASC_3 = only moves the FOR entries' loop-variable addresses by BC, minus
;;   the bytes deleted (STKADJ), and relinks
KILASC:
    .byte $3E                           ; MVI A,$E5: skips the PUSH

KILASC_1:
    PUSH H
    LXI B,$0000
    MOV M,C                             ; the entry is free
    MOV L,E                             ; HL = the file
    MOV H,D

KILASC_2:
    LDAX D
    INX D
    INX B                               ; BC counts the bytes
    CPI $1A                             ; through the end mark
    JNZ KILASC_2
    CALL MASDEL                         ; delete them

KILASC_3:
    CALL STKADJ
    CALL LNKFIL                         ; relink the directory
    POP H
    RET

;; Deletes a CO file: its 6-byte header and the length in its header, keeping COSTRT.
;;
;; In:    HL = the directory entry, DE = the file's start
;; Entry: KILCO_1 = with a word already stacked for KILASC_3's POP H
KILCO:
    PUSH H

KILCO_1:
    MVI M,$00                           ; the entry is free
    LHLD COSTRT
    PUSH H                              ; keep COSTRT
    XCHG
    PUSH H
    INX H
    INX H
    MOV C,M                             ; BC = the length in the header
    INX H
    MOV B,M
    LXI H,$0006                         ; and the header's 6 bytes
    DAD B
    MOV B,H
    MOV C,L
    POP H
    CALL MASDEL
    POP H
    SHLD COSTRT
    JMP KILASC_3

;; Deletes EDIT's text file, the directory entry at $F9AF, as a DO file.
KILEDT:
    CALL LNKFIL
    LHLD EDTADR
    XCHG
    LXI H,$F9AF                         ; EDIT's entry
    JMP KILASC_1

;; Deletes a BA file other than the running program, then clears the variables and goes to Ok.
;;
;; In:    HL = the directory entry, DE = the file's start
;; Errors: Illegal function call for the running program
KILBA:
    PUSH H
    LHLD TXTTAB
    RST 3                               ; the running program?
    POP H
    JZ FCERR
    CALL DELBA
    CALL CLEARC                         ; clear the variables
    JMP READY

;; Deletes the BA file at DE, through its links' end (CHEAD), moving TXTTAB down if the file was below it.
;;
;; Remarks: CHEAD finds the file's end by its lines' zero bytes, relinking them, up to its zero link.
;;
;; In:    HL = the directory entry, DE = the file's start
DELBA:
    MVI M,$00                           ; the entry is free
    LHLD TXTTAB
    RST 3                               ; carry: the file above the program
    PUSH PSW
    PUSH D
    CALL CHEAD                          ; HL = its zero link's second byte
    POP D
    INX H
    CALL DELBLK                         ; delete it
    PUSH B
    CALL LNKFIL
    POP B
    POP PSW
    RZ                                  ; the program itself
    RC                                  ; above the program
    LHLD TXTTAB
    DAD B                               ; move TXTTAB down
    SHLD TXTTAB
    RET

;; NAME "old" AS "new": renames a RAM file, keeping its extension.
;;
;; Remarks: SWPNAM swaps FILNAM with the second name at FILNAM+9. Another device goes to RST 7's hook $5A.
;;
;; In:    HL = the text after NAME
;; Errors: Illegal function call for a new name that exists, a different extension or two devices; File not
;;   found; Bad file name; Syntax error without AS
ST_NAME:
    CALL FILARG
    PUSH D
    CALL SWPNAM                         ; keep the old name at FILNAM+9
    RST 1
    .byte 'A'                           ; SYNCHR
    RST 1
    .byte 'S'                           ; SYNCHR
    CALL FILARG
    MOV A,D
    POP D
    CMP D                               ; one device for both
    JNZ FCERR
    CPI $F8                             ; RAM:
    JZ ST_NAME_1
    RST 7
    .byte $5A                           ; the hook's offset in the table at $FADA: another device

ST_NAME_1:
    PUSH H
    CALL FNDFIL                         ; the new name
    JNZ FCERR                           ; must not exist
    CALL SWPNAM                         ; the old name back in FILNAM
    CALL FNDFIL
    JZ FFERR                            ; must exist
    PUSH H
    LHLD FILNAM+6                       ; the old extension
    XCHG
    LHLD FILNAM+9+6                     ; the new
    RST 3
    JNZ FCERR                           ; must be the same
    POP H
    CALL SWPNAM                         ; the new name back
    INX H                               ; HL = the entry's name
    INX H
    INX H
    CALL DIRNAM                         ; copy the new name in
    POP H
    RET

;; Reads a file name and its device, RAM: if none is given (NAMFIL).
;;
;; Out:   D = the device's code, $F8 for RAM:, FILNAM = the name, HL = the text after it
;; Errors: Bad file name, Type mismatch
FILARG:
    CALL NAMFIL                         ; the name, D = the device; zero if none
    RNZ
    MVI D,$F8                           ; RAM:
    RET

;; Tests whether the running program is the unsaved one, $F999's entry.
;;
;; Out:   zero = set if it is
;; Uses:  A, DE, HL
ISUNSV:
    LHLD PRGDIR
    LXI D,$F999                         ; the unsaved program's entry
    RST 3
    RET

;; Looks the name in FILNAM up as a CO file.
FNDCO:
    LXI B,$434F                         ; CO
    JMP FNDEXT

;; Looks the name in FILNAM up as a DO file; its extension must be blank or DO.
;;
;; Errors: Bad file name for another extension
FNDDO:
    LHLD FILNAM+6
    LXI D,$2020                         ; blank
    RST 3
    JZ FNDDO_1
    LXI D,$4F44                         ; DO
    RST 3
    JNZ NMERR

FNDDO_1:
    LXI B,$444F                         ; DO
    JMP FNDEXT

;; Looks the name in FILNAM up as a BA file.
FNDBA:
    LXI B,$4241                         ; BA

;; Sets FILNAM's extension to B and C, then looks the name up (FNDFIL).
FNDEXT:
    LXI H,FILNAM+6
    MOV M,B
    INX H
    MOV M,C

;; Looks the 8 bytes of FILNAM, the name and its extension, up in the directory.
;;
;; Out:   zero = clear if found: A = the entry's flags, DE = the file's start, HL = the entry
FNDFIL:
    LXI H,$F957                         ; before the first entry
    .byte $3E                           ; MVI A,$E1: skips the POP

FNDFIL_1:
    POP H
    CALL NXTDIR
    RZ
    PUSH H
    INX H
    INX H
    LXI D,FILNAM-1                      ; before FILNAM
    MVI B,$08                           ; the name and extension

FNDFIL_2:
    INX D
    INX H
    LDAX D
    CMP M
    JNZ FNDFIL_1
    DCR B
    JNZ FNDFIL_2
    POP H
    MOV A,M                             ; A = the flags
    INX H
    MOV E,M                             ; DE = the file
    INX H
    MOV D,M
    DCX H
    DCX H
    ANA A                               ; zero clear: found
    RET

;; Steps HL to the directory's next entry in use (bit 7 of its flags set).
;;
;; Remarks: An entry is 11 bytes: the flags, the file's address and the name's 8 bytes; a flags byte of $FF ends
;; the directory. Bit 6 is a DO file, bit 5 a CO file, bit 4 a ROM file, bit 3 invisible, bit 0 LNKFIL's mark.
;;
;; In:    HL = an entry
;; Out:   HL = the next entry in use, A = its flags; or zero = set at the directory's end
;; Keeps: BC, DE
NXTDIR:
    PUSH B
    LXI B,$000B                         ; an entry's 11 bytes
    DAD B
    POP B
    MOV A,M
    CPI $FF                             ; the directory's end
    RZ
    ANA A
    JP NXTDIR                           ; not in use
    RET

;; Finds a free directory entry after $F9AF's, or gives EDIT's own entry, $F9AF, while EDIT runs (EDTFLG).
;;
;; Out:   HL = the entry
;; Errors: Directory full
FREDIR:
    LDA EDTFLG                          ; in EDIT?
    ANA A
    LXI H,$F9AF                         ; EDIT's entry
    RNZ
    LXI H,$F9AF
    LXI B,$000B                         ; an entry's 11 bytes

FREDIR_1:
    DAD B
    MOV A,M
    CPI $FF                             ; the directory's end
    JZ FLERR
    ADD A
    JC FREDIR_1                         ; bit 7 set: in use
    RET

;; NEW: makes the program the unsaved one, empty, deleting its old text, and clears the variables.
;;
;; Remarks: A program loaded from a BA file stays in its file, the directory relinked first. NEWPGM erases the
;; program as MBASIC's SCRTCH does, in other code, but leaves the files open; LOAD (not MERGE) calls it, then closes
;; them.
;;
;; In:    zero = set at the end of the statement
;; Entry: NEWPGM = for other modules, without the end-of-statement test
ST_NEW:
    RNZ                                 ; NEW takes no argument

NEWPGM:
    CALL ISUNSV                         ; the unsaved program?
    CNZ LNKFIL                          ; no: relink the directory first
    LXI H,$F999                         ; the unsaved program's entry
    SHLD PRGDIR
    LHLD UNSADR                         ; its address
    SHLD TXTTAB
    XRA A
    MOV M,A                             ; a zero link: no lines
    INX H
    MOV M,A
    INX H
    XCHG
    LHLD DOSTRT
    CALL DELBLK                         ; delete the old text up to DOSTRT
    LHLD EDTOFS
    DAD B
    SHLD EDTOFS
    LXI H,$FFFF
    SHLD PSTPTR                         ; no paste in progress
    JMP RUNC

;; Deletes the lines from LSTFST to LSTNXT, LIST's first line and the next it had not listed.
DELLST:
    LHLD LSTFST
    XCHG
    LHLD LSTNXT

;; Deletes the bytes from DE up to HL (MASDEL), moving DOSTRT down with them.
;;
;; Remarks: MASDEL leaves BC negative, the bytes deleted, which DOSTRT's DAD subtracts.
;;
;; In:    DE = the first byte, HL = the byte after the last
;; Out:   BC = minus the bytes deleted
DELBLK:
    MOV A,L
    SUB E
    MOV C,A                             ; BC = HL less DE
    MOV A,H
    SBB D
    MOV B,A
    XCHG
    CALL MASDEL                         ; delete them; BC = minus their count
    LHLD DOSTRT
    DAD B                               ; DOSTRT moves down
    SHLD DOSTRT
    RET

;; Relinks the directory: gives each file its address after files have moved, walking the file area from its
;; start in the order of the files' old addresses.
;;
;; Remarks: The BA files come first, then the DO files from DOSTRT, then the CO files from COSTRT; NXTFIL steps over
;; each by its kind (FILKND: 0, 1, 2). Bit 0 of an entry's flags marks it done, and is cleared at the end, and on
;; the Tandy 102 at the start too (LNKCLR); the 102's NXTDR2 reads a $F0 entry as done. The entries searched
;; start at $F999, after the ROM's programs.
;;
;; Entry: LNKFIL_4 = clears the done marks only, as LNKFIL ends and for the 102's LNKCLR
LNKFIL:
    XRA A

.if MODEL = 100
    STA FILKND                          ; walk the BA files first
    LHLD RAMBOT                         ; the byte before the file area
    INX H

LNKFIL_1:
    PUSH H
    LXI H,$F98E                         ; before $F999's entry
    LXI D,$FFFF                         ; no file found yet

LNKFIL_2:
    CALL NXTDIR
.else
    CALL LNKCLR                         ; the BA files first, the marks cleared
    LHLD RAMBOT
    INX H

LNKFIL_1:
    PUSH H
    LXI H,$F98E
    LXI D,$FFFF

LNKFIL_2:
    CALL NXTDR2
.endif

    JZ LNKFIL_3
    RRC                                 ; bit 0: done already
    JC LNKFIL_2
    PUSH H
    INX H
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    RST 3                               ; below the lowest so far?
    POP H
    JNC LNKFIL_2
    MOV B,H                             ; BC = this entry
    MOV C,L
    INX H
    MOV E,M                             ; DE = its old address
    INX H
    MOV D,M
    DCX H
    DCX H
    JMP LNKFIL_2

LNKFIL_3:
    MOV A,E
    ANA D
    INR A                               ; none left
    POP D                               ; DE = the file's new place
    JZ LNKFIL_4
    MOV H,B
    MOV L,C
    MOV A,M
    ORI $01                             ; done
    MOV M,A
    INX H
    MOV M,E                             ; its new address
    INX H
    MOV M,D
    XCHG
    CALL NXTFIL                         ; HL = past the file
    JMP LNKFIL_1

LNKFIL_4:
    LXI H,$F957

LNKFIL_5:
    CALL NXTDIR
    RZ
    ANI $FE                             ; clear the marks
    MOV M,A
    JMP LNKFIL_5

;; Steps HL past the file there by the kind being walked, and moves on to the next kind at DOSTRT or COSTRT.
;;
;; In:    HL = the file's start, FILKND = 0 for BA, 1 for DO, 2 for CO
;; Out:   HL = the next file's start
NXTFIL:
    LDA FILKND
    DCR A
    JM NXTFIL_3                         ; FILKND was 0: BA
    JZ NXTFIL_1                         ; 1: DO
    INX H
    INX H
    MOV E,M                             ; CO: the length in the header
    INX H
    MOV D,M
    INX H
    INX H
    INX H
    DAD D                               ; and the 6-byte header
    RET

NXTFIL_1:
    MVI A,$1A                           ; DO: the end mark

NXTFIL_2:
    CMP M
    INX H
    JNZ NXTFIL_2
    XCHG
    LHLD COSTRT
    XCHG
    RST 3                               ; at the CO files?
    RNZ
    MVI A,$02                           ; now walk them
    STA FILKND
    RET

NXTFIL_3:
    XCHG
    CALL CHEAD                          ; BA: to the zero link
    INX H
    XCHG
    LHLD DOSTRT
    XCHG
    RST 3                               ; at the DO files?
    RNZ
    MVI A,$01                           ; now walk them
    STA FILKND
    RET

;; Makes a new, empty unsaved program at DOSTRT, after SAVE has made the program a BA file.
;;
;; Remarks: The unsaved program's entry ($F999) gets DOSTRT less 1, which sorts before the DO files, so LNKFIL
;; gives it DOSTRT's old place, where OPNHOL opens two bytes for its zero link; the variables are cleared.
NEWBAS:
    LHLD VARTAB                         ; clear the variables
    SHLD ARYTAB
    SHLD STREND
    LHLD DOSTRT
    DCX H                               ; for now: LNKFIL sets it
    SHLD UNSADR                         ; in the unsaved entry
    INX H
    LXI B,$0002                         ; two bytes
    XCHG
    CALL OPNHOL                         ; open them
    XRA A
    MOV M,A                             ; a zero link
    INX H
    MOV M,A
    LHLD DOSTRT
    DAD B                               ; DOSTRT moves up
    SHLD DOSTRT
    JMP LNKFIL                          ; relink the directory

;; Counts the characters of the zero-terminated text at HL.
;;
;; Out:   E = the count
;; Keeps: HL
NAMLEN:
    PUSH H
    MVI E,$FF                           ; E counts

NAMLEN_1:
    INR E
    MOV A,M
    INX H
    ANA A
    JNZ NAMLEN_1
    POP H
    RET

;; Reads the file name at HL, of E characters (NAMLEN), into FILNAM (NAMSTR), and falls into Files.asm's MAKTXT,
;; which finds or makes the DO file, for TEXT and TELCOM.
;;
;; Out:   HL = the file, DE = its entry, carry = set if it existed
;; Errors: Syntax error for a name with a device, Bad file name, Directory full, Out of memory
NAMTXT:
    CALL NAMLEN
    CALL NAMSTR
    JNZ SNERR
