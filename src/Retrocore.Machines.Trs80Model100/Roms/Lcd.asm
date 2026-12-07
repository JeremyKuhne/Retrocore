;; MODEL 100 ROM: THE SCREEN'S CONTROLS, ESCAPE SEQUENCES AND FUNCTION-KEY LINE
;;
;; Runs at $4222-$4643. Model100.asm describes the ROM as a whole and how it is named.

;; Prints a carriage return and a line feed.
CRLF:
    MVI A,$0D
    RST 4
    MVI A,$0A
    RST 4
    RET

;; BEEP: prints BEL, which sounds the buzzer (BELL).
ST_BEEP:
    MVI A,$07
    RST 4
    RET

;; Prints VT, which homes the cursor.
HOME:
    MVI A,$0B
    RST 4
    RET

;; Prints FF, which clears the screen.
CLS:
    MVI A,$0C
    RST 4
    RET

;; Prints ESC T, which protects the bottom line, the system line: ESC Y and line feeds keep the cursor off it and
;; scrolling leaves it (SYSON).
SETSYS:
    MVI A,$54
    JMP ESCA

;; Prints ESC U, which lets the bottom line be written and scrolled with the rest (SYSOFF).
RSTSYS:
    MVI A,$55
    JMP ESCA

;; Prints ESC V, which stops a line feed on the last line from scrolling the screen (LCKON).
LOCK:
    MVI A,$56
    JMP ESCA

;; Prints ESC W, which lets a line feed on the last line scroll the screen again (LCKOFF).
UNLOCK:
    MVI A,$57
    JMP ESCA

;; Prints ESC P, which shows the cursor (DSPCON).
CURSON:
    MVI A,$50
    JMP ESCA

;; Prints ESC Q, which hides the cursor (DSPCOF).
CUROFF:
    MVI A,$51
    JMP ESCA

;; Prints ESC M, which deletes the cursor's line (DSPDLN).
DELLIN:
    MVI A,$4D
    JMP ESCA

;; Prints ESC L, which inserts a blank line at the cursor (DSPILN).
INSLIN:
    MVI A,$4C
    JMP ESCA

;; Prints ESC K, which erases to the end of the cursor's line (DSPEOL).
ERAEOL:
    MVI A,$4B
    JMP ESCA

;; Prints ESC X, which restores an escape sequence that another ESC interrupted (ESCRES).
ESCRSM:
    MVI A,$58
    JMP ESCA

;; Turns reverse video on (ENTREV) if the byte at HL is nonzero.
;;
;; In:    A = 0, HL = the flag
;; Entry: ENTREV = prints ESC p, which turns reverse video on (RVSON), EXTREV = prints ESC q, which turns it off
;;   (RVSOFF), ESCA = prints ESC and the character in A
REVIF:
    ORA M
    RZ

ENTREV:
    MVI A,$70
    JMP ESCA

EXTREV:
    MVI A,$71

ESCA:
    PUSH PSW
    MVI A,$1B
    RST 4
    POP PSW
    RST 4
    RET

;; Moves the cursor to the start of the bottom line, the system line (SCRLIN).
;;
;; Remarks: The system line must be open to the cursor (RSTSYS) first: while it is protected, ESC Y stops the
;; cursor on the line above.
;;
;; Entry: POSIT = moves the cursor to column H, row L, by ESC Y
BOTLIN:
    LHLD SCRLIN
    MVI H,$01

POSIT:
    MVI A,$59
    CALL ESCA
    MOV A,L
    ADI $1F
    RST 4
    MOV A,H
    ADI $1F
    RST 4
    RET

;; Erases the function keys' line, if it is shown, putting the cursor back.
;;
;; Remarks: The system line is left unprotected (RSTSYS), so the screen can use it.
;;
;; Out:   A = 0
ERAFNK:
    LDA SYSLIN
    ANA A
    RZ
    CALL RSTSYS
    LHLD CSRY
    PUSH H
    CALL BOTLIN
    CALL ERAEOL
    POP H
    CALL POSIT
    CALL ESCRSM
    XRA A
    RET

