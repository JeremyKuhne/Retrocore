;; MODEL 100 ROM: MAKING A TEXT FILE, CSAVE, CLOAD AND THE CO FILES' SAVEM, CSAVEM, LOADM AND CLOADM
;;
;; Runs at $220F-$270B. Model100.asm describes the ROM as a whole and how it is named.

;; Makes the DO file FILNAM, empty, at the start of the DO files (DOSTRT), unless it exists already.
;;
;; Remarks: The new file is a ^Z inserted at DOSTRT (INSCHR), and its directory entry ($C0, a DO file) is given an
;; address just below it, so that the relinking (LNKFIL) puts it first among the DO files.
;;
;; Out:   HL = the file's text, DE = its directory entry, carry = set if it existed
;; Errors: Out of memory, Directory full, Bad file name for an extension other than DO
MAKTXT:
    CALL LNKFIL
    CALL FNDDO
    XCHG
    STC
    RNZ
    CALL FREDIR
    PUSH H
    LHLD DOSTRT
    PUSH H
    MVI A,$1A
    CALL INSCHR
    JC OMERR
    POP D
    POP H
    PUSH H
    PUSH D
    MVI A,$C0
    DCX D
    CALL DIRSET
    CALL LNKFIL
    POP H
    POP D
    ANA A
    RET

;; Fills the directory entry at HL: the flags in A, the file's address in DE and FILNAM's 8 characters.
;;
;; In:    A = the flags, DE = the address, HL = the entry
;; Keeps: DE
;; Entry: DIRNAM = copies only FILNAM's 8 characters to HL
DIRSET:
    PUSH D
    MOV M,A
    INX H
    MOV M,E
    INX H
    MOV M,D
    INX H
    .byte $3E                           ; MVI A,$D5: skips the next byte

DIRNAM:
    PUSH D
    LXI D,FILNAM
    MVI B,$08
    CALL MOVE1
    POP D
    RET

;; Swaps FILNAM's 9 bytes with the second name's, at FILNAM+9.
;;
;; Keeps: HL
SWPNAM:
    PUSH H
    MVI B,$09
    LXI D,FILNAM
    LXI H,FILNAM+9

SWPNAM_1:
    MOV C,M
    LDAX D
    MOV M,A
    MOV A,C
    STAX D
    INX D
    INX H
    DCR B
    JNZ SWPNAM_1
    POP H
    RET

;; Deletes the paste buffer's text, leaving its ^Z, at the address in D_F9A5 (MASDEL), ends any paste (PSTPTR = $FFFF)
;; and relinks the files (LNKFIL).
PSTCLR:
    CALL LNKFIL
    LXI H,$FFFF
    SHLD PSTPTR
    MOV B,H
    MOV C,L
    LHLD D_F9A5
    PUSH H
    MVI A,$1A

PSTCLR_1:
    CMP M
    INX B
    INX H
    JNZ PSTCLR_1
    POP H
    CALL MASDEL
    JMP LNKFIL

;; CSAVE "name"[,A]: saves the program to the cassette, in binary or as text with ,A (CASSAV); CSAVEM for CSAVE M.
;;
;; In:    A = the character after CSAVE, HL = its address
ST_CSAVE:
    CPI 'M'
    JZ CSAVEM
    CALL CASNAM_3

;; Saves the program to CAS: with ,A as text, listed to file 0 (SAVLST); otherwise in binary: a BA file's header
;; (CASHBA) with the length in COLEN, a data block's mark (CASWMK), then the program's bytes (CASWRB). An empty
;; program writes nothing.
;;
;; In:    HL = the text after the name
CASSAV:
    DCX H
    RST 2
    JZ CASSAV_1
    RST 1
    .byte ','                           ; SYNCHR
    RST 1
    .byte 'A'                           ; SYNCHR
    MVI E,$02
    ANA A
    PUSH PSW
    JMP SAVLST

CASSAV_1:
    CALL LINKER
    XCHG
    LHLD TXTTAB
    MOV A,E
    SUB L
    MOV L,A
    MOV A,D
    SBB H
    MOV H,A
    DCX H
    MOV A,H
    ORA L
    JZ STPRDY
    SHLD COLEN
    PUSH H
    CALL CASHBA
    CALL CASWMK
    POP D
    LHLD TXTTAB

