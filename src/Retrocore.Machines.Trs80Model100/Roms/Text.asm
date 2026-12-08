;; MODEL 100 ROM: TEXT
;;
;; Runs at $5DEE-$6B60. Model100.asm describes the ROM as a whole and how it is named.

;; TEXT: asks File to edit, with no function keys but F8, which returns to the menu, then edits that DO file
;; (NAMTXT, TXTFIL); an empty answer goes to MENU.
;;
;; Entry: TXTPMT = the error trap (ERRVEC): beeps unless zero is set, and asks again
TEXT:
    LXI H,TXTPMT
    SHLD ERRVEC
    LXI H,TXTPFK
    CALL STFNK
    XRA A

TXTPMT:
    CNZ ST_BEEP
    CALL DIRRST
    LXI H,TXTMSG
    CALL STROUT
    CALL QINLIN
    RST 2
    ANA A
    JZ MENU
    CALL NAMTXT
    JMP TXTFIL

;; TEXT's prompt.
TXTMSG:
    .byte "File to edit", $00

;; The function keys while TEXT asks for a file: none but F8, which types ^C.
TXTPFK:
    .byte $80, $80, $80, $80, $80, $80, $80, $83

;; TEXT's function keys: Find (^N), Load (^V), Save (^G), Copy (^O), Cut (^U), Sel (^L) and Menu (ESC ESC).
TXTFNK:
    .byte "Find", $8E, "Load", $96, "Save", $87, $80
    .byte "Copy", $8F, "Cut ", $95, "Sel ", $8C, "Menu", $1B
    .byte $9B

;; What SHIFT+PRINT types in TEXT (SPRTXT): ^Y, which prints the text (TXTPRT).
TXTSPR:
    .byte $19, $00

;; EDIT [range]: lists the program, or the range, into EDIT's own DO file (PRGFIL, ST_LIST), which LIST's end
;; hands to EDTTXT, so that TEXT edits it.
;;
;; Remarks: EDTFLG = 1 with no range, $FF with one. While it is set, a DO file made for output takes EDIT's directory
;; entry, $F9AF (FREDIR, through MAKTXT), and RAM:'s open for input reads that entry whatever the name (RAMOPN).
;; FILNAM's third byte is zeroed and its extension blanked first.
;; In:    HL = the text after EDIT, zero = set at the end of the statement
;; Errors: as PRGFIL's and LIST's, through EDTERR
ST_EDIT:
    PUSH H
    PUSH PSW
    MVI A,$01
    JZ ST_EDIT_1
    MVI A,$FF

ST_EDIT_1:
    STA EDTFLG
    XRA A
    STA FILNAM+2
    LXI H,$2020                         ; two spaces
    SHLD FILNAM+6
    LXI H,EDTERR_1
    SHLD ERRVEC
    LXI D,$F802                         ; RAM:'s code and output
    LXI H,NULNAM
    CALL PRGFIL
    LXI H,EDTERR
    SHLD ERRVEC
    POP PSW
    POP H
    PUSH H
    JMP ST_LIST

;; After EDIT's listing: closes the file (PRGFIN), deletes the lines listed (DELLST), keeps SYSLIN in EDTSYS, and
;; edits the text from its start (TXTPOS = 0).
;;
;; Entry: EDTRUN = relinks the files (LNKFIL), resets ON ... GOSUB's traps (TRPINI) and edits the text at EDTADR
;;   without word wrap, returning to EDTLOD; an empty text ends EDIT (EDTEND_1)
EDTTXT:
    CALL PRGFIN
    CALL DELLST
    LDA SYSLIN
    STA EDTSYS
    LXI H,$0000
    SHLD TXTPOS

EDTRUN:
    CALL LNKFIL
    CALL TRPINI
    LHLD EDTADR
    MOV A,M
    CPI $1A
    JZ EDTEND_1
    PUSH H
    XRA A
    LXI H,EDTLOD
    JMP TXTEDT

;; Leaving EDIT's TEXT: loads the edited text back as program lines (LODFIL) from EDIT's RAM: file, with
;; EDTBAD as the error trap; the load's end goes to EDTEND (INLFIL).
EDTLOD:
    XRA A
    LXI H,EDTBAD
    SHLD ERRVEC
    LXI H,NULNAM
    MVI D,$F8                           ; RAM:'s code
    JMP LODFIL

;; Ends EDIT: clears the screen (CLS), clears EDTFLG and ERRVEC, deletes EDIT's file (KILEDT), resets the stack
;; (STKINI), restores SYSLIN from EDTSYS and goes back to BASIC (BASRET).
;;
;; Entry: EDTEND_1 = without clearing the screen
EDTEND:
    CALL CLS

EDTEND_1:
    XRA A
    STA EDTFLG
    MOV L,A
    MOV H,A
    SHLD ERRVEC
    CALL KILEDT
    CALL STKINI
    LDA EDTSYS
    STA SYSLIN
    JMP BASRET

;; An error while EDIT lists: deletes EDIT's file (KILEDT), then reports it.
;;
;; In:    E = the error's code
;; Entry: EDTERR_1 = an error while opening the file: clears EDTFLG and ERRVEC, closes it (PRGFIN) and reports the
;;   error (ERROR)
EDTERR:
    PUSH D
    CALL KILEDT
    POP D

EDTERR_1:
    PUSH D
    XRA A
    STA EDTFLG
    MOV L,A
    MOV H,A
    SHLD ERRVEC
    CALL PRGFIN
    POP D
    JMP ERROR

;; An error while loading EDIT's text back: puts the cursor where the load stopped, from file 0's control block (the
;; three bytes before FILBF0: the offset of the next 256-byte block, less 256, plus the count read, less one), or at
;; the start, shows Memory full for error 7 or Text ill-formed for any other, waits for the space bar (PRSSPC), and
;; edits the text again (EDTRUN).
;;
;; In:    E = the error's code
EDTBAD:
    MOV A,E
    PUSH PSW
    LHLD FILBF0
    DCX H
    MOV B,M
    DCR B
    DCX H
    MOV C,M
    DCX H
    MOV L,M
    XRA A
    MOV H,A
    DAD B
    LXI B,$FFFF
    DAD B
    JC EDTBAD_1
    MOV L,A
    MOV H,A

EDTBAD_1:
    SHLD TXTPOS
    CALL PRGFIN
    POP PSW
    CPI $07
    LXI H,FULMSG
    JZ EDTBAD_2
    LXI H,ILLMSG

EDTBAD_2:
    CALL CLS
    CALL STROUT
    LXI H,TXTWRD
    CALL PRSSPC
    JMP EDTRUN

;; Prints Press space bar for and the text at HL, then waits for a space.
;;
;; In:    HL = the text
PRSSPC:
    PUSH H
    LXI H,SPCMSG
    CALL STROUT
    POP H
    CALL STROUT

PRSSPC_1:
    CALL CHGET
    CPI $20
    JNZ PRSSPC_1
    RET

;; EDIT's message for text that will not load as a program; it runs into NULNAM's zero.
ILLMSG:
    .byte "Text ill-formed", $07

;; An empty text: EDIT's file name, and the default of a prompt (PMTNUL).
NULNAM:
    .byte $00

;; The start of PRSSPC's message.
SPCMSG:
    .byte Ascii::CR, Ascii::LF, "Press space ba"
    .byte "r for ", $00

;; The word PRSSPC prints after EDIT's message.
TXTWRD:
    .byte "TEXT", $00

;; Edits a DO file from the menu or TEXT's prompt: from its start, with word wrap, returning to MENU.
;;
;; In:    HL = the file's text
;; Entry: TXTEDT = the editor, which takes FMTWRP from A, TXTRET from HL, the text's address from the stack and
;;   the cursor's offset in it from TXTPOS: sets the function keys (F8 reads Exit under EDIT), the line format and
;;   D_F650 (so that PASTE comes to TEXT), opens the gap after the text (OPNGAP), shows the text with the cursor's
;;   line at the bottom (SHWAT, CSRPOS) and goes on to TXTLP
TXTFIL:
    PUSH H
    LXI H,$0000
    SHLD TXTPOS
    MVI A,$01
    LXI H,MENU

