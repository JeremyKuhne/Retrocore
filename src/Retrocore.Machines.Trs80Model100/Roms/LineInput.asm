;; MODEL 100 ROM: INLIN, THE LINE EDITOR THAT READS TYPED LINES
;;
;; The Model 100's own INLIN, not Microsoft's: it reads a typed line with its own editing keys, or a line of the
;; file a LOAD is reading (INLFIL). DIMCON, DIM's comma check, follows it.
;;
;; Runs at $4644-$478A. Model100.asm describes the ROM as a whole and how it is named.

;; Reads a line into BUF, ending it with a zero: from the keyboard, or from the file a LOAD is reading.
;;
;; Remarks: The characters are echoed as typed, from the column where the line starts (INLCOL). Backspace, left
;; arrow and DEL erase the last character; Control-U and Control-X erase the line; Tab is kept; Control-C ends with
;; carry set (one that stops a paste is only skipped); Return ends the line. Other control characters are ignored,
;; and past 254 characters the beeper sounds. On the Tandy 102, BUFCOM also puts a comma at BUFMIN at Return.
;;
;; Out:   HL = BUFMIN, BUF less 1, carry = set for Control-C
INLIN:
    CALL ISFLIO                         ; a file to read?
    JNZ INLFIL
    LDA CSRX                            ; the column the line starts at
    STA INLCOL
    LXI D,BUF
    MVI B,$01                           ; B = the count plus one

;; Reads the next key and handles it, returning here after each.
;;
;; In:    DE = the next place in BUF, B = the count of characters in it, plus one
INLINC:
    CALL CHGET                          ; carry: Control-C ended a paste, skipped
    LXI H,INLINC                        ; each key returns here
    PUSH H
    RC
    CPI $7F                             ; DEL erases
    JZ INLBS
    CPI ' '
    JNC GOODCH                          ; a printing character
    LXI H,INLCTL-2                      ; the control keys
    MVI C,$07                           ; seven of them
    JMP TBLJMP                          ; the key's routine, if it has one

;; INLIN's control keys and their routines, which TBLJMP searches.
INLCTL:
    DISPATCH $03, INLBRK
    DISPATCH $08, INLBS
    DISPATCH $09, INLTAB
    DISPATCH $0D, INLEND
    DISPATCH $15, INLCAN
    DISPATCH $18, INLCAN
    DISPATCH $1D, INLBS

;; Ends the line at Control-C: prints ^C, empties BUF, and returns with carry set.
;;
;; Out:   HL = BUFMIN, carry = set
INLBRK:
    POP H                               ; drop the return to INLINC
    MVI A,'^'
    RST 4
    MVI A,'C'
    RST 4
    CALL CRLF
    LXI H,BUF                           ; an empty line
    MVI M,$00
    DCX H                               ; HL = BUFMIN
    STC                                 ; carry: Control-C
    RET

;; Ends the line at Return.
;;
;; Out:   HL = BUFMIN, carry = clear
INLEND:
    POP H                               ; drop the return to INLINC
    CALL CRLF
    XRA A
    STAX D                              ; the line's zero

.if MODEL = 100
    LXI H,BUFMIN                        ; carry clear
.else
    JMP BUFCOM                          ; a comma at BUFMIN, then HL = BUFMIN
.endif

    RET

;; Erases the last character: drops it from BUF, then backs the cursor up with DEL to the column it started at.
;;
;; Out:   carry = set if BUF is empty or the cursor reaches the screen's top left
INLBS:
    MOV A,B
    DCR A
    STC                                 ; empty: nothing to erase
    RZ
    DCR B
    DCX D                               ; drop the last character
    CALL INLPOS                         ; A = the column it started at

INLBS_1:
    PUSH PSW
    MVI A,$7F                           ; DEL backs the cursor up and erases
    RST 4
    LHLD CSRY                           ; L = the row, H = the column
    DCR L
    DCR H
    MOV A,H
    ORA L
    JZ INLBS_2                          ; the screen's top left
    LXI H,CSRX
    POP PSW
    CMP M                               ; back at the character's column?
    JNZ INLBS_1
    RET

INLBS_2:
    POP PSW
    STC
    RET

;; Erases the whole line, for Control-U and Control-X, or back to the screen's top left.
INLCAN:
    CALL INLBS                          ; erase a character
    JNC INLCAN                          ; until the line is empty or the screen's top
    RET

;; Stores a Tab.
INLTAB:
    MVI A,$09                           ; a Tab

;; Stores and echoes the character in A, or sounds the beeper if BUF is full.
;;
;; In:    A = the character, DE = the next place in BUF, B = the count, plus one
GOODCH:
    INR B                               ; one more
    JZ GOODCH_1                         ; B wraps: BUF is full
    RST 4                               ; OUTDO: echo it
    STAX D                              ; store it
    INX D
    RET

