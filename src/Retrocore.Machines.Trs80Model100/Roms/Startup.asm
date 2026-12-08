;; MODEL 100 ROM: THE COLD START, MAX, BASIC'S SIGN-ON AND THE BYTES-FREE MESSAGE
;;
;; Runs at $7D33-$7FFF. Model100.asm describes the ROM as a whole and how it is named.

;; The cold start, at power-on and reset: sets up the 8155, then resumes after POWER OFF,RESUME or a power failure if
;; the RAM kept its state, or else initialises it (COLDIN).
;; Remarks: The Model 100 first waits for 10000 loops. The Tandy 102 goes to COLDLP unless A is 1, then waits for port
;; $D8's bit 7. Holding CTRL and BREAK at reset (port $E8's modifier row) forces COLDIN, as do a RAM image whose first
;; word is not $8A4D (RAMMRK), RAM that starts elsewhere than before (RAMSIZ, RAMBOT+1) or OPTCHK's check. After
;; PWROFF (PWRMRK = $9C0B), the stack is restored (PWRSP), the I/O initialised again (IORSM), the screen redrawn and
;; the caller resumed (POPALL), or the character being drawn (DRWCHR_4); while EDIT runs (EDTFLG) it initialises the
;; I/O again too and goes back to EDIT (TXTLP); otherwise it falls into IORSM's body, initialising the I/O with a boot
;; from the I/O controller allowed, and goes to MENU, typing the IPL text at $FAAF (IPLTXT, through FNKPTR).
.if MODEL = 100
COLD:
    DI
    LXI SP,$FCC0
    LXI H,$2710

COLD_1:
    DCX H
    MOV A,H
    ORA L
    JNZ COLD_1
.else
COLD:
    LXI SP,$FCC0
    DCR A
    JNZ COLDLP

COLD_1:
    IN $D8
    ANA A
    JP COLD_1
.endif

    MVI A,$43
    OUT $B8
    MVI A,$EC
    OUT $BA
    MVI A,$FF
    OUT $B9
    IN $E8
    ANI $82
    MVI A,$ED
    OUT $BA
    JZ COLDIN
    LHLD RAMMRK
    LXI D,$8A4D
    RST 3
    JNZ COLDIN
    LDA RAMBOT+1
    MOV D,A
    CALL RAMSIZ
    CMP D
    JNZ COLDIN
    CALL OPTCHK
    MVI A,$00
    JNZ COLD_2
    DCR A

COLD_2:
    LXI H,OPTROM
    CMP M
    JNZ COLDIN
    LHLD PWRMRK
    XCHG
    LXI H,$0000
    SHLD PWRMRK
    LXI H,$9C0B
    RST 3
    JNZ COLD_3
    LHLD PWRSP
    SPHL
    CALL INIHK
    CALL IORSM
    LHLD DRWSP
    PUSH H
    CALL REDRAW
    POP H
    MOV A,H
    ANA A
    JZ POPALL
    SPHL
    JMP DRWCHR_4

COLD_3:
    LDA EDTFLG
    ANA A
    JZ COLD_4
    CALL IORSM
    CALL DIRRST
    CALL REDRAW
    JMP TXTLP

COLD_4:
    LXI H,IPLTXT
    SHLD FNKPTR
    LHLD STKTOP
    SPHL
    CALL INIHK
    CALL STKINI
    LXI H,MENU
    PUSH H
    .byte $F6                           ; ORI $AF: skips the next byte

;; Initialises the I/O again (IOINIT, without a boot when entered here), clears KEYWAT, and turns the serial port back
;; on with its settings (SETSER, from SERSET) if it was on (SEROPN).
IORSM:
    XRA A
    CALL IOINIT
    XRA A
    STA KEYWAT
    LDA SEROPN
    ANA A
    RZ
    LXI H,SERSET-1
    RST 2
    CNC INXHRT
    JMP SETSER

