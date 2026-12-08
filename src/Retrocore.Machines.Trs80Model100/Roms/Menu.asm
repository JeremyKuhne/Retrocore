;; MODEL 100 ROM: THE MAIN MENU, THE FUNCTION KEYS AND THE DIRECTORY SEARCH, ADDRSS AND SCHEDL
;;
;; Runs at $5797-$5DED. Model100.asm describes the ROM as a whole and how it is named.

;; The main menu: resets BASIC's state and the screen, lists the files in four columns of slots under the date
;; line, and lets the user pick one with the arrow keys or by typing its name at Select:, then runs it (MNURUN).
;;
;; Remarks: The files are listed by kind, the ROM's programs ($B0), the option ROM's ($F0), DO, BA and CO files
;; (MNUTYP), and the slots left empty show -.-; with more than 24 files the filling wraps and writes -.- over the
;; slots. MNUTBL keeps each slot's directory entry's address, MNULST the last slot, and MNUSCR the screen to go back
;; to. Errors on the way go back to the menu (ERRVEC).
MENU:
    LHLD MEMSIZ
    SHLD STKTOP
    CALL CLEARC
    CALL CLSCOM
    CALL L_6370
    CALL LNKFIL
    CALL EXTREV
    CALL CUROFF
    CALL ERAFNK
    CALL LOCK
    LDA SCRNUM
    STA MNUSCR
    MVI A,$FF
    STA D_FAC8
    INR A
    STA D_F650
    STA D_FAAD
    CALL SETSCR
    CALL PRGRST
    LXI H,MENU
    SHLD ERRVEC
    CALL CLRFLK
    CALL MNUTOP
    LXI H,$1C01
    CALL POSIT
    LXI H,CPYMSG
    CALL PRTTXT
    LXI H,MNUTBL
    SHLD MNUPTR
    MVI B,$36

MENU_1:
    MVI M,$FF
    INX H
    DCR B
    JNZ MENU_1
    MOV L,B
    LXI D,MNUTYP

MENU_2:
    LDAX D
    ORA A
    JZ MENU_3
    MOV C,A
    PUSH D
    CALL MNUFIL
    POP D
    INX D
    JMP MENU_2

MENU_3:
    MOV A,L
    DCR A
    STA MNULST
    CPI $17
    JZ MENU_5

MENU_4:
    CALL MNUPOS
    PUSH H
    LXI H,NOFMSG
    CALL PRTTXT
    POP H
    INR L
    MOV A,L
    CPI $18
    JNZ MENU_4

MENU_5:
    SUB A
    STA MNUNAM
    STA MNUCUR
    MOV L,A
    CALL MNUREV
    LXI H,$1808
    CALL POSIT
    CALL PRTFRE

;; Select: takes keys until ENTER, with the date line kept current (MNUKEY): a typed name, BS or DEL to erase,
;; CTRL-U to start again, the arrow keys or a space before any name to move the reversed slot.
;; A name stops at 9 characters, a tenth only beeping.
;;
;; Remarks: An error while it runs beeps and asks again (MNUERR).
MNUSEL:
    CALL PRGRST
    LXI H,MNUERR
    SHLD ERRVEC
    LXI H,$0108
    CALL POSIT
    LXI H,SELMSG
    CALL PRTTXT
    LXI H,$0908
    CALL POSIT
    SUB A
    STA MNUCNT
    LXI H,MNUNAM
    INR A

MNUSEL_1:
    CZ ST_BEEP

MNUSEL_2:
    CALL MNUKEY
    CALL GETKUP
    CPI Ascii::CR
    JZ MNUENT
    CPI $08
    JZ MNUSEL_3
    CPI $7F
    JZ MNUSEL_3
    CPI $15
    JZ MNUSEL
    CPI $20
    JC MNUARW
    MOV C,A
    LDA MNUCNT
    CZ MNUSPC
    CPI $09
    JZ MNUSEL_1
    CALL MNUCHR
    JMP MNUSEL_2

MNUSEL_3:
    CALL MNUBS
    JZ MNUSEL_1
    JMP MNUSEL_2

