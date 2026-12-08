;; MODEL 100 ROM: THE KEYBOARD QUEUE, POWER, THE CASSETTE'S MOTOR AND BYTES, AND THE DEVICES' DRIVERS
;;
;; Runs at $12CB-$19AA. Model100.asm describes the ROM as a whole and how it is named.

;; Waits for the next character and takes it (KEYGET): a function key's text, the paste buffer's or a key's, with the
;; cursor shown while it waits.
;;
;; Out:   A = the character, carry = set for a key that TELCOM or TEXT handles itself (TELCOM's function keys, $F8
;;   to $FF, and TEXT's PASTE, with A meaningless) and for CTRL-C stopping a paste (A = 3)
;; Keeps: BC, DE, HL
CHGET:
    PUSH H
    PUSH D
    PUSH B
    CALL KEYGET
    JMP POPBDH

;; Takes the next character typed: the next of a function key's text while one is being typed (FNKPTR, whose high
;; byte is 0 when none is), or else PSTCHR's.
;;
;; Remarks: The hook at offset $04 (HOOK) can take it over. FNKPTR's high byte is cleared at the text's last
;; character.
;;
;; Out:   A = the character, carry = as CHGET's
KEYGET:
    RST 7
    .byte $04                           ; the hook's offset in the table at $FADA
    LHLD FNKPTR
    INR H
    DCR H
    JZ PSTCHR
    MOV B,M
    MOV A,B
    ORA A
    JZ KEYGET_1
    INX H
    MOV A,M
    ORA A
    JNZ KEYGET_2

KEYGET_1:
    MOV H,A

KEYGET_2:
    SHLD FNKPTR
    MOV A,B
    RET

;; PASTE: starts typing the paste buffer, the text whose address is in PSTADR, from its start, unless TEXT handles the
;; key itself (bit 7 of FNKMOD).
;;
;; Remarks: PSTPTR is the offset of the next character, or $FFFF when nothing is being pasted; PSTLST is the last one
;; typed, and after a carriage return the files are relinked (LNKFIL), since entering the line may have moved them.
;; The paste ends at the ^Z that closes the buffer, after the character before it, or when CTRL-C is pressed (KEYX).
;;
;; Out:   A = the character, carry = set when TEXT handles PASTE (A meaningless), or for CTRL-C stopping a paste
;;   (A = 3)
;; Entry: PSTCHR = types the paste buffer's next character or, with nothing being pasted, takes a key (KEYWT)
PSTKEY:
    LDA FNKMOD
    ADD A
    RC
    LXI H,$0000
    SHLD PSTPTR
    MVI A,$0D
    STA PSTLST

PSTCHR:
    LHLD PSTPTR
    MOV A,L
    ANA H
    INR A
    JZ KEYWT
    PUSH H
    LDA PSTLST
    CPI $0D
    CZ LNKFIL
    LHLD PSTADR
    POP D
    DAD D
    MOV A,M
    STA PSTLST
    MOV B,A
    CPI $1A
    MVI A,$00
    JZ PSTCHR_1
    CALL KEYX
    JC PSTCHR_1
    INX H
    MOV A,M
    XCHG
    INX H
    SHLD PSTPTR
    CPI $1A
    MOV A,B
    STC
    CMC
    RNZ

PSTCHR_1:
    LXI H,$FFFF
    SHLD PSTPTR
    RET

;; Takes a key, waiting with the cursor shown (KEYCON) when none waits, and acts on the special keys: PASTE (PSTKEY),
;; SHIFT+PRINT, which types the text whose address is in SPRTXT, PRINT (PRTLCD), LABEL (LBLKEY), and F1 to F8, which
;; type their texts, 16 bytes each from $F789 (4 bytes in while TEXT runs).
;;
;; Remarks: KEYWAT is $FF while it waits. A request from the power-off timer (PWRDUE) turns the power off instead
;; (PWRREQ), returning A = 0 after the power comes back, and each key reloads the timer (PWRRLD). In TELCOM (bit 6 of
;; FNKMOD) a function key is returned as $F8 to $FF with carry set; the codes after PASTE return A = 0, and PRINT and
;; LABEL return what PRTLCD, ERAFNK or DSPFNK leave in A.
;;
;; Out:   A = the character, carry = set for TELCOM's function keys, TEXT's PASTE (A meaningless) and CTRL-C
;;   stopping a paste
KEYWT:
    CALL CHSNS
    JNZ KEYWT_2
    CALL KEYCON
    MVI A,$FF
    STA KEYWAT

KEYWT_1:
    CALL CHSNS
    JZ KEYWT_1
    XRA A
    STA KEYWAT
    CALL KEYCOF

KEYWT_2:
    LXI H,PWRDUE
    MOV A,M
    ANA A
    JNZ PWRREQ
    CALL PWRRLD
    CALL KYREAD
    RNC
    SUI $0B
    JZ PSTKEY
    JNC PWRREQ_1
    INR A
    JZ KEYWT_4
    INR A
    JZ PRTLCD
    INR A
    JZ LBLKEY
    MOV E,A
    LDA FNKMOD
    ADD A
    ADD A
    MOV A,E
    RC
    MVI D,$FF
    XCHG
    DAD H
    DAD H
    DAD H
    DAD H
    LXI D,FNKTXT+8*16                   ; HL = 16 times key - $100: F1 ($F8) at FNKTXT
    DAD D
    LDA FNKMOD
    ANA A
    JP KEYWT_3
    INX H
    INX H
    INX H
    INX H