;; Writes DE bytes from HL to the cassette (CSOUT) with their checksum (CASEND), then goes to STPRDY.
;;
;; In:    HL = the bytes, DE = the count
CASWRB:
    MVI C,$00

CASWRB_1:
    MOV A,M
    CALL CSOUT
    INX H
    DCX D
    MOV A,D
    ORA E
    JNZ CASWRB_1
    CALL CASEND
    JMP STPRDY

;; SAVEM "file",top,end[,exe]: saves memory as a CO file on CAS: (CSAVEM_1) or RAM: (SAVCO).
;;
;; Remarks: Another device goes to the hook at offset $5C, and without one is an Illegal function call.
SAVEM:
    RST 2
    CALL FILARG
    MOV A,D
    CPI $FD
    JZ CSAVEM_1
    CPI $F8
    JZ SAVCO
    RST 7
    .byte $5C                           ; the hook's offset in the table at $FADA

;; CSAVEM "name",top,end[,exe]: writes memory to the cassette as a CO file: its header (CASHCO, with COTOP, COLEN
;; and COEXE from MEMARG), a data block's mark (CASWMK), then the bytes (CASWRB).
;;
;; Entry: CSAVEM_1 = from SAVEM, with the name read
CSAVEM:
    RST 2
    CALL CASNAM_3

CSAVEM_1:
    CALL MEMARG
    CALL CASHCO
    CALL CASWMK
    LHLD COLEN
    XCHG
    LHLD COTOP
    JMP CASWRB

;; Saves COLEN bytes from COTOP as the CO file FILNAM in RAM:, replacing one of the name (KILCO): makes room at
;; VARTAB, the CO files' end, for its 6-byte header and the bytes (MAKHOL), copies them, fills its directory entry
;; ($A0, a CO file), relinks the files and goes to READY.
;;
;; Remarks: The old file of the name is deleted first, so a save that then fails, Directory full or Out of memory,
;; loses it.
;;
;; Errors: Out of memory, also for 65536 bytes (a length of 0), Directory full
SAVCO:
    CALL MEMARG
    CALL LNKFIL
    CALL FNDCO
    CNZ KILCO
    CALL FREDIR
    PUSH H
    LHLD COSTRT
    PUSH H
    LHLD COLEN
    MOV A,H
    ORA L
    JZ OMERR
    PUSH H
    LXI B,$0006
    DAD B
    MOV B,H
    MOV C,L
    LHLD VARTAB
    SHLD TEMP
    CNC MAKHOL
    JC OMERR
    XCHG
    LXI H,COTOP
    CALL CPYHDR
    LHLD COTOP
    POP B
    CALL MOVMEM
    POP H
    SHLD COSTRT
    POP H
    MVI A,$A0
    XCHG
    LHLD TEMP
    XCHG
    CALL DIRSET
    CALL LNKFIL
    JMP READY

;; Reads ,top,end[,exe] after a CO file's name: COTOP = top, COLEN = end less top plus 1, COEXE = exe, or 0; the
;; statement must end there.
;;
;; In:    HL = the text after the name
;; Out:   HL = COLEN
;; Errors: Syntax error, Illegal function call for end below top
MEMARG:
    CALL SYNQNT
    PUSH D
    CALL SYNQNT
    PUSH D
    DCX H
    RST 2
    LXI D,$0000
    CNZ SYNQNT
    DCX H
    RST 2
    JNZ SNERR
    XCHG
    SHLD COEXE
    POP D
    POP H
    SHLD COTOP
    MOV A,E
    SUB L
    MOV L,A
    MOV A,D
    SBB H
    MOV H,A
    JC FCERR
    INX H
    SHLD COLEN
    RET

;; Reads a comma and a 16-bit number (FRMQNT).
;;
;; Out:   DE = the number
SYNQNT:
    RST 1
    .byte ','                           ; SYNCHR
    JMP FRMQNT

;; CLOAD ["name"][,R]: loads a BA or DO file from the cassette (CASLOD); CLOAD? compares (CLDVFY), CLOADM loads a
;; CO file.
;;
;; In:    A = the character after CLOAD, HL = its address
ST_CLOAD:
    CPI 'M'
    JZ CLOADM
    CPI TK_PRINT                        ; ?, CLOAD? or CLOADM?
    JZ CLDVFY
    CALL CASNAM
    ORI $FF
    PUSH PSW