;; A space before any name moves to the next slot, as the right arrow does.
;;
;; Remarks: MNUSEL calls it only for a space; once a name is started it returns, and the space is typed;
;; otherwise it drops its return address and goes on at MNUARW.
;;
;; In:    A = MNUCNT, the characters typed
MNUSPC:
    ORA A
    RNZ
    POP PSW
    MVI A,$1C

;; Moves the reversed slot for an arrow key: right and left step through the slots, wrapping, up and down step a
;; row, stopping at the edges.
;;
;; In:    A = the key, a control code; those below $1C are dropped
MNUARW:
    PUSH PSW
    LDA MNUCUR
    MOV E,A
    POP PSW
    SUI $1C
    LXI B,MNUSEL_2
    PUSH B
    RM
    LXI B,MNUMOV
    PUSH B
    JZ MNURIT
    DCR A
    JZ MNULFT
    DCR A
    POP B
    JZ MNUUP
    MOV A,E
    ADI $04
    MOV D,A
    LDA MNULST
    CMP D
    RM
    MOV A,D

;; Moves the reversed slot from E to A (MNUCUR), keeping the cursor.
;;
;; In:    A and D = the new slot, E = the old one
MNUMOV:
    STA MNUCUR
    PUSH H
    LHLD CSRY
    PUSH H
    MOV L,E
    PUSH D
    CALL MNUREV
    POP D
    MOV L,D
    CALL MNUREV
    POP H
    CALL POSIT
    POP H
    RET

;; Up: D = E less 4, a row up, unless it is above the first.
MNUUP:
    MOV A,E
    SUI $04
    MOV D,A
    RM
    PUSH B
    RET

;; Left: D = E less 1, or the last slot from the first.
MNULFT:
    MOV A,E
    DCR A
    MOV D,A
    RP
    LDA MNULST
    MOV D,A
    RET

;; Right: D = E plus 1, or the first slot from the last.
MNURIT:
    MOV A,E
    INR A
    MOV D,A
    LDA MNULST
    CMP D
    MOV A,D
    RP
    SUB A
    MOV D,A
    RET

;; ENTER: runs the file whose name was typed (DIRSRC), or the reversed slot's (MNUSLT); a name not found beeps and
;; asks again.
;;
;; Entry: MNUERR = beeps and asks again
MNUENT:
    LDA MNUCNT
    ORA A
    JZ MNUSLT
    MVI M,$00
    CALL DIRSRC
    JNZ MNURUN

MNUERR:
    CALL ST_BEEP
    JMP MNUSEL

;; Runs the reversed slot's file: its directory entry from MNUTBL, then MNURUN.
MNUSLT:
    LDA MNUCUR
    LXI H,MNUTBL
    LXI D,$0002

MNUSLT_1:
    ORA A
    JZ MNUSLT_2
    DAD D
    DCR A
    JMP MNUSLT_1

MNUSLT_2:
    CALL GETWRD

;; Runs the file whose directory entry is at HL: the screen back as it was and unlocked (UNLOCK), LABEL allowed
;; (D_FAAD), then a CO file (RUNCO), a ROM program at its address (JMPHL), an option ROM's ($F0, the RAM hook at
;; D_F624), a DO file in TEXT (L_5F65), or a BA file, made the program and run from its start.
;;
;; In:    HL = the directory entry
MNURUN:
    PUSH H
    CALL CLS
    CALL UNLOCK
    LDA MNUSCR
    CALL SETSCR
    MVI A,$0C
    RST 4
    SUB A
    STA D_FAC8
    MOV L,A
    MOV H,L
    SHLD ERRVEC
    DCR A
    STA D_FAAD
    POP H
    MOV A,M
    CALL GTXTTB
    CPI $A0
    JZ RUNCO
    CPI $B0
    JZ JMPHL
    CPI $F0
    JZ D_F624
    CPI $C0
    JZ L_5F65
    SHLD TXTTAB
    DCX D
    DCX D
    XCHG
    SHLD PRGDIR
    CALL LINKER
    CALL FNKRST
    CALL SETSTK
    CALL RUNC
    JMP NEWSTT

;; Jumps to the address in HL.
JMPHL:
    PCHL

;; Lists in the menu's slots the directory entries whose flags are C, storing each one's address in MNUTBL.
;;
;; In:    C = the flags, L = the first free slot, MNUPTR = the next free word of MNUTBL
;; Out:   L = the next free slot
MNUFIL:
    MVI B,$1B
    LXI D,DIRTBL

