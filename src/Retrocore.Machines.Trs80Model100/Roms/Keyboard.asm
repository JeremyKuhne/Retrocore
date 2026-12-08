;; MODEL 100 ROM: THE KEYBOARD'S SCAN AND ITS BUFFER, BREAK, SOUND, THE CLOCK AND CHARACTER DRAWING
;;
;; Runs at $7055-$744B. Model100.asm describes the ROM as a whole and how it is named.

;; Scans the keyboard every third tick of the 4 ms interrupt (KBTICK), then leaves the interrupt by INTRET.
;;
;; Remarks: Each column of the matrix, and the modifier row (KEYMOD), is read into KBRAW, a bit set for each key down;
;; a column that reads the same on two scans is taken into KBDEB, and a key newly down there (KEYNEW) is taken by
;; KEYTAK at the end of the same scan; KBNEW lets only one new key in a scan. A held key repeats after 84 scans and
;; then every 6, while fewer than two keys wait in the buffer, except the keys from $33 up. No key at all goes to
;; KEYIDL.
KEYSCN:
    LXI H,INTRET
    PUSH H
    LXI H,KBTICK
    DCR M                               ; every third tick
    RNZ
    MVI M,$03
    LXI H,KBRAW+8
    LXI D,KBMOD
    CALL KEYMOD                         ; the modifier row
    CMA
    CMP M
    MOV M,A
    CZ BRKKEY                           ; stable: take it
    XRA A
    OUT $B9
    IN $E8
    INR A
    MVI A,$FF
    OUT $B9
    JZ KEYIDL                           ; no key down
    MVI A,$7F
    MVI C,$07

KEYSCN_1:
    DCX H
    DCX D
    MOV B,A
    OUT $B9                             ; one column
    IN $E8
    CMA
    CMP M
    MOV M,A
    JNZ KEYSCN_2                        ; not stable yet
    LDAX D
    CMP M
    CNZ KEYNEW                          ; stable and changed

KEYSCN_2:
    MVI A,$FF
    OUT $B9
    MOV A,B
    RRC
    DCR C
    JP KEYSCN_1
    DCX H
    MVI M,$02
    LXI H,KBNEW
    DCR M
    JZ KEYTAK                           ; a new key this scan
    INR M
    RM
    LDA KBBIT
    LHLD KBADR
    ANA M
    RZ                                  ; the key is up: no repeat
    LDA KBCNT
    CPI $02
    RNC                                 ; keys waiting: no repeat
    LXI H,KBRPT
    DCR M
    RNZ
    MVI M,$06                           ; repeat every 6 scans
    MVI A,$01
    STA BLKCNT
    JMP KEYDEC

;; Finds a key newly down in a stable column and marks it for KEYTAK: KBNEW, KBKEY (the column times 8 plus the
;; row), KBBIT and KBADR. A second new key in the same scan waits for the next.
;;
;; In:    A = the column's debounced bits, C = the column, HL = its raw byte, DE = its debounced byte
;; Keeps: BC, DE, HL
KEYNEW:
    PUSH B
    PUSH H
    PUSH D
    MOV B,A
    MVI A,$80
    MVI E,$07

KEYNEW_1:
    MOV D,A
    ANA M
    JZ KEYNEW_2
    ANA B
    JZ KEYNEW_4

KEYNEW_2:
    MOV A,D
    RRC
    DCR E
    JP KEYNEW_1
    POP D

KEYNEW_3:
    POP H
    MOV A,M
    STAX D
    POP B
    RET

KEYNEW_4:
    LXI H,KBNEW
    INR A
    CMP M
    JNZ KEYNEW_5
    POP D
    POP H
    POP B
    RET

KEYNEW_5:
    MOV M,A
    MOV A,C
    RLC
    RLC
    RLC
    ORA E
    INX H
    MOV M,A                             ; KBKEY = the column times 8 plus the row
    INX H
    MOV M,D
    POP D
    XCHG
    SHLD KBADR
    XCHG
    JMP KEYNEW_3

