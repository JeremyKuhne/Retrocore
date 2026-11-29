;; MODEL 100 ROM: THE MODEL 100'S OWN STATEMENTS AND FUNCTIONS: TIME$, DATE$, DAY$, IPL, COM, MDM, KEY, THE 4 MS
;; INTERRUPT, PSET, PRESET, LINE, PRINT @, CSRLIN, MAX, HIMEM, WIDTH, SOUND, MOTOR, CALL, SCREEN, LCOPY, FILES,
;; KILL, NAME AND NEW
;;
;; Runs at $19AB-$220E. Model100.asm describes the ROM as a whole and how it is named.

;; TIME$ = "hh:mm:ss": sets the clock; or TIME$ ON, OFF or STOP, for ON TIME$ GOSUB's trap (TIMCMD).
;;
;; Remarks: The clock's buffer at $F923 holds, a digit a byte from the bottom, the seconds, minutes and hours, the
;; day of the month, the day of the week ($F92B, 0 for Sunday), the month ($F92C, 1 to 12) and the year's two
;; digits ($F92D and $F92E, ones first). GETCLK reads the clock chip into it first, so the fields a statement does
;; not set keep their values.
;;
;; In:    HL = the text after TIME$, A = the character there
;; Errors: Syntax error for a time not of the form hh:mm:ss, or a first digit above 2 for the hour or above 5 for
;;   the minutes and seconds (25:00:00 is taken)
ST_TIME:
    CPI TK_EQUAL                        ; TIME$ =
    JNZ TIMCMD                          ; or TIME$ ON, OFF or STOP
    CALL TIMARG                         ; the time into the buffer

;; Writes the clock's buffer to the clock chip (L_732A), with the 4 ms tick masked (L_765C), and returns to the
;; statement's caller with the text pointer stacked by CLKARG.
SETTIM:
    LXI H,$F923                         ; the clock's buffer
    DI
    CALL L_732A                         ; write it to the clock chip
    EI
    POP H                               ; HL = the text, stacked by CLKARG
    RET