MNUFIL_1:
    LDAX D
    INR A
    RZ
    DCR A
    CMP C
    JNZ MNUFIL_2
    PUSH B
    PUSH D
    PUSH H
    LHLD MNUPTR
    MOV M,E
    INX H
    MOV M,D
    INX H
    INX D
    INX D
    INX D
    SHLD MNUPTR
    POP H
    CALL MNUPOS
    PUSH H
    LXI H,MNUNAM
    PUSH H
    CALL FMTNAM
    POP H
    CALL PRTTXT
    POP H
    INR L
    POP D
    POP B

MNUFIL_2:
    PUSH H
    LXI H,$000B
    DAD D
    XCHG
    POP H
    DCR B
    JNZ MNUFIL_1
    RET

;; Writes a directory entry's name as the menu shows it: its 6 characters without trailing spaces, then a point and
;; the 2 of its extension, unless it has none, and a zero.
;;
;; In:    DE = the name, HL = where it goes
;; Out:   HL = the zero
FMTNAM:
    MVI A,$06
    CALL COPYN
    MVI A,$20

FMTNAM_1:
    DCX H
    CMP M
    JZ FMTNAM_1
    INX H
    MVI M,$00
    LDAX D
    CPI $20
    RZ
    MVI M,$2E
    INX H
    CALL COPY2
    MVI M,$00
    RET

;; Puts the cursor at slot L: row L/4 plus 2, column 10 times L mod 4, plus 2.
;;
;; In:    L = the slot
;; Keeps: DE, HL
MNUPOS:
    PUSH D
    PUSH H
    MOV A,L
    RAR
    RAR
    ANI $3F
    MOV E,A
    INR E
    INR E
    MOV A,L
    ANI $03
    ADD A
    MOV D,A
    ADD A
    ADD A
    ADD D
    MOV D,A
    INR D
    INR D
    XCHG
    CALL POSIT
    POP H
    POP D
    RET

;; Flips the 10 cells of slot L between normal and reversed on the screen.
;;
;; In:    L = the slot
;; Keeps: DE, HL
MNUREV:
    CALL HIDCSR
    CALL MNUPOS
    MVI B,$0A
    PUSH H
    LXI H,CSRX
    DCR M

MNUREV_1:
    PUSH B
    PUSH D
    LHLD CSRY
    CALL REVFLP
    XCHG
    CALL SETCEL
    DI
    CALL CSRINV
    EI
    POP D
    LXI H,CSRX
    INR M
    POP B
    DCR B
    JNZ MNUREV_1
    CALL HIDCSR
    POP H
    RET

;; Clears the screen and prints the date line (MNUCLK).
;;
;; Entry: MNUCLK = prints the date line at the top left, as Mmm dd,19yy Day hh:mm:ss, built at CLKTXT
MNUTOP:
    CALL CLS

MNUCLK:
    CALL HOME1
    LXI H,CLKTXT+3
    CALL DATE
    MVI M,$20
    INX H
    CALL DAY
    XCHG
    MVI M,$20
    INX H
    CALL TIME
    MVI M,$00
    LDA D_F92C
    LXI H,MONTHS-3
    LXI B,$0003

MNUCLK_1:
    DAD B
    DCR A
    JNZ MNUCLK_1
    LXI D,CLKTXT
    XCHG
    PUSH H
    MOV A,C
    CALL COPYN
    MOV D,H
    MOV E,L
    MVI M,$20
    INX D
    INX D
    INX D
    INX H
    CALL COPY2
    MVI M,$2C
    INX H
    MVI M,$31
    INX H
    MVI M,$39
    POP H

;; Prints the zero-ended text at HL.
;;
;; Out:   HL = the zero, A = 0
PRTTXT:
    MOV A,M
    ORA A
    RZ
    RST 4
    INX H
    JMP PRTTXT

;; Copies 2 bytes from DE to HL.
;;
;; Out:   DE = past the source, HL = past the copy
;; Entry: COPYN = copies A bytes
COPY2:
    MVI A,$02

COPYN:
    PUSH PSW
    LDAX D
    MOV M,A
    INX D
    INX H
    POP PSW
    DCR A
    JNZ COPYN
    RET

