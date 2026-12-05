;; MODEL 100 ROM: LIST AND LLIST, PEEK AND POKE
;;
;; Microsoft's LIST, in MBASIC's form (Mbasic/List.asm), and BUFLIN, in Level II's form (Level2.asm), which is the
;; Model III's and watches for quotes, DATA and remarks. Then DEL, which deletes lines, PEEK and POKE, and FRMQNT
;; and FRQINT, which read an address from -32768 to 65535, as MBASIC's do.
;;
;; Runs at $113B-$12CA. Model100.asm describes the ROM as a whole and how it is named.

;; LLIST: lists the program to the printer, setting PRTFLG and going on as LIST does.
;;
;; In:    HL = the text after LLIST, zero = set at the end of the statement
ST_LLIST:
    MVI A,$01                           ; output to the printer
    STA PRTFLG

;; LIST: prints the program, or a range of its lines.
;;
;; Remarks: Drops NEWSTT's return address: LIST ends at LSTEND, past the range or at the program's end. D_FABA
;; keeps the first line listed, and D_FABC the next line to list.
;;
;; In:    HL = the text after LIST, zero = set at the end of the statement
ST_LIST:
    POP B                               ; drop the return to NEWSTT
    CALL SCNLIN                         ; BC = the first line, the last line number stacked
    PUSH B
    MOV H,B
    MOV L,C
    SHLD D_FABA                         ; the first line listed

;; Prints the line at the top of the stack, and the lines after it up to the number under it.
;;
;; Remarks: BREAK stops it and Control-S pauses it (ISCNTC), unless the output goes to a file.
LIST4:
    LXI H,$FFFF                         ; BREAK must not set up CONT
    SHLD CURLIN
    POP H                               ; HL = the line
    SHLD D_FABC                         ; the next line to list
    POP D                               ; DE = the last line number
    MOV C,M                             ; BC = the link to the next line
    INX H
    MOV B,M
    INX H
    MOV A,B
    ORA C                               ; a zero link ends the program
    JZ LSTEND
    CALL ISFLIO                         ; output to a file?
    CZ ISCNTC                           ; no: BREAK stops, Control-S pauses
    PUSH B                              ; keep the link
    MOV C,M                             ; BC = the line's number
    INX H
    MOV B,M
    INX H
    PUSH B
    XTHL                                ; HL = the line number, the text stacked
    XCHG                                ; HL = the last line number, DE = this one
    RST 3                               ; COMPAR: past the range?
    POP B                               ; BC = the text
    JC LIST4_1
    XTHL                                ; stack the last line number, HL = the link
    PUSH H
    PUSH B
    XCHG                                ; HL = the line number
    SHLD DOT                            ; the current line for EDIT and LIST .
    CALL LINPRT                         ; print the line number
    POP H                               ; HL = the line's text
    MOV A,M
    CPI $09                             ; a Tab after the number needs no space
    JZ NOSPAL
    MVI A,' '
    RST 4

NOSPAL:
    CALL BUFLIN                         ; expand the line into BUF
    LXI H,BUF
    CALL LISPRT
    CALL CRDO                           ; end the line
    JMP LIST4

LIST4_1:
    POP B                               ; drop this line's link to the next

;; Ends LIST: goes to L_5E82 when D_F651, EDIT's flag, is set; otherwise sends $1A, the end mark of a file LIST
;; writes, and goes to Ok.
LSTEND:
    LDA D_F651                          ; EDIT's flag: set by ST_EDIT
    ANA A
    JNZ L_5E82
    MVI A,$1A                           ; the end mark
    RST 4
    JMP READY

;; Prints the text at HL, up to a zero, as a line from BUFLIN.
;;
;; In:    HL = the text
;; Out:   HL = the zero at its end
LISPRT:
    MOV A,M
    ORA A
    RZ
    RST 4                               ; OUTDO
    INX H
    JMP LISPRT

;; Expands the crunched line at HL into BUF, spelling out its reserved words.
;;
;; Remarks: At most 255 characters are stored; a longer line is cut short. DORES says where the line is: bit 0 =
;; inside quotes, bit 1 = inside DATA, bit 2 = inside a remark. A token inside any of them is copied as it is,
;; and a colon outside quotes ends DATA. CRUNCH's :REM before an apostrophe, and its colon before ELSE, are taken
;; back. This is the Model III's BUFLIN (CPATC1 to RESEXP in Level2.asm, for the Model III).
;;
;; In:    HL = the line's text, after its link and number
;; Out:   BUF = the line, ending in a zero unless it is cut short
BUFLIN:
    LXI B,BUF                           ; BC = where to store
    MVI D,$FF                           ; D = the room left
    XRA A
    STA DORES                           ; not in quotes, DATA or a remark
    JMP PLOOP2

PLOOP:
    INX B
    DCR D
    RZ                                  ; BUF is full

PLOOP2:
    MOV A,M
    INX H
    ORA A
    STAX B                              ; stored as it is
    RZ                                  ; the zero ends the line
    CPI '"'                             ; a quote
    JNZ PLOOP2_1
    LDA DORES
    XRI $01                             ; inside quotes, or out
    STA DORES
    MVI A,'"'

;; Notes the end of DATA at a colon outside quotes.
PLOOP2_1:
    CPI ':'
    JNZ NTEMBL
    LDA DORES
    RAR
    JC QTCOLN                           ; inside quotes: nothing ends
    RAL
    ANI $FD                             ; DATA ends
    STA DORES

QTCOLN:
    MVI A,':'