KEYWT_3:
    SHLD FNKPTR
    JMP KEYGET

KEYWT_4:
    LHLD SPRTXT
    JMP KEYWT_3

;; LABEL: erases the function keys' line if it is shown, or shows it (DSPFNK), unless LBLENA is 0.
;;
;; Entry: LBLSET = erases the line when zero is set (ERAFNK), or shows it
LBLKEY:
    LDA LBLENA
    ANA A
    RZ
    LDA SYSLIN
    XRI $FF

LBLSET:
    JZ ERAFNK
    JMP DSPFNK

;; Turns the power off (PWROFF) because the power-off timer ran out (PWRDUE), reloading the timer from PWRSET for when
;; it comes back on.
;;
;; In:    HL = PWRDUE
;; Out:   A = 0
PWRREQ:
    DI
    MVI M,$00
    LDA PWRSET
    DCX H
    MOV M,A
    CALL PWROFF

PWRREQ_1:
    XRA A
    RET

;; Shows the cursor while a key is awaited, unless it is on already, keeping its state in CSRSAV.
KEYCON:
    LDA CSRFLG
    STA CSRSAV
    ANA A
    RNZ
    CALL CURSON
    JMP ESCRSM

;; Hides the cursor again after the key, unless it was on before (CSRSAV).
KEYCOF:
    LDA CSRSAV
    ANA A
    RNZ
    CALL CUROFF
    JMP ESCRSM

;; Tells whether a character waits: a function key's text being typed, a power-off request (PWRDUE), the paste
;; buffer being typed, or a key (KEYX).
;;
;; Remarks: The hook at offset $06 (HOOK) can take over the keyboard's part.
;;
;; Out:   zero = set if none waits; for a key, carry = set for CTRL-C (KEYX)
CHSNS:
    LDA FNKPTR+1
    ANA A
    RNZ
    LDA PWRDUE
    ANA A
    RNZ
    PUSH H
    LHLD PSTPTR
    MOV A,L
    ANA H
    INR A
    POP H
    RNZ
    RST 7
    .byte $06                           ; the hook's offset in the table at $FADA
    JMP KEYX

;; Checks for BREAK while a program runs: CTRL-C stops it (ST_STOP), emptying the keyboard's queue; CTRL-S pauses,
;; with the cursor shown, until CTRL-S again or CTRL-C.
ISCNTC:
    CALL BRKCHK
    RZ
    CPI $03
    JZ ISCNTC_2
    CPI $13
    RNZ
    CALL KEYCON

ISCNTC_1:
    CALL BRKCHK
    CPI $13
    JZ KEYCOF
    CPI $03
    JNZ ISCNTC_1
    CALL KEYCOF

ISCNTC_2:
    XRA A
    STA KBCNT
    JMP ST_STOP

;; POWER: POWER CONT (PWRCON), POWER OFF, POWER OFF,RESUME (PWROFF) or POWER n (PWRNUM).
;;
;; Remarks: POWER OFF turns the power off at once (PWRHLT), so the next power-on starts at the menu.
;;
;; In:    A = the character after POWER, the CONT or OFF token or n's first, HL = its address
ST_POWER:
    SUI TK_CONT
    JZ PWRCON
    CPI TK_OFF-TK_CONT
    JNZ PWRNUM
    RST 2
    JZ PWRHLT
    RST 1
    .byte ','                           ; SYNCHR
    RST 1
    .byte TK_RESUME                     ; SYNCHR
    JNZ SNERR
    JMP PWROFF

;; The power failure's interrupt (TRAP, through the jump at $F602): turns the power off, saving the state for a
;; resume (PWROFF), or at once (PWRHLT) while a key is awaited (KEYWAT) or after a first failure, which sets KEYWAT to
;; 1.
PWRFAL:
    PUSH PSW
    LDA KEYWAT
    ANA A
    MVI A,$01
    STA KEYWAT
    JNZ PWRHLT
    POP PSW

;; Turns the power off so that the next power-on resumes here: AF, BC, DE and HL are pushed, the stack pointer is kept
;; in PWRSP and PWRMRK is set to $9C0B, which the cold start (COLD) checks before it returns to the caller through
;; POPALL, or goes back to drawing a character (DRWCHR_4).
;;
;; Entry: PWRHLT = turns the power off at once, by bit 4 of port $BA, and halts
PWROFF:
    DI
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    LXI H,$0000
    DAD SP
    SHLD PWRSP
    LXI H,$9C0B
    SHLD PWRMRK

PWRHLT:
    DI
    IN $BA
    ORI $10
    OUT $BA
    HLT

;; POWER CONT: turns the power-off timer off (PWRSET and PWRCNT = 0, PWRDUE = 0).
PWRCON:
    CALL SETPWR
    STA PWRDUE
    RST 2
    RET

;; POWER n: the power-off time, n from 10 to 255 tenths of a minute.
;;
;; Errors: Illegal function call for n below 10 or above 255
PWRNUM:
    CALL GETBYT
    CPI $0A
    JC FCERR