;; Takes the debounced modifier row: BREAK newly down makes CTRL-C with SHIFT, CTRL-S (PAUSE) without, and
;; returns into KEYDEC_12+2 to queue it, which leaves the interrupt and so skips the rest of that scan.
;;
;; In:    HL = the address of the row read now, DE = KBMOD's address
BRKKEY:
    LDAX D
    MOV B,A
    MOV A,M
    STAX D
    RLC
    RNC                                 ; BREAK is not down
    MOV A,B
    RLC
    RC                                  ; it was already
    XTHL
    LXI H,KEYDEC_12+2                   ; return into KEYDEC_12+2, to queue it
    XTHL
    MVI B,$00
    MOV D,B
    MOV A,M
    RRC
    MVI A,$03                           ; with SHIFT: CTRL-C
    RC
    MVI A,$13                           ; without: CTRL-S
    RET

;; Takes the new key: KBRPT gets the repeat's first wait, 84 scans, and KBMDS the modifiers; it falls into KEYDEC.
KEYTAK:
    DCX H
    MVI M,$54                           ; 84 scans before it repeats
    DCX H
    LDA KBMOD
    MOV M,A

;; Turns the key KBKEY, with the modifiers KBMDS, into a character and queues it.
;;
;; Remarks: The tables are KBNORM and KBSHFT for the character keys, KBGRPH and KBCODE for GRAPH and CODE, KBFUNC and
;; KBFSHF, from key $2C, for the keys from $2C up; CTRL goes to KEYCTL, NUM to KEYNUM and CAPS to KEYCAP. A function
;; key F1 to F8 whose ON KEY trap is on (KEYTRP) while a program runs, outside TEXT and TELCOM (any of FNKMOD's bits 5
;; to 7: TEXT sets bit 7, TELCOM bit 6), becomes $80 plus its number in KBSPC; any other function key is queued with
;; $FF as its second byte. CTRL-C and CTRL-S (PAUSE) go to KBSPC as well, except in TEXT and TELCOM (FNKMOD's bits 6
;; and 7); CTRL-C empties the queue before it is queued. The queue, at KBCNT, holds up to 32 keys of two bytes each.
KEYDEC:
    LDA KBKEY
    MOV C,A
    LXI D,$002C
    MOV B,D
    CPI $33
    JC KEYDEC_1
    LXI H,KBBIT
    MOV M,B

KEYDEC_1:
    LDA KBMDS
    RRC                                 ; carry: SHIFT
    PUSH PSW
    MOV A,C
    CMP E
    JC KEYDEC_5
    CPI $30
    JNC KEYDEC_2
    POP PSW
    PUSH PSW
    RRC
    JC KEYDEC_5

KEYDEC_2:
    LXI H,KBFUNC-$2C
    POP PSW
    JNC KEYDEC_3
    LXI H,KBFSHF-$2C

KEYDEC_3:
    DAD B
    MOV A,M
    RLC
    ORA A
    RAR
    MOV C,A
    JNC KEYDEC_14                       ; not a function key: queue it
    CPI $08
    JNC KEYDEC_4
    LDA FNKMOD
    ANI $E0
    JNZ KEYDEC_4
    LHLD CURLIN
    MOV A,H
    ANA L
    INR A
    JZ KEYDEC_4                         ; no program running
    LXI H,KEYTRP
    DAD B
    MOV A,M
    ORA A
    JZ KEYDEC_4
    MOV A,C
    ORI $80
    JMP KEYDEC_13                       ; an ON KEY trap

KEYDEC_4:
    DCR B
    JMP KEYDEC_14

KEYDEC_5:
    POP PSW
    JC KEYDEC_6
    MOV E,B

KEYDEC_6:
    RRC
    PUSH PSW
    JC KEYCTL                           ; CTRL