TXTEDT:
    STA FMTWRP
    SHLD TXTRET
    CALL EXTREV
    CALL ERAFNK
    CALL LOCK
    CALL CUROFF
    CALL KEYFLS
    LXI H,TXTFNK
    CALL STFNK
    LDA EDTFLG
    ANA A
    JZ TXTEDT_1
    LXI H,('x'<<8)|'E'                  ; F8's label becomes Exit
    SHLD FNKTXT+7*16
    LXI H,('t'<<8)|'i'
    SHLD FNKTXT+7*16+2

TXTEDT_1:
    LXI H,TXTSPR
    SHLD SPRTXT
    LDA LINLEN
    STA FMTWID
    MVI A,$80
    STA D_F650
    XRA A
    MOV L,A
    MOV H,A
    STA KEYLST
    STA FMTPRT
    STA MSGFLG
    STA FNDSTR
    SHLD SELBEG
    POP H
    SHLD TXTBEG
    PUSH H
    CALL FNDEND
    CALL OPNGAP
    POP D
    LHLD TXTPOS
    DAD D
    CALL LSTROW
    PUSH H
    CALL SHWAT
    POP H
    CALL CSRPOS

;; TEXT's loop, also its error trap (ERRVEC): reads a key (TXTKEY), keeping the one before in KEYPRV, clears a
;; message (MSGCLR), and runs PASTE (TXTPST), DEL (TXTDEL), a character (TXTINS), or a control key from TXTCTL, which
;; is entered with HL = the cursor and returns to TXTLP.
TXTLP:
    CALL DIRRST
    LXI H,TXTLP
    SHLD ERRVEC
    PUSH H
    LDA KEYLST
    STA KEYPRV
    CALL TXTKEY
    STA KEYLST
    PUSH PSW
    CALL MSGCLR
    POP PSW
    JC TXTPST
    CPI $7F
    JZ TXTDEL
    CPI $20
    JNC TXTINS
    MOV C,A
    MVI B,$00
    LXI H,TXTCTL
    DAD B
    DAD B
    MOV C,M
    INX H
    MOV H,M
    MOV L,C
    PUSH H
    LHLD CSRY

;; A control key that does nothing.
TXTNOP:
    RET

;; TEXT's control keys' routines, ^@ to ^_.
TXTCTL:
    .word TXTNOP                        ; ^@
    .word WRDLFT                        ; ^A
    .word SCRBOT                        ; ^B
    .word SELOFF                        ; ^C
    .word CSRRGT                        ; ^D
    .word CSRUP                         ; ^E
    .word WRDRGT                        ; ^F
    .word TXTSAV                        ; ^G
    .word TXTBS                         ; ^H
    .word TXTINS                        ; ^I
    .word TXTNOP                        ; ^J
    .word TXTNOP                        ; ^K
    .word TXTSEL                        ; ^L
    .word TXTCR                         ; ^M
    .word TXTFND                        ; ^N
    .word TXTCPY                        ; ^O
    .word TXTLIT                        ; ^P
    .word LINBEG                        ; ^Q
    .word LINEND                        ; ^R
    .word CSRLFT                        ; ^S
    .word SCRTOP                        ; ^T
    .word TXTCUT                        ; ^U
    .word TXTLOD                        ; ^V
    .word TXTTOP                        ; ^W
    .word CSRDN                         ; ^X
    .word TXTPRT                        ; ^Y
    .word TXTBOT                        ; ^Z
    .word TXTESC                        ; ^[
    .word CSRRGT                        ; ^\
    .word CSRLFT                        ; ^]
    .word CSRUP                         ; ^^
    .word CSRDN                         ; ^_

;; ESC: a second ESC in a row leaves TEXT: calls the hook at offset $38 (HOOK), which returns at once unless set,
;; clears the keyboard, lets the last line scroll again (UNLOCK), erases the keys' line, puts the cursor below the
;; text, closes the gap (CLSGAP) and goes to TXTRET.
TXTESC:
    LDA KEYPRV
    SUI $1B
    RNZ
    MOV L,A
    MOV H,A
    SHLD ERRVEC
    RST 7
    .byte $38                           ; the hook's offset in the table at $FADA
    CALL KEYFLS
    CALL UNLOCK
    CALL ERAFNK
    CALL BOTPOS
    CALL POSIT
    CALL CRLF
    CALL CLSGAP
    LHLD TXTRET
    PCHL

;; ^P: inserts the next key as it is (TXTINS), except NUL, ^Z and DEL; PASTE pastes (TXTPST).
TXTLIT:
    CALL TXTKEY
    JC TXTPST
    ANA A
    RZ
    CPI $1A
    RZ
    CPI $7F
    RZ

;; Inserts a character at the cursor: ends any selection (SELOFF), keeps the line before (PRVSET), inserts it
;; (INSBYT), adjusts the rows below (ADJINS) and redraws from the cursor's row (RDRCUR); a full memory shows Memory
;; full (MEMFUL).
;;
;; In:    A = the character
;; Entry: INSRDR = inserts A at HL
TXTINS:
    PUSH PSW
    CALL SELOFF
    CALL PRVSET
    CALL CSRADR
    POP PSW

INSRDR:
    CALL INSBYT
    JC MEMFUL
    PUSH H
    CALL ADJINS
    POP H
    JMP RDRCUR

;; Shows Memory full on the bottom row (MSGSHW), moving the cursor's row up if it is there (BOTFRE).
;;
;; Entry: RSTPOS = moves the cursor to the position on the stack (POSIT), dropping it
MEMFUL:
    CALL BOTFRE
    PUSH H
    LXI H,FULMSG
    CALL MSGSHW

RSTPOS:
    POP H
    JMP POSIT

;; TEXT's and EDIT's message for a full memory.
FULMSG:
    .byte "Memory full", $07, $00

;; ENTER: inserts a carriage return and a line feed, if 2 bytes of the gap are left; otherwise Memory full.
TXTCR:
    CALL SELOFF
    CALL PRVSET
    LHLD TXTEND
    INX H
    MOV A,M
    INX H
    ORA M
    JNZ MEMFUL
    CALL ADJINS
    CALL CSRADR
    MVI A,Ascii::CR
    CALL INSBYT
    MVI A,$0A
    JMP INSRDR

;; Right arrow and ^D: moves the cursor right (MOVRGT), then updates the selection (SELUPD).
;;
;; Entry: CSRDN = down arrow and ^X: moves it down (MOVDN)
CSRRGT:
    CALL MOVRGT
    STC

CSRDN:
    CNC MOVDN
    JMP SELUPD

;; Moves the cursor a column right, or to the next row's start past the last column.
;;
;; Out:   carry = set if there is no next row
;; Entry: MOVDN = moves the cursor at HL to the next row, scrolling at the bottom (SCRUPR), with carry set if the row
;;   holds no text
MOVRGT:
    LHLD CSRY
    LDA LINLEN
    INR H
    CMP H
    JNC POSOK
    MVI H,$01

MOVDN:
    INR L
    MOV A,L
    PUSH H
    CALL ROWADR
    MOV A,E
    ANA D
    INR A
    POP H
    STC
    RZ
    CALL LSTROW
    CMP L
    CC SCRUPR
    JMP POSOK

;; ^H, BACKSPACE: moves the cursor left (MOVLFT), unless at the text's start, and deletes there (TXTDEL).
TXTBS:
    CALL SELOFF
    CALL CSRADR
    CALL CSRPOS
    CALL MOVLFT
    RC

;; DEL: deletes the character at the cursor (DELBYT), both of a carriage return and its line feed, adjusts the rows
;; below (ADJDEL) and redraws (RDRCUR); not the ^Z at the end.
TXTDEL:
    CALL SELOFF
    CALL CSRADR
    PUSH H
    CALL CSRPOS
    POP H
    MOV A,M
    CPI $1A
    RZ
    PUSH PSW
    PUSH H
    PUSH H
    CALL PRVSET
    POP H