;; Sets the power-off time and its timer (PWRSET, PWRCNT) to A.
;;
;; In:    A = the time, in tenths of a minute, or 0 for none
;; Keeps: A, BC, DE, HL
SETPWR:
    STA PWRSET
    STA PWRCNT
    RET

;; Sends the character in A to the printer (PRINTR), without expanding a TAB; LPTOK is $FF once the printer has
;; taken it.
;;
;; Remarks: The hook at offset $0A (HOOK) can take it over.
;;
;; In:    A = the character
;; Errors: I/O error when SHIFT+BREAK stops the wait for the printer
PNOTAB:
    RST 7
    .byte $0A                           ; the hook's offset in the table at $FADA
    CALL PRINTR
    JNC PNOTAB_1
    XRA A
    STA LPTOK
    JMP IOERR

PNOTAB_1:
    PUSH PSW
    MVI A,$FF
    STA LPTOK
    CALL PWRRLD
    POP PSW
    RET

;; Turns the cassette's motor on (CTON) and reads a leader and its sync byte (SYNCR).
;;
;; Errors: I/O error, with the motor off, when SHIFT+BREAK stops it
CASRDL:
    CALL CTON
    CALL SYNCR
    RNC

;; Turns the cassette's motor off (CTOFF) and gives an I/O error.
;;
;; Entry: IOERR = gives the I/O error only
CTOERR:
    CALL CTOFF

IOERR:
    MVI E,ERR_IO
    JMP ERROR

;; Turns the cassette's motor on (CTON), waits about two thirds of a second for it to reach speed, and writes a
;; leader and its sync byte (SYNCW).
;;
;; Out:   carry = set if SHIFT+BREAK is down
CASWRL:
    CALL CTON
    LXI B,$0000

CASWRL_1:
    DCX B
    MOV A,B
    ORA C
    JNZ CASWRL_1
    JMP SYNCW

;; Turns the cassette's motor on, with interrupts off while the cassette is used.
;;
;; Entry: CTOFF = turns the motor off and interrupts back on
CTON:
    DI
    .byte $11                           ; LXI D,$1EFB: skips the next two bytes

CTOFF:
    EI
    MVI E,$00
    JMP CASMTR

;; Reads a byte from the cassette (DATAR), adding it to the checksum in C.
;;
;; In:    C = the checksum
;; Out:   A = the byte, C = the checksum
;; Errors: I/O error, with the motor off, when SHIFT+BREAK stops it
;; Keeps: B, DE, HL
CASIN:
    PUSH D
    PUSH H
    PUSH B
    CALL DATAR
    JC CTOERR
    MOV A,D
    POP B
    ADD C
    MOV C,A
    MOV A,D
    POP H
    POP D
    RET

;; Writes the byte in A to the cassette (DATAW), adding it to the checksum in C.
;;
;; In:    A = the byte, C = the checksum
;; Out:   C = the checksum
;; Errors: I/O error, with the motor off, when SHIFT+BREAK stops it
;; Keeps: B, DE, HL
CSOUT:
    PUSH D
    PUSH H
    MOV D,A
    ADD C
    MOV C,A
    PUSH B
    MOV A,D
    CALL DATAW
    JC CTOERR
    POP B
    POP H
    POP D
    RET

;; LCD:'s driver: its open (LCDOPN), close (CLSFIN) and output (LCDOUT) routines.
;;
;; Remarks: Each device's table lists its routines in the order open, close, output, input and put back a character;
;; DEVCAL (Disk.asm) dispatches them, with HL = the file's block. A file's block holds its mode at +0 (1 input, 2
;; output; RAM: opens an append as output, the others refuse it), its device at +4 ($F8 to $FF, DEVTAB), its buffer's
;; count at +6 and the buffer, 256 bytes, from +9.
LCDDEV:
    .word LCDOPN                        ; the driver's routine 0
    .word CLSFIN                        ; the driver's routine 1
    .word LCDOUT                        ; the driver's routine 2

;; LCD:'s and LPT:'s open: output only.
;;
;; In:    HL = the file's block, E = the mode
;; Errors: Bad file name for a mode other than output
;; Entry: OPNFIN = ends an open: PTRFIL = the block, the mode stored in it, and returns with AF and HL taken from the
;;   stack
LCDOPN:
    MVI A,$02
    CMP E
    JNZ NMERR

OPNFIN:
    SHLD PTRFIL
    MOV M,E
    POP PSW
    POP H
    RET

;; LCD:'s output: shows the character on the stack (DSP_1).
;;
;; Entry: DEVDON = ends an output: reloads the power-off timer (PWRRLD), and returns with AF, BC, DE and HL from the
;;   stack
LCDOUT:
    POP PSW
    PUSH PSW
    CALL DSP_1

DEVDON:
    CALL PWRRLD

;; Returns with AF, BC, DE and HL taken from the stack, in that order.
;;
;; Entry: POPBDH = returns with BC, DE and HL from the stack
POPALL:
    POP PSW

POPBDH:
    POP B
    POP D
    POP H
    RET

;; CRT:'s driver: its open (CRTOPN), close (CLSFIN) and output (CRTOUT) routines.
CRTDEV:
    .word CRTOPN                        ; the driver's routine 0
    .word CLSFIN                        ; the driver's routine 1
    .word CRTOUT                        ; the driver's routine 2