;; Compares up to C bytes at DE and HL, ending early at a zero in both.
;;
;; In:    DE and HL = the texts, C = the count
;; Out:   zero = set if they are equal
CMPSTR:
    LDAX D
    CMP M
    RNZ
    ORA A
    RZ
    INX H
    INX D
    DCR C
    JNZ CMPSTR
    RET

;; Clears the function keys' texts (STFNK with NOFNK), then shows their line if it is on (FNKSB).
;;
;; Entry: STFNK = sets the 8 keys' texts at FNKTXT, 16 bytes each, from the table at HL: each text ends at a byte with
;;   bit 7 set, its last character, and the rest of its 16 bytes and the byte after it are cleared
CLRFLK:
    LXI H,NOFNK

STFNK:
    LXI D,FNKTXT
    MVI B,$08

STFNK_1:
    MVI C,$10

STFNK_2:
    MOV A,M
    INX H
    ORA A
    PUSH PSW
    ANI $7F
    STAX D
    POP PSW
    JM STFNK_3
    INX D
    DCR C
    JNZ STFNK_2

STFNK_3:
    SUB A

STFNK_4:
    INX D
    DCR C
    STAX D
    JNZ STFNK_4
    DCR B
    JNZ STFNK_1

;; Shows the function keys' line (DSPFNK) if it is on (SYSLIN).
FNKSB:
    LDA SYSLIN
    ORA A
    CNZ DSPFNK
    RET

;; Looks ADRS.DO up in the directory (CHKDC).
;;
;; Out:   HL = the directory entry, zero = clear if found (DIRSRC); the Technical Reference says HL = the file's
;;   start, which GTXTTB gives
;; Entry: CHKDC = looks up the name at DE, as the menu shows it and zero-ended within
;;   8 bytes, copied to MNUNAM
FNDADR:
    LXI D,ADRNAM

CHKDC:
    MVI A,$08
    LXI H,MNUNAM
    CALL COPYN

;; Looks the name in MNUNAM up among the directory's shown entries (bit 7 of the flags), comparing it with each one's
;; name as the menu shows it (FMTNAM).
;;
;; Out:   HL = the entry, zero = clear if found
DIRSRC:
    MVI B,$1B
    LXI D,DIRTBL

DIRSRC_1:
    LXI H,FMTBUF
    LDAX D
    INR A
    RZ
    ANI $80
    JZ DIRSRC_3
    PUSH D
    INX D
    INX D
    INX D
    PUSH H
    CALL FMTNAM
    POP H
    MVI C,$09
    LXI D,MNUNAM
    CALL CMPSTR
    JNZ DIRSRC_2
    POP H
    INR C
    RET

DIRSRC_2:
    POP D

DIRSRC_3:
    LXI H,$000B
    DAD D
    XCHG
    DCR B
    JNZ DIRSRC_1
    RET

;; Gives the address of the file whose directory entry is at HL.
;;
;; In:    HL = the entry
;; Out:   HL = the file's address, DE = the entry plus 2
;; Entry: GETWRD = HL = the word at HL
GTXTTB:
    INX H

GETWRD:
    MOV E,M
    INX H
    MOV D,M
    XCHG
    RET

;; The months' names, 3 characters each: the Model 100's July is Jly, the Tandy 102's Jul.
MONTHS:
    .byte "JanFebMarAprMayJ"
    .byte $75, $6E, $4A

.if MODEL = 100
    .byte $6C, $79
.else
    .byte $75, $6C
.endif

    .byte "AugSepOctNovDec"

;; The menu's copyright line.
CPYMSG:
    .byte "(C)Microsoft", $00

;; An empty slot's text.
NOFMSG:
    .byte $2D, $2E, $2D, $00

;; The kinds of file the menu lists, in order: the ROM's programs, the option ROM's, DO, BA and CO files.
MNUTYP:
    .byte $B0, $F0, $C0, $80, $A0, $00

;; The menu's prompt.
SELMSG:
    .byte "Select: _       "
    .byte $20, $20, $00

;; Erases a typed character: a space, two backspaces, then UNDMSG's cursor.
BSMSG:
    .byte $20, $08, $08

;; The typing cursor: an underline and a backspace.
UNDMSG:
    .byte $5F, $08