;; Loads a program from the cassette, the first BA or DO file named FILNAM (any for a blank name), printing Found: or
;; Skip : for each: a BA file into an empty program, a DO file as text (CLDTXT); ,R runs it.
;;
;; Remarks: While a BA file is read, ERRVEC points at CLDERR, so that an error leaves no half-read program. MERGE
;; skips BA files.
;;
;; In:    HL = the text after the name, the stack = LOAD's flags: zero = set for MERGE, carry = set to run
;; Errors: Illegal function call for anything after MERGE's name, Syntax error, Out of memory, I/O error
CASLOD:
    POP PSW
    PUSH PSW
    JNZ CASLOD_1
    DCX H
    RST 2
    JNZ FCERR

CASLOD_1:
    DCX H
    RST 2
    MVI A,$00
    STC
    CMC
    JZ CASLOD_2
    RST 1
    .byte ','                           ; SYNCHR
    RST 1
    .byte 'R'                           ; SYNCHR
    JNZ SNERR
    POP PSW
    STC
    PUSH PSW
    MVI A,$80

CASLOD_2:
    PUSH PSW
    STA LODFLG

CASLOD_3:
    CALL CASHDR
    CPI $D3
    JZ CASLOD_5
    CPI $9C
    JZ CLDTXT

CASLOD_4:
    CALL PRTSKP
    JMP CASLOD_3

CASLOD_5:
    POP B
    POP PSW
    PUSH PSW
    PUSH B
    JZ CASLOD_4
    POP PSW
    POP PSW
    SBB A
    STA RUNFLG
    CALL PRTFND
    CALL NEWPGM
    LHLD COLEN
    PUSH H
    MOV B,H
    MOV C,L
    LHLD TXTTAB
    PUSH H
    CALL MAKHOL
    JC OMERR
    LXI H,CLDERR
    SHLD ERRVEC
    LHLD DOSTRT
    DAD B
    SHLD DOSTRT
    CALL CASRMK
    POP H
    POP D
    CALL CASRDB
    JNZ CLDERR
    MOV L,A
    MOV H,A
    SHLD ERRVEC
    CALL CTOFF
    CALL CRDONZ
    CALL LINKER
    CALL RUNC
    LDA RUNFLG
    ANA A
    JNZ NEWSTT
    JMP READY

;; Reads DE bytes from the cassette to HL, then their checksum (CASIN).
;;
;; In:    HL = where they go, DE = the count
;; Out:   A = their sum with the checksum, zero = set if it is 0, HL = past them
CASRDB:
    MVI C,$00

CASRDB_1:
    CALL CASIN
    MOV M,A
    INX H
    DCX D
    MOV A,D
    ORA E
    JNZ CASRDB_1
    CALL CASIN
    MOV A,C
    ANA A
    RET

;; CLOAD's error trap (ERRVEC): clears the half-read program (NEWPGM) and ERRVEC, turns the motor off and gives an
;; I/O error (CTOERR).
CLDERR:
    CALL NEWPGM
    LXI H,$0000
    SHLD ERRVEC
    JMP CTOERR

;; Loads a DO file found on the cassette as text: prints Found:, opens it as file 0 on CAS: for input, with an empty
;; buffer and no put-back character, and reads it through MAIN (LODMAN).
CLDTXT:
    CALL PRTFND
    CALL CRDONZ
    LHLD FILTAB
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    SHLD PTRFIL
    MVI M,$01
    INX H
    INX H
    INX H
    INX H
    MVI M,$FD
    INX H
    INX H
    XRA A
    MOV M,A
    INX H
    MOV M,A
    STA CASPBK
    JMP LODMAN

;; CLOAD? ["name"]: compares the program with a BA file on the cassette (CASCMP), and that it ends there, printing
;; Verify failed on a difference.
;;
;; Entry: CLDVFY_2 = prints Verify failed and turns the motor off
CLDVFY:
    CALL CASNAM_1
    PUSH H
    CALL CASFBA
    CALL CASRMK
    LHLD COLEN
    XCHG
    LHLD TXTTAB
    CALL CASCMP
    JNZ CLDVFY_2
    MOV A,M
    INX H
    ORA M
    JNZ CLDVFY_2

CLDVFY_1:
    CALL CTOFF
    POP H
    RET