KEYDEC_7:
    LXI H,KBGRPH
    RRC
    JC KEYDEC_9                         ; GRAPH
    LXI H,KBCODE
    RRC
    JC KEYDEC_9                         ; CODE
    RRC
    JNC KEYDEC_8                        ; not NUM
    LXI H,KBNORM
    DAD B
    PUSH D
    MOV D,A
    CALL KEYNUM
    MOV A,D
    POP D
    JZ KEYDEC_11

KEYDEC_8:
    RRC
    CC KEYCAP                           ; CAPS
    LXI H,KBNORM

KEYDEC_9:
    DAD D

KEYDEC_10:
    DAD B

KEYDEC_11:
    POP PSW
    MOV A,M
    JNC KEYDEC_12
    CPI $60
    RNC
    ANI $3F                             ; CTRL: a control code
    .byte $DA                           ; JC $C8B7: skips the next two bytes, unless it jumps

KEYDEC_12:
    ORA A
    RZ
    MOV C,A
    ANI $EF
    CPI $03
    JNZ KEYDEC_14
    LDA FNKMOD
    ANI $C0
    JNZ KEYDEC_14
    MOV A,C

KEYDEC_13:
    STA KBSPC                           ; a special key for BRKCHK
    CPI $03
    RNZ
    LXI H,KBCNT
    MVI M,$01
    INX H
    JMP KEYDEC_15

KEYDEC_14:
    LXI H,KBCNT
    MOV A,M
    CPI $20
    RZ                                  ; the queue is full
    INR M
    RLC
    INX H
    MOV E,A
    DAD D

KEYDEC_15:
    MOV M,C
    INX H
    MOV M,B
    POP PSW

;; Leaves the clock's interrupt: unmasks it and restores PSW, BC, DE and HL, which the interrupt pushed.
;;
;; Entry: INTRET_1 = with the clock's interrupt as it is, INTRET_2 = restores BC, DE and HL only
INTRET:
    MVI A,$09
    SIM

INTRET_1:
    POP PSW

INTRET_2:
    POP B
    POP D
    POP H
    EI
    RET

;; Counts the scans with no key down in KBIDLE, which KEYSCN sets to 2 on every scan with a key down: on the second
;; scan with none, and every 256 after, KBRAW and KBDEB are cleared (CLRMEM).
KEYIDL:
    LXI H,KBIDLE
    DCR M
    RNZ
    LXI H,KBRAW
    MVI B,$11
    JMP CLRMEM

;; Takes a key with CTRL: a letter from KBSHFT and an arrow key from KBCARW, and any other key from its table; the
;; character's low 6 bits are its control code, and a character of $60 or more gives none (KEYDEC_11).
KEYCTL:
    MOV A,C
    CPI $1A
    LXI H,KBSHFT
    JC KEYDEC_10
    CPI $2C
    JC KEYCTL_1
    CPI $30
    JC KEYCTL_2

KEYCTL_1:
    POP PSW
    PUSH PSW
    JMP KEYDEC_7

KEYCTL_2:
    SUI $2C
    LXI H,KBCARW
    MOV C,A
    DAD B
    JMP KEYDEC_11

;; With CAPS on, sets E to KBSHFT's offset for a letter key.
;;
;; In:    C = the key
;; Out:   E = 44 for a letter
KEYCAP:
    MOV A,C
    CPI $1A
    RNC
    MVI E,$2C
    RET

;; Looks up the key's character in KBNUM, the seven keys NUM makes digits.
;;
;; In:    HL = the key's entry in KBNORM
;; Out:   zero = set if it is there, HL = its digit, A = the character, E changed
KEYNUM:
    MOV A,M
    MVI E,$06
    LXI H,KBNUM

KEYNUM_1:
    CMP M
    INX H
    RZ
    INX H
    DCR E
    JP KEYNUM_1
    RET