;; CRT:'s open: through the hook at offset $40 (HOOK), for an external screen; an Illegal function call unless one is
;; set.
CRTOPN:
    RST 7
    .byte $40                           ; the hook's offset in the table at $FADA

;; CRT:'s output: through the hook at offset $44 (HOOK); an Illegal function call unless one is set.
CRTOUT:
    RST 7
    .byte $44                           ; the hook's offset in the table at $FADA

;; RAM:'s driver: its open (RAMOPN), close (RAMCLS), output (RAMOUT), input (RAMIN) and put-back (RAMBAK)
;; routines.
;;
;; Remarks: A RAM file's block also holds, at +2, the address of its directory entry's start address, and at +7 the
;; offset in the file of the next block of 256 bytes.
RAMDEV:
    .word RAMOPN                        ; the driver's routine 0
    .word RAMCLS                        ; the driver's routine 1
    .word RAMOUT                        ; the driver's routine 2
    .word RAMIN                         ; the driver's routine 3
    .word RAMBAK                        ; the driver's routine 4

;; RAM:'s open: the DO file FILNAM names, marked open in its directory entry (bit 1), for output from its start,
;; replacing it or making it (MAKTXT), for append from its end, or for input from its start.
;;
;; Remarks: While EDIT runs (EDTFLG), input reads EDIT's own directory entry, $F9AF, instead of FILNAM's file.
;;
;; In:    HL = the file's block, E = the mode
;; Errors: File already open, File not found for input, Bad file name for an extension other than DO, Out of
;;   memory or Directory full when making the file (MAKTXT)
RAMOPN:
    PUSH H
    PUSH D
    INX H
    INX H
    PUSH H
    MOV A,E
    CPI $01
    JZ RAMOPN_4
    CPI $08
    JZ RAMOPN_5

RAMOPN_1:
    CALL MAKTXT
    JC RAMOPN_7
    PUSH D
    CALL STKINC
    POP D

RAMOPN_2:
    LXI B,$0000

RAMOPN_3:
    POP H
    LDAX D
    ANI $02
    JNZ AOERR
    LDAX D
    ORI $02
    STAX D
    INX D
    MOV M,E
    INX H
    MOV M,D
    INX H
    INX H
    INX H
    MVI M,$00
    INX H
    MOV M,C
    INX H
    MOV M,B
    POP D
    POP H
    JMP OPNFIN

RAMOPN_4:
    LDA EDTFLG
    ANA A
    LXI H,$F9AF
    CZ FNDDO
    JZ FFERR
    XCHG
    CALL RAMPBK
    XRA A
    MOV M,A
    MOV L,A
    MOV H,A
    SHLD LODOFS
    JMP RAMOPN_2

RAMOPN_5:
    POP H
    POP D
    MVI E,$02
    PUSH D
    PUSH H
    CALL LNKFIL
    CALL FNDDO
    JZ RAMOPN_1
    MOV E,L
    MOV D,H
    INX H
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    LXI B,$FFFF

RAMOPN_6:
    MOV A,M
    INX H
    INX B
    CPI $1A
    JNZ RAMOPN_6
    JMP RAMOPN_3

RAMOPN_7:
    LDAX D
    ANI $02
    JNZ AOERR
    XCHG
    CALL KILASC_1
    JMP RAMOPN_1

;; RAM:'s close: clears the file's open mark (RAMUNO), writes what an output file's buffer holds (RAMWR), clears the
;; file's put-back character and ends the close (CLSFIN).
;;
;; In:    HL = the file's block
RAMCLS:
    PUSH H
    CALL RAMUNO
    POP H
    CALL BUFCNT
    CNZ RAMWR
    CALL RAMPBK
    MVI M,$00
    JMP CLSFIN

;; Clears the open mark, bit 1, of the directory entry of the RAM file whose block is at HL.
;;
;; In:    HL = the file's block
;; Out:   HL = the directory entry
;; Keeps: BC, DE
RAMUNO:
    INX H
    INX H
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    DCX H
    MOV A,M
    ANI $FD
    MOV M,A
    RET

;; RAM:'s output: puts the character on the stack in the buffer (BUFPUT), ignoring NUL, ^Z and DEL, and adds the
;; buffer to the file (RAMWR) when it holds 256.
;;
;; In:    HL = the file's block
RAMOUT:
    POP PSW
    PUSH PSW
    LXI B,DEVDON
    PUSH B
    ANA A
    RZ
    CPI $1A
    RZ
    CPI $7F
    RZ
    CALL BUFPUT
    RNZ
    LXI B,$0100
    JMP RAMWR

;; RAM:'s input: the put-back character if there is one (GETBAK), or else the buffer's next character, reading the
;; file's next 256 bytes into the buffer when it is empty.
;;
;; Remarks: ^Z, the file's end, is kept as the put-back character, so that later reads end too.
;;
;; In:    HL = the file's block
;; Out:   A = the character, carry = set at the file's end
RAMIN:
    XCHG
    CALL RAMPBK
    CALL GETBAK
    XCHG
    CALL BUFIDX
    JNZ RAMIN_2
    XCHG
    LHLD FILBF0
    RST 3
    PUSH PSW
    PUSH D
    CNZ LNKFIL
    POP H
    POP PSW
    LXI B,$FFF9
    DAD B
    MOV E,M
    INX H
    MOV D,M
    XCHG
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    JNZ RAMIN_1
    PUSH D
    XCHG
    LHLD LODOFS
    XCHG
    DAD D
    POP D