CLDVFY_2:
    LXI H,VFYMSG
    CALL L_5791
    JMP CLDVFY_1

;; The message for a difference CLOAD? or CLOADM? finds.
VFYMSG:
    .byte "Verify failed", Ascii::CR, Ascii::LF, $00

;; LOADM "file": loads a CO file from CAS: (CLOADM_1) or RAM: (LODCO), and RUNM runs it.
;;
;; Remarks: Another device goes to the hook at offset $5E, and without one is an Illegal function call.
;;
;; Errors: Illegal function call for MERGE
LOADM:
    RST 2
    POP PSW
    PUSH PSW
    JZ FCERR
    CALL FILARG
    MOV A,D
    CPI $FD
    JZ CLOADM_1
    CPI $F8
    JZ LODCO
    RST 7
    .byte $5E                           ; the hook's offset in the table at $FADA

;; CLOADM ["name"]: loads a CO file from the cassette at its top address, printing its addresses (COCHK); with RUNM
;; it runs it at its exe address (EXEJMP), then the program goes on (NEWSTT); CLOADM? compares (CLDVFM).
;;
;; Remarks: The variables are cleared (CLEARC), whether or not it runs.
;;
;; Entry: CLOADM_1 = from LOADM, with the name read and LOAD's flags on the stack
;; Errors: Syntax error, Illegal function call to run a file with no exe address, Out of memory to load below
;;   HIMEM, I/O error
CLOADM:
    RST 2
    CPI TK_PRINT                        ; ?, CLOAD? or CLOADM?
    JZ CLDVFM
    CALL CASNAM
    ORI $FF
    PUSH PSW

CLOADM_1:
    DCX H
    RST 2
    JNZ SNERR
    PUSH H
    CALL CASFCO
    LHLD COEXE
    MOV A,H
    ORA L
    JNZ CLOADM_2
    POP H
    POP PSW
    PUSH PSW
    PUSH H
    JC FCERR

CLOADM_2:
    CALL COCHK
    JC OMERR
    CALL CASRMK
    LHLD COLEN
    XCHG
    LHLD COTOP
    CALL CASRDB
    JNZ CTOERR
    CALL CTOFF
    JMP LODCO_2

;; Loads the CO file FILNAM from RAM: at its top address, as CLOADM does.
;;
;; Errors: File not found, Illegal function call to run a file with no exe address, Out of memory to load below
;;   HIMEM
LODCO:
    PUSH H
    CALL LNKFIL
    CALL FNDCO
    JZ FFERR
    XCHG
    CALL GETHDR
    PUSH H
    LHLD COEXE
    MOV A,H
    ORA L
    JNZ LODCO_1
    POP D
    POP H
    POP PSW
    PUSH PSW
    PUSH H
    PUSH D
    JC FCERR

LODCO_1:
    CALL COCHK
    JC OMERR
    LHLD COLEN
    MOV B,H
    MOV C,L
    LHLD COTOP
    XCHG
    POP H
    CALL MOVMEM

LODCO_2:
    POP H
    POP PSW
    JNC CLEARC
    CALL CLEARC
    LHLD COEXE
    SHLD EXEJMP+1
    CALL EXEJMP
    LHLD TEMP
    JMP NEWSTT

;; Prints the CO file's addresses (PRTADR) and compares its top with HIMEM.
;;
;; Out:   carry = set if COTOP is below HIMEM, where it would overwrite BASIC's memory
;; Entry: HIMCHK = without printing
COCHK:
    CALL PRTADR

HIMCHK:
    LHLD HIMEM
    XCHG
    LHLD COTOP
    RST 3
    RET

;; Copies a CO file's 6-byte header at HL, top, length and exe, to COTOP.
;;
;; Out:   HL = past the header
;; Entry: CPYHDR = copies 6 bytes from HL to DE, CPYMEM = copies B bytes from HL to DE, 256 for B = 0
GETHDR:
    LXI D,COTOP

CPYHDR:
    MVI B,$06

CPYMEM:
    MOV A,M
    STAX D
    INX H
    INX D
    DCR B
    JNZ CPYMEM
    RET