;; Takes the next key from the keyboard's queue, if there is one.
;;
;; Out:   A = the character, or 0 for none, zero = set for none, carry = set for a function key
KYREAD:
    CALL INTOFF                         ; mask the clock
    LDA KBCNT
    ORA A
    JZ KYREAD_3
    LXI H,KBCNT+2
    MOV A,M
    ADI $02                             ; carry: a function key
    DCX H
    MOV A,M
    PUSH PSW
    DCX H
    DCR M
    MOV A,M
    RLC
    MOV C,A
    INX H
    LXI D,KBCNT+3

KYREAD_1:
    DCR C
    JM KYREAD_2
    LDAX D
    MOV M,A
    INX H
    INX D
    JMP KYREAD_1

KYREAD_2:
    POP PSW

KYREAD_3:
    PUSH PSW
    MVI A,$09
    SIM
    POP PSW
    RET

;; Tells whether a key waits, and whether CTRL-C was pressed (BRKCHK, which takes KBSPC: a CTRL-S is lost and an ON
;; KEY trap requested).
;;
;; Out:   zero = set for no key, carry = set for CTRL-C
KEYX:
    CALL BRKCHK
    JZ KEYX_1
    CPI $03
    JNZ KEYX_1
    ORA A
    STC
    RET

KEYX_1:
    LDA KBCNT
    ORA A
    RET

;; Takes KBSPC, the special key the keyboard saw: CTRL-C, CTRL-S, or an ON KEY trap, which it requests (TRPREQ).
;;
;; Out:   A = CTRL-C or CTRL-S, or 0, the flags set by it
BRKCHK:
    PUSH H
    LXI H,KBSPC
    MOV A,M
    MVI M,$00                           ; taken
    POP H
    ORA A
    RP                                  ; not a trap
    PUSH H
    PUSH B
    LXI H,TRPTBL+6-$180                 ; the key's trap is at TRPTBL+6 plus 3 times its number
    MOV C,A
    MVI B,$00
    DAD B
    DAD B
    DAD B
    CALL TRPREQ
    POP B
    POP H
    XRA A
    RET

;; Tells whether SHIFT and BREAK are both down, keeping port $B9's columns.
;;
;; Out:   carry = set if they are
;; Keeps: BC, DE, HL
SHFBRK:
    PUSH B
    IN $B9
    MOV C,A
    CALL KEYMOD
    PUSH PSW
    MOV A,C
    OUT $B9
    POP PSW
    POP B
    ANI $81
    RNZ
    STC
    RET

;; Reads the keyboard's modifier row, through port $BA's bit 0.
;;
;; Out:   A = the row, a bit clear for each key down, B = port $BA's bits less bit 0
KEYMOD:
    MVI A,$FF
    OUT $B9
    IN $BA
    ANI $FE
    MOV B,A
    OUT $BA
    IN $E8
    PUSH PSW
    MOV A,B
    INR A
    OUT $BA
    POP PSW
    RET

;; Sounds the buzzer at the 8155 timer's count in DE for B units of about 20 ms, for SOUND.
;;
;; Remarks: SHIFT and BREAK together stop it, leaving CTRL-C in KBSPC.
;;
;; In:    DE = the timer's count, B = the length
MUSIC:
    DI
    MOV A,E
    OUT $BC
    MOV A,D
    ORI $40
    OUT $BD
    MVI A,$C3
    OUT $B8                             ; start the timer
    IN $BA
    ANI $F8
    ORI $20
    OUT $BA

MUSIC_1:
    CALL SHFBRK                         ; SHIFT and BREAK stop it
    JNC MUSIC_2
    MVI A,$03
    STA KBSPC
    JMP MUSIC_4

MUSIC_2:
    MVI C,$64

MUSIC_3:
    PUSH B
    MVI C,$1E
    CALL DELAY
    POP B
    DCR C
    JNZ MUSIC_3
    DCR B
    JNZ MUSIC_1

MUSIC_4:
    IN $BA
    ORI $04
    OUT $BA
    CALL BAUDRS
    EI
    RET