RAMIN_1:
    XCHG
    INX H
    INX H
    INX H
    INX H
    MOV C,M
    INX H
    MOV B,M
    INR M
    INX H
    XCHG
    DAD B
    MVI B,$00
    CALL CPYMEM
    XCHG
    DCR H
    XRA A

RAMIN_2:
    MOV C,A
    DAD B
    MOV A,M
    CPI $1A
    STC
    CMC
    JNZ INPRET
    CALL RAMPBK
    MOV M,A
    STC
    JMP INPRET

;; RAM:'s put-back: keeps the character in C as the file's put-back character (SETBAK).
RAMBAK:
    CALL RAMPBK
    JMP SETBAK

;; Writes BC bytes from a RAM file's buffer into the file at the block's offset (+7), advancing it: makes room
;; (MAKHOL), moves the FOR loops' addresses past it (STKADJ), copies them and relinks the files (LNKFIL).
;;
;; Remarks: The files are relinked before and after, except for file 0's buffer (FILBF0).
;;
;; In:    HL = the file's buffer, BC = the count, 1 to $100
;; Errors: Out of memory, after closing the file
RAMWR:
    PUSH H
    PUSH B
    PUSH H
    XCHG
    LHLD FILBF0
    RST 3
    CNZ LNKFIL
    POP H
    DCX H
    MOV D,M
    DCX H
    MOV E,M
    XCHG
    POP B
    PUSH B
    PUSH H
    DAD B
    XCHG
    MOV M,E
    INX H
    MOV M,D
    LXI B,$FFFA
    DAD B
    MOV E,M
    INX H
    MOV D,M
    LDAX D
    MOV L,A
    INX D
    LDAX D
    MOV H,A
    POP B
    DAD B
    POP B
    PUSH H
    PUSH B
    CALL MAKHOL
    CNC STKADJ
    POP B
    POP D
    POP H
    JC RAMWR_2
    PUSH H

RAMWR_1:
    MOV A,M
    STAX D
    INX D
    INX H
    DCR C
    JNZ RAMWR_1
    POP D
    LHLD FILBF0
    RST 3
    RZ
    JMP LNKFIL

RAMWR_2:
    LXI B,$FFF7
    DAD B
    MVI M,$00
    CALL RAMUNO
    JMP OMERR

;; Gives the address of the current RAM file's put-back character, in PBKTBL by FILNUM.
;;
;; Out:   HL = the address
;; Keeps: A, BC, DE
RAMPBK:
    PUSH D
    LHLD FILNUM
    LXI D,PBKTBL
    DAD D
    POP D
    RET

;; CAS:'s driver: its open (CASOPN), close (CASCLS), output (CASPUT), input (CASGET) and put-back (CASBAK)
;; routines.
CASDEV:
    .word CASOPN                        ; the driver's routine 0
    .word CASCLS                        ; the driver's routine 1
    .word CASPUT                        ; the driver's routine 2
    .word CASGET                        ; the driver's routine 3
    .word CASBAK                        ; the driver's routine 4

;; CAS:'s open: reads the file's header for input (CASFDO), or writes it for output (CASHDO).
;;
;; In:    HL = the file's block, E = the mode
;; Errors: Bad file name for append
CASOPN:
    PUSH H
    PUSH D
    LXI B,$0006
    DAD B
    XRA A
    MOV M,A
    STA CASPBK
    MOV A,E
    CPI $08
    JZ NMERR
    CPI $01
    JZ CASOPN_2
    CALL CASHDO

CASOPN_1:
    POP D
    POP H
    JMP OPNFIN

CASOPN_2:
    CALL CASFDO
    JMP CASOPN_1

;; CAS:'s close: an output file's last block, padded with ^Z, is written (CASBLK) if its buffer holds any; CASPBK
;; is cleared, and the close ends (CLSFIN).
;;
;; In:    HL = the file's block
CASCLS:
    CALL BUFCNT
    JZ CASCLS_2
    PUSH H
    DAD B

CASCLS_1:
    MVI M,$1A
    INX H
    INR C
    JNZ CASCLS_1
    POP H
    CALL CASBLK

CASCLS_2:
    XRA A
    STA CASPBK
    JMP CLSFIN

;; CAS:'s output: puts the character on the stack in the buffer (BUFPUT), writing a block (CASBLK) when it holds
;; 256.
;;
;; In:    HL = the file's block
CASPUT:
    POP PSW
    PUSH PSW
    CALL BUFPUT
    CZ CASBLK
    JMP DEVDON

;; CAS:'s input: the put-back character if there is one (GETBAK), or else the buffer's next character, reading the
;; next block when it is empty: its leader and mark, $8D (CASRMK), and 256 bytes, which with the checksum after them
;; must add to 0.
;;
;; In:    HL = the file's block
;; Out:   A = the character, carry = set at the file's end, ^Z
;; Errors: I/O error for a bad mark or checksum, or SHIFT+BREAK
CASGET:
    XCHG
    LXI H,CASPBK
    CALL GETBAK
    XCHG
    CALL BUFIDX
    JNZ CASGET_2
    PUSH H
    CALL CASRMK
    POP H
    LXI B,$0000