;; Runs a CO file from the menu: copies it to its top address and calls its exe address, if it has one, then goes to
;; MENU; a file whose top is below HIMEM only beeps.
;;
;; In:    HL = the file's header
RUNCO:
    CALL GETHDR
    PUSH H
    CALL HIMCHK
    JC RUNCO_1
    XCHG
    LHLD COLEN
    MOV B,H
    MOV C,L
    POP H
    CALL MOVMEM
    LHLD COEXE
    MOV A,H
    ORA L
    SHLD EXEJMP+1
    CNZ EXEJMP
    JMP MENU

RUNCO_1:
    CALL ST_BEEP
    JMP MENU

;; CLOADM? ["name"]: compares memory from COTOP with a CO file on the cassette (CASCMP), printing Verify failed on a
;; difference.
CLDVFM:
    RST 2
    CALL CASNAM
    PUSH H
    CALL CASFCO
    CALL CASRMK
    LHLD COLEN
    XCHG
    LHLD COTOP
    CALL CASCMP
    JNZ CLDVFY_2
    CALL CTOFF
    POP H
    RET

;; Compares DE bytes from the cassette with those at HL, then reads the checksum (CASIN).
;;
;; In:    HL = the bytes, DE = the count
;; Out:   zero = clear at the first difference; at the end, zero = set if the sum with the checksum is 0
CASCMP:
    MVI C,$00

CASCMP_1:
    CALL CASIN
    CMP M
    RNZ
    INX H
    DCX D
    MOV A,D
    ORA E
    JNZ CASCMP_1
    CALL CASIN
    MOV A,C
    ANA A
    RET

;; Prints Top:, End: and, if it is not 0, Exe:, with the CO file's addresses, unless a program runs (CURLIN is not
;; $FFFF).
;;
;; Entry: PRTADR_1 = prints the message at HL and the number in DE (LINPRT)
PRTADR:
    LHLD CURLIN
    INX H
    MOV A,H
    ORA L
    RNZ
    LHLD COTOP
    PUSH H
    XCHG
    LXI H,TOPMSG
    CALL PRTADR_1
    LHLD COLEN
    DCX H
    POP D
    DAD D
    XCHG
    LXI H,ENDMSG
    CALL PRTADR_1
    LHLD COEXE
    MOV A,H
    ORA L
    RZ
    XCHG
    LXI H,EXEMSG

PRTADR_1:
    PUSH D
    CALL L_5791
    POP H
    JMP LINPRT

;; The labels PRTADR prints.
TOPMSG:
    .byte "Top: ", $00

ENDMSG:
    .byte "End: ", $00

EXEMSG:
    .byte "Exe: ", $00

;; Reads an optional name for a cassette statement into FILNAM: none gives a blank name; a name without a device is
;; on CAS:.
;;
;; In:    HL = the text
;; Out:   D = $FD, CAS:'s code
;; Entry: CASNAM_1 = with HL just before the text, CASNAM_3 = a name must follow (NAMFIL)
;; Errors: Illegal function call for another device
CASNAM:
    DCX H

CASNAM_1:
    RST 2
    JNZ CASNAM_3
    MVI B,$06
    LXI D,FILNAM
    MVI A,$20

CASNAM_2:
    STAX D
    INX D
    DCR B
    JNZ CASNAM_2
    JMP CASNAM_4

CASNAM_3:
    CALL NAMFIL
    JNZ CASNAM_5

CASNAM_4:
    MVI D,$FD

CASNAM_5:
    MOV A,D
    CPI $FD
    JNZ FCERR
    RET

;; Writes a BA file's header to the cassette: a leader (CASWRL), the type ($D3), FILNAM's 6 characters and the 10
;; bytes from COTOP, then the checksum and the motor off (CASEND).
;;
;; Entry: CASHDO = a DO file's ($9C), CASHCO = a CO file's ($D0)
CASHBA:
    MVI A,$D3
    .byte $01                           ; LXI B,$9C3E: skips the next two bytes

CASHDO:
    MVI A,$9C
    .byte $01                           ; LXI B,$D03E: skips the next two bytes

CASHCO:
    MVI A,$D0
    PUSH PSW
    CALL CASWRL
    POP PSW
    CALL CSOUT
    MVI C,$00
    LXI H,FILNAM
    LXI D,$0602

CASHCO_1:
    MOV A,M
    CALL CSOUT
    INX H
    DCR D
    JNZ CASHCO_1
    LXI H,COTOP
    MVI D,$0A
    DCR E
    JNZ CASHCO_1