.if MODEL = 100

;; Reads a block from the device on ports $70 to $73: four bytes at HL give the address and count, and three more
;; go to ports $70 to $72; the block comes from port $73. Nothing in the ROM calls it.
;;
;; In:    HL = the destination, the count, and the three port bytes
PIOBLK:
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    MOV E,M
    INX H
    MOV D,M
    INX H
    MOV C,M
    INX H
    MOV B,M
    INX H
    MOV A,M
    OUT $70
    DI
    INX H
    MOV A,M
    OUT $71
    INX H
    MOV A,M
    OUT $72

PIOBLK_1:
    MOV A,B
    ORA C
    JZ INTRET_1
    IN $73
    STAX D
    INX D
    DCX B
    JMP PIOBLK_1
.else

;; Checks for a string (CHKSTR) and copies its descriptor to a temporary (PUTTMP) when it is below $F5F0, for
;; PRINT USING on the Tandy 102.
USGSTR:
    CALL CHKSTR
    PUSH H
    LHLD FACLO
    LXI D,$F5F0                         ; the top of RAM
    RST 3
    XCHG
    CC PUTTMP
    POP H
    RET

;; Reads a character from the RS-232 port (RV232C) for TELCOM on the Tandy 102, with carry set for SHIFT+BREAK or
;; for a DEL on the modem (':' or above, not a baud digit, in SERSET).
;;
;; Out:   A = the character, carry = set for SHIFT+BREAK or for the modem's DEL
RCVDEL:
    CALL RV232C
    RC
    CPI $7F
    STC
    CMC
    RNZ
    MOV B,A
    LDA SERSET
    CPI $3A
    MOV A,B
    CMC
    RET

    .byte $3C, $C9                      ; INR A, RET: nothing reaches it
.endif

;; Reads the clock chip's ten digits, a nibble a byte, into the 10 bytes at HL.
;;
;; Remarks: The uPD1990AC's commands go through CLKCMD: 3 to read the time, 1 to shift; its 40 bits come in by
;; port $BB's bit 0 a bit at a time. The clock's interrupt is masked meanwhile.
;;
;; In:    HL = where they go
;; Entry: CLKWR = writes the 10 digits at HL to the clock chip, ending with command 2 to set the time
CLKRD:
    .byte $F6                           ; ORI $AF: skips the next byte

CLKWR:
    XRA A
    PUSH PSW
    CALL INTOFF
    MVI A,$03
    CNZ CLKCMD
    MVI A,$01
    CALL CLKCMD
    MVI C,$07
    CALL DELAY
    MVI B,$0A

CLKWR_1:
    MVI C,$04
    MOV D,M

CLKWR_2:
    POP PSW
    PUSH PSW
    JZ CLKWR_3
    IN $BB                              ; a bit in
    RAR
    MOV A,D
    RAR
    MOV D,A
    XRA A
    JMP CLKWR_4

CLKWR_3:
    MOV A,D
    RRC
    MOV D,A
    MVI A,$10
    RAR
    RAR
    RAR
    RAR
    OUT $B9

CLKWR_4:
    ORI $09
    OUT $B9
    ANI $F7
    OUT $B9                             ; the shift clock
    DCR C
    JNZ CLKWR_2
    MOV A,D
    RRC
    RRC
    RRC
    RRC
    ANI $0F
    MOV M,A
    INX H
    DCR B
    JNZ CLKWR_1
    POP PSW
    MVI A,$02
    CZ CLKCMD
    XRA A
    CALL CLKCMD
    JMP INTON

;; Gives the clock chip the command in A, by port $B9 and a strobe on port $E8's bit 2.
;;
;; In:    A = the command
CLKCMD:
    OUT $B9
    LDA PORTE8
    ORI $04
    OUT $E8
    ANI $FB
    OUT $E8
    RET