CASGET_1:
    CALL CASIN
    MOV M,A
    INX H
    DCR B
    JNZ CASGET_1
    CALL CASIN
    MOV A,C
    ANA A
    JNZ CTOERR
    CALL CTOFF
    DCR H
    XRA A
    MOV B,A

CASGET_2:
    MOV C,A
    DAD B
    MOV A,M
    CPI $1A
    STC
    CMC
    JNZ INPRET
    STA CASPBK
    STC
    JMP INPRET

;; CAS:'s put-back: keeps the character in C in CASPBK (SETBAK).
CASBAK:
    LXI H,CASPBK
    JMP SETBAK

;; Writes the 256 bytes at HL to the cassette as a block: a leader and the block's mark, $8D (CASWMK), the bytes,
;; then their checksum, negated, 20 zeros, and the motor off (CASEND).
;;
;; In:    HL = the buffer
CASBLK:
    PUSH H
    CALL CASWMK
    POP H
    LXI B,$0000

CASBLK_1:
    MOV A,M
    CALL CSOUT
    INX H
    DCR B
    JNZ CASBLK_1
    JMP CASEND

;; Takes the count of an output file's buffer, clearing it; an input file's (mode 1) returns at once.
;;
;; In:    HL = the file's block
;; Out:   C = the count, B = 0, HL = the buffer, zero = set if it was empty; for an input file, zero = set with HL
;;   unchanged
BUFCNT:
    MOV A,M
    CPI $01
    RZ
    LXI B,$0006
    DAD B
    MOV A,M
    MOV C,A
    MVI M,$00
    JMP BUFADR

;; Puts the character in A at the end of the file's buffer.
;;
;; In:    A = the character, HL = the file's block
;; Out:   HL = the buffer, E = the character, zero = set when the buffer holds 256
BUFPUT:
    MOV E,A
    LXI B,$0006
    DAD B
    MOV A,M
    INR M
    INX H
    INX H
    INX H
    PUSH H
    MOV C,A
    DAD B
    MOV M,E
    POP H
    RET

;; Counts a character taken from the file's buffer.
;;
;; In:    HL = the file's block
;; Out:   A = the character's index, HL = the buffer, zero = set if the buffer was empty
;; Entry: BUFADR = steps HL from the count to the buffer, setting zero if A is 0
BUFIDX:
    LXI B,$0006
    DAD B
    MOV A,M
    INR M

BUFADR:
    INX H
    INX H
    INX H
    ANA A
    RET

;; LPT:'s driver: its open (LCDOPN), close (CLSFIN) and output (LPTPUT) routines.
LPTDEV:
    .word LCDOPN                        ; the driver's routine 0
    .word CLSFIN                        ; the driver's routine 1
    .word LPTPUT                        ; the driver's routine 2

;; LPT:'s output: prints the character on the stack, a TAB as spaces (PRTTAB).
LPTPUT:
    POP PSW
    PUSH PSW
    CALL PRTTAB
    JMP DEVDON

;; COM:'s driver: its open (COMOPN), close (COMCLS), output (COMPUT), input (COMGET) and put-back (COMBAK)
;; routines.
COMDEV:
    .word COMOPN                        ; the driver's routine 0
    .word COMCLS                        ; the driver's routine 1
    .word COMPUT                        ; the driver's routine 2
    .word COMGET                        ; the driver's routine 3
    .word COMBAK                        ; the driver's routine 4

;; MDM:'s open: as COM:'s, for the modem: the line is connected (MDMCON) after the settings.
;;
;; In:    HL = the file's block, E = the mode
;; Errors: Bad file name for append or a bad setting, I/O error if SHIFT+BREAK stops the wait for a carrier
;; Entry: COMOPN = COM:'s open: disconnects the phone line (DISC) and sets the RS-232 port from the settings in FILNAM
;;   (SETSER)
MDMOPN:
    .byte $F6                           ; ORI $37: skips the next byte

COMOPN:
    STC
    PUSH PSW
    CC DISC
    POP PSW
    PUSH PSW
    PUSH H
    PUSH D
    LXI H,FILNAM
    CALL SETSER
    POP D
    MOV A,E
    CPI $08
    JZ NMERR
    SUI $01
    JNZ COMOPN_1
    STA COMPBK

COMOPN_1:
    POP H
    POP PSW
    JC OPNFIN
    CALL MDMCON
    JC IOERR
    MVI A,$02
    CALL PAUSEN
    JMP OPNFIN

;; COM:'s close: turns the port off (CLSCOM), clears COMPBK and ends the close (CLSFIN).
COMCLS:
    CALL CLSCOM
    XRA A
    STA COMPBK
    JMP CLSFIN

;; COM:'s and MDM:'s output: sends the character on the stack (SD232C).
COMPUT:
    POP PSW
    PUSH PSW
    CALL SD232C
    JMP DEVDON

;; COM:'s and MDM:'s input: the put-back character if there is one (GETBAK), or else the next received (RV232C).
;;
;; Out:   A = the character, or $FF for one received with an error (RV232C), carry = set for ^Z,
;;   the file's end
;; Errors: I/O error for SHIFT+BREAK
COMGET:
    LXI H,COMPBK
    CALL GETBAK
    CALL RV232C
    JC IOERR
    CPI $1A
    STC
    CMC
    JNZ INPRET
    STA COMPBK
    STC
    JMP INPRET

