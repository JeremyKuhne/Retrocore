;; MODEL 100 ROM: OPEN, LOAD, MERGE, SAVE, CLOSE, THE DEVICES (DEVTAB, DEVDSP), THE FILE INPUT ROUTINES, LOF, LOC,
;; LFILES, DSKO$, DSKI$, INPUT$, INPUT # AND LINE INPUT #
;;
;; Runs at $4CCB-$5145. Model100.asm describes the ROM as a whole and how it is named.

;; OPEN "file" FOR INPUT, OUTPUT or APPEND AS [#]n: opens the file, on RAM: unless a device is named, through its
;; device's driver (PRGFIL).
;;
;; Remarks: It returns through FINPRT, which clears PTRFIL. The hook at offset $18 (HOOK) sees the file number.
;;
;; In:    HL = the text after OPEN
;; Errors: Syntax error, Bad file name (NAMFIL), Bad file number for 0 or above MAXFIL, and PRGFIL's
ST_OPEN:
    LXI B,FINPRT
    PUSH B
    CALL NAMFIL
    JNZ ST_OPEN_1
    MVI D,$F8

ST_OPEN_1:
    RST 1
    .byte TK_FOR                        ; SYNCHR
    CPI TK_INPUT
    MVI E,$01
    JZ ST_OPEN_3
    CPI TK_OUT
    JZ ST_OPEN_2
    RST 1
    .byte 'A'                           ; SYNCHR
    RST 1
    .byte 'P'                           ; SYNCHR
    RST 1
    .byte 'P'                           ; SYNCHR
    RST 1
    .byte TK_END                        ; SYNCHR
    MVI E,$08
    JMP ST_OPEN_4

ST_OPEN_2:
    RST 2
    RST 1
    .byte 'P'                           ; SYNCHR
    RST 1
    .byte 'U'                           ; SYNCHR
    RST 1
    .byte 'T'                           ; SYNCHR
    MVI E,$02
    .byte $3E                           ; MVI A,$D7: skips the next byte

ST_OPEN_3:
    RST 2

ST_OPEN_4:
    RST 1
    .byte 'A'                           ; SYNCHR
    RST 1
    .byte 'S'                           ; SYNCHR
    PUSH D
    MOV A,M
    CPI $23
    CZ CHRGTR
    CALL GETBYT
    ORA A
    JZ BNERR
    RST 7
    .byte $18                           ; the hook's offset in the table at $FADA
    .byte $1E                           ; MVI E,$D5: skips the next byte

;; Opens file A in mode E on device D, through the open routine of the device's driver (DEVCAL); the statement
;; must end here.
;;
;; Remarks: The driver's open (OPNFIN) returns with the file number in A and the text in HL, which this pushes. The
;; hook at offset $1C (HOOK) sees every open, with carry set for a device below 9, a disk's.
;;
;; In:    A = the file number, D = the device, E = the mode (1 input, 2 output, 8 append, $80 a binary SAVE), HL =
;;   the text
;; Out:   PTRFIL = the file's block, A = the file number, HL = the text
;; Errors: Syntax error, File already open, Bad file number, Internal error for a disk device, and the driver's
PRGFIL:
    PUSH D
    DCX H
    MOV E,A
    RST 2
    JNZ SNERR
    XTHL
    MOV A,E
    PUSH PSW
    PUSH H
    CALL FILIDX
    JNZ AOERR
    POP D
    MOV A,D
    CPI $09
    RST 7
    .byte $1C                           ; the hook's offset in the table at $FADA
    JC IEERR
    PUSH H
    LXI B,$0004
    DAD B
    MOV M,D
    MVI A,$00
    POP H
    JMP DEVCAL

;; Closes file A through its driver's close routine (DEVCAL), which ends at CLSFIN; a file that is not open has only
;; its block and PTRFIL cleared. File 0 is left open while a LOAD reads it (LODFLG's bit 0).
;;
;; Remarks: A disk file goes to the hook at offset $1E, from FILIDX; the hook at offset $14 is reached only if that
;; hook returns straight to CLSFIL with carry clear.
;;
;; In:    A = the file number
;; Errors: Bad file number above MAXFIL, Internal error for a disk file
CLSFIL:
    PUSH H
    ORA A
    JNZ CLSFIL_1
    LDA LODFLG
    ANI $01
    JNZ CLRBUF_1

CLSFIL_1:
    CALL FILIDX
    JZ CLSFIN_1
    SHLD PTRFIL
    PUSH H
    MVI A,$02
    JC DEVCAL
    RST 7
    .byte $14                           ; the hook's offset in the table at $FADA
    JMP IEERR

;; Ends a driver's close: clears the file's buffer (CLRBUF) and its block's bytes 0, the mode, and 7, and PTRFIL.
;;
;; Remarks: It expects the block, then the text, on the stack, as CLSFIL leaves them.
;;
;; Out:   A = the mode the file had
;; Entry: CLSFIN_1 = without clearing the buffer, with the block in HL and the text on the stack
CLSFIN:
    CALL CLRBUF
    POP H

CLSFIN_1:
    PUSH H
    LXI D,$0007
    DAD D
    MOV M,A
    MOV H,A
    MOV L,A
    SHLD PTRFIL
    POP H
    ADD M
    MVI M,$00
    POP H
    RET

;; RUN "file": LOAD with its run flag (carry) set; RUN M, LOAD M and MERGE M go to LOADM.
;;
;; Entry: ST_LOAD = LOAD "file"[,R], ST_MERGE = MERGE "file", which keeps the program and adds the file's lines
LRUN:
    STC
    .byte $11                           ; LXI D,$AFF6: skips the next two bytes

ST_LOAD:
    .byte $F6                           ; ORI $AF: skips the next byte

ST_MERGE:
    XRA A
    PUSH PSW
    DCX H
    RST 2
    CPI 'M'
    JZ LOADM
    CALL NAMFIL
    JZ LODRAM
    MOV A,D
    CPI $F8
    JZ LODRAM
    CPI $FD
    JZ CASLOD
    RST 7
    .byte $1A                           ; the hook's offset in the table at $FADA

;; Loads a program as text, for LOAD, RUN or MERGE of a DO file on RAM: or a file on another device than CAS:, reading
;; it as file 0 through MAIN as if typed (LODMAN); ,R after the name runs it and keeps the files open.
;;
;; In:    HL = the text after the name, the stack = LOAD's flags: zero = set for MERGE, carry = set to run
;; Entry: LODFIL = opens file 0 for input with the flags in AF pushed twice
LODTXT:
    POP PSW
    PUSH PSW
    JZ LODFIL_1
    MOV A,M
    SUI $2C
    ORA A
    JNZ LODFIL_1
    RST 2
    RST 1
    .byte 'R'                           ; SYNCHR
    POP PSW
    STC

LODFIL:
    PUSH PSW

LODFIL_1:
    PUSH PSW
    XRA A
    MVI E,$01
    CALL PRGFIL

;; Starts reading the program from file 0: LODFLG = $81 for ,R, which keeps the files open, or $01, RUNFLG = $FF to
;; run, a new program unless merging (NEWPGM), the other files closed (CLSALL), file 0 current, and on to MAIN.
;;
;; Remarks: A file whose block's byte 7 is negative goes to BINLOD; for the ROM's own files it is the low byte of a
;; RAM: file's offset of its next 256-byte block, or 0, and $80 or more would send one here, so this is presumably for
;; a disk's binary program.
;;
;; In:    PTRFIL = file 0's block, the stack = LOAD's flags pushed twice
LODMAN:
    LHLD PTRFIL
    LXI B,$0007
    DAD B
    POP PSW
    SBB A
    ANI $80
    ORI $01
    STA LODFLG
    POP PSW
    PUSH PSW
    SBB A
    STA RUNFLG
    MOV A,M
    ORA A
    JM BINLOD
    POP PSW
    CNZ NEWPGM
    CALL CLSALL
    XRA A
    CALL FILCUR_1
    JMP MAIN

;; SAVE "file"[,A]: saves the program to RAM: (SAVRAM), CAS: (CASSAV) or another device, as text (SAVLST); SAVEM for
;; SAVE M.
;;
;; Remarks: The hook at offset $16 (HOOK) sees every device but RAM: and CAS:; a disk's binary save goes to BINSAV.
;;
;; In:    A = the character after SAVE, HL = its address
ST_SAVE:
    CPI 'M'
    JZ SAVEM
    CALL CLEARC
    CALL NAMFIL
    JZ SAVRAM
    MOV A,D
    CPI $F8
    JZ SAVRAM
    CPI $FD
    JZ CASSAV
    RST 7
    .byte $16                           ; the hook's offset in the table at $FADA
    DCX H
    RST 2
    MVI E,$80
    STC
    JZ ST_SAVE_1
    RST 1
    .byte ','                           ; SYNCHR
    RST 1
    .byte 'A'                           ; SYNCHR
    ORA A
    MVI E,$02

ST_SAVE_1:
    PUSH PSW
    MOV A,D
    CPI $09
    JC SAVLST
    MOV A,E
    ANI $80
    JZ SAVLST
    MVI E,$02
    POP PSW
    XRA A
    PUSH PSW

;; Opens file 0 for output in mode E (PRGFIL) and lists the program to it (ST_LIST), or with carry on the stack saves
;; it in binary (BINSAV).
;;
;; In:    D = the device, E = the mode, HL = the text, the stack = AF, carry = set for binary
SAVLST:
    XRA A
    CALL PRGFIL
    POP PSW
    JC BINSAV
    DCX H
    RST 2
    JMP ST_LIST

;; A disk's binary SAVE, through the hook at offset $22; Bad file name without one.
BINSAV:
    RST 7
    .byte $22                           ; the hook's offset in the table at $FADA
    JMP NMERR

;; A disk's binary LOAD, through the hook at offset $24; Bad file name without one.
BINLOD:
    RST 7
    .byte $24                           ; the hook's offset in the table at $FADA
    JMP NMERR

;; Closes every file, 0 to MAXFIL, unless a LOAD ,R is reading the program (LODFLG negative).
;;
;; Entry: ST_CLOSE = CLOSE [[#]n[,[#]n]...]: closes the files listed, or every one when entered with zero set (nothing
;;   or a colon after CLOSE)
CLSALL:
    LDA LODFLG
    ORA A
    RM
    XRA A

ST_CLOSE:
    LDA MAXFIL
    JNZ ST_CLOSE_2
    PUSH H

ST_CLOSE_1:
    PUSH PSW
    ORA A
    CALL CLSFIL
    POP PSW
    DCR A
    JP ST_CLOSE_1
    POP H
    RET

ST_CLOSE_2:
    MOV A,M
    CPI $23
    CZ CHRGTR
    CALL GETBYT
    PUSH H
    STC
    CALL CLSFIL
    POP H
    MOV A,M
    CPI $2C
    RNZ
    RST 2
    JMP ST_CLOSE_2

;; Sends the character LCD is printing to the current file (PTRFIL), through its driver's output routine (FILCAL),
;; which returns to LCD's caller (DEVDON).
;;
;; Remarks: LCD jumps here with its AF and HL still pushed. A disk file goes to the hook at offset $20.
;;
;; Errors: Bad file name if a disk's hook does not take it
FILOUT:
    POP H
    POP PSW
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    LHLD PTRFIL
    MVI A,$04
    CALL FILCAL
    RST 7
    .byte $20                           ; the hook's offset in the table at $FADA
    JMP NMERR

;; Jumps to routine A of the driver of the file at HL in place of its caller: the routine returns to the caller's
;; caller, except a put-back, which goes on at NOSKCR. For a disk device, below 9, it returns instead, and the caller
;; goes to its hook.
;;
;; In:    A = the routine's offset (DEVCAL), HL = the file's block
FILCAL:
    PUSH PSW
    PUSH D
    XCHG
    LXI H,$0004
    DAD D
    MOV A,M
    XCHG
    POP D
    CPI $09
    JC PSWRET
    POP PSW
    XTHL
    POP H
    JMP DEVCAL

;; Reads a character from the current file (PTRFIL) through its driver's input routine (FILCAL), which ends at
;; INPRET.
;;
;; Remarks: A disk file goes to the hook at offset $0E.
;;
;; Out:   A = the character, carry = set at the file's end
;; Keeps: BC, DE, HL
INDSKC:
    PUSH B
    PUSH H
    PUSH D
    LHLD PTRFIL
    MVI A,$06
    CALL FILCAL
    RST 7
    .byte $0E                           ; the hook's offset in the table at $FADA
    JMP NMERR

;; Ends a driver's input routine: returns with DE, HL and BC, which INDSKC or DEVGET pushed.
INPRET:
    POP D
    POP H
    POP B
    RET

;; INPUT$(n[,[#]f]): a string of n characters from the keyboard (CHGET), or from file f; CTRL-C at the keyboard stops
;; the program.
;;
;; Remarks: PTRFIL is saved and cleared, set to file f's block when one is given, and restored after the hook at
;; offset $10 (HOOK); after CTRL-C at the keyboard it stays 0.
;;
;; Errors: Illegal function call for n = 0, Input past end at the file's end or for a file in a mode other than 1
;;   (input) or 4, Bad file number, File not open
FN_INPUT:
    RST 2
    RST 1
    .byte '$'                           ; SYNCHR
    RST 1
    .byte '('                           ; SYNCHR
    PUSH H
    LHLD PTRFIL
    PUSH H
    LXI H,$0000
    SHLD PTRFIL
    POP H
    XTHL
    CALL GETBYT
    PUSH D
    MOV A,M
    CPI $2C
    JNZ FN_INPUT_2
    RST 2
    CALL FILCUR
    CPI $01
    JZ FN_INPUT_1
    CPI $04
    JNZ EFERR

FN_INPUT_1:
    POP H
    XRA A
    MOV A,M

FN_INPUT_2:
    PUSH PSW
    RST 1
    .byte ')'                           ; SYNCHR
    POP PSW
    XTHL
    PUSH PSW
    MOV A,L
    ORA A
    JZ FCERR
    PUSH H
    CALL STRINI
    XCHG
    POP B

FN_INPUT_3:
    POP PSW
    PUSH PSW
    JZ FN_INPUT_6
    CALL CHGET
    CPI $03
    JZ FN_INPUT_5

FN_INPUT_4:
    MOV M,A
    INX H
    DCR C
    JNZ FN_INPUT_3
    POP PSW
    POP B
    POP H
    RST 7
    .byte $10                           ; the hook's offset in the table at $FADA
    SHLD PTRFIL
    PUSH B
    JMP PUTNEW

FN_INPUT_5:
    POP PSW
    LHLD CURLIN
    SHLD ERRLIN
    POP H
    JMP READYR

FN_INPUT_6:
    CALL INDSKC
    JC EFERR
    JMP FN_INPUT_4

;; Clears the current file's buffer, 256 bytes from PTRFIL+9.
;;
;; Entry: CLRBUF_1 = returns, taking HL from the stack
CLRBUF:
    CALL CURBUF
    PUSH H
    MVI B,$00
    CALL CLRMEM

CLRBUF_1:
    POP H
    RET

;; Clears B bytes at HL, 256 for B = 0.
;;
;; In:    HL = the bytes, B = the count
;; Out:   A = 0, B = 0, HL = past them
;; Keeps: C, DE
CLRMEM:
    XRA A

CLRMEM_1:
    MOV M,A
    INX H
    DCR B
    JNZ CLRMEM_1
    RET

;; Gives the current file's buffer, PTRFIL+9.
;;
;; Out:   HL = the buffer, DE = 9
CURBUF:
    LHLD PTRFIL
    LXI D,$0009
    DAD D
    RET

;; Returns with AF taken from the stack.
PSWRET:
    POP PSW
    RET

;; Runs a direct statement (GONE), unless the line came from a file being loaded: then it is a Direct statement in
;; file, and file 0, which CLSFIL leaves open while LODFLG's bit 0 is set, is closed later by READY.
;;
;; In:    HL = the text, at the statement
DIRDO:
    CALL ISFLIO
    JZ GONE
    XRA A
    CALL CLSFIL
    JMP DSERR

;; Reads #n, if A is #, for a statement that reads a file, and makes file n current (FILCUR); its mode must be
;; input.
;;
;; In:    A = the text's character, HL = its address
;; Out:   A = the text's next character, HL = its address, after the number and its comma; A unchanged if no # follows
;; Entry: FILGET = with the mode wanted in C
;; Errors: Bad file number for a file in another mode or above MAXFIL, File not open, Syntax error for a missing comma
FILINP:
    MVI C,$01

FILGET:
    CPI $23
    RNZ
    PUSH B
    CALL GTBYTC
    RST 1
    .byte ','                           ; SYNCHR
    MOV A,E
    PUSH H
    CALL FILCUR_1
    MOV A,M
    POP H
    POP B
    CMP C
    JZ FILGET_1
    JMP BNERR

FILGET_1:
    MOV A,M
    RET

;; Ends reading or writing a program file: closes file 0 (CLSFIL, which leaves it open while a LOAD reads it) and
;; returns through GTMPRT, with the text pointer from TEMP.
PRGFIN:
    LXI B,GTMPRT
    PUSH B
    XRA A
    JMP CLSFIL

;; Reads the next item for INPUT # from the current file into the variable being read.
;;
;; Remarks: A number ends at a space, a comma or the end of a line; a string at a comma or the end of a line, or at
;; its closing quote if it starts with one. Leading spaces are skipped. The item goes to BUF and on to DOASIG, by
;; the return address pushed here, through DLINE's code at INPDOR, which LINE INPUT # enters with no terminators.
;; The item is cut at 255 characters (STRCHR).
;;
;; In:    HL = the text, VALTYP = the variable's type
;; Errors: Input past end at the file's end before anything is read
FILIND:
    RST 5
    LXI B,DOASIG
    LXI D,$2C20
    JNZ INPDOR
    MOV E,D
    JMP INPDOR

;; LINE INPUT #n, var$: reads the rest of a line from file n into a string variable.
;;
;; In:    HL = the text after LINE INPUT
;; Entry: INPDOR = from FILIND, with the type in A, the return address in BC and the terminators in D and E
;; Errors: Input past end, Type mismatch for a variable that is not a string, and FILINP's
DLINE:
    LXI B,FINPRT
    PUSH B
    CALL FILINP
    CALL PTRGET
    CALL CHKSTR
    PUSH D
    LXI B,LETCON
    XRA A
    MOV D,A
    MOV E,A

INPDOR:
    PUSH PSW
    PUSH B
    PUSH H

NOTNWT:
    CALL INDSKC
    JC EFERR
    CPI $20
    JNZ NTSPCI
    INR D
    DCR D
    JNZ NOTNWT

NTSPCI:
    CPI $22
    JNZ NOTQTE
    MOV A,E
    CPI $2C
    MVI A,$22
    JNZ NOTQTE
    MOV D,A
    MOV E,A
    CALL INDSKC
    JC QUITSI

NOTQTE:
    LXI H,BUF
    MVI B,$FF

LOPCRS:
    MOV C,A
    MOV A,D
    CPI $22
    MOV A,C
    JZ NOTQTL
    CPI Ascii::CR
    PUSH H
    JZ ICASLF
    POP H
    CPI $0A
    JNZ NOTQTL

LOPCRS_1:
    MOV C,A
    MOV A,E
    CPI $2C
    MOV A,C
    CNZ STRCHR
    CALL INDSKC
    JC QUITSI
    CPI $0A
    JZ LOPCRS_1
    CPI Ascii::CR
    JNZ NOTQTL
    MOV A,E
    CPI $20
    JZ LPCRGT
    CPI $2C
    MVI A,$0D
    JZ LPCRGT

NOTQTL:
    ORA A
    JZ LPCRGT
    CMP D
    JZ QUITSI
    CMP E
    JZ QUITSI
    CALL STRCHR

LPCRGT:
    CALL INDSKC
    JNC LOPCRS

QUITSI:
    PUSH H
    CPI $22
    JZ MORSPC
    CPI $20
    JNZ NOSKCR

MORSPC:
    CALL INDSKC
    JC NOSKCR
    CPI $20
    JZ MORSPC
    CPI $2C
    JZ NOSKCR
    CPI Ascii::CR
    JNZ BAKUPT

ICASLF:
    CALL INDSKC
    JC NOSKCR
    CPI $0A
    JZ NOSKCR

BAKUPT:
    LHLD PTRFIL
    MOV C,A
    MVI A,$08
    CALL FILCAL
    RST 7
    .byte $12                           ; the hook's offset in the table at $FADA
    JMP NMERR

NOSKCR:
    POP H

QUIT2B:
    MVI M,$00
    LXI H,BUFMIN
    MOV A,E
    SUI $20
    JZ NUMIMK
    MVI B,$00
    CALL STRLT3
    POP H
    RET

;; Scans the number read into BUF by FILIND as the type of the variable being read.
;;
;; In:    HL = BUFMIN, the item less one, the text pointer on the stack
;; Out:   FAC = the number, HL = the text
NUMIMK:
    RST 5
    PUSH PSW
    RST 2
    POP PSW
    PUSH PSW
    CC FIN
    POP PSW
    CNC FIN
    POP H
    RET

;; Stores a character of the item FILIND is reading, ending the item if BUF is full: a zero is not stored, and after
;; the 255th it drops its return address and ends the item at QUIT2B.
;;
;; In:    A = the character, HL = where it goes, B = the room left
;; Out:   HL = past the character, B = the room left
STRCHR:
    ORA A
    RZ
    MOV M,A
    INX H
    DCR B
    RNZ
    POP PSW
    JMP QUIT2B

;; Gives a file error: NMERR Bad file name, and each entry below its own.
;;
;; Entry: AOERR = File already open, DSERR = Direct statement in file, FFERR = File not found, CFERR = File not open,
;;   BNERR = Bad file number, IEERR = Internal error, EFERR = Input past end, FLERR = Directory full
NMERR:
    MVI E,ERR_NM
    .byte $01                           ; LXI B,$351E: skips the next two bytes

AOERR:
    MVI E,ERR_AO
    .byte $01                           ; LXI B,$381E: skips the next two bytes

DSERR:
    MVI E,ERR_DS
    .byte $01                           ; LXI B,$341E: skips the next two bytes

FFERR:
    MVI E,ERR_FF
    .byte $01                           ; LXI B,$3A1E: skips the next two bytes

CFERR:
    MVI E,ERR_CF
    .byte $01                           ; LXI B,$331E: skips the next two bytes

BNERR:
    MVI E,ERR_BN
    .byte $01                           ; LXI B,$321E: skips the next two bytes

IEERR:
    MVI E,ERR_IE
    .byte $01                           ; LXI B,$361E: skips the next two bytes

EFERR:
    MVI E,ERR_EF
    .byte $01                           ; LXI B,$391E: skips the next two bytes

FLERR:
    MVI E,ERR_FL
    JMP ERROR

;; LOF(n): through the hook at offset $4E, for a disk; an Illegal function call unless one is set.
FN_LOF:
    RST 7
    .byte $4E                           ; the hook's offset in the table at $FADA

;; LOC(n): through the hook at offset $50, for a disk; an Illegal function call unless one is set.
FN_LOC:
    RST 7
    .byte $50                           ; the hook's offset in the table at $FADA

;; LFILES: through the hook at offset $52, for a disk; an Illegal function call unless one is set.
ST_LFILES:
    RST 7
    .byte $52                           ; the hook's offset in the table at $FADA

;; DSKO$: through the hook at offset $56, for a disk; an Illegal function call unless one is set.
ST_DSKO:
    RST 7
    .byte $56                           ; the hook's offset in the table at $FADA

;; DSKI$: through the hook at offset $54, for a disk; an Illegal function call unless one is set.
FN_DSKI:
    RST 7
    .byte $54                           ; the hook's offset in the table at $FADA

;; Reads a device name before a colon at the start of a file name, such as CAS:, and looks it up in DEVTAB, for
;; NAMFIL.
;;
;; Remarks: The hooks at offsets $28, $2A, $2C and $2E (HOOK) see the start, a name without a device, a device name
;; too short and a first character below ':'.
;;
;; In:    HL = the name, E = its length
;; Out:   A = the device's code ($F8 to $FF), with zero = clear, HL and E = the name after the colon; or A = 0 and
;;   zero = set for no device
;; Errors: Bad file name for a first character below ':', a device name of fewer than 2 or more than 4 characters, or
;;   an unknown one
DEVNAM:
    RST 7
    .byte $28                           ; the hook's offset in the table at $FADA
    MOV A,M
    CPI $3A
    JC DEVNAM_3
    PUSH H
    MOV D,E
    CALL NAMCHR
    JZ DEVNAM_2

DEVNAM_1:
    CPI $3A
    JZ DEVNAM_4
    CALL NAMCHR
    JP DEVNAM_1

DEVNAM_2:
    MOV E,D
    POP H
    XRA A
    RST 7
    .byte $2A                           ; the hook's offset in the table at $FADA
    RET

DEVNAM_3:
    RST 7
    .byte $2E                           ; the hook's offset in the table at $FADA
    JMP NMERR

DEVNAM_4:
    MOV A,D
    SUB E
    DCR A
    CPI $02
    JNC DEVNAM_5
    RST 7
    .byte $2C                           ; the hook's offset in the table at $FADA
    JMP NMERR

DEVNAM_5:
    CPI $05
    JNC NMERR
    POP B
    PUSH D
    PUSH B
    MOV C,A
    MOV B,A
    LXI D,DEVTAB
    XTHL
    PUSH H

DEVNAM_6:
    CALL MAKUPL
    PUSH B
    MOV B,A
    LDAX D
    INX H
    INX D
    CMP B
    POP B
    JNZ DEVNAM_9
    DCR C
    JNZ DEVNAM_6

DEVNAM_7:
    LDAX D
    ORA A
    JM DEVNAM_8
    CPI $31
    JNZ DEVNAM_9
    INX D
    LDAX D
    JMP DEVNAM_9

DEVNAM_8:
    POP H
    POP H
    POP D
    ORA A
    RET

DEVNAM_9:
    ORA A
    JM DEVNAM_7

DEVNAM_10:
    LDAX D
    ORA A
    INX D
    JP DEVNAM_10
    MOV C,B
    POP H
    PUSH H
    LDAX D
    ORA A
    JNZ DEVNAM_6
    JMP NMERR

;; The devices' names, each followed by its code, $FF for LCD: down to $F8 for RAM:, and a zero after them.
DEVTAB:
    .byte $4C, $43, $44, $FF, $43, $52, $54, $FE, $43, $41, $53, $FD, $43, $4F, $4D, $FC
    .byte "WAND", $FB, $4C, $50, $54, $FA, $4D, $44, $4D, $F9, $52, $41, $4D
    .byte $F8, $00

;; The devices' drivers' tables, by code from $FF down.
DEVDSP:
    .word LCDDEV                        ; LCD:
    .word CRTDEV                        ; CRT:
    .word CASDEV                        ; CAS:
    .word COMDEV                        ; COM:
    .word WNDDEV                        ; WAND:
    .word LPTDEV                        ; LPT:
    .word MDMDEV                        ; MDM:
    .word RAMDEV                        ; RAM:

;; Jumps to routine A of the driver of the file whose block is at HL: the device's code at +4 picks its table in
;; DEVDSP, and A, 0 open, 2 close, 4 output, 6 input or 8 put back, the routine.
;;
;; Remarks: The hook at offset $30 (HOOK) can take it over. The routine starts with A, DE and HL as they came.
;;
;; In:    A = the routine's offset, HL = the file's block
DEVCAL:
    RST 7
    .byte $30                           ; the hook's offset in the table at $FADA
    PUSH H
    PUSH D
    PUSH PSW
    LXI D,$0004
    DAD D
    MVI A,$FF
    SUB M
    ADD A
    MOV E,A
    MVI D,$00
    LXI H,DEVDSP
    DAD D
    MOV E,M
    INX H
    MOV D,M
    POP PSW
    MOV L,A
    MVI H,$00
    DAD D
    MOV E,M
    INX H
    MOV D,M
    XCHG
    POP D
    XTHL
    RET