;; Sets the function keys' texts from the table at HL (STFNK) and shows their line.
;;
;; Remarks: With the cursor on the bottom line, the screen first scrolls up a line, the top line going to TELCOM's
;; previous screen (PRVSCR) when kept, and the cursor with it. Each key's label is the first 4 characters of its 16 at
;; $F789, or 9 on a wider screen; the second key's is reversed while D_FAC3-1 is nonzero, the third's while D_FAC3 is.
;;
;; Entry: DSPFNK = shows the function keys' line
STDSPF:
    CALL STFNK

DSPFNK:
    LHLD CSRY
    LDA SCRLIN
    CMP L
    JNZ DSPFNK_1
    PUSH H
    CALL PRVSCR
    MVI L,$01
    CALL POSIT
    CALL DELLIN
    POP H
    DCR L

DSPFNK_1:
    PUSH H
    CALL RSTSYS
    CALL BOTLIN
    LXI H,$F789
    MVI E,$08
    LDA REVFLG
    PUSH PSW
    CALL EXTREV

DSPFNK_2:
    LDA LINLEN
    CPI $28
    LXI B,$040C
    JZ DSPFNK_3
    LXI B,$0907

DSPFNK_3:
    PUSH H
    LXI H,D_FAC3
    MOV A,E
    SUI $06
    JZ DSPFNK_4
    DCR A
    DCX H

DSPFNK_4:
    CZ REVIF
    POP H
    CALL KEYTXT
    DAD B
    CALL EXTREV
    DCR E
    CNZ OUTSPC
    JNZ DSPFNK_2
    CALL ERAEOL
    CALL SETSYS
    POP PSW
    ANA A
    CNZ ENTREV
    POP H
    CALL POSIT
    CALL ESCRSM
    XRA A
    RET

;; Shows the character in A on the screen, keeping every register, through RST 7's hook $08.
;;
;; Remarks: The character goes to the screen SCRNUM selects: the LCD, through SCRCHR with the cursor hidden while
;; it changes, LCDCSR keeping the LCD's cursor after it; or, for any other, RST 7's hook $3C, and if the hook
;; returns, on into SCRCHR, with the cursor as it is.
;;
;; In:    A = the character
;; Entry: DSP_1 = for the LCD device, without saving the registers or the hook $08, DSP_3 = sets the cursor's cell
;;   and shows the cursor again, if it is on
DSP:
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    RST 7                               ; the hook $08
    .byte $08                           ; the hook's offset in the table at $FADA
    CALL DSP_1
    JMP POPALL                          ; restore the registers and return

DSP_1:
    MOV C,A
    XRA A
    STA D_FAC7
    LDA SCRNUM
    ANA A
    JNZ DSP_4                           ; another screen
    CALL DSP_2
    LHLD CSRY
    SHLD LCDCSR                         ; the LCD's cursor
    RET

DSP_2:
    CALL HIDCSR
    CALL SCRCHR

DSP_3:
    LHLD CSRY
    XCHG
    CALL SETCEL
    LDA CSRFLG
    ANA A
    RZ
    JMP SHWCSR

DSP_4:
    RST 7
    .byte $3C                           ; the hook's offset in the table at $FADA

;; Writes the character in C at the cursor, or carries out a control code or an escape sequence.
;;
;; Remarks: In an escape sequence (ESCSTA) the character goes to DSPESC. TAB and DEL have their own routines and the
;; other control codes go through LCDCTL (DSPCTL). A printable character is put at the cursor (DSPPUT) and the
;; cursor moved right; at the end of the line it goes to the next line's start (DSPLF).
;;
;; In:    C = the character
SCRCHR:
    LXI H,ESCSTA
    MOV A,M
    ANA A
    JNZ DSPESC                          ; in an escape sequence
    MOV A,C
    LHLD CSRY
    CPI $09
    JZ DSPTAB
    CPI $7F
    JZ DSPDEL
    CPI $20
    JC DSPCTL
    CALL DSPPUT                         ; a printable character
    CALL DSPRHT
    RNZ                                 ; not at the end of the line
    MVI H,$01
    JMP DSPLF                           ; the next line

;; Carries out the control code in A through LCDCTL, ignoring codes it does not list.
;;
;; Remarks: Each routine is entered with HL = the cursor, CSRY and CSRX.
;;
;; In:    A = the code
DSPCTL:
    LXI H,LCDCTL-2
    MVI C,$08