;; COM:'s and MDM:'s put-back: keeps the character in C in COMPBK.
;;
;; Entry: SETBAK = keeps the character in C at HL, and goes on at NOSKCR
COMBAK:
    LXI H,COMPBK

SETBAK:
    MOV M,C
    JMP NOSKCR

;; MDM:'s driver: its open (MDMOPN), close (MDMCLS), output (COMPUT), input (COMGET) and put-back (COMBAK)
;; routines.
MDMDEV:
    .word MDMOPN                        ; the driver's routine 0
    .word MDMCLS                        ; the driver's routine 1
    .word COMPUT                        ; the driver's routine 2
    .word COMGET                        ; the driver's routine 3
    .word COMBAK                        ; the driver's routine 4

;; MDM:'s close: PAUSEN with A = 2, disconnects the line (DISC), then COM:'s close (COMCLS).
MDMCLS:
    MVI A,$02
    CALL PAUSEN
    CALL DISC
    JMP COMCLS

;; Sets the serial port from a STAT setting, such as 78E1E, and turns it on (INZCOM): the baud rate, 1 to 9 (for the
;; RS-232 port only), the word length, 6 to 8, the parity, I, E, O or N, the stop bits, 1 or 2, and XON/XOFF, E or
;; D.
;;
;; Remarks: The five characters are copied to SERSET, with M for the modem's baud rate. RCVMSK masks the characters
;; received: $FF, or for parity I the word length's bits.
;;
;; In:    HL = the setting, carry = set for the RS-232 port, clear for the modem
;; Out:   HL = the text after the setting
;; Errors: Bad file name for a bad setting
SETSER:
    PUSH PSW
    LXI B,NMERR
    PUSH B
    JNC SETSER_1
    MOV A,M
    SUI $31
    CPI $09
    RNC
    INR A
    MOV D,A
    INX H

SETSER_1:
    MOV A,M
    SUI $36
    CPI $03
    RNC
    INR A
    ADD A
    ADD A
    ADD A
    MOV E,A
    INX H
    CALL MAKUPL
    CPI $49
    JNZ SETSER_2
    MOV A,E
    CPI $18
    RZ
    ADI $0C
    MOV E,A
    ANI $08
    ADD A
    ADD A
    ADD A
    ORI $3F
    JMP SETSER_4

SETSER_2:
    CPI $45
    MVI B,$02
    JZ SETSER_3
    SUI $4E
    MVI B,$04
    JZ SETSER_3
    DCR A
    RNZ
    MOV B,A

SETSER_3:
    MOV A,B
    ORA E
    MOV E,A
    MVI A,$FF

SETSER_4:
    STA RCVMSK
    INX H
    MOV A,M
    SUI $31
    CPI $02
    RNC
    ORA E
    MOV E,A
    INX H
    CALL MAKUPL
    CPI $44
    JZ SETSER_5
    CPI $45
    RNZ
    CALL XONON
    STC

SETSER_5:
    CNC XONOFF
    POP B
    POP PSW
    PUSH PSW
    PUSH D
    DCX H
    DCX H
    DCX H
    DCX H
    LXI D,SERSET
    MVI B,$05
    MOV A,M
    JC SETSER_6
    MVI A,$4D

SETSER_6:
    STAX D
    INX H
    INX D
    CALL MAKUPL
    DCR B
    JNZ SETSER_6
    XCHG
    POP H
    POP PSW
    PUSH D
    CALL INZCOM
    POP H
    RET

;; WAND:'s driver: its routines are the hooks at offsets $46, $48, $4A and $4C (HOOK), for a bar-code reader; output
;; is an Illegal function call, as is each routine unless a hook is set.
WNDDEV:
    .word WNDOPN                        ; the driver's routine 0
    .word WNDCLS                        ; the driver's routine 1
    .word FCERR                         ; the driver's routine 2
    .word WNDGET                        ; the driver's routine 3
    .word WNDBAK                        ; the driver's routine 4

;; WAND:'s open, through the hook at offset $46 (HOOK).
WNDOPN:
    RST 7
    .byte $46                           ; the hook's offset in the table at $FADA

;; WAND:'s close, through the hook at offset $48.
WNDCLS:
    RST 7
    .byte $48                           ; the hook's offset in the table at $FADA

;; WAND:'s input, through the hook at offset $4A.
WNDGET:
    RST 7
    .byte $4A                           ; the hook's offset in the table at $FADA

;; WAND:'s put-back, through the hook at offset $4C.
WNDBAK:
    RST 7
    .byte $4C                           ; the hook's offset in the table at $FADA

;; EOF(n): -1 at the end of file n, else 0: reads a character (DEVGET) and keeps it as the file's put-back character
;; (CAS:'s and WAND:'s in CASPBK).
;;
;; Remarks: The hook at offset $26 (HOOK) can take it over.
;;
;; Errors: Bad file number for n above MAXFIL (FILFRM), File not open for a closed file, Bad file name for a file not
;;   open for input
FN_EOF:
    RST 7
    .byte $26                           ; the hook's offset in the table at $FADA
    CALL FILFRM
    JZ CFERR
    CPI $01
    JNZ NMERR
    PUSH H
    CALL DEVGET
    MOV C,A
    SBB A
    CALL CONIA
    POP H
    INX H
    INX H
    INX H
    INX H
    MOV A,M
    LXI H,COMPBK
    CPI $FC
    JZ FN_EOF_1
    CPI $F9
    JZ FN_EOF_1
    CALL RAMPBK
    CPI $F8
    JZ FN_EOF_1
    LXI H,CASPBK