;; An empty text, for SHIFT+PRINT outside BASIC.
EMPTXT:
    .byte $00, $00

;; Eight empty function keys.
NOFNK:
    .byte $80, $80, $80, $80, $80, $80, $80, $80

;; BASIC's function keys: Files, Load ", Save ", Run, List, two empty, and Menu.
BASKEY:
    .byte "Files", $8D, "Load ", $A2, "Save"
    .byte $20, $A2, $52, $75, $6E, $8D, "List", $8D, $80, $80, $4D, $65, $6E
    .byte $75, $8D

;; ADDRSS: looks names up in ADRS.DO.
;;
;; Entry: SCHEDL = SCHEDL: the same with NOTE.DO
ADDRSS:
    LXI D,ADRNAM
    SUB A
    JMP ADRSTR

SCHEDL:
    LXI D,SCHNAM
    MVI A,$FF

;; Starts ADDRSS or SCHEDL on its file, or shows that it is missing (ADRNF), with the name's address in MNUCUR as a
;; word.
;;
;; In:    A = 0 for ADDRSS or $FF for SCHEDL, kept in MNUCNT, DE = the file's name
ADRSTR:
    STA MNUCNT
    CALL PRGRST
    PUSH D
    CALL CHKDC
    CALL GTXTTB
    JNZ ADRRUN
    POP H
    SHLD MNUCUR

;; Shows that ADRS.DO or NOTE.DO, whose name's address is in MNUCUR, is missing, beeping, then waits for the space bar
;; (L_5F24) and goes to MENU.
ADRNF:
    LXI H,ADRNF
    SHLD ERRVEC
    CALL CLS
    CALL ST_BEEP
    LHLD MNUCUR
    CALL PRTTXT
    LXI H,NFMSG
    CALL PRTTXT
    LXI H,MNUMSG
    CALL L_5F24
    JMP MENU

;; Runs ADDRSS or SCHEDL on the file at HL (MNUPTR), with Find, Lfnd and Menu on the function keys.
;;
;; Entry: ADRPRM = asks for a command again
ADRRUN:
    SHLD MNUPTR
    CALL CLS
    LXI H,ADRFNK
    CALL STDSPF
    LXI H,ADRERR
    SHLD ERRVEC

ADRPRM:
    CALL STKRST
    SUB A
    STA PRTFLG
    LXI H,ADRPMT
    LDA MNUCNT
    ORA A
    JZ ADRPRM_1
    LXI H,SCHPMT

ADRPRM_1:
    CALL PRTTXT
    CALL INLIN
    INX H
    MOV A,M
    ORA A
    JZ ADRPRM
    LXI D,ADRCMD
    CALL CMDSRC
    RNZ

;; ADDRSS's and SCHEDL's error trap (ERRVEC) and an unknown command: beeps, shows the function keys and asks again.
ADRERR:
    SUB A
    STA PRTFLG
    CALL CRDONZ
    CALL ST_BEEP
    LXI H,ADRFNK
    CALL STFNK
    JMP ADRPRM

;; FIND text: shows the records of the file with the text in them, a screen at a time.
;;
;; Entry: LFND = LFND text: prints the records instead
FIND:
    SUB A
    .byte $01                           ; LXI B,$FF3E: skips the next two bytes

LFND:
    MVI A,$FF
    CALL FNDSET

;; Finds the next record with the text in it (STRSRC) and shows or prints its lines (L_67DF, L_6A10), asking More or
;; Quit at the end of each screen (PAGCNT), until the file ends.
;;
;; In:    HL = the text, DE = where the search goes on
ADRFND:
    CALL STRSRC
    JNC ADRPRM
    PUSH H
    PUSH D
    CALL FMTSET

ADRFND_1:
    CALL L_67DF
    LDA MNUCUR
    STA PRTFLG
    CALL L_6A10
    SUB A
    STA PRTFLG
    LDA MNUCUR
    ORA A
    JNZ ADRFND_2
    CALL PAGCNT
    JZ ADRPRM

ADRFND_2:
    DCX D
    LDAX D
    INX D
    CPI $0A
    JZ ADRFND_3
    PUSH D
    INX D
    MOV A,E
    ORA D
    POP D
    JNZ ADRFND_1
    JMP ADRPRM