TXTDEL_1:
    CALL DELBYT
    CALL ADJDEL
    POP H
    POP PSW
    CPI Ascii::CR
    JNZ RDRCUR
    MOV A,M
    CPI $0A
    JNZ RDRCUR
    PUSH PSW
    PUSH H
    JMP TXTDEL_1

;; Redraws from the cursor's row (RDRROW) and shows the text at HL (SHWPOS).
;;
;; In:    HL = the address
RDRCUR:
    PUSH H
    LDA CSRY
    CALL RDRROW
    POP H
    JMP SHWPOS

;; Left arrow and ^S: moves the cursor left (MOVLFT), then updates the selection (SELUPD).
;;
;; Entry: CSRUP = up arrow and ^E: moves it up (MOVUP)
CSRLFT:
    CALL MOVLFT
    STC

CSRUP:
    CNC MOVUP
    JMP SELUPD

;; Moves the cursor a column left, or to the previous row's end at the first column.
;;
;; Out:   carry = set at the text's start
;; Entry: MOVUP = moves the cursor at HL to the previous row, scrolling at the top (SCRDNR), with carry set at the
;;   text's first row
MOVLFT:
    LHLD CSRY
    DCR H
    JNZ POSOK
    LDA LINLEN
    MOV H,A

MOVUP:
    PUSH H
    CALL CURROW
    LHLD TXTBEG
    RST 3
    POP H
    CMC
    RC
    DCR L
    CZ SCRDNR

;; Moves the cursor to column H, row L (POSIT), with carry clear.
POSOK:
    CALL POSIT
    ANA A
    RET

;; SHIFT+right arrow and ^F: moves to the next word's start, past the word's characters and then the breaks
;; (BRKCHR), and updates the selection.
WRDRGT:
    CALL CSRADR

WRDRGT_1:
    CALL NXTSTP
    JNZ WRDRGT_1

WRDRGT_2:
    CALL NXTSTP
    JZ WRDRGT_2
    JMP WRDLFT_3

;; SHIFT+left arrow and ^A: moves to the start of the word before the cursor, and updates the selection.
;;
;; Entry: WRDLFT_3 = shows the cursor at HL (SHWPOS) and updates the selection
WRDLFT:
    CALL CSRADR

WRDLFT_1:
    CALL PRVSTP
    JZ WRDLFT_1

WRDLFT_2:
    CALL PRVSTP
    JNZ WRDLFT_2
    CALL NXTSTP

WRDLFT_3:
    CALL SHWPOS
    JMP SELUPD

;; Steps HL a character right for WRDRGT and WRDLFT; at the ^Z it ends the move (WRDLFT_3).
;;
;; In:    HL = the address
;; Out:   HL = the next one, zero = set if the character there is a break (BRKCHR)
NXTSTP:
    MOV A,M
    CPI $1A
    POP B
    JZ WRDLFT_3
    INX H
    JMP PRVSTP_1

;; Steps HL a character left; at the text's start it ends the move (WRDLFT_3).
;;
;; In:    HL = the address
;; Out:   HL = the one before, zero = set if the character there is a break (BRKCHR)
PRVSTP:
    XCHG
    LHLD TXTBEG
    XCHG
    RST 3
    POP B
    JZ WRDLFT_3
    DCX H

PRVSTP_1:
    PUSH B
    PUSH H
    MOV A,M
    CALL BRKCHR
    POP H
    RET

;; SHIFT+up arrow and ^T: moves the cursor to the top row, or a screen up when it is on the top row (SHWBOT).
;;
;; In:    HL = the cursor
;; Entry: SCRTOP_1 = moves the cursor to column H, row L and updates the selection
SCRTOP:
    DCR L
    MVI L,$01
    JNZ SCRTOP_1
    PUSH H
    CALL CURROW
    XCHG
    CALL SHWBOT
    POP H

SCRTOP_1:
    CALL POSIT
    JMP SELUPD

;; SHIFT+down arrow and ^B: moves the cursor to the bottom row with text, or a screen down when it is on the
;; text's last row (LSTROW, SHWROW).
;;
;; In:    HL = the cursor
SCRBOT:
    PUSH H
    INR L
    CALL LSTROW
    INR A
    CMP L
    JNZ SCRBOT_1
    PUSH PSW
    CALL CURROW
    XCHG
    MVI A,$01
    CALL SHWROW
    POP PSW

SCRBOT_1:
    DCR A
    CALL ROWADR
    MOV B,A
    INX D
    MOV A,D
    ORA E
    MOV A,B
    JZ SCRBOT_1
    POP H
    MOV L,A
    JMP SCRTOP_1

;; CTRL+right arrow and ^R: moves the cursor to the end of its row (ADRPOS).
LINEND:
    LDA LINLEN
    MOV H,A
    CALL POSIT
    CALL CSRADR
    CALL ADRPOS
    .byte $01                           ; LXI B,$0126: skips the next two bytes

;; CTRL+left arrow and ^Q: moves the cursor to the start of its row.
LINBEG:
    MVI H,$01
    JMP SCRTOP_1

;; CTRL+up arrow and ^W: shows the text from its start (SHWTOP), with the cursor at the top.
TXTTOP:
    LHLD TXTBEG
    CALL SHWTOP
    CALL HOME
    JMP SELUPD

;; CTRL+down arrow and ^Z: moves the cursor to the text's end, with the end on the bottom row unless it is shown.
;;
;; Entry: TXTBOT_1 = moves the cursor to the address on the stack (CSRPOS) and updates the selection
TXTBOT:
    LHLD TXTEND
    PUSH H
    CALL ROWEND
    POP H
    RST 3
    PUSH H
    CNC SHWBOT

TXTBOT_1:
    POP H
    CALL CSRPOS
    JMP SELUPD

;; Shows the text with HL's line on the bottom row.
;;
;; In:    HL = the address
;; Entry: SHWROW = on row A, SHWTOP = with the line at HL on the top row; redraws the screen (RDRFRM) only if the
;;   top line changes
SHWBOT:
    CALL LSTROW

SHWROW:
    CALL LINBAK

SHWTOP:
    CALL TOPCMP
    RZ
    SHLD ROWTBL+2
    MVI A,$01
    JMP RDRFRM

;; ^L, SELECT: ends any selection and starts one at the cursor (SELBEG and SELEND).
TXTSEL:
    CALL SELOFF
    CALL CSRADR
    SHLD SELBEG
    SHLD SELEND
    MOV E,L
    MOV D,H
    JMP SELUPD_2

;; Adds one to the line starts of the rows below the cursor's, after an insertion, up to a row with no text.
;;
;; Entry: ADJDEL = takes one away, after a deletion
ADJINS:
    MVI C,$00
    .byte $21                           ; LXI H,$800E: skips the next two bytes

ADJDEL:
    MVI C,$80
    CALL LSTROW
    LXI H,CSRY
    SUB M
    MOV B,A
    CALL CURROW
    INX H

ADJDEL_1:
    INX H
    MOV E,M
    INX H
    MOV D,M
    INX D
    MOV A,D
    ORA E
    RZ
    DCR C
    JM ADJDEL_2
    DCX D
    DCX D

ADJDEL_2:
    DCX H
    MOV M,E
    INX H
    MOV M,D
    DCR B
    JP ADJDEL_1
    RET

;; Scrolls the screen up a row: deletes the top row (DELLIN) and moves the line table up (TBLUP).
;;
;; Entry: TBLUP = moves A entries of ROWTBL from row 2 to row 1
SCRUP:
    CALL HOME
    CALL DELLIN
    CALL LSTROW

TBLUP:
    ADD A
    MOV B,A
    LXI D,ROWTBL+2
    LXI H,ROWTBL+4
    JMP CPYMEM

;; ^C: ends the selection, if there is one, redrawing its rows without reverse video (SELUPD_1).
SELOFF:
    CALL INSEL
    PUSH H
    LXI H,$0000
    SHLD SELBEG
    CALL CSRADR
    POP D
    JMP SELUPD_1