;; Searches a table of code and routine entries for A and jumps to the routine, with HL = the cursor. DSPESC,
;; INLIN's keys and TEXT's use it too.
;;
;; In:    A = the code, HL = the table's address less 2, C = the number of entries
;; Out:   C = $FF when A is not in the table, and the routine is not called
TBLJMP:
    INX H
    INX H
    DCR C
    RM                                  ; not in the table
    CMP M
    INX H
    JNZ TBLJMP
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    PUSH H                              ; the routine, when this returns
    LHLD CSRY
    RET

LCDCTL:
    DISPATCH $07, BELL
    DISPATCH $08, DSPBS
    DISPATCH $09, DSPTAB
    DISPATCH $0A, DSPLF
    DISPATCH $0B, DSPHOM
    DISPATCH $0C, DSPCLS
    DISPATCH $0D, DSPCRH
    DISPATCH $1B, ESCST

;; Returns from its caller if the byte at $FAC7 is nonzero, leaving the screen as it is.
;;
;; Remarks: DSP_1 clears the byte; nothing else in the ROM sets it. TELCOM calls this too, before PRVSHW.
DRWCHK:
    LDA D_FAC7
    ANA A
    RZ
    POP PSW
    RET

;; Gives the last line the screen scrolls: 8, or 7 when the system line is protected (SYSLIN).
;;
;; Out:   A = the line
LSTLIN:
    LDA SYSLIN
    ADI $08
    RET

;; ESC Y: the next two characters are the cursor's row and column, each plus $1F.
;;
;; Entry: ESCST = starts an escape sequence, the next character naming it, ESCEND = ends it, for an ordinary
;;   character next
ESCY:
    MVI A,$02
    .byte $01                           ; LXI B,$AF3E: skips the next two bytes

ESCST:
    .byte $3E                           ; MVI A,$AF: skips the next byte

ESCEND:
    XRA A
    STA ESCSTA
    RET

ESCTAB:
    DISPATCH 'j', DSPCLS
    DISPATCH 'E', DSPCLS
    DISPATCH 'K', DSPEOL
    DISPATCH 'J', DSPEOF
    DISPATCH 'l', DSPERL
    DISPATCH 'L', DSPILN
    DISPATCH 'M', DSPDLN
    DISPATCH 'Y', ESCY
    DISPATCH 'A', DSPUP
    DISPATCH 'B', DSPDWN
    DISPATCH 'C', DSPRHT
    DISPATCH 'D', DSPLFT
    DISPATCH 'H', DSPHOM
    DISPATCH 'p', RVSON
    DISPATCH 'q', RVSOFF
    DISPATCH 'P', DSPCON
    DISPATCH 'Q', DSPCOF
    DISPATCH 'T', SYSON
    DISPATCH 'U', SYSOFF
    DISPATCH 'V', LCKON
    DISPATCH 'W', LCKOFF
    DISPATCH 'X', ESCRES

;; Takes the character in C as part of an escape sequence: its code, or ESC Y's row or column.
;;
;; Remarks: An ESC inside a sequence keeps the sequence's state in ESCSTA+1 and starts a new one, which ESC X can
;; take back (ESCRES). ESC Y's row is kept within the lines, the system line counting only while it is open, and its
;; column within LINLEN.
;;
;; In:    C = the character, HL = ESCSTA
DSPESC:
    MOV A,C
    CPI $1B
    MOV A,M
    JZ ESCNST                           ; another ESC
    ANA A
    JP DSPESC_1                         ; ESC Y's coordinates
    CALL ESCEND
    MOV A,C
    LXI H,ESCTAB-2
    MVI C,$16
    JMP TBLJMP

DSPESC_1:
    DCR A
    STA ESCSTA
    LDA LINLEN
    LXI D,CSRX
    JZ DSPESC_2                         ; the second: the column
    LDA SCRLIN
    LXI H,SYSLIN
    ADD M
    DCX D

DSPESC_2:
    MOV B,A
    MOV A,C
    SUI $20
    CMP B
    INR A
    STAX D                              ; within the screen
    RC
    MOV A,B
    STAX D
    RET