ADRFND_3:
    POP D
    CALL SKPLIN
    POP H
    JMP ADRFND

;; Looks for the text at HL in the file from DE, ignoring case, line by line.
;;
;; Remarks: It ends at POPDRT at the file's ^Z. After a partial match it goes on after the character that differed,
;; not from the next start, so ab is not found in aab.
;;
;; In:    HL = the text, zero-ended, DE = the file
;; Out:   carry = set if found, DE = the start of the line it is in; at the ^Z, carry = clear, DE = the last line's
;;   start
STRSRC:
    PUSH D

STRSRC_1:
    PUSH H
    PUSH D

STRSRC_2:
    LDAX D
    CALL MAKUPS
    MOV C,A
    CALL MAKUPL
    CMP C
    JNZ STRSRC_3
    INX D
    INX H
    JMP STRSRC_2

STRSRC_3:
    CPI $00
    MOV A,C
    POP B
    POP H
    JZ STRSRC_4
    CPI $1A
    JZ POPDRT
    CALL NEXTCH
    JNZ STRSRC_1
    POP PSW
    JMP STRSRC

STRSRC_4:
    POP D
    STC
    RET

;; Steps DE past the end of the line, its CR LF.
SKPLIN:
    CALL NEXTCH
    JNZ SKPLIN
    RET

;; Steps DE past one character, or past a CR LF.
;;
;; Out:   zero = set after a CR LF
NEXTCH:
    LDAX D
    CPI Ascii::CR
    INX D
    RNZ
    LDAX D
    CPI $0A
    RNZ
    INX D
    RET

;; Asks Call, More or Quit with the function keys (GETMQ), then puts TELCOM's keys back and starts the page's line
;; count again (PAGSET).
;;
;; Out:   A = the key, zero = set for Quit
;; Entry: POPDRT = returns with DE from the stack
CALPMT:
    PUSH D
    LXI H,CALFNK
    CALL STFNK
    CALL GETMQ
    PUSH PSW
    LXI H,D_51A4

CALPMT_1:
    CALL STFNK
    CALL PAGSET
    POP PSW
    CPI $51

POPDRT:
    POP D
    RET

;; Asks More or Quit with the function keys (GETMQ), asking again for C or ENTER, then puts ADDRSS's keys back and
;; starts the page's line count again (PAGSET).
;;
;; Out:   A = the key, zero = set for Quit
MORPMT:
    PUSH D
    LXI H,MORFNK
    CALL STFNK

MORPMT_1:
    CALL GETMQ
    CPI $43
    JZ MORPMT_1
    PUSH PSW
    LXI H,ADRFNK
    JMP CALPMT_1

;; Waits for Q, the space bar, M, C or ENTER, which gives C, and stops the rest of a function key's text.
;;
;; Out:   A = the key
GETMQ:
    CALL CHGET
    PUSH PSW
    SUB A
    STA FNKPTR+1
    POP PSW
    CALL MAKUPS
    CPI $51
    RZ
    CPI $20
    RZ
    CPI $4D
    RZ
    CPI $43
    RZ
    CPI Ascii::CR
    JNZ GETMQ
    ADI $36
    RET

;; ADDRSS's file's name.
ADRNAM:
    .byte "ADRS.DO", $00

;; The message after a missing file's name.
NFMSG:
    .byte " not found", $00

;; ADDRSS's prompt.
ADRPMT:
    .byte "Adrs: ", $00

;; SCHEDL's prompt.
SCHPMT:
    .byte "Schd: ", $00

ADRCMD:
    .byte "FIND"
    .word FIND
    .byte "LFND"
    .word LFND
    .byte "MENU"
    .word MENU
    .byte $FF                           ; the end

;; SCHEDL's file's name.
SCHNAM:
    .byte "NOTE.DO", $00

;; ADDRSS's function keys: Find, Lfnd and Menu.
ADRFNK:
    .byte "Find", $A0, $80, $80, $80, "Lfnd", $A0, $80, $80, $4D
    .byte $65, $6E, $75, $8D

;; The function keys More and Quit, 13 bytes for 7 keys: the eighth key is CALFNK's first byte.
MORFNK:
    .byte $80, $80, $4D, $6F, $72, $E5, $51, $75, $69, $F4, $80, $80, $80