;; Moves the selection's end to the cursor, if there is a selection, and redraws the rows between the old end and
;; the new one.
;;
;; Entry: SELUPD_1 = redraws the rows between HL and DE (SRTPTR), SELUPD_2 = with HL the lower
SELUPD:
    CALL INSEL
    CALL CSRADR
    XCHG
    LHLD SELEND
    RST 3
    RZ
    XCHG
    SHLD SELEND

SELUPD_1:
    CALL SRTPTR

SELUPD_2:
    PUSH H
    PUSH D
    CALL ROWEND
    POP H
    RST 3
    JC SELUPD_3
    CALL BOTPOS

SELUPD_3:
    CC ADRPOS
    MOV H,L
    XTHL
    CALL TOPCMP
    JNC SELUPD_4
    MVI L,$01

SELUPD_4:
    CNC ADRPOS
    POP PSW
    SUB L
    MOV C,A
    XCHG
    LHLD CSRY
    XCHG
    PUSH D
    MVI H,$01
    CALL POSIT
    CALL CURROW
    MOV A,C

SELUPD_5:
    PUSH PSW
    CALL SHWLIN
    POP PSW
    DCR A
    JP SELUPD_5
    JMP RSTPOS

;; Returns from its caller too unless a selection is on.
;;
;; Out:   HL = SELBEG, zero = clear
INSEL:
    LHLD SELBEG
    MOV A,H
    ORA L
    RNZ
    POP H
    RET

;; Scrolls the screen until the address is on it (SCRDNL, SCRUPL), and moves the cursor there.
;;
;; In:    HL = the address
;; Entry: CSRPOS = moves the cursor to the address on the screen (ADRPOS)
SHWPOS:
    CALL TOPCMP
    CC SCRDNL
    JC SHWPOS

SHWPOS_1:
    PUSH H
    CALL ROWEND
    POP H
    RST 3
    CNC SCRUPL
    JNC SHWPOS_1

CSRPOS:
    CALL ADRPOS
    JMP POSIT

;; Scrolls the text up a row, keeping the cursor's row: one less row in L.
;;
;; Remarks: A and H are kept; the flags are those of the step of L (none at the entry below).
;; Entry: SCRUPL = without changing L; scrolls (SCRUP) and draws the bottom row (RDRFRM)
SCRUPR:
    DCR L

SCRUPL:
    PUSH PSW
    PUSH H
    CALL SCRUP
    CALL LSTROW
    JMP SCRDNL_1

;; Scrolls the text down a row, keeping the cursor's row: one more row in L.
;;
;; Remarks: A and H are kept; the flags are those of the step of L (none at the entry below).
;; Entry: SCRDNL = without changing L: erases the bottom row (BOTCLR), inserts a row at the top (INSLIN), moves the
;;   line table down, and draws the line before (PRVLIN) on the top row (RDRFRM)
SCRDNR:
    INR L

SCRDNL:
    PUSH PSW
    PUSH H
    CALL BOTCLR
    CALL HOME
    CALL INSLIN
    CALL PRVLIN
    PUSH D
    CALL ROWEND
    INX H
    MOV E,L
    MOV D,H
    DCX H
    DCX H
    DCR A
    ADD A
    MOV C,A
    MVI B,$00
    CALL MOVDWN
    XCHG
    POP D
    MOV M,D
    DCX H
    MOV M,E
    MVI A,$01

SCRDNL_1:
    CALL RDRFRM
    POP H
    POP PSW
    RET

;; Opens the gap after the text: fills the memory free but 200 bytes below the stack with zeros, after the text's
;; ^Z (OPNHOL), so that typing only moves the text after the cursor (INSBYT).
OPNGAP:
    LHLD STREND
    LXI B,$00C8
    DAD B
    XRA A
    SUB L
    MOV L,A
    SBB A
    SUB H
    MOV H,A
    DAD SP
    RNC
    MOV A,H
    ORA L
    RZ
    MOV B,H
    MOV C,L
    LHLD TXTEND
    XCHG
    INX D
    CALL OPNHOL

OPNGAP_1:
    MVI M,$00
    INX H
    DCX B
    MOV A,B
    ORA C
    JNZ OPNGAP_1
    RET

;; Closes a gap left after a DO file, as the menu starts and TERM ends (TRMEND): looks for a file whose ^Z is
;; followed by a zero (EOFSRC) and closes its gap (CLSGAP).
;;
;; Entry: CLSGAP = deletes the zeros after TXTEND's ^Z (MASDEL), as TEXT and TELCOM's download end
FIXGAP:
    LHLD DOSTRT

FIXGAP_1:
    CALL EOFSRC
    INX H
    XCHG
    LHLD COSTRT
    XCHG
    RST 3
    RNC
    MOV A,M
    ANA A
    JNZ FIXGAP_1

CLSGAP:
    LHLD TXTEND
    PUSH H
    LXI B,$FFFF
    XRA A

CLSGAP_1:
    INX H
    INX B
    CMP M
    JZ CLSGAP_1
    POP H
    INX H
    JMP MASDEL

;; Inserts a character in the text, using a byte of the gap.
;;
;; In:    A = the character, HL = where
;; Out:   carry = set if the gap is used up, with nothing inserted; otherwise HL = after it
INSBYT:
    XCHG
    LHLD TXTEND
    INX H
    INR M
    DCR M
    STC
    RNZ
    PUSH PSW
    SHLD TXTEND
    XCHG
    MOV A,E
    SUB L
    MOV C,A
    MOV A,D
    SBB H
    MOV B,A
    MOV L,E
    MOV H,D
    DCX H
    CALL MOVDWN
    INX H
    POP PSW
    MOV M,A
    INX H
    ANA A
    RET

;; Deletes a character from the text, giving a byte back to the gap.
;;
;; In:    HL = the character
DELBYT:
    XCHG
    LHLD TXTEND
    MOV A,L
    SUB E
    MOV C,A
    MOV A,H
    SBB D
    MOV B,A
    DCX H
    SHLD TXTEND
    MOV L,E
    MOV H,D
    INX H
    CALL MOVMEM
    XRA A
    STAX D
    RET

;; Gives the text's last row: 8, or 7 while the function keys' line is shown (SCRLIN + SYSLIN); LSTLIN gives the
;; same from 8 rather than SCRLIN.
;;
;; Out:   A = the row
;; Keeps: BC, DE, HL
LSTROW:
    PUSH H
    PUSH PSW
    LXI H,SYSLIN
    LDA SCRLIN
    ADD M
    MOV L,A
    POP PSW
    MOV A,L
    POP H
    RET

;; Gives the last column of the text's last row (LSTROW).
;;
;; Out:   H = LINLEN, L = the row
;; Keeps: A, BC, DE
BOTPOS:
    PUSH PSW
    LHLD SCRLIN
    CALL LSTROW
    MOV L,A
    POP PSW
    RET