GOODCH_1:
    DCR B
    JMP ST_BEEP                         ; sound the beeper

;; Works out the cursor's column after the line's first B-1 characters, where the next one starts, counting a Tab to
;; the column after the next multiple of 8 (columns 9, 17, ..., counting from 1) and a wrap past LINLEN.
;;
;; In:    B = the count, plus one
;; Out:   A = the column
;; Keeps: BC, DE
INLPOS:
    PUSH B
    LDA INLCOL                          ; the line's starting column
    DCR B
    JZ INLPOS_4                         ; no characters
    MOV C,A
    LXI H,BUF                           ; the line's first character

INLPOS_1:
    INR C                               ; one column more
    MOV A,M
    CPI $09                             ; a Tab?
    JNZ INLPOS_2
    MOV A,C
    DCR A
    ANI $07                             ; on to the next multiple of 8
    JNZ INLPOS_1

INLPOS_2:
    LDA LINLEN                          ; past the line's length?
    CMP C
    JNC INLPOS_3
    MVI C,$01                           ; wrapped to the next line's first column

INLPOS_3:
    INX H
    DCR B
    JNZ INLPOS_1
    MOV A,C

INLPOS_4:
    POP B
    RET

;; Reads a line from the file at PTRFIL, for LOAD, up to a carriage return or 256 characters, keeping Tabs and
;; dropping other control characters.
;;
;; Remarks: For a RAM file (byte 4 of its control block is $F8, RAM:'s code), it prints a carriage return and " Wait "
;; (WAIMSG, which runs into WAITXT), in reverse video every other line, as each line is read. At the file's end with
;; no characters it closes the file, then runs the program when RUNFLG, which RUN and LOAD's ,R set, is nonzero;
;; otherwise it goes to L_5EBA when D_F651, EDIT's flag, is nonzero, or to Ok.
;;
;; Out:   HL = BUFMIN
INLFIL:
    LHLD PTRFIL                         ; the file's control block
    PUSH H
    INX H
    INX H
    INX H
    INX H
    MOV A,M                             ; its device
    SUI $F8                             ; RAM:?
    JNZ INLFIL_1
    MOV L,A
    MOV H,A
    SHLD PTRFIL                         ; output to the screen for now
    LXI H,DLPTR
    INR M                               ; lines read, in DLPTR's low byte, borrowed
    MOV A,M
    RRC                                 ; every other line
    CNC ENTREV
    LXI H,WAIMSG
    CALL STROUT                         ; a carriage return and " Wait "
    CALL EXTREV

INLFIL_1:
    POP H
    SHLD PTRFIL                         ; the file back
    MVI B,$00                           ; B counts to 256
    LXI H,BUF

INLFIL_2:
    XRA A
    STA FILNUM
    STA FILNUM+1
    CALL INDSKC                         ; A = the next character, carry at the end
    JC INLFIL_5
    MOV M,A                             ; store it
    CPI Ascii::CR                       ; a carriage return ends the line
    JZ INLFIL_4
    CPI $09                             ; Tabs are kept
    JZ INLFIL_3
    CPI ' '
    JC INLFIL_2                         ; other control characters are dropped

INLFIL_3:
    INX H
    DCR B
    JNZ INLFIL_2

INLFIL_4:
    XRA A
    MOV M,A                             ; the line's zero
    LXI H,BUFMIN
    RET

INLFIL_5:
    MOV A,B
    ANA A
    JNZ INLFIL_4                        ; a last line without its carriage return
    LDA LODFLG
    ANI $80                             ; keep only bit 7: bit 0 clear for the close
    STA LODFLG
    CALL PRGFIN                         ; close the file
    MVI A,$0D
    RST 4
    CALL ERAEOL                         ; erase to the end of the line
    LDA RUNFLG                          ; run it?
    ANA A
    JZ INLFIL_6
    CALL RUNC                           ; clear, and run it
    JMP NEWSTT

INLFIL_6:
    LDA D_F651                          ; EDIT's flag
    ANA A
    JNZ L_5EBA
    JMP STPRDY                          ; Ok

;; Goes on to DIM's next array after a comma, or returns at the end of the statement.
;;
;; Remarks: ST_DIM pushes it as the return address of each array it makes. After the comma it falls into ST_DIM,
;; which Model100.asm includes next.
;;
;; In:    HL = the text after an array's dimensions
;; Errors: Syntax error for anything but a comma
DIMCON:
    DCX H
    RST 2                               ; CHRGTR
    RZ                                  ; the end of the statement
    RST 1
    .byte ','                           ; SYNCHR