;; ESC p: turns reverse video on, for the characters that follow (REVFLG).
;;
;; Entry: RVSOFF = ESC q: turns it off
RVSON:
    .byte $F6                           ; ORI $AF: skips the next byte

RVSOFF:
    XRA A
    STA REVFLG
    RET

;; ESC U: opens the system line to the screen's writing and scrolling (SYSLIN).
;;
;; Entry: SYSON = ESC T: protects it
SYSOFF:
    XRA A
    .byte $C2                           ; JNZ $FF3E: skips the next two bytes, unless it jumps

SYSON:
    MVI A,$FF
    STA SYSLIN
    RET

;; ESC V: stops a line feed on the last line from scrolling the screen (SCRLCK).
;;
;; Entry: LCKOFF = ESC W: lets it scroll again
LCKON:
    .byte $F6                           ; ORI $AF: skips the next byte

LCKOFF:
    XRA A
    STA SCRLCK
    RET

;; Keeps the escape sequence's state in A at ESCSTA+1 and starts a new sequence, for an ESC inside one (DSPESC).
;;
;; In:    A = the state, HL = ESCSTA
ESCNST:
    INX H
    MOV M,A
    JMP ESCST

;; ESC X: takes back the escape sequence's state that a nested ESC kept (ESCNST), clearing the copy.
ESCRES:
    LXI H,ESCSTA+1
    MOV A,M
    MVI M,$00
    DCX H
    MOV M,A
    RET

;; ESC C: moves the cursor right one column, unless it is at the end of the line.
;;
;; In:    HL = the cursor
;; Out:   zero = set if it is at the end
DSPRHT:
    LDA LINLEN
    CMP H
    RZ
    INR H
    JMP CSRSET

;; ESC D: moves the cursor left one column, unless it is at the start of the line.
;;
;; In:    HL = the cursor
;; Out:   zero = set if it is at the start
DSPLFT:
    DCR H
    RZ
    JMP CSRSET

;; BS: moves the cursor left, to the end of the line above from the start of a line, and stops at the top left.
;;
;; In:    HL = the cursor
DSPBS:
    CALL DSPLFT
    RNZ
    LDA LINLEN
    MOV H,A

;; ESC A: moves the cursor up a line, unless it is on the top one.
;;
;; In:    HL = the cursor
DSPUP:
    DCR L
    RZ
    JMP CSRSET

;; ESC B: moves the cursor down a line, unless it is on the last line the screen scrolls.
;;
;; Remarks: A cursor on the protected system line moves up to the line above it instead.
;;
;; In:    HL = the cursor
;; Out:   zero = set if it is on the last line, or was moved up off the system line
DSPDWN:
    CALL L_63CD
    CMP L
    RZ
    JC DSPDWN_1
    INR L

;; Sets the cursor, CSRY and CSRX, from HL.
;;
;; In:    H = the column, L = the row
;; Keeps: A, BC, DE, HL
CSRSET:
    SHLD CSRY
    RET

DSPDWN_1:
    DCR L
    XRA A
    JMP CSRSET

;; TAB: writes spaces until the cursor's column is a multiple of 8 plus 1, or the cursor can't move.
DSPTAB:
    LDA CSRX
    PUSH PSW
    MVI A,$20
    RST 4
    POP B
    LDA CSRX
    CMP B
    RZ                                  ; the cursor can't move
    DCR A
    ANI $07
    JNZ DSPTAB
    RET

;; LF: moves the cursor down a line, scrolling the screen up on the last line unless it is locked (SCRLCK).
;;
;; Remarks: Scrolling deletes the top line (DSPDLN_1) and, when TELCOM keeps the previous screen, takes the top line
;; into that copy (PRVSCR). An LF on the protected system line moves the cursor up off it and scrolls too.
;;
;; In:    HL = the cursor
DSPLF:
    CALL DSPDWN
    RNZ                                 ; not the last line
    LDA SCRLCK
    ANA A
    RNZ                                 ; locked: no scrolling
    CALL CSRSET
    CALL PRVSCR
    MVI L,$01
    JMP DSPDLN_1

;; VT and ESC H: moves the cursor to the top left.
;;
;; Entry: DSPCRH = CR: moves it to the start of its line
DSPHOM:
    MVI L,$01

DSPCRH:
    MVI H,$01
    JMP CSRSET