;; Ends a cassette write: the checksum negated, so that the bytes add to 0, 20 zeros, then the motor off (CTOFF).
;;
;; In:    C = the checksum
CASEND:
    MOV A,C
    CMA
    INR A
    CALL CSOUT
    MVI B,$14

CASEND_1:
    XRA A
    CALL CSOUT
    DCR B
    JNZ CASEND_1
    JMP CTOFF

;; Writes a leader (CASWRL) and a data block's mark, $8D.
CASWMK:
    CALL CASWRL
    MVI A,$8D
    JMP CSOUT

;; Finds the header of the BA file FILNAM on the cassette (CASHDR), any for a blank name, printing Found: for it and
;; Skip : for the files of other kinds.
;;
;; Remarks: On the Model 100, PRTSKP's printing (STROUT) loses B, the type sought, after the first Skip : for a file
;; of another type in direct mode, so later headers may not match; the Tandy 102 calls PRTSK2, which keeps BC.
;;
;; Entry: CASFDO = a DO file's, CASFCO = a CO file's
CASFBA:
    MVI B,$D3
    .byte $11                           ; LXI D,$9C06: skips the next two bytes

CASFDO:
    MVI B,$9C
    .byte $11                           ; LXI D,$D006: skips the next two bytes

CASFCO:
    MVI B,$D0

CASFCO_1:
    PUSH B
    CALL CASHDR
    POP B
    CMP B
    JZ PRTFND

.if MODEL = 100
    CALL PRTSKP
.else
    CALL PRTSK2
.endif

    JMP CASFCO_1

;; Reads the next file header from the cassette whose name is FILNAM, or any for a blank name: its type ($D3, $9C or
;; $D0), the name, into FILNAM+9, and 10 bytes, to COTOP; with a bad checksum it reads the next one, and another name
;; prints Skip : (PRTSKP). The motor is off after a good header.
;;
;; Out:   A = the type
;; Errors: I/O error for SHIFT+BREAK
CASHDR:
    CALL CASRDL
    CALL CASIN
    CPI $D3
    JZ CASHDR_1
    CPI $9C
    JZ CASHDR_1
    CPI $D0
    JNZ CASHDR

CASHDR_1:
    PUSH PSW
    LXI H,FILNAM+9
    LXI D,$0602
    MVI C,$00

CASHDR_2:
    CALL CASIN
    MOV M,A
    INX H
    DCR D
    JNZ CASHDR_2
    LXI H,COTOP
    MVI D,$0A
    DCR E
    JNZ CASHDR_2
    CALL CASIN
    MOV A,C
    ANA A
    JNZ CASHDR_8
    CALL CTOFF
    LXI H,FILNAM
    MVI B,$06
    MVI A,$20

CASHDR_3:
    CMP M
    JNZ CASHDR_4
    INX H
    DCR B
    JNZ CASHDR_3
    JMP CASHDR_6

CASHDR_4:
    LXI D,FILNAM
    LXI H,FILNAM+9
    MVI B,$06

CASHDR_5:
    LDAX D
    CMP M
    JNZ CASHDR_7
    INX D
    INX H
    DCR B
    JNZ CASHDR_5

CASHDR_6:
    POP PSW
    RET

CASHDR_7:
    CALL PRTSKP

CASHDR_8:
    POP PSW
    JMP CASHDR

;; Reads a leader (CASRDL) and a data block's mark, $8D.
;;
;; Errors: I/O error, with the motor off, for another byte
CASRMK:
    CALL CASRDL
    CALL CASIN
    CPI $8D
    JNZ CTOERR
    RET

;; Prints Skip : and the name found, at FILNAM+9, erasing the rest of the line, unless a program runs.
;;
;; Entry: PRTFND = prints Found:, PRTFNM = prints the message at DE
PRTSKP:
    LXI D,SKPMSG
    JMP PRTFNM

PRTFND:
    LXI D,FNDMSG

PRTFNM:
    LHLD CURLIN
    INX H
    MOV A,H
    ORA L
    RNZ
    XCHG
    CALL L_5791
    XRA A
    STA FILNAM+9+6                      ; a zero after the 6-character name
    LXI H,FILNAM+9
    CALL STROUT
    JMP ERAEOL

;; The labels PRTFND and PRTSKP print.
FNDMSG:
    .byte "Found:", $00

SKPMSG:
    .byte "Skip :", $00
