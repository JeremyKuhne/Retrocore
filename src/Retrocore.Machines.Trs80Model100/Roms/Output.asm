;; MODEL 100 ROM: CHARACTER OUTPUT TO THE SCREEN, THE PRINTER AND FILES, INKEY$, FILE NAMES AND FILE NUMBERS
;;
;; Runs at $4B44-$4CCA. Model100.asm describes the ROM as a whole and how it is named.

;; Prints the character in A where output goes: an open file (ISFLIO), the printer (PRTFLG), or the screen.
;;
;; In:    A = the character
;; Entry: PRTTAB = prints it on the printer, TAB as spaces to the next multiple of 8 and the column kept in
;;   LPTPOS
LCD:
    PUSH PSW
    PUSH H
    CALL ISFLIO
    JNZ L_4E52                          ; a file
    POP H
    LDA PRTFLG
    ORA A
    JZ LCD_1                            ; the screen
    POP PSW

PRTTAB:
    PUSH PSW
    CPI $09
    JNZ PRTTAB_2

PRTTAB_1:
    MVI A,$20                           ; TAB: spaces to a multiple of 8
    CALL PRTTAB
    LDA LPTPOS
    ANI $07
    JNZ PRTTAB_1
    POP PSW
    RET

PRTTAB_2:
    SUI Ascii::CR
    JZ PRTTAB_3                         ; CR: the column is 0
    JC PRTTAB_4                         ; control characters below CR don't move it
    LDA LPTPOS
    INR A

PRTTAB_3:
    STA LPTPOS

PRTTAB_4:
    POP PSW

;; Sends the character in A to the printer (PNOTAB), dropping a line feed after a carriage return and CTRL-Z.
;;
;; Remarks: LPTLST keeps the last character given, sent or not.
;;
;; In:    A = the character
LPTOUT:
    CPI Ascii::LF
    JNZ LPTOUT_1
    PUSH B
    MOV B,A
    LDA LPTLST
    CPI Ascii::CR
    MOV A,B
    POP B

LPTOUT_1:
    STA LPTLST
    RZ                                  ; a line feed after a carriage return
    CPI $1A
    RZ                                  ; CTRL-Z
    JMP PNOTAB

;; Sends output back to the screen and ends a printer line left open with a carriage return, if the printer took
;; the last character (LPTOK).
;;
;; Entry: FINLPT_1 = ends the printer line, clearing LPTPOS
FINLPT:
    XRA A
    STA PRTFLG
    LDA LPTPOS
    ORA A
    RZ
    LDA LPTOK
    ORA A
    RZ

FINLPT_1:
    MVI A,Ascii::CR
    CALL LPTOUT
    XRA A
    STA LPTPOS
    RET

LCD_1:
    POP PSW
    PUSH PSW
    CALL DSP                            ; on the screen
    LDA CSRX
    DCR A
    STA TTYPOS
    POP PSW
    RET

;; Prints a carriage return and line feed unless the cursor is at the start of a line.
;;
;; Remarks: FININL keeps MBASIC's name, though nothing here jumps to it.
;;
;; Entry: FININL = ends the line at HL with a zero and, unless the input is from a file, prints a carriage return
;;   and line feed, with HL = BUFMIN, CRDO = prints a carriage return and line feed, setting the output's column
;;   to 0 unless it is a file, CRFIN = sets the output's column to 0 unless it is a file, with A = 0
CRDONZ:
    LDA CSRX
    DCR A
    RZ
    JMP CRDO

FININL:
    MVI M,$00
    CALL ISFLIO
    LXI H,BUFMIN
    JNZ CRFIN

CRDO:
    MVI A,Ascii::CR
    RST 4
    MVI A,Ascii::LF
    RST 4

CRFIN:
    CALL ISFLIO
    JZ CRFIN_1
    XRA A
    RET

CRFIN_1:
    LDA PRTFLG
    ORA A
    JZ CRFIN_2
    XRA A
    STA LPTPOS
    RET

CRFIN_2:
    XRA A
    STA TTYPOS
    RET

;; INKEY$: gives the key waiting as a one-character string, or the empty string.
;;
;; Remarks: The empty string's descriptor is at $03F5. A key's string is made by SETSTR, which returns to this
;; routine's caller.
FN_INKEY:
    RST 2
    PUSH H
    CALL CHSNS
    JZ FN_INKEY_1                       ; no key
    CALL CHGET
    PUSH PSW
    CALL STRIN1
    POP PSW
    MOV E,A
    CALL SETSTR

FN_INKEY_1:
    LXI H,$03F5
    SHLD FACLO
    MVI A,$03
    STA VALTYP
    POP H
    RET