;; ESC P: shows the cursor (CSRFLG, SHWCSR).
DSPCON:
    MVI A,$01
    STA CSRFLG
    CALL DRWCHK
    JMP SHWCSR

;; ESC Q: hides the cursor (CSRFLG, HIDCSR).
DSPCOF:
    XRA A
    STA CSRFLG
    CALL DRWCHK
    JMP HIDCSR

;; ESC M: deletes the cursor's line, moving the lines below it up and blanking the last.
;;
;; Remarks: The cursor goes to the start of its line.
;;
;; In:    HL = the cursor
;; Entry: DSPDLN_1 = deletes line L, for DSPLF
DSPDLN:
    CALL DSPCRH

DSPDLN_1:
    CALL DRWCHK
    CALL LSTLIN
    SUB L
    RC
    JZ DSPERL

DSPDLN_2:
    PUSH PSW
    MVI H,$28

DSPDLN_3:
    INR L
    CALL GETCEL
    DCR L
    CALL PUTCEL
    DCR H
    JNZ DSPDLN_3
    INR L
    POP PSW
    DCR A
    JNZ DSPDLN_2
    JMP DSPERL

;; ESC L: inserts a blank line at the cursor's, moving the lines below it down; the last is lost.
;;
;; Remarks: The cursor goes to the start of its line.
;;
;; In:    HL = the cursor
DSPILN:
    CALL DSPCRH
    CALL DRWCHK
    CALL LSTLIN
    MOV H,A
    SUB L
    RC
    JZ DSPERL
    MOV L,H

DSPILN_1:
    PUSH PSW
    MVI H,$28

DSPILN_2:
    DCR L
    CALL GETCEL
    INR L
    CALL PUTCEL
    DCR H
    JNZ DSPILN_2
    DCR L
    POP PSW
    DCR A
    JNZ DSPILN_1
    JMP DSPERL

;; Reads the character at column H, row L, and whether it is reversed.
;;
;; In:    H = the column, L = the row
;; Out:   C = the character, A = nonzero if it is reversed
;; Keeps: HL
GETCEL:
    PUSH H
    PUSH H
    CALL CELADR
    MOV C,M
    POP H
    CALL REVBIT
    ANA M
    POP H
    RET

;; DEL: backspaces and blanks the character there, in normal video, leaving the cursor on it.
DSPDEL:
    LDA REVFLG
    PUSH PSW
    CALL EXTREV
    MVI A,$08
    RST 4
    MVI A,$20
    RST 4
    MVI A,$08
    RST 4
    POP PSW
    ANA A
    RZ
    JMP ENTREV

;; ESC l: erases the cursor's line, from its start.
;;
;; In:    L = the row
DSPERL:
    MVI H,$01

;; ESC K: erases from the cursor to the end of its line.
;;
;; In:    HL = the cursor
DSPEOL:
    CALL DRWCHK

DSPEOL_1:
    MVI C,$20
    XRA A
    CALL PUTCEL
    INR H
    MOV A,H
    CPI $29
    JC DSPEOL_1
    RET

;; FF, ESC E and ESC j: clears the screen to its last scrolling line and homes the cursor, clearing TELCOM's
;; previous screen too (PRVCLR); a protected system line stays.
DSPCLS:
    CALL DSPHOM
    CALL PRVCLR

;; ESC J: erases from the cursor to the end of the screen's last scrolling line.
;;
;; In:    HL = the cursor
DSPEOF:
    CALL DRWCHK

DSPEOF_1:
    CALL DSPEOL
    CALL LSTLIN
    CMP L
    RC
    RZ
    MVI H,$01
    INR L
    JMP DSPEOF_1

;; Puts the character in C at the cursor, reversed if REVFLG says so.
;;
;; In:    C = the character, HL = the cursor
DSPPUT:
    CALL DRWCHK
    LDA REVFLG

;; Puts a character at column H, row L: in the screen's memory, in the reverse bitmap, and on the LCD.
;;
;; In:    C = the character, A = nonzero to reverse it, H = the column, L = the row
;; Keeps: HL
PUTCEL:
    PUSH H
    PUSH PSW
    PUSH H
    PUSH H
    CALL REVSET
    POP H
    CALL CELADR
    MOV M,C
    POP D
    CALL DRWCHR                         ; on the LCD
    POP PSW
    ANA A
    POP H
    RZ
    DI
    MVI A,$0D
    SIM
    EI
    CALL CSRINV                         ; reversed: invert the cell
    MVI A,$09
    SIM
    RET