FN_EOF_1:
    MOV M,C
    RET

;; Reads a character from the file whose block is at HL, through its driver's input routine (DEVCAL).
;;
;; In:    HL = the file's block
;; Out:   A = the character, carry = set at the file's end
;; Keeps: BC, DE, HL
DEVGET:
    PUSH B
    PUSH H
    PUSH D
    MVI A,$06
    JMP DEVCAL

;; Takes the put-back character at HL, clearing it: with one, it returns from the driver's input routine (INPRET).
;;
;; In:    HL = the put-back character's address
;; Out:   zero = set for none; or, to the input routine's caller, A = the character, carry = set for ^Z, which stays
;;   put back
GETBAK:
    MOV A,M
    MVI M,$00
    ANA A
    RZ
    INX SP
    INX SP
    CPI $1A
    STC
    CMC
    JNZ INPRET
    MOV M,A
    STC
    JMP INPRET

;; Moves the FOR loops' variable addresses on BASIC's stack by 1 (STKADJ), for a byte inserted.
;;
;; Entry: STKADJ = moves them by BC, for the entries from SAVSTK up to STKTOP, after the files moved
STKINC:
    LXI B,$0001

STKADJ:
    LHLD SAVSTK

STKADJ_1:
    MOV A,M
    ANA A
    RZ
    XCHG
    LHLD STKTOP
    XCHG
    RST 3
    RNC
    MOV A,M
    CPI $81
    LXI D,$0007
    JNZ STKADJ_2
    INX H
    MOV E,M
    INX H
    MOV D,M
    XCHG
    DAD B
    XCHG
    MOV M,D
    DCX H
    MOV M,E
    LXI D,$0018

STKADJ_2:
    DAD D
    JMP STKADJ_1

;; TIME$: the time as an 8-character string, hh:mm:ss (TIME).
FN_TIME:
    RST 2
    PUSH H
    CALL STRBUF
    CALL TIME
    JMP PUTNEW

;; Writes the time at HL as hh:mm:ss, from the clock chip (GETCLK).
;;
;; In:    HL = 8 bytes
;; Out:   HL = the address after them
TIME:
    CALL GETCLK
    LXI D,CLKBUF+5
    CALL PUTDG2
    MVI M,$3A
    INX H
    CALL PUTDG2
    MVI M,$3A

TIME_1:
    INX H
    JMP PUTDG2

;; DATE$: the date as an 8-character string, mm/dd/yy (DATE).
FN_DATE:
    RST 2
    PUSH H
    CALL STRBUF
    CALL DATE
    JMP PUTNEW

;; Writes the date at HL as mm/dd/yy, from the clock chip (GETCLK).
;;
;; In:    HL = 8 bytes
;; Out:   HL = the address after them
DATE:
    CALL GETCLK
    LXI D,CLKBUF+9
    LDAX D
    CPI $0A
    MVI B,$30
    JC DATE_1
    MVI B,$31
    SUI $0A

DATE_1:
    MOV M,B
    INX H
    CALL PUTDGA
    DCX D
    MVI M,$2F
    INX H
    CALL PUTDG2
    MVI M,$2F
    LXI D,CLKBUF+11
    JMP TIME_1

;; DAY$: the day of the week as a 3-character string (DAY).
FN_DAY:
    RST 2
    PUSH H
    MVI A,$03
    CALL STRBUF_1
    CALL DAY
    JMP PUTNEW

;; Writes the day of the week at HL, Sun to Sat, from the clock chip (GETCLK).
;;
;; In:    HL = 3 bytes
DAY:
    CALL GETCLK
    LDA CLKBUF+8
    MOV C,A
    ADD A
    ADD C
    MOV C,A
    MVI B,$00
    XCHG
    LXI H,DAYNAM
    DAD B
    MVI B,$03
    JMP CPYMEM

;; The days of the week's names, 3 characters each, Sunday first.
DAYNAM:
    .byte "SunMonTueWedThuF"
    .byte "riSat"

;; Makes a string of 8 characters in string space (STRINI).
;;
;; Out:   HL = its text
;; Entry: STRBUF_1 = of A characters
STRBUF:
    MVI A,$08

STRBUF_1:
    CALL STRINI
    LHLD DSCPTR
    RET

;; Writes the two decimal digits at DE and DE-1, one to a byte, at HL as characters.
;;
;; In:    DE = the first digit's address, HL = the text
;; Out:   DE = 2 less, HL = 2 more
;; Keeps: BC
;; Entry: PUTDG1 = writes the one at DE, PUTDGA = writes the digit in A
PUTDG2:
    CALL PUTDG1

PUTDG1:
    LDAX D

PUTDGA:
    ORI $30
    MOV M,A
    DCX D
    INX H
    RET

;; Reads the clock chip into the clock's buffer at $F923 (CLKRD), with interrupts off.
;;
;; Keeps: HL
GETCLK:
    PUSH H
    LXI H,CLKBUF
    DI
    CALL CLKRD
    EI
    POP H
    RET