;; Reads the file name of E characters at HL into FILNAM, as NAMFIL does.
;;
;; In:    HL = the name, E = its length
;; Out:   FILNAM = the name, A, D = the device, zero = set if none was given, HL = the name
;; Errors: as NAMFIL's, but with E = 0 FILNAM is all spaces once the byte at HL passes the device check (L_5075)
NAMSTR:
    PUSH H
    JMP NAMFIL_1

;; Evaluates a string and reads it as a file name: an optional device (L_5075), then up to 9 characters, or up to 6
;; and an extension after a point, into FILNAM, padded with spaces.
;;
;; Remarks: Reading stops at FILNAM's 9 bytes, leaving any further characters. A device with no file name after it
;; gives a blank name.
;;
;; In:    HL = the text, at the expression
;; Out:   FILNAM = the name, A, D = the device, zero = set if none was given, HL = the text after it
;; Errors: Bad file name for an empty string, a first character below ':' (L_5075), an unknown device or one
;;   whose name is the wrong length, a control character or DEL, a point right after the device or after more
;;   than 6 characters, or a first byte of $FF
;; Entry: NAMFIL_1 = reads the E characters at HL, with the text pointer on the stack
NAMFIL:
    CALL FRMEVL
    PUSH H
    CALL FRESTR
    MOV A,M
    ORA A
    JZ NAMFIL_4                         ; an empty name
    INX H
    MOV E,M
    INX H
    MOV H,M
    MOV L,E
    MOV E,A

NAMFIL_1:
    CALL L_5075                         ; A = the device
    PUSH PSW
    LXI B,FILNAM
    MVI D,$09
    INR E

NAMFIL_2:
    DCR E
    JZ NAMFIL_7
    CALL MAKUPL
    CPI $20
    JC NAMFIL_4
    CPI $7F
    JZ NAMFIL_4
    CPI $2E
    JZ NAMFIL_6                         ; the extension's point
    STAX B
    INX B
    INX H
    DCR D
    JNZ NAMFIL_2

NAMFIL_3:
    POP PSW
    PUSH PSW
    MOV D,A
    LDA FILNAM
    INR A
    JZ NAMFIL_4
    POP PSW
    POP H
    RET

NAMFIL_4:
    JMP NMERR

NAMFIL_5:
    INX H
    JMP NAMFIL_2

NAMFIL_6:
    MOV A,D
    CPI $09
    JZ NAMFIL_4                         ; a point first
    CPI $03
    JC NAMFIL_4
    JZ NAMFIL_5                         ; after 6 characters: skip it
    MVI A,$20                           ; pad the name to 6
    STAX B
    INX B
    DCR D
    JMP NAMFIL_6

NAMFIL_7:
    MVI A,$20
    STAX B
    INX B
    DCR D
    JNZ NAMFIL_7
    JMP NAMFIL_3

;; Gives the next character of a name being read: A = the character at HL, HL past it, E one less, the zero and
;; sign flags set by E.
NAMCHR:
    MOV A,M
    INX H
    DCR E
    RET

;; Finds the block of the file whose number is in the FAC (CONINT).
;;
;; Remarks: The file numbers' blocks are listed from the address at D_FC83; D_FAA2 keeps the number. A file open on
;; a device below 9 goes to RST 7's hook $1E, an internal error unless something takes it.
;;
;; Out:   HL = the file's block, A = its mode, zero = set if the file is closed, carry = set if it is open
;; Errors: Bad file number above MAXFIL
;; Entry: FILIDX = with the number in A
FILFRM:
    CALL CONINT

FILIDX:
    MOV L,A
    LDA MAXFIL
    CMP L
    JC BNERR                            ; above MAXFIL
    MVI H,$00
    SHLD D_FAA2
    DAD H
    XCHG
    LHLD D_FC83
    DAD D
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    MOV A,M
    ORA A
    RZ                                  ; closed
    PUSH H
    LXI D,$0004
    DAD D
    MOV A,M
    CPI $09
    JNC FILIDX_1
    RST 7
    .byte $1E                           ; the hook's offset in the table at $FADA
    JMP IEERR

FILIDX_1:
    POP H
    MOV A,M
    ORA A
    STC
    RET

;; Reads a file number, with or without its #, makes its file the current one (PTRFIL), calls RST 7's hook $0C,
;; and leaves the text pointer under the return address.
;;
;; In:    HL = the text, at the number
;; Out:   HL = the file's block, A = its mode
;; Errors: Bad file number, and File not open (CFERR) for a closed file
;; Entry: FILCUR_1 = with the number in A
FILCUR:
    DCX H
    RST 2
    CPI $23
    CZ CHRGTR                           ; skip the #
    CALL GETBYT
    XTHL                                ; the text pointer under the return
    PUSH H

FILCUR_1:
    CALL FILIDX
    JZ CFERR                            ; not open
    SHLD PTRFIL
    RST 7
    .byte $0C                           ; the hook's offset in the table at $FADA
    RET