;; Gives the address in the screen's memory (BEGLCD) of column H, row L.
;;
;; In:    H = the column, L = the row, both from 1
;; Out:   HL = the address
CELADR:
    MOV A,L
    ADD A
    ADD A
    ADD L
    ADD A
    ADD A
    ADD A
    MOV E,A
    SBB A
    CMA
    MOV D,A
    MOV L,H
    MVI H,$00
    DAD D
    LXI D,BEGLCD+$100-$29
    DAD D                               ; BEGLCD - 41 + 40 * L + H
    RET

;; Sets or clears the reverse bit of column H, row L.
;;
;; In:    A = nonzero to set it, H = the column, L = the row
REVSET:
    MOV B,A
    CALL REVBIT
    INR B
    DCR B
    JZ REVSET_1
    ORA M
    MOV M,A
    RET

REVSET_1:
    CMA
    ANA M
    MOV M,A
    RET

;; Finds the reverse bit of column H, row L: five bytes a row from REVMAP, the first column in the top bit.
;;
;; In:    H = the column, L = the row
;; Out:   HL = the byte, A = the bit's mask
REVBIT:
    MOV A,L
    ADD A
    ADD A
    ADD L
    MOV L,A
    MOV A,H
    DCR A
    PUSH PSW
    RRC
    RRC
    RRC
    ANI $1F
    ADD L
    MOV L,A
    MVI H,$00
    LXI D,REVMAP-5
    DAD D
    POP PSW
    ANI $07
    MOV D,A
    XRA A
    STC

REVBIT_1:
    RAR
    DCR D
    JP REVBIT_1
    RET

;; Flips the reverse bit of column H, row L.
;;
;; In:    H = the column, L = the row
;; Keeps: HL
REVFLP:
    PUSH H
    CALL REVBIT
    XRA M
    MOV M,A
    POP H
    RET

;; Fills TELCOM's copy of the previous screen at PRVBUF with spaces, when $F650's bit 6 says it is kept.
;;
;; Keeps: HL
PRVCLR:
    CALL DRWCHK
    LDA D_F650
    ADD A
    RP
    PUSH H
    LXI H,PRVBUF
    LXI B,$0140

PRVCLR_1:
    MVI M,$20
    INX H
    DCX B
    MOV A,B
    ORA C
    JNZ PRVCLR_1
    POP H
    RET

;; Scrolls TELCOM's copy of the previous screen up a line, the screen's top line coming in at its bottom: PRVBUF's
;; 320 bytes end at BEGLCD, so the copy runs on into the screen. Only when $F650's bit 6 says it is kept.
PRVSCR:
    CALL DRWCHK
    LDA D_F650
    ADD A
    RP
    LXI D,PRVBUF
    LXI H,PRVBUF+40
    LXI B,$0140
    JMP L_6BDB

;; Draws the whole screen again from its memory, the cursor hidden meanwhile.
REDRAW:
    CALL HIDCSR
    MVI L,$01

REDRAW_1:
    MVI H,$01

REDRAW_2:
    CALL GETCEL
    CALL PUTCEL
    INR H
    MOV A,H
    CPI $29
    JNZ REDRAW_2
    INR L
    MOV A,L
    CPI $09
    JNZ REDRAW_1
    JMP DSP_3

;; Draws TELCOM's copy of the previous screen, PRVBUF, on the LCD.
PRVSHW:
    LXI H,PRVBUF
    MVI E,$01

PRVSHW_1:
    MVI D,$01

PRVSHW_2:
    PUSH H
    PUSH D
    MOV C,M
    CALL DRWCHR
    POP D
    POP H
    INX H
    INR D
    MOV A,D
    CPI $29
    JNZ PRVSHW_2
    INR E
    MOV A,E
    CPI $09
    JNZ PRVSHW_1
    RET

;; Prints "? " and reads a line (INLIN, which follows).
QINLIN:
    MVI A,$3F
    RST 4
    MVI A,$20
    RST 4