;; Copies a token as it is inside quotes, DATA or a remark, or expands it; drops the :REM before an
;; apostrophe.
;;
;; In:    A = the byte, HL = past it, BC = where it was stored, D = the room left
NTEMBL:
    ORA A
    JP PLOOP                            ; not a token
    LDA DORES
    RAR
    JC PLOOP                            ; inside quotes
    DCX H                               ; HL = the token
    RAR
    RAR
    JNC CHKDRS                          ; not inside a remark
    MOV A,M
    CPI TK_APOSTROPHE
    PUSH H
    PUSH B
    LXI H,NOSNGQ                        ; a token inside a remark is copied as it is
    PUSH H
    RNZ                                 ; to NOSNGQ
    DCX B                               ; an apostrophe: look back for :REM
    LDAX B
    CPI 'M'
    RNZ
    DCX B
    LDAX B
    CPI 'E'
    RNZ
    DCX B
    LDAX B
    CPI 'R'
    RNZ
    DCX B
    LDAX B
    CPI ':'
    RNZ
    POP PSW                             ; :REM is there: drop NOSNGQ and BC's copy
    POP PSW
    POP H                               ; HL = the token
    INR D                               ; the four characters are room again
    INR D
    INR D
    INR D
    JMP RESEXP

;; Copies a token inside a remark as it is.
NOSNGQ:
    POP B
    POP H
    MOV A,M                             ; the byte again

PLOOP3:
    INX H
    JMP PLOOP

;; Notes that a DATA statement has started.
;;
;; Out:   A = 0
DATSET:
    LDA DORES
    ORI $02                             ; inside DATA

SETDRS:
    STA DORES
    XRA A                               ; A = 0
    RET

;; Notes that a remark has started.
;;
;; Out:   A = 0
REMSET:
    LDA DORES
    ORI $04                             ; inside a remark
    JMP SETDRS

;; Copies a token inside DATA as it is; otherwise notes DATA and REM and expands it.
CHKDRS:
    RAL
    JC PLOOP3                           ; inside DATA: copied as it is
    MOV A,M
    CPI TK_DATA
    CZ DATSET
    CPI TK_REM
    CZ REMSET

;; Stores the reserved word whose token is at HL, after taking back ELSE's colon.
RESEXP:
    MOV A,M
    INX H
    CPI TK_ELSE
    CZ DCXBRT                           ; take back the colon before ELSE
    SUI $7F                             ; E = the token's number, from 1
    PUSH H
    MOV E,A
    LXI H,RESLST                        ; the reserved words, in token order

LOPRES:
    MOV A,M
    INX H
    ORA A                               ; each word's first letter has bit 7 set
    JP LOPRES
    DCR E                               ; count down to the token's word
    JNZ LOPRES

    ANI $7F                             ; its first letter

MORPUR:
    STAX B
    INX B
    DCR D
    JZ PPSWRT                           ; BUF is full
    MOV A,M
    INX H
    ORA A
    JP MORPUR                           ; up to the next word's first letter
    POP H
    JMP PLOOP2                          ; on with the line

;; Deletes a line, or lines, by moving the rest of the program and the files after it down over them.
;;
;; In:    BC = the first byte to delete, HL = the first byte after them
;; Out:   BC = HL = the new VARTAB, DE = the old VARTAB, ARYTAB = STREND = the new VARTAB
DEL:
    XCHG                                ; DE = the first byte after them
    LHLD VARTAB                         ; HL = the end

MLOOP:
    LDAX D
    STAX B
    INX B
    INX D
    RST 3                               ; COMPAR: up to VARTAB
    JNZ MLOOP
    MOV H,B
    MOV L,C
    SHLD VARTAB                         ; the new end
    SHLD ARYTAB
    SHLD STREND
    RET

;; PEEK(address): the byte at the address.
;;
;; In:    FAC = the address, -32768 to 65535
;; Out:   FAC = the byte
FN_PEEK:
    CALL FRQINT                         ; HL = the address
    MOV A,M
    JMP SNGFLT                          ; A as the FAC's number

;; POKE address, byte: stores the byte at the address.
;;
;; In:    HL = the text after POKE
ST_POKE:
    CALL FRMQNT                         ; DE = the address
    PUSH D
    RST 1
    .byte ','                           ; SYNCHR
    CALL GETBYT                         ; A = the byte
    POP D
    STAX D
    RET

;; Evaluates the expression at HL as an address from -32768 to 65535.
;;
;; In:    HL = the text
;; Out:   DE = the address, HL = the text after the expression
;; Errors: Overflow outside -32768 to 65535
FRMQNT:
    CALL FRMEVL
    PUSH H
    CALL FRQINT
    XCHG                                ; DE = the address
    POP H
    RET

;; Makes the FAC an integer address, taking 32768 to 65535 for the addresses -32768 to -1 stand for.
;;
;; Remarks: A single or double from 32768 to 65535 has 65536 subtracted before FN_CINT makes it an integer. The
;; constants are single precision BCD: 32768, 65536 and -65536.
;;
;; In:    FAC = the number
;; Out:   HL = the integer
;; Errors: Overflow outside -32768 to 65535
FRQINT:
    LXI B,FN_CINT                       ; FN_CINT when done
    PUSH B
    RST 5                               ; GETYPE
    RM                                  ; an integer already
    RST 6                               ; SIGN
    RM                                  ; negative: FN_CINT gives the error, or the number
    CALL FN_CSNG
    LXI B,$3245                         ; 32768
    LXI D,$8076
    CALL L_3498                         ; single compare
    RC                                  ; below it: FN_CINT as it is
    LXI B,$6545                         ; 65536
    LXI D,$6053
    CALL L_3498
    JNC OVERR                           ; 65536 and above
    LXI B,$65C5                         ; -65536
    LXI D,$6053
    JMP L_37F4                          ; single add, then FN_CINT