;; Initialises the RAM: finds where it starts (RAMSIZ), copies the RAM image from RAMIMG to $F5F0, sets the hooks
;; (HOOKIN), the power-off timer, the function keys (STFNK) and the ROM programs' directory entries (ROMDIR), clears
;; the rest of the directory, makes room for one file (SETMAX), an empty BASIC program and empty files, initialises
;; the I/O (INITIO) and the clock (CLKINI), and goes to MENU.
;;
;; Remarks: With OPTCHK, the RAM's check for an option ROM, returning zero, OPTROM is set to $FF, which COLD compares
;; later, and a directory entry at $F9BA is made from the 6 bytes at $FAA6.
COLDIN:
    LXI SP,$F5E6
    CALL RAMSIZ
    MVI B,$90
    LXI D,RAMMRK
    LXI H,RAMIMG
    CALL CPYMEM
    CALL HOOKIN
    MVI A,$0C
    STA HLFCNT
    MVI A,$64
    STA PWRCNT
    LXI H,BASKEY
    CALL STFNK
    CALL FNKSAV
    MVI B,$58
    LXI D,ROMDIR
    LXI H,DIRTBL
    CALL MOVE1
    MVI B,$D1
    XRA A

COLDIN_1:
    MOV M,A
    INX H
    DCR B
    JNZ COLDIN_1
    MVI M,$FF
    CALL OPTCHK
    JNZ COLDIN_2
    DCR A
    STA OPTROM
    LXI H,$F9BA
    MVI M,$F0
    INX H
    INX H
    INX H
    LXI D,$FAA6
    MVI B,$06
    CALL MOVE1
    MVI M,$20
    INX H
    MVI M,$00

COLDIN_2:
    XRA A
    STA UNUSED
    STA LODFLG
    CALL ST_IPL_2
    STA PWRDUE
    MVI A,$3A
    STA KBUF-1
    LXI H,$FBD4
    SHLD PRMPRV
    SHLD STKTOP
    SHLD MEMSIZ
    MVI A,$01
    STA VARTAB+1
    CALL SETMAX
    CALL STKINI
    LHLD RAMBOT
    XRA A
    MOV M,A
    INX H
    SHLD TXTTAB
    SHLD UNSADR
    MOV M,A
    INX H
    MOV M,A
    INX H
    SHLD DOSTRT
    SHLD PSTADR
    MVI M,$1A
    INX H
    SHLD COSTRT
    SHLD VARTAB
    LXI H,$F999
    SHLD PRGDIR
    CALL NEWPGM
    CALL INITIO
    LXI H,$0000
    SHLD CLKBUF+10
    LXI H,CLKINI
    CALL CLKWR
    JMP MENU

;; Prints BASIC's sign-on (HEDING) and the bytes free.
;;
;; Entry: PRTFRE = prints the bytes free, STKTOP less VARTAB less 14, and " Bytes free"
SIGNON:
    LXI H,HEDING
    CALL STROUT

PRTFRE:
    LHLD VARTAB
    XCHG
    LHLD STKTOP
    MOV A,L
    SUB E
    MOV L,A
    MOV A,H
    SBB D
    MOV H,A
    LXI B,$FFF2
    DAD B
    CALL LINPRT
    LXI H,BYTFRE
    JMP STROUT