;; DATE$ = "mm/dd/yy": sets the clock's month, day and year.
;;
;; Remarks: The month is read as a number (GETBYT, on the string's text), 1 to 12; the day's first digit must be
;; below 4. D_F655, the month the Model 100's TICK last saw, is cleared.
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
    LXI D,$F92C                         ; the month's byte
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
    LXI D,$F92F                         ; above the year's two digits
    CALL CLKDIG
    CALL CLKDIG
    XRA A                               ; the month TICK last saw
    STA D_F655
    JMP SETTIM

;; DAY$ = "ddd": sets the day of the week from its name, Sun to Sat in any case (D_1978).
;;
;; In:    HL = the text after DAY$
;; Errors: Syntax error for a string not 3 characters or not a day's name
ST_DAY:
    CALL CLKARG
    CPI $03                             ; 3 characters
    JNZ SNERR
    LXI D,D_1978                        ; the days' names, Sun to Sat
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
    STA D_F92B                          ; the day of the week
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
    LXI D,$F929                         ; above the hours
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
;; Remarks: The name, at most 9 characters, goes to $FAAF with a carriage return and a zero after it.
;;
;; In:    HL = the text after IPL, zero = set at the end of the statement
;; Errors: Illegal function call for a name of 10 or more characters
;; Entry: ST_IPL_2 = forgets it, returning A = 0, which Startup.asm's cold start stores at D_F932
ST_IPL:
    JZ ST_IPL_2                         ; IPL alone forgets it
    CALL CLKAR2                         ; the name
    ANA A
    JZ ST_IPL_1                         ; an empty name forgets it too
    CPI 10
    JNC FCERR
    MOV B,A
    XCHG
    LXI H,$FAAF                         ; the name's buffer
    CALL L_3469                         ; copy B characters from DE
    MVI M,$0D                           ; a carriage return after it
    INX H
    MOV M,B                             ; and a zero
    POP H                               ; HL = the text
    RET

ST_IPL_1:
    POP H                               ; HL = the text

ST_IPL_2:
    XRA A
    STA D_FAAF
    STA D_FAB0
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
    LXI H,$F93D                         ; the alarm
    MVI B,$06                           ; its 6 digits
    CALL L_3469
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
;; Remarks: Every 125 ticks, half a second, it reads the clock into $F933 and compares it with the alarm at $F93D,
;; recording ON TIME$'s event once (D_F943); every 12 of those, 6 seconds, it counts the power-off timer at $F931
;; down, setting $F932 to $FF when it runs out, but reloads it from D_F657 while a program runs. On the Model 100 a
;; new month below the last one (D_F655) counts the year up. Every tick goes on at L_7391, the cursor's blink, which
;; returns through L_7055, the keyboard's scan; each half second first calls L_7682, LcdDriver.asm's routine for the
;; device on ports $80-$83. D_F5FF is a hook in RAM, called first.
TICK:
    CALL D_F5FF                         ; the RAM hook
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    MVI A,$0D                           ; the interrupt masks for the tick
    SIM
    EI
    LXI H,$F92F                         ; ticks to the half second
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
    LXI H,$F933                         ; the clock's time, for the alarm
    PUSH H
    CALL L_7329                         ; read the clock
    POP D
    LXI H,$F93D                         ; the alarm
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
    STA D_F943                          ; nonzero: recorded

.if MODEL = 100
TICK_4:
    LDA D_F93C                          ; the clock's month
    LXI H,D_F655
    CMP M
    MOV M,A
    JNC TICK_5                          ; not below the last: the same year
    LXI H,$F92D                         ; the year's ones digit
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

;; The Tandy 102's step to the next directory entry: as L_20D5, but an entry whose flags are $F0 reads as $F1.
L_1B8F:
    CALL L_20D5
    RZ
    CPI $F0
    RNZ
    INR A
    RET

;; The Tandy 102's start of TEXT's FIND (Control-N, L_6551): keeps the cursor in D_F6E7, makes L_66E6 the error
;; routine (ERRVEC), and goes on at L_659B.
L_1B98:
    LHLD CSRY
    SHLD D_F6E7
    LXI H,L_66E6
    SHLD ERRVEC
    JMP L_659B

;; The Tandy 102's reset: enters COLD with A = 0, so that COLD's first loop runs 256 times.
L_1BA7:
    XRA A

L_1BA8:
    JMP COLD
.endif

TICK_5:
    CALL L_7682                         ; the device on ports $80-$83

TICK_6:
    JMP L_7391

;; Reloads the power-off timer from the POWER setting (D_F657).
PWRRLD:
    LDA D_F657
    STA D_F931                          ; the power-off timer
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
    LXI H,$F789                         ; the keys' texts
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
;; keys' line (FNKSB, when it is on) and calls L_6C93, which copies the 128 bytes at $F789 to $F80A.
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
    LXI B,$F789                         ; the keys' texts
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
    CALL L_6C93                         ; and copy the texts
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
;; Remarks: The routine for each point, PLOT or UNPLOT by c's bit 0, goes in the JMP at D_F660 that DRWLIN calls.
;; D_F64E keeps the last point.
;;
;; In:    HL = the text after LINE, A = the character there
GLINE:
    CPI TK_MINUS                        ; no first point: from the last
    XCHG
    LHLD D_F64E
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
    SHLD D_F661                         ; the routine for each point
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

;; Draws the line from H, L to D, E, a point at a time through D_F660.
;;
;; Remarks: Bresenham's way: the step along the shorter axis and the one along the longer are INR or DCR opcodes
;; stored in the RAM routines at D_F663 and D_F665.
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
    STA D_F663                          ; the step along the shorter axis
    MOV A,C
    STA D_F665                          ; along the longer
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
    CALL D_F660                         ; the point
    POP B
    POP D
    POP H
    CALL D_F665                         ; a step along the longer axis
    MOV A,C
    ADD L
    MOV C,A
    JC DRWLIN_6
    CMP H
    JC DRWLIN_7

DRWLIN_6:
    SUB H
    MOV C,A
    CALL D_F663                         ; a step along the shorter

DRWLIN_7:
    DCR B
    JNZ DRWLIN_5
    JMP L_14EE                          ; POP B, D, H and return

;; Reads (x, y[, c]): x below 240 and y below 64, and the colour, 1 if not given.
;;
;; Remarks: The point is kept in D_F64E, as LINE's next start.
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
    SHLD D_F64E                         ; the last point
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
    LDA D_F63B                          ; the screen's rows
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
    CALL L_340A                         ; A as an integer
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
    CALL L_37DB                         ; HL as an unsigned number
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
    CALL L_37DB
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

;; SOUND pitch, length: plays a note; or SOUND ON or OFF, which sets D_FF44, which the cassette's routines test
;; before L_7676.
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
    STA D_FF44                          ; 0 for ON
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
    JMP L_7043                          ; the motor's bit

;; CALL address[, A[, HL]]: calls the machine-code routine with A and HL set.
;;
;; Remarks: The address goes in the JMP at D_F660.
;;
;; In:    HL = the text after CALL
ST_CALL:
    CALL FRMQNT                         ; the address
    XCHG
    SHLD D_F661                         ; in the JMP at D_F660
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
    CALL D_F660                         ; the routine
    POP H
    RET

;; SCREEN [mode][, keys]: picks the screen, 0 for the LCD, and shows or hides the function keys' line.
;;
;; In:    HL = the text after SCREEN, A = the character there
;; Errors: Illegal function call for a mode other than 0, through SETSCR's hook, until a program sets it
ST_SCREEN:
    CPI ','                             ; no mode
    LDA D_F638                          ; the screen as it is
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
    CALL L_13AF
    POP H
    RET

;; Sets the screen: 0, the LCD, 40 by 8 with the cursor where it was (D_F640). Any other is set back to 0 and
;; goes to RST 7's hook $3E, for an external screen; by default the hook is FCERR. A hook that returns has it
;; set to 40 by 8, with CLMLST the A it leaves, 0 on entry.
;;
;; In:    A = the screen
;; Keeps: HL
SETSCR:
    PUSH H
    STA D_F638                          ; the screen
    ANA A
    LXI D,$2808                         ; 40 by 8
    LHLD D_F640                         ; the LCD's cursor
    MVI A,$0E                           ; CLMLST for 40 columns
    JZ SETSCR_1
    XRA A
    STA D_F638
    RST 7
    .byte $3E                           ; the external screen's hook

SETSCR_1:
    SHLD CSRY                           ; the cursor
    XCHG
    SHLD D_F63B                         ; the rows and LINLEN
    STA CLMLST
    POP H
    RET

;; LCOPY: prints the screen's 8 lines of 40 characters on the printer; a special key's code
;; from KYREAD comes here too (Devices.asm).
;;
;; Keeps: HL
PRTLCD:
    PUSH H
    CALL L_4BA0                         ; a carriage return to the printer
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
    CALL L_4BA0                         ; a carriage return
    DCR E
    JNZ PRTLCD_1
    POP H
    RET

L_1E7B:
    PUSH H
    CALL L_2146
    LHLD D_FC99
    LXI D,$2020
    RST 3
    PUSH PSW
    JZ L_1E91
    LXI D,$4142
    RST 3
    JNZ L_1EC7

L_1E91:
    CALL L_20A6
    JZ L_1EC7
    POP PSW
    POP B
    POP PSW
    JZ FCERR
    MVI A,$00
    PUSH PSW
    PUSH B
    SHLD D_FA8C
    XCHG
    SHLD TXTTAB
    CALL LINKER
    POP H
    MOV A,M
    CPI $2C
    JNZ L_1EBA
    RST 2
    RST 1
    .byte 'R'                           ; SYNCHR
    POP PSW
    MVI A,$80
    STC
    PUSH PSW

L_1EBA:
    POP PSW
    STA D_FCA7
    JC RUNC
    CALL RUNC
    JMP READY

L_1EC7:
    POP PSW
    POP H
    MVI D,$F8
    JNZ L_4D8D
    PUSH H
    LXI H,$2020
    SHLD D_FC99
    POP H
    JMP L_4D8D

L_1ED9:
    PUSH H
    LHLD D_FC99
    LXI D,$4F44
    RST 3
    MVI B,$00
    JZ L_1EF8
    LXI D,$4142
    RST 3
    MVI B,$01
    JZ L_1EF8
    LXI D,$2020
    RST 3
    MVI B,$02
    JNZ NMERR

L_1EF8:
    POP H
    PUSH B
    DCX H
    RST 2
    JZ L_1F10
    RST 1
    .byte ','                           ; SYNCHR
    RST 1
    .byte 'A'                           ; SYNCHR
    POP B
    DCR B
    JZ NMERR

L_1F08:
    XRA A
    LXI D,$F802
    PUSH PSW
    JMP L_4E0B

L_1F10:
    POP B
    DCR B
    JM L_1F08
    CALL L_2081
    JNZ FCERR
    CALL L_20A6
    CNZ L_2017
    CALL L_2146
    CALL L_20E4
    SHLD D_FA8C
    MVI A,$80
    XCHG
    LHLD TXTTAB
    XCHG
    CALL L_2239
    CALL L_21D4
    JMP READY

ST_FILES:
    PUSH H
    CALL L_1F42
    POP H
    JMP CRDONZ

L_1F42:
    LXI H,$F957

L_1F45:
    MVI C,$03
    LDA LINLEN
    CPI $28
    JZ L_1F51
    MVI C,$06

L_1F51:
    CALL L_20D5
    RZ
    ANI $18
    JNZ L_1F51
    PUSH H
    INX H
    MOV E,M
    INX H
    MOV D,M
    INX H
    PUSH D
    MVI B,$06

L_1F63:
    MOV A,M
    RST 4
    INX H
    DCR B
    JNZ L_1F63
    MVI A,$2E
    RST 4
    MOV A,M
    RST 4
    INX H
    MOV A,M
    RST 4
    POP D
    LHLD TXTTAB
    RST 3
    MVI A,$2A
    MVI B,$20
    JZ L_1F7F
    MOV A,B

L_1F7F:
    RST 4
    MOV A,B
    RST 4
    RST 4
    POP H
    DCR C
    JNZ L_1F51
    CALL CRLF
    CALL ISCNTC
    JMP L_1F45

ST_KILL:
    CALL L_207A
    DCX H
    RST 2
    JNZ SNERR
    MOV A,D
    CPI $F8
    JZ L_1FA1
    RST 7
    .byte $58                           ; the hook's offset in the table at $FADA

L_1FA1:
    PUSH H
    XRA A
    STA D_FCA7
    CALL L_4E22
    CALL L_2146
    CALL L_20AF
    JZ FFERR
    MOV B,A
    ANI $20
    JNZ L_1FDA
    MOV A,B
    ANI $40
    JZ L_2005

KILASC:
    .byte $3E                           ; MVI A,$E5: skips the next byte

L_1FBF:
    PUSH H
    LXI B,$0000
    MOV M,C
    MOV L,E
    MOV H,D

L_1FC6:
    LDAX D
    INX D
    INX B
    CPI $1A
    JNZ L_1FC6
    CALL MASDEL

L_1FD1:
    CALL L_18DD
    CALL L_2146
    POP H
    RET

L_1FD9:
    PUSH H

L_1FDA:
    MVI M,$00
    LHLD COSTRT
    PUSH H
    XCHG
    PUSH H
    INX H
    INX H
    MOV C,M
    INX H
    MOV B,M
    LXI H,$0006
    DAD B
    MOV B,H
    MOV C,L
    POP H
    CALL MASDEL
    POP H
    SHLD COSTRT
    JMP L_1FD1

L_1FF8:
    CALL L_2146
    LHLD D_F9B0
    XCHG
    LXI H,$F9AF
    JMP L_1FBF

L_2005:
    PUSH H
    LHLD TXTTAB
    RST 3
    POP H
    JZ FCERR
    CALL L_2017
    CALL CLEARC
    JMP READY

L_2017:
    MVI M,$00
    LHLD TXTTAB
    RST 3
    PUSH PSW
    PUSH D
    CALL CHEAD
    POP D
    INX H
    CALL L_2134
    PUSH B
    CALL L_2146
    POP B
    POP PSW
    RZ
    RC
    LHLD TXTTAB
    DAD B
    SHLD TXTTAB
    RET

ST_NAME:
    CALL L_207A
    PUSH D
    CALL L_224C
    RST 1
    .byte 'A'                           ; SYNCHR
    RST 1
    .byte 'S'                           ; SYNCHR
    CALL L_207A
    MOV A,D
    POP D
    CMP D
    JNZ FCERR
    CPI $F8
    JZ L_2052
    RST 7
    .byte $5A                           ; the hook's offset in the table at $FADA

L_2052:
    PUSH H
    CALL L_20AF
    JNZ FCERR
    CALL L_224C
    CALL L_20AF
    JZ FFERR
    PUSH H
    LHLD D_FC99
    XCHG
    LHLD D_FCA2
    RST 3
    JNZ FCERR
    POP H
    CALL L_224C
    INX H
    INX H
    INX H
    CALL L_2241
    POP H
    RET

L_207A:
    CALL L_4C0F
    RNZ
    MVI D,$F8
    RET

L_2081:
    LHLD D_FA8C
    LXI D,$F999
    RST 3
    RET

L_2089:
    LXI B,$434F
    JMP L_20A9

L_208F:
    LHLD D_FC99
    LXI D,$2020
    RST 3
    JZ L_20A0
    LXI D,$4F44
    RST 3
    JNZ NMERR

L_20A0:
    LXI B,$444F
    JMP L_20A9

L_20A6:
    LXI B,$4241

L_20A9:
    LXI H,$FC99
    MOV M,B
    INX H
    MOV M,C

L_20AF:
    LXI H,$F957
    .byte $3E                           ; MVI A,$E1: skips the next byte

L_20B3:
    POP H
    CALL L_20D5
    RZ
    PUSH H
    INX H
    INX H
    LXI D,$FC92
    MVI B,$08

L_20C0:
    INX D
    INX H
    LDAX D
    CMP M
    JNZ L_20B3
    DCR B
    JNZ L_20C0
    POP H
    MOV A,M
    INX H
    MOV E,M
    INX H
    MOV D,M
    DCX H
    DCX H
    ANA A
    RET

L_20D5:
    PUSH B
    LXI B,$000B
    DAD B
    POP B
    MOV A,M
    CPI $FF
    RZ
    ANA A
    JP L_20D5
    RET

L_20E4:
    LDA D_F651
    ANA A
    LXI H,$F9AF
    RNZ
    LXI H,$F9AF
    LXI B,$000B

L_20F2:
    DAD B
    MOV A,M
    CPI $FF
    JZ FLERR
    ADD A
    JC L_20F2
    RET

ST_NEW:
    RNZ

L_20FF:
    CALL L_2081
    CNZ L_2146
    LXI H,$F999
    SHLD D_FA8C
    LHLD D_F99A
    SHLD TXTTAB
    XRA A
    MOV M,A
    INX H
    MOV M,A
    INX H
    XCHG
    LHLD DOSTRT
    CALL L_2134
    LHLD D_FAD8
    DAD B
    SHLD D_FAD8
    LXI H,$FFFF
    SHLD D_F62E
    JMP RUNC

L_212D:
    LHLD D_FABA
    XCHG
    LHLD D_FABC

L_2134:
    MOV A,L
    SUB E
    MOV C,A
    MOV A,H
    SBB D
    MOV B,A
    XCHG
    CALL MASDEL
    LHLD DOSTRT
    DAD B
    SHLD DOSTRT
    RET

L_2146:
    XRA A

.if MODEL = 100
    STA D_F809
    LHLD D_FAC0
    INX H

L_214E:
    PUSH H
    LXI H,$F98E
    LXI D,$FFFF

L_2155:
    CALL L_20D5
.else
    CALL L_6C42
    LHLD D_FAC0
    INX H

L_214E:
    PUSH H
    LXI H,$F98E
    LXI D,$FFFF

L_2155:
    CALL L_1B8F
.endif

    JZ L_2175
    RRC
    JC L_2155
    PUSH H
    INX H
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    RST 3
    POP H
    JNC L_2155
    MOV B,H
    MOV C,L
    INX H
    MOV E,M
    INX H
    MOV D,M
    DCX H
    DCX H
    JMP L_2155

L_2175:
    MOV A,E
    ANA D
    INR A
    POP D
    JZ L_218D
    MOV H,B
    MOV L,C
    MOV A,M
    ORI $01
    MOV M,A
    INX H
    MOV M,E
    INX H
    MOV M,D
    XCHG
    CALL L_219A
    JMP L_214E

L_218D:
    LXI H,$F957

L_2190:
    CALL L_20D5
    RZ
    ANI $FE
    MOV M,A
    JMP L_2190

L_219A:
    LDA D_F809
    DCR A
    JM L_21C2
    JZ L_21AE
    INX H
    INX H
    MOV E,M
    INX H
    MOV D,M
    INX H
    INX H
    INX H
    DAD D
    RET

L_21AE:
    MVI A,$1A

L_21B0:
    CMP M
    INX H
    JNZ L_21B0
    XCHG
    LHLD COSTRT
    XCHG
    RST 3
    RNZ
    MVI A,$02
    STA D_F809
    RET

L_21C2:
    XCHG
    CALL CHEAD
    INX H
    XCHG
    LHLD DOSTRT
    XCHG
    RST 3
    RNZ
    MVI A,$01
    STA D_F809
    RET

L_21D4:
    LHLD VARTAB
    SHLD ARYTAB
    SHLD STREND
    LHLD DOSTRT
    DCX H
    SHLD D_F99A
    INX H
    LXI B,$0002
    XCHG
    CALL L_6B7F
    XRA A
    MOV M,A
    INX H
    MOV M,A
    LHLD DOSTRT
    DAD B
    SHLD DOSTRT
    JMP L_2146

L_21FA:
    PUSH H
    MVI E,$FF

L_21FD:
    INR E
    MOV A,M
    INX H
    ANA A
    JNZ L_21FD
    POP H
    RET

L_2206:
    CALL L_21FA
    CALL L_4C0B
    JNZ SNERR