;; The function keys Call, More and Quit; 9 bytes of code follow, JMP MENU, LXI D,$0010, DAD D, DCR C and RET,
;; which nothing in the ROM reaches.
CALFNK:
    .byte $80, "Call", $A0, $4D, $6F, $72, $E5, $51, $75, $69, $F4, $80, $80
    .byte $80, $80, $C3, $97, $57, $11, $10, $00, $19, $0D, $C9

;; Steps HL past a space, if it is at one.
SKPSPC:
    MOV A,M
    INX H
    CPI $20
    RZ
    DCX H
    RET

;; Back to direct mode: SHIFT+PRINT types nothing (EMPTXT), then DIRRST.
;;
;; Entry: DIRRST = CURLIN = $FFFF and D_FAC2 and D_FAC3 = 0, then STKRST, STKRST = resets the stack to SAVSTK,
;;   keeping the return address
PRGRST:
    LXI H,EMPTXT
    SHLD D_F88A

DIRRST:
    LXI H,$FFFF
    SHLD CURLIN
    INX H
    SHLD D_FAC2

STKRST:
    POP B
    LHLD SAVSTK
    SPHL
    PUSH B
    RET

;; Takes a key (CHGET), as a capital (MAKUPS).
;;
;; Out:   A = the key
GETKUP:
    CALL CHGET
    JMP MAKUPS

;; Puts the cursor at the top left.
HOME1:
    LXI H,$0101
    JMP POSIT

;; Waits until a key waits (CHSNS), without taking it, keeping the date line current (MNUCLK) and the cursor
;; where it was.
;;
;; Keeps: HL
MNUKEY:
    PUSH H
    LHLD CSRY
    PUSH H
    CALL CHSNS
    PUSH PSW
    CZ MNUCLK
    POP PSW
    POP H
    PUSH PSW
    CALL POSIT
    POP PSW
    POP H
    JZ MNUKEY
    RET

;; Stores and shows a typed character, counting it (MNUCNT), then the typing cursor.
;;
;; In:    C = the character, HL = where it goes
;; Out:   HL = past it
MNUCHR:
    MOV M,C
    INX H
    PUSH H
    LXI H,MNUCNT
    INR M
    MOV A,C
    RST 4
    LXI H,UNDMSG
    CALL PRTTXT
    POP H
    RET

;; Gives the count of characters typed (MNUCNT).
;;
;; Out:   A = the count, zero = set for none
TYPCNT:
    LDA MNUCNT
    ORA A
    RET

;; Erases the last typed character, if there is one.
;;
;; In:    HL = past it
;; Out:   HL = it, zero = set if there was none
MNUBS:
    CALL TYPCNT
    RZ
    DCR A
    STA MNUCNT
    DCX H
    PUSH H
    LXI H,BSMSG
    CALL PRTTXT
    POP H
    INR A
    RET

;; Sets up FIND or LFND: MNUCUR = A, $FF to print, the text after a space, and the page's lines (PAGSET).
;;
;; In:    A = 0 to show or $FF to print, HL = the text
;; Out:   HL = the text, DE = the file (MNUPTR)
;; Entry: PAGSET = MNULST = the screen's lines less 2
FNDSET:
    STA MNUCUR
    CALL SKPSPC
    XCHG
    LHLD MNUPTR
    XCHG

PAGSET:
    LDA SCRLIN
    DCR A
    DCR A
    STA MNULST
    RET

;; Sets the line format TEXT's display routines use (D_F920 to D_F922): the screen's width (LINLEN), or the
;; printer's (D_F649) for LFND.
FMTSET:
    LXI H,LINLEN
    MVI A,$FF
    STA D_F921
    STA D_F920
    LDA MNUCUR
    ORA A
    JZ FMTSET_1
    MVI A,$01
    STA D_F920
    LXI H,D_F649

FMTSET_1:
    MOV A,M
    STA D_F922
    RET

;; Counts a line shown; at the page's end asks More or Quit (MORPMT).
;;
;; Remarks: Without the prompt, zero is clear only because A is not Q on entry, as at ADRFND.
;;
;; Out:   zero = set for Quit
PAGCNT:
    LXI H,MNULST
    DCR M
    CZ MORPMT
    CPI $51
    RET