;; Blinks the cursor every 125 ticks, half a second (BLKCNT), then scans the keyboard (KEYSCN).
;;
;; Remarks: CSRSTA's bit 0 is whether the cursor's cell is inverted and bit 7 whether the cursor is hidden; a hidden
;; cursor left inverted is put back once.
;; Entry: CSRBLK_1 = flips the cursor's bit and its cell
CSRBLK:
    CALL INTOFF
    LXI H,KEYSCN
    PUSH H
    LXI H,BLKCNT
    DCR M                               ; every 125 ticks
    RNZ
    MVI M,$7D
    DCX H
    MOV A,M
    ORA A
    JP CSRBLK_1
    RPO

CSRBLK_1:
    XRI $01
    MOV M,A

;; Inverts the cell at CELCOL, CELROW on the LCD, through CELBUF.
;;
;; Keeps: HL
CSRINV:
    PUSH H
    LXI H,CELBUF
    MVI D,$00
    CALL LCDCEL
    MVI B,$06
    DCX H

CSRINV_1:
    MOV A,M
    CMA
    MOV M,A
    DCX H
    DCR B
    JNZ CSRINV_1
    INX H
    MVI D,$01
    CALL LCDCEL
    POP H
    RET

;; Hides the cursor, putting its cell back if it is inverted.
;;
;; Keeps: A, BC, DE, HL
HIDCSR:
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    CALL INTOFF
    LXI H,CSRSTA
    MOV A,M
    RRC
    CC CSRINV                           ; shown: put the cell back
    MVI M,$80
    JMP INTRET

;; Shows the cursor, to blink at the next tick.
;;
;; Keeps: A, BC, DE, HL
SHWCSR:
    PUSH PSW
    PUSH H
    CALL INTOFF
    LXI H,CSRSTA
    MOV A,M
    ANI $7F
    MOV M,A
    INX H
    MVI M,$01
    MVI A,$09
    SIM
    POP H
    POP PSW
    RET

;; Draws the character in C on the LCD at column D, row E, with the clock's interrupt masked.
;;
;; Remarks: The glyph is 5 columns at FONT+1 for $20 to $7F, with a sixth left blank, or 6 at FONT+1+$60*5 for $80
;; up. SP is kept in DRWSP meanwhile, so that a power-on can come back to DRWCHR_4 (Startup.asm); DRWSP+1 is
;; cleared when the drawing is done.
;;
;; In:    C = the character, D = the column, E = the row, both from 1
;; Entry: DRWCHR_4 = ends a drawing, INTON = unmasks the clock's interrupt
DRWCHR:
    CALL INTOFF
    LXI H,$0000
    DAD SP
    SHLD DRWSP                          ; SP
    DCR D
    DCR E
    XCHG
    SHLD CELROW
    MOV A,C
    LXI D,FONT
    SUI $20
    JZ DRWCHR_1
    INX D
    CPI $60
    JC DRWCHR_1
    LXI D,FONT+1+$60*5-$60*6

DRWCHR_1:
    PUSH PSW
    MOV L,A
    MVI H,$00
    MOV B,H
    MOV C,L
    DAD H
    DAD H
    DAD B
    POP PSW
    PUSH PSW
    JC DRWCHR_2
    DAD B

DRWCHR_2:
    DAD D
    POP PSW
    JNC DRWCHR_3
    LXI D,CELBUF
    PUSH D
    MVI B,$05
    CALL CPYMEM                         ; the 5 columns to CELBUF
    XRA A
    STAX D
    POP H

DRWCHR_3:
    MVI D,$01
    CALL LCDCEL                         ; draw it

DRWCHR_4:
    XRA A
    STA DRWSP+1
    CALL LCDSTP

INTON:
    MVI A,$09
    SIM
    RET

;; Sets the cell CELCOL, CELROW to column D, row E, for the cursor, without drawing.
;;
;; In:    D = the column, E = the row, both from 1
SETCEL:
    CALL INTOFF
    DCR D
    DCR E
    XCHG
    SHLD CELROW
    JMP INTON