;; Waits for a key (CHGET) with LABEL allowed (LBLENA holds the cursor's row, nonzero, meanwhile), and when LABEL
;; changes the text's rows, adjusts the line table or redraws the last rows.
;;
;; Out:   A = the key, carry = set for PASTE
TXTKEY:
    LHLD CSRY
    PUSH H
    MOV A,L
    STA LBLENA
    LDA SYSLIN
    PUSH PSW
    CALL CHGET
    POP B
    POP H
    PUSH PSW
    XRA A
    STA LBLENA
    LDA SYSLIN
    CMP B
    JNZ TXTKEY_1
    POP PSW
    RET

TXTKEY_1:
    ANA A
    JZ TXTKEY_2
    LDA CSRY
    CMP L
    LDA SCRLIN
    CNZ TBLUP
    POP PSW
    RET

TXTKEY_2:
    PUSH H
    LDA SCRLIN
    DCR A
    CALL ROWADR
    INX H
    MVI M,$FE
    INX H
    INX H
    MVI M,$FE
    DCR A
    CALL RDRFRM
    XRA A
    STA MSGFLG
    POP H
    CALL POSIT
    POP PSW
    RET

;; ^O, COPY: copies the selection to the paste buffer (SELPST) with the gap closed, and ends the selection; without
;; room, Memory full.
TXTCPY:
    CALL INSEL
    CALL CLSGAP
    CALL SELPST
    PUSH PSW
    CALL OPNGAP
    POP PSW
    JNC SELOFF
    JMP MEMFUL

;; ^U, CUT: moves the selection to the paste buffer (SELPST, then MASDEL). Without room for a copy, it moves it 256
;; bytes at a time through file 0's buffer (CUTMOV), reloading the power-off timer (PWRRLD) for each whole 256.
;; Then it ends the selection, redraws the screen with the cursor's line on its row (SHWAT), finds the text's end
;; and opens the gap again.
TXTCUT:
    CALL INSEL
    CALL CLSGAP
    CALL SELPST
    PUSH PSW
    CNC MASDEL
    POP PSW
    JNC TXTCUT_3
    MOV A,B
    ANA A
    JZ TXTCUT_2

TXTCUT_1:
    CALL PWRRLD
    PUSH B
    LXI B,$0100
    CALL CUTMOV
    POP B
    DCR B
    JNZ TXTCUT_1

TXTCUT_2:
    MOV A,C
    ANA A
    CNZ CUTMOV

TXTCUT_3:
    LXI D,$0000
    XCHG
    SHLD SELBEG
    XCHG
    PUSH H
    LDA CSRY
    CALL SHWAT
    POP H
    CALL CSRPOS
    CALL FNDEND
    JMP OPNGAP

;; Moves BC bytes, 256 at most, from the text to the paste buffer through file 0's buffer (FILBF0), after the pieces
;; moved before.
;;
;; Remarks: PSTADR is the paste buffer's address before the cut, as MASDEL does not relink the files; less the bytes
;; moved, it is the end of the pieces already there.
;; In:    BC = the count, HL = the text
;; Keeps: HL
CUTMOV:
    PUSH H
    PUSH B
    XCHG
    LHLD FILBF0
    XCHG
    CALL MOVMEM
    POP B
    POP H
    PUSH H
    PUSH B
    CALL MASDEL
    LHLD PSTADR
    DAD B
    XCHG
    POP B
    CALL OPNHOL
    XCHG
    LHLD FILBF0
    CALL MOVMEM
    POP H
    RET

;; Gives the selection's ends in order.
;;
;; Out:   HL = the lower, DE = the higher
;; Entry: SRTPTR = puts HL and DE in that order
SELRNG:
    LHLD SELBEG
    XCHG
    LHLD SELEND

SRTPTR:
    RST 3
    RC
    XCHG
    RET

;; Empties the paste buffer (PSTCLR) and copies the selection into it (CPYPST), at PSTADR.
;;
;; Out:   carry = set if out of memory, HL = the selection, BC = its length
;; Entry: CPYPST = copies the text from HL to DE, which is its last byte, into a hole made at TXTTMP (MAKHOL): a ^Z
;;   at DE is left out and the line feed after a carriage return at DE taken; TMPFLG nonzero moves HL past the hole
SELPST:
    CALL PSTCLR
    LHLD PSTADR
    SHLD TXTTMP
    XRA A
    STA TMPFLG
    CALL SELRNG
    DCX D

CPYPST:
    MOV A,E
    SUB L
    MOV C,A
    MOV A,D
    SBB H
    MOV B,A
    JC CPYPST_1
    LDAX D
    CPI $1A
    JZ CPYPST_2
    CPI Ascii::CR
    JNZ CPYPST_1
    INX D
    LDAX D
    CPI $0A
    JNZ CPYPST_1
    INX B

CPYPST_1:
    INX B

CPYPST_2:
    MOV A,B
    ORA C
    RZ
    PUSH H
    LHLD TXTTMP
    CALL MAKHOL
    XCHG
    POP H
    RC
    LDA TMPFLG
    ANA A
    JZ CPYPST_3
    DAD B

CPYPST_3:
    PUSH H
    PUSH B
    CALL MOVMEM
    POP B
    POP H
    RET

;; PASTE: copies the paste buffer's text into the text at the cursor (CPYPST), with the gap closed, and shows the
;; text from the cursor's row, with the end of the pasted text on the screen; without room, Memory full.
TXTPST:
    CALL SELOFF
    CALL CLSGAP
    CALL LNKFIL
    CALL CSRADR
    SHLD TXTTMP
    MOV A,H
    STA TMPFLG
    LHLD PSTADR
    MOV A,M
    CPI $1A
    JZ OPNGAP
    MOV E,L
    MOV D,H
    DCX D

TXTPST_1:
    INX D
    LDAX D
    CPI $1A
    JNZ TXTPST_1
    CALL CPYPST
    PUSH PSW
    PUSH D
    CALL FNDEND
    CALL OPNGAP
    POP D
    POP PSW
    JC MEMFUL
    PUSH D
    LHLD TXTTMP
    LDA CSRY
    CALL SHWAT
    CALL ROWEND
    POP H
    RST 3
    CALL LSTROW
    PUSH H
    CNC SHWAT
    POP H
    JMP CSRPOS

;; ^N, FIND: asks String:, with the last one (FNDSTR) as the default (PROMPT), searches the text from after the
;; cursor for it (STRSRC), and shows the match, in the middle row if it is off the screen (SHWMID); else No match.
;;
;; Remarks: On the Tandy 102 it starts at L_1B98, which keeps the cursor in TXTPOS and makes TXTRES the error trap.
.if MODEL = 100
TXTFND:
    CALL BOTFRE
.else
TXTFND:
    CALL L_1B98
.endif

    CALL CSRADR
    PUSH H
    LXI H,STRPMT
    LXI D,FNDSTR
    PUSH D
    CALL PROMPT
    POP D
    INX H
    MOV A,M
    ANA A
    STC
    JZ TXTFND_1
    CALL CPYSTR
    POP D
    PUSH D
    LDAX D
    CPI $1A
    JZ TXTFND_2
    INX D
    CALL STRSRC
    JNC TXTFND_2
    POP D
    PUSH B
    PUSH B
    CALL ROWEND
    POP H
    RST 3
    JC TXTFND_1
    CALL SHWMID
    ANA A

TXTFND_1:
    CC BOTRDR
    STC

TXTFND_2:
    LXI H,NOMTCH
    CNC MSGSHW
    JMP TXTBOT_1

;; Ends the selection (SELOFF) before a prompt.
;;
;; Entry: BOTFRE = scrolls the text up a row if the cursor is on the bottom row, which the prompts and messages use
PMTPRP:
    CALL SELOFF

BOTFRE:
    LHLD CSRY
    CALL LSTROW
    CMP L
    RNZ
    DCR L
    PUSH H
    CALL SCRUP
    JMP RSTPOS

;; Shows ABTMSG, " aborted", on the bottom row.
;;
;; Entry: MSGSHW = shows the message at HL there until the next key (MSGFLG), BOTMSG = shows it, KEYFLS = drops the
;;   keys waiting (CHSNS, CHGET)
ABTSHW:
    LXI H,ABTMSG

MSGSHW:
    MVI A,$01
    STA MSGFLG

BOTMSG:
    CALL BOTCLR
    CALL STROUT

KEYFLS:
    CALL CHSNS
    RZ
    CALL CHGET
    JMP KEYFLS

;; Copies a zero-terminated text, with its zero.
;;
;; In:    HL = the text, DE = where
;; Out:   A = 0, DE = after the zero
;; Keeps: HL
CPYSTR:
    PUSH H

CPYSTR_1:
    MOV A,M
    STAX D
    INX H
    INX D
    ANA A
    JNZ CPYSTR_1
    POP H
    RET

;; FIND's message when the text is not found.
NOMTCH:
    .byte "No match", $00

;; FIND's prompt.
STRPMT:
    .byte "String:", $00

;; Erases the bottom row (ERAEOL), with the cursor at its start.
;;
;; Keeps: HL
BOTCLR:
    PUSH H
    CALL BOTPOS
    MVI H,$01
    CALL POSIT
    POP H
    JMP ERAEOL

;; Redraws the bottom row if a message is shown on it (MSGFLG).
;;
;; Entry: BOTRDR = redraws it (RDRFRM), keeping the cursor
MSGCLR:
    LXI H,MSGFLG
    XRA A
    CMP M
    RZ
    MOV M,A

BOTRDR:
    LHLD CSRY
    PUSH H
    CALL LSTROW
    CALL RDRFRM
    JMP RSTPOS

;; Asks on the bottom row, with no default.
;;
;; In:    HL = the prompt
;; Entry: PROMPT = with DE = the default, which ENTER as the first key takes (CPYSTR): any other key erases it and
;;   edits a line in BUF, with TXTINL's keys, up to 9 columns before the row's end
;; Out:   HL = BUFMIN, BUF = the line
PMTNUL:
    LXI D,NULNAM

PROMPT:
    PUSH D
    CALL BOTMSG
    LDA CSRX
    STA INLCOL
    POP H
    PUSH H
    CALL STROUT

PROMPT_1:
    CALL CHGET
    JC PROMPT_1
    ANA A
    JZ PROMPT_1
    POP H
    CPI Ascii::CR
    JZ PROMPT_4
    PUSH PSW
    CALL BOTPOS
    LDA INLCOL
    MOV H,A
    CALL POSIT
    CALL ERAEOL
    POP PSW
    LXI D,BUF
    MVI B,$01
    ANA A
    JMP PROMPT_3

PROMPT_2:
    CALL CHGET

PROMPT_3:
    LXI H,PROMPT_2
    PUSH H
    RC
    CPI $7F
    JZ INLBS
    CPI $20
    JNC PMTCHR
    LXI H,TXTINL-2
    MVI C,$07
    JMP TBLJMP

PROMPT_4:
    LXI D,BUF
    CALL CPYSTR
    JMP PMTEND_1

;; The prompt's control keys and their routines, which TBLJMP searches: ^C, BACKSPACE, TAB, ENTER, ^U, ^X and
;; left arrow.
TXTINL:
    DISPATCH $03, PMTBRK
    DISPATCH $08, INLBS
    DISPATCH $09, PMTTAB
    DISPATCH $0D, PMTEND
    DISPATCH $15, INLCAN
    DISPATCH $18, INLCAN
    DISPATCH $1D, INLBS

;; ^C: ends the prompt with an empty line.
;;
;; Entry: PMTEND = ENTER: ends it at DE
PMTBRK:
    LXI D,BUF

PMTEND:
    POP H
    XRA A
    STAX D

PMTEND_1:
    LXI H,BUFMIN
    RET

;; TAB: adds a Tab.
;;
;; Entry: PMTCHR = adds the character in A to BUF and prints it, or beeps past 9 columns before the row's end
PMTTAB:
    MVI A,$09

PMTCHR:
    MOV C,A
    LDA LINLEN
    SUI $09
    LXI H,CSRX
    CMP M
    JC ST_BEEP
    MOV A,C
    INR B
    RST 4
    STAX D
    INX D
    RET

;; ^Y, SHIFT+PRINT: asks Width:, with the last one (PRTWID+1) as the default, and prints the text on the printer at
;; that width, 10 to 132, in FMTPRT 1's layout (FMTLIN); another width shows aborted (PRTERR).
;;
;; Entry: TXTRES = redraws the bottom row (BOTRDR), puts the cursor back from TXTPOS and goes on with TXTLP
TXTPRT:
    CALL PMTPRP
    LXI H,PRTERR
    SHLD ERRVEC
    PUSH H
    LHLD CSRY
    SHLD TXTPOS
    LXI H,WIDPMT
    LXI D,PRTWID+1
    CALL PROMPT
    RST 2
    XRA A
    CMP M
    JZ TXTRES
    STA BUF+3
    CALL GETBYT
    CPI $0A
    RC
    CPI $85
    RNC
    POP D
    STA PRTWID
    STA FMTWID
    STA PRTFLG
    LXI D,PRTWID+1
    LXI H,BUF
    CALL CPYSTR
    INR A
    STA FMTPRT
    CALL CRLF
    LHLD TXTBEG
    XCHG

TXTPRT_1:
    CALL SHWLIN
    MOV A,D
    ANA E
    INR A
    JNZ TXTPRT_1
    CALL FMTRST

TXTRES:
    CALL BOTRDR

TXTRES_1:
    LHLD TXTPOS
    CALL POSIT
    JMP TXTLP

;; TEXT's error trap while it prompts, prints or saves (LOAD has LODERR): resets the line format (FMTRST), closes file
;; 0 (PRGFIN), shows aborted and goes on with TXTLP.
PRTERR:
    CALL FMTRST
    CALL PRGFIN
    CALL ABTSHW
    JMP TXTRES_1

;; Formats for TEXT's screen again: FMTWID = LINLEN, PRTFLG and FMTPRT = 0.
FMTRST:
    LDA LINLEN
    STA FMTWID
    XRA A
    STA PRTFLG
    STA FMTPRT
    RET

;; SHIFT+PRINT's prompt.
WIDPMT:
    .byte "Width:", $00

;; ^G, SAVE: asks Save to: (FILPMT) and writes the text, with its ^Z, to the file (PRGFIL).
TXTSAV:
    LXI D,SAVPMT
    CALL FILPMT
    JC PRTERR
    JZ TXTRES
    MVI E,$02
    CALL PRGFIL
    LHLD TXTBEG

TXTSAV_1:
    MOV A,M
    RST 4
    INX H
    CPI $1A
    JNZ TXTSAV_1
    CALL PRGFIN
    JMP TXTRES

;; SAVE's prompt.
SAVPMT:
    .byte "Save to:", $00

;; Asks for a file on a device: a name without one is the cassette's (CAS:); RAM:, CRT: and LCD: are refused.
;;
;; In:    DE = the prompt
;; Out:   carry = set for a refused device; otherwise zero = set for an empty answer, or D = the device, A = 0, HL =
;;   NULNAM and FILNAM = the name, for PRGFIL
FILPMT:
    PUSH D
    CALL PMTPRP
    LXI H,PRTERR
    SHLD ERRVEC
    LHLD CSRY
    SHLD TXTPOS
    POP H
    CALL PMTNUL
    RST 2
    ANA A
    RZ
    CALL NAMLEN
    CALL NAMSTR
    JNZ FILPMT_1
    MVI D,$FD

FILPMT_1:
    MOV A,D
    CPI $F8
    STC
    RZ
    CPI $FE
    STC
    RZ
    CPI $FF
    STC
    RZ
    LXI H,NULNAM
    CMC
    MVI A,$00
    RET

;; ^V, LOAD: asks Load from: (FILPMT) and adds the file's text at the text's end (INSBYT), through DLFILT, with a
;; line feed after each carriage return, then shows the text from where it was added; without room, Memory full.
TXTLOD:
    LXI D,LODPMT
    CALL FILPMT
    JC PRTERR
    JZ TXTRES
    PUSH H
    LXI H,LODERR
    SHLD ERRVEC
    LHLD TXTEND
    SHLD TXTPOS
    STA LSTCHR
    XTHL
    MVI E,$01
    CALL PRGFIL
    POP H

TXTLOD_1:
    CALL INDSKC
    JC TXTLOD_3
    CALL DLFILT
    JZ TXTLOD_1
    JNC TXTLOD_2
    CALL INSBYT
    MVI A,$0A

TXTLOD_2:
    CNC INSBYT
    JNC TXTLOD_1
    CALL PRGFIN
    CALL MEMFUL

TXTLOD_3:
    CALL PRGFIN

TXTLOD_4:
    CALL FNDEND
    LHLD TXTPOS
    PUSH H
    CALL SHWMID
    POP H
    CALL CSRPOS
    JMP TXTLP

;; LOAD's error trap: closes the file, shows aborted, and shows the text.
LODERR:
    CALL PRGFIN
    CALL ABTSHW
    JMP TXTLOD_4

;; LOAD's prompt.
LODPMT:
    .byte "Load from:", $00

;; Formats a line of the text into LINBUF as the screen or printer shows it: up to FMTWID columns, a Tab to the
;; next multiple of 8, a control character as ^ and its letter, a carriage return and line feed as $8F and the end as
;; $9B on the screen, the selection in reverse video (FMTREV). With word wrap (ISBRK) the line breaks after the last
;; break that fits.
;;
;; Remarks: FMTPRT picks the layout. 0, TEXT's screen: the $8F and $9B marks and the selection's reverse video, a
;; short line ended with ESC K and a carriage return and line feed, a full one with nothing, as the screen wraps.
;; 1, printing (TEXT's, and LFND's in ADDRSS and SCHEDL) and TELCOM's upload: no marks, every line ended with a
;; carriage return and line feed. $FF, FIND's screen in ADDRSS and SCHEDL: no marks, a short line ended with a
;; carriage return and line feed, a full one with nothing, unless a control character's ^ and letter filled it,
;; which ends it with a carriage return and line feed as for 1. With FMTPRT nonzero, a single space after a full
;; line is dropped.
;; In:    DE = the line's start
;; Out:   DE = the next line's, $FFFF after the last
;; Entry: PRTEOL = ends a printed line (PUTCRL) and returns
FMTLIN:
    XRA A
    STA LINCOL
    STA TMPFLG
    LXI H,LINBUF
    SHLD LINPTR

FMTLIN_1:
    PUSH D
    CALL FMTREV
    POP D
    LDAX D
    INX D
    CPI $1A
    JZ FMTEOF
    CPI Ascii::CR
    JZ FMTCR
    CPI $09
    JZ FMTLIN_2
    CPI $20
    JC FMTCTL

FMTLIN_2:
    CALL FMTPUT
    JNC FMTLIN_1
    LDAX D
    CALL ISBRK
    JNZ FMTLIN_3
    CALL PRTEOL
    LDAX D
    CPI $20
    RNZ
    LDA FMTPRT
    ANA A
    RZ
    INX D
    LDAX D
    CPI $20
    RNZ
    DCX D
    RET

FMTLIN_3:
    XCHG
    SHLD TXTTMP
    XCHG
    LHLD LINPTR
    SHLD LINSAV
    DCX D
    LDAX D
    INX D
    CALL ISBRK
    JZ PRTEOL

FMTLIN_4:
    DCX D
    LDAX D
    INX D
    CALL ISBRK
    JZ FMTEND
    DCX D
    CALL BUFBAK
    JNZ FMTLIN_4
    LHLD LINSAV
    SHLD LINPTR
    LHLD TXTTMP
    XCHG

PRTEOL:
    LDA FMTPRT
    DCR A
    JZ PUTCRL
    RET

;; Puts a control character as ^ and its letter, or ends the line before it if there is no room.
;;
;; In:    A = the character
FMTCTL:
    PUSH PSW
    MVI A,$5E
    CALL FMTPUT
    JC FMTCTL_1
    POP PSW
    ORI $40
    CALL FMTPUT
    JNC FMTLIN_1
    LDA FMTPRT
    ANA A
    JNZ PUTCRL
    RET

FMTCTL_1:
    POP PSW
    DCX D
    LHLD LINPTR
    DCX H
    SHLD LINPTR
    LXI H,LINCOL
    DCR M
    JMP FMTEND

;; At the text's ^Z: puts $9B on the screen, ends the line (FMTEND), and returns DE = $FFFF.
FMTEOF:
    LDA FMTPRT
    ANA A
    MVI A,$9B
    CZ FMTPUT
    CALL FMTEND
    LXI D,$FFFF
    RET

;; At a carriage return: with a line feed after it, puts $8F on the screen and ends the line; alone, puts ^M.
FMTCR:
    LDAX D
    CPI $0A
    MVI A,Ascii::CR
    JNZ FMTCTL
    PUSH D
    CALL FMTREV
    POP D
    LDA FMTPRT
    ANA A
    MVI A,$8F
    CZ FMTPUT
    CALL FMTEND
    INX D
    RET

;; Puts a character in LINBUF and counts its columns, to the next multiple of 8 for a Tab.
;;
;; In:    A = the character
;; Out:   carry = set if the line is full (LINCOL has reached FMTWID)
;; Keeps: HL
FMTPUT:
    PUSH H
    CALL LBFPUT
    LXI H,LINCOL
    CPI $09
    JZ FMTPUT_1
    INR M
    JMP FMTPUT_2

FMTPUT_1:
    INR M
    MOV A,M
    ANI $07
    JNZ FMTPUT_1

FMTPUT_2:
    LDA FMTWID
    DCR A
    CMP M
    POP H
    RET

;; Puts a byte in LINBUF at LINPTR.
;;
;; In:    A = the byte
LBFPUT:
    LHLD LINPTR
    MOV M,A
    INX H
    SHLD LINPTR
    RET

;; Takes the last character back out of LINBUF, with an ESC p or ESC q before it.
;;
;; Out:   zero = set when LINCOL reaches 0
BUFBAK:
    LHLD LINPTR
    DCX H
    DCX H
    DCX H
    MOV A,M
    CPI $1B
    JZ BUFBAK_1
    INX H
    INX H

BUFBAK_1:
    SHLD LINPTR
    LXI H,LINCOL
    DCR M
    RET

;; Ends a line that is not full: on the screen with ESC K, then a carriage return and line feed (PUTCRL).
;;
;; Entry: PUTCRL = puts a carriage return and line feed
FMTEND:
    LDA LINCOL
    LXI H,FMTWID
    CMP M
    RNC
    LDA FMTPRT
    ANA A
    JNZ PUTCRL
    MVI A,$1B
    CALL LBFPUT
    MVI A,$4B
    CALL LBFPUT

PUTCRL:
    MVI A,Ascii::CR
    CALL LBFPUT
    MVI A,$0A
    JMP LBFPUT

;; Puts ESC p in LINBUF where the selection starts and ESC q where it ends, on the screen, with the state in
;; TMPFLG.
;;
;; In:    DE = the character's address
FMTREV:
    CALL INSEL
    LDA FMTPRT
    ANA A
    RNZ
    LXI B,TMPFLG
    PUSH D
    XCHG
    LHLD SELEND
    XCHG
    RST 3
    POP D
    JNC FMTREV_2
    XCHG
    RST 3
    JC FMTREV_3
    XCHG
    LHLD SELEND
    XCHG
    RST 3
    JNC FMTREV_3

FMTREV_1:
    LDAX B
    ANA A
    RNZ
    INR A
    MVI H,$70
    JMP FMTREV_4

FMTREV_2:
    XCHG
    RST 3
    JNC FMTREV_3
    XCHG
    LHLD SELEND
    XCHG
    RST 3
    JNC FMTREV_1

FMTREV_3:
    LDAX B
    ANA A
    RZ
    XRA A
    MVI H,$71

FMTREV_4:
    PUSH H
    STAX B
    MVI A,$1B
    CALL LBFPUT
    POP PSW
    JMP LBFPUT

;; Tells whether a character is a word break, where a line may wrap: any character without word wrap (FMTWRP).
;;
;; In:    A = the character
;; Out:   zero = set if it may
;; Entry: BRKCHR = with word wrap: a space, a control character and ( ) < > [ ] + - * /
ISBRK:
    MOV B,A
    LDA FMTWRP
    ANA A
    MOV A,B
    RZ

BRKCHR:
    LXI H,BRKTAB
    MVI B,$0A

BRKCHR_1:
    CMP M
    RZ
    INX H
    DCR B
    JNZ BRKCHR_1
    CPI $21
    INR B
    RNC
    DCR B
    RET

;; The characters besides spaces and control characters that end a word.
BRKTAB:
    .byte "()<>[]+-*/"

;; Shows the text with HL's line in the middle row.
;;
;; In:    HL = the address
;; Entry: SHWAT = with HL's line on row A, redrawing the whole screen
SHWMID:
    CALL LSTROW
    ANA A
    RAR

SHWAT:
    CALL LINBAK
    SHLD ROWTBL+2
    CALL LSTROW
    ADD A
    LXI H,ROWTBL+4

SHWAT_1:
    MVI M,$FE
    INX H
    DCR A
    JNZ SHWAT_1
    INR A
    JMP RDRFRM

;; Redraws from row A after a change, starting a row higher when the line before (ROWTBL) now ends elsewhere, as
;; word wrap can pull a word back or push one on.
;;
;; In:    A = the row
RDRROW:
    PUSH PSW
    LHLD ROWTBL
    MOV A,H
    ORA L
    JZ RDRROW_1
    XCHG
    CALL FMTLIN
    POP PSW
    MOV B,A
    CALL ROWSET
    MOV A,B
    PUSH PSW
    JZ RDRROW_1
    DCR A
    JZ RDRROW_1
    MOV L,A
    MVI H,$01
    CALL POSIT
    CALL LBFOUT
    MOV A,D
    ANA E
    INR A
    POP B
    JZ ERAEOL
    PUSH B

RDRROW_1:
    POP PSW

;; Draws the rows from row A to the last (SHWLIN), storing each row's line start in ROWTBL, and stops early at a row
;; whose start has not changed; the rows past the text are erased and marked $FFFF.
;;
;; In:    A = the row
RDRFRM:
    MOV L,A
    MVI H,$01
    CALL POSIT
    CALL CURROW
    MOV A,E
    ANA D
    INR A
    JZ RDRFRM_5
    CALL CURROW

RDRFRM_1:
    CALL BOTPOS
    CMP L
    JZ RDRFRM_2
    CALL SHWLIN
    MOV A,D
    ANA E
    INR A
    JZ RDRFRM_4
    CALL CURSET
    JNZ RDRFRM_1
    RET

RDRFRM_2:
    CALL SHWLIN

RDRFRM_3:
    CALL LSTROW
    INR A
    JMP ROWSET

RDRFRM_4:
    CALL CURSET
    JZ RDRFRM_3

RDRFRM_5:
    CALL ERAEOL
    CALL CRLF
    JMP RDRFRM_4

;; Formats the line at DE (FMTLIN) and prints it.
;;
;; In:    DE = the line
;; Out:   DE = the next line, $FFFF after the last
;; Entry: LBFOUT = prints LINBUF, ending reverse video on the screen
SHWLIN:
    CALL FMTLIN

LBFOUT:
    PUSH D
    LHLD LINPTR
    LXI D,LINBUF

LBFOUT_1:
    LDAX D
    RST 4
    INX D
    RST 3
    JNZ LBFOUT_1
    LDA FMTPRT
    ANA A
    CZ EXTREV
    POP D
    RET

;; Stores a row's line start in ROWTBL.
;;
;; In:    A = the row, DE = the start
;; Out:   zero = set if it was already there
;; Entry: CURSET = for the cursor's row
ROWSET:
    PUSH D
    CALL ROWADR
    JMP CURSET_1

CURSET:
    PUSH D
    CALL CURROW

CURSET_1:
    MOV C,A
    XTHL
    RST 3
    MOV A,C
    XCHG
    POP H
    RZ
    MOV M,E
    INX H
    MOV M,D
    MOV A,C
    RET

;; Gives the entry after the last row's, the address after the screen's text.
;;
;; Out:   DE = the address, HL = the entry
;; Entry: CURROW = the cursor's row's, ROWADR = row A's
ROWEND:
    CALL LSTROW
    INR A
    JMP ROWADR

CURROW:
    LDA CSRY

ROWADR:
    MOV E,A
    MVI D,$00
    LXI H,ROWTBL
    DAD D
    DAD D
    MOV E,M
    INX H
    MOV D,M
    DCX H
    RET

;; Gives the start of the line before the cursor's row.
;;
;; Out:   DE = the line, 0 at the text's start
PRVLIN:
    CALL CURROW
    DCR A
    JZ LINBCK
    DCX H
    MOV D,M
    DCX H
    MOV E,M
    RET

;; Gives the start of the line before DE's, formatting from the paragraph's start, after a carriage return and line
;; feed.
;;
;; In:    DE = the line
;; Out:   DE = the line before, 0 at the text's start
LINBCK:
    LHLD TXTBEG
    RST 3
    JC LINBCK_1
    LXI D,$0000
    RET

LINBCK_1:
    PUSH D
    DCX D
    RST 3
    JNC LINBCK_3

LINBCK_2:
    DCX D
    RST 3
    JNC LINBCK_3
    LDAX D
    CPI $0A
    JNZ LINBCK_2
    DCX D
    RST 3
    JNC LINBCK_3
    LDAX D
    INX D
    CPI Ascii::CR
    JNZ LINBCK_2
    INX D

LINBCK_3:
    PUSH D
    CALL FMTLIN
    POP B
    XCHG
    POP D
    PUSH D
    RST 3
    XCHG
    JC LINBCK_3
    POP D
    MOV E,C
    MOV D,B
    RET

;; Keeps the line before the cursor's row in ROWTBL's first entry, for RDRROW.
PRVSET:
    CALL PRVLIN
    XCHG
    SHLD ROWTBL
    RET

;; Gives the screen position of an address: the row whose line holds it (ROWTBL) and the column (COLCNT).
;;
;; Remarks: An address past the screen's text halts the computer (DI and HLT).
;; In:    HL = the address
;; Out:   H = the column, L = the row, TXTPOS = the address
;; Entry: COLCNT = the columns from the line at HL to DE, with L = the last row less B
ADRPOS:
    SHLD TXTPOS
    PUSH H
    LXI H,ROWTBL+2
    CALL LSTROW
    MOV B,A

ADRPOS_1:
    MOV E,M
    INX H
    MOV D,M
    INX H
    PUSH H
    LHLD TXTPOS
    RST 3
    JC ADRPOS_2
    POP H
    XCHG
    XTHL
    XCHG
    DCR B
    JP ADRPOS_1
    DI
    HLT

ADRPOS_2:
    XCHG
    POP H
    POP H

COLCNT:
    PUSH H
    LXI H,LINBUF
    SHLD LINPTR
    XRA A
    STA LINCOL
    POP H
    DCX H

COLCNT_1:
    INX H
    RST 3
    JNC COLCNT_2
    MOV A,M
    CALL FMTPUT
    MOV A,M
    CPI $20
    JNC COLCNT_1
    CPI $09
    JZ COLCNT_1
    CALL FMTPUT
    JMP COLCNT_1

COLCNT_2:
    LDA LINCOL
    INR A
    MOV H,A
    CALL LSTROW
    SUB B
    MOV L,A
    RET

;; Gives the text's address at the cursor: the last character of its row at or before the cursor's column.
;;
;; Out:   HL = the address, DE = the row's start
CSRADR:
    CALL CURROW
    PUSH D
    INR A
    CALL ROWADR
    MOV A,D
    ANA E
    INR A
    JNZ CSRADR_1
    LHLD TXTEND
    XCHG
    INX D

CSRADR_1:
    DCX D
    LDAX D
    CPI $0A
    JNZ CSRADR_2
    DCX D
    LDAX D
    CPI Ascii::CR
    JZ CSRADR_2
    INX D

CSRADR_2:
    POP H
    PUSH H
    CALL COLCNT
    LDA CSRX
    CMP H
    JC CSRADR_1
    POP H
    XCHG
    RET

;; Finds the edited text's ^Z.
;;
;; Out:   HL = its address, which TXTEND keeps too
;; Entry: EOFSRC = from HL
FNDEND:
    LHLD TXTBEG

EOFSRC:
    MVI A,$1A

EOFSRC_1:
    CMP M
    INX H
    JNZ EOFSRC_1
    DCX H
    SHLD TXTEND
    RET

;; Gives the start of the line A-1 lines before HL's, or the text's start.
;;
;; In:    HL = the address, A = 1 or more
;; Out:   HL = the line
LINBAK:
    PUSH PSW
    XCHG
    LHLD TXTBEG
    XCHG

LINBAK_1:
    PUSH H
    PUSH D
    CALL FMTLIN
    POP B
    POP H
    RST 3
    JNC LINBAK_1
    MOV H,B
    MOV L,C
    POP B
    DCR B
    RZ
    XCHG

LINBAK_2:
    PUSH B
    CALL LINBCK
    POP B
    MOV A,D
    ORA E
    LHLD TXTBEG
    RZ
    DCR B
    JNZ LINBAK_2
    XCHG
    RET