;; Fills the hook table at $FADA: 29 hooks return at once (the RET at $7FF3, HOOK's last), the next 19 give an
;; Illegal function call (FCERR).
HOOKIN:
    LXI H,$FADA
    LXI B,$1D02
    LXI D,$7FF3

HOOKIN_1:
    MOV M,E
    INX H
    MOV M,D
    INX H
    DCR B
    JNZ HOOKIN_1
    MVI B,$13
    LXI D,FCERR
    DCR C
    JNZ HOOKIN_1
    RET

;; Finds where RAM starts: tests a page at $C000, $A000 and $8000, each byte inverted and read back, and keeps the
;; start, the lowest of $8000, $A000, $C000 and $E000 that has RAM above it, in RAMBOT.
;;
;; Out:   HL = the start, A = its high byte
RAMSIZ:
    LXI H,$C000

RAMSIZ_1:
    MOV A,M
    CMA
    MOV M,A
    CMP M
    CMA
    MOV M,A
    MOV A,H
    JNZ RAMSIZ_2
    INR L
    JNZ RAMSIZ_1
    SUI $20
    MOV H,A
    JM RAMSIZ_1

RAMSIZ_2:
    MVI L,$00
    ADI $20
    MOV H,A
    SHLD RAMBOT
    RET

;; The clock's setting at a cold start, for CLKWR: 00:00:00 on day 1 of month 1, a Sunday.
CLKINI:
    .byte $00, $00, $00, $00, $00, $00, $01, $00, $00, $01

;; MAXFILES = n: makes room for files 0 to n (SETMAX), n up to 15, after closing the files (CLSALL).
;;
;; Errors: Illegal function call for n above 15, Syntax error, Out of memory (SETMAX)
ST_MAX:
    RST 1
    .byte TK_FILES                      ; SYNCHR
    RST 1
    .byte TK_EQUAL                      ; SYNCHR
    CALL GETBYT
    JNZ SNERR
    CPI $10
    JNC FCERR
    SHLD TEMP
    PUSH PSW
    CALL CLSALL
    POP PSW
    CALL SETMAX
    CALL CLEARC_1
    JMP NEWSTT

;; Makes room below HIMEM for A files besides file 0, 267 bytes each, moving MEMSIZ, STKTOP and the stack down and
;; keeping the string space's size: MAXFIL = A, FILTAB = the files' table of block addresses, FILBF0 = file 0's
;; buffer, and each block's mode cleared.
;;
;; In:    A = the number of files
;; Errors: Out of memory
SETMAX:
    PUSH PSW
    LHLD HIMEM
    LXI D,$FEF5

SETMAX_1:
    DAD D
    DCR A
    JP SETMAX_1
    XCHG
    LHLD STKTOP
    MOV B,H
    MOV C,L
    LHLD MEMSIZ
    MOV A,L
    SUB C
    MOV L,A
    MOV A,H
    SBB B
    MOV H,A
    POP PSW
    PUSH H
    PUSH PSW
    LXI B,$008C
    DAD B
    MOV B,H
    MOV C,L
    LHLD VARTAB
    DAD B
    RST 3
    JNC OMERR
    POP PSW
    STA MAXFIL
    MOV L,E
    MOV H,D
    SHLD FILTAB
    DCX H
    DCX H
    SHLD MEMSIZ
    POP B
    MOV A,L
    SUB C
    MOV L,A
    MOV A,H
    SBB B
    MOV H,A
    SHLD STKTOP
    DCX H
    DCX H
    POP B
    SPHL
    PUSH B
    LDA MAXFIL
    MOV L,A
    INR L
    MVI H,$00
    DAD H
    DAD D
    XCHG
    PUSH D
    LXI B,$0109

SETMAX_2:
    MOV M,E
    INX H
    MOV M,D
    INX H
    XCHG
    MVI M,$00
    DAD B
    XCHG
    DCR A
    JP SETMAX_2
    POP H
    LXI B,$0009
    DAD B
    SHLD FILBF0
    RET

;; The text printed after the bytes-free count.
BYTFRE:
    .byte " Bytes free", $00

;; BASIC's sign-on.
HEDING:
    .byte "TRS-80 Model 100"
    .byte " Software", Ascii::CR, Ascii::LF, "Copr."
    .byte " 1983 Microsoft", Ascii::CR
    .byte $0A, $00

;; RST 7's handler: jumps to the hook whose offset is the byte after the RST, in the table at $FADA, keeping every
;; register.
HOOK:
    XTHL
    PUSH PSW
    MOV A,M
    STA HOOKNO
    POP PSW
    INX H
    XTHL
    PUSH H
    PUSH B
    PUSH PSW
    LXI H,$FADA
    LDA HOOKNO
    MOV C,A
    MVI B,$00
    DAD B
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    POP PSW
    POP B
    XTHL
    RET

;; Converts the FAC to double precision (FN_CDBL) and copies it into ARG (DMOVAF).
DBLARG:
    CALL FN_CDBL
    JMP DMOVAF

.if MODEL = 100
    .byte $00, $00, $00, $00, $00, $00
.else

;; Puts a comma at BUFMIN, for INLIN's Return on the Tandy 102.
;;
;; Out:   HL = BUFMIN
BUFCOM:
    LXI H,BUFMIN
    MVI M,$2C
    RET
.endif

