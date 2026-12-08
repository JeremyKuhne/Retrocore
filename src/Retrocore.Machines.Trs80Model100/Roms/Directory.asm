;; MODEL 100 ROM: INSERTING AND DELETING IN RAM FILES, THE ROM'S DIRECTORY, BASIC'S ENTRY, THE FUNCTION KEYS' COPIES
;; AND THE COMMANDS' SEARCH
;;
;; Runs at $6B61-$6CD5. Model100.asm describes the ROM as a whole and how it is named.

;; Inserts the character in A at HL, in the file area (MAKHOL).
;;
;; In:    A = the character, HL = where
;; Out:   HL = past it; or carry = set if out of memory, with DE = where and HL not past it
INSCHR:
    LXI B,$0001
    PUSH PSW
    CALL MAKHOL
    POP B
    RC
    MOV M,B
    INX H
    RET

;; Makes a hole of BC bytes at HL, moving everything from HL up to STREND up by BC, and COSTRT, VARTAB and ARYTAB
;; with it (ADJPTR), if 120 bytes are left below the stack.
;;
;; Remarks: The hole keeps what was there. DOSTRT is not moved.
;;
;; In:    BC = the size, HL = where
;; Out:   HL = the hole; or carry = set if out of memory, with nothing moved, DE = where and HL not the hole
;; Keeps: BC
;; Entry: OPNHOL = without the room check, with DE = where
MAKHOL:
    XCHG
    LHLD STREND
    DAD B
    RC
    MVI A,$88
    SUB L
    MOV L,A
    MVI A,$FF
    SBB H
    MOV H,A
    RC
    DAD SP
    CMC
    RC

OPNHOL:
    PUSH B
    CALL ADJPTR
    LHLD STREND
    MOV A,L
    SUB E
    MOV E,A
    MOV A,H
    SBB D
    MOV D,A
    PUSH D
    MOV E,L
    MOV D,H
    DAD B
    SHLD STREND
    XCHG
    DCX D
    DCX H
    POP B
    MOV A,B
    ORA C
    CNZ MOVDWN
    INX H
    POP B
    RET

;; Deletes BC bytes at HL, moving everything after them down to STREND, and COSTRT, VARTAB and ARYTAB with it
;; (ADJPTR).
;;
;; In:    BC = the count, HL = where
;; Out:   BC = minus the count
;; Keeps: HL
MASDEL:
    MOV A,B
    ORA C
    RZ
    PUSH H
    PUSH B
    PUSH H
    DAD B
    XCHG
    LHLD STREND
    XCHG
    MOV A,E
    SUB L
    MOV C,A
    MOV A,D
    SBB H
    MOV B,A
    POP D
    MOV A,B
    ORA C
    CNZ MOVMEM
    XCHG
    SHLD STREND
    POP B
    XRA A
    SUB C
    MOV C,A
    SBB A
    SUB B
    MOV B,A
    POP H

;; Adds BC to COSTRT, VARTAB and ARYTAB, for bytes inserted or deleted below them.
;;
;; In:    BC = the change
;; Keeps: BC, DE, HL
ADJPTR:
    PUSH H
    LHLD COSTRT
    DAD B
    SHLD COSTRT
    LHLD VARTAB
    DAD B
    SHLD VARTAB
    LHLD ARYTAB
    DAD B
    SHLD ARYTAB
    POP H
    RET

;; Copies BC bytes from HL to DE, the lowest first.
;;
;; In:    HL = the source, DE = the destination, BC = the count, 1 or more
;; Out:   HL and DE = past them, BC = 0
MOVMEM:
    MOV A,M
    STAX D
    INX H
    INX D
    DCX B
    MOV A,B
    ORA C
    JNZ MOVMEM
    RET

;; Copies BC bytes from HL to DE, the highest first: HL and DE are the last bytes.
;;
;; In:    HL = the source's last byte, DE = the destination's, BC = the count, 1 or more
;; Out:   HL and DE = below them, BC = 0
MOVDWN:
    MOV A,M
    STAX D
    DCX H
    DCX D
    DCX B
    MOV A,B
    ORA C
    JNZ MOVDWN
    RET

;; The ROM's programs' directory entries, copied to DIRTBL at a cold start: BASIC, TEXT, TELCOM, ADDRSS and SCHEDL,
;; each $B0, its address and its name; then three hidden entries, whose names are a zero byte followed by the
;; programmers' names in the Model 100's (Suzuki, Hayashi, RickY): BASIC's unsaved program ($88, at $F999, PRGDIR's),
;; the paste buffer ($C8, at $F9A4) and EDIT's file ($48, at $F9AF). The Tandy 102 has code inside those names.
ROMDIR:
    .byte $B0, "IlBASIC  ", $00, $B0, $EE, $5D, $54, $45
    .byte "XT   ", $00, $B0, "FQTELCOM "
    .byte $00, $B0, "h[ADDRSS ", $00, $B0, $6F, $5B, $53
    .byte "CHEDL ", $00, $88, $00, $00, $00

.if MODEL = 100
    .byte "Suzuki ", $C8, $00, $00, $00, "Hayas"
    .byte $68, $69, $48, $00, $00, $00, "RickY "
.else
;; Sets IOCFLG to A and looks for the optional I/O controller (IOCPOL), for IOINIT on the Tandy 102.
IOCSET:
    STA IOCFLG
    JMP IOCPOL

    .byte $20, $C8, $00, $00, $00

;; Prints Skip : and the name found (PRTSKP), keeping BC, for the Tandy 102's CASFBA.
;;
;; Keeps: BC
PRTSK2:
    PUSH B
    CALL PRTSKP
    POP B
    RET

    .byte $69, $48, $00, $00, $00

;; Sets D_F809 to A and clears the directory's done marks (LNKFIL_4), for the Tandy 102's LNKFIL.
LNKCLR:
    STA D_F809
    JMP LNKFIL_4
.endif

    .byte $20

;; The menu's BASIC: sets STKTOP (SETSTK), prints the sign-on (SIGNON), and enters BASIC with its unsaved program
;; (PRGDIR = $F999, TXTTAB from D_F99A).
;;
;; Entry: BASRET = back to BASIC, as from EDIT: BASIC's function keys and their line, SHIFT+PRINT typing LLIST, the
;;   program relinked and its variables cleared, then READY
BASIC:
    CALL SETSTK
    CALL SIGNON
    LXI H,$F999
    SHLD PRGDIR
    LHLD D_F99A
    SHLD TXTTAB

BASRET:
    CALL FNKRST
    CALL FNKSB
    XRA A
    STA D_F650
    INR A
    STA LBLENA
    LXI H,LLSMSG
    SHLD SPRTXT
    CALL LINKER
    CALL RUNC
    JMP READY

;; The text SHIFT+PRINT types in BASIC.
LLSMSG:
    .byte "llist", Ascii::CR, $00

;; Sets STKTOP, the string space's start, to MEMSIZ, or 256 bytes below it when VARTAB is 376 bytes or more below
;; MEMSIZ.
;;
;; Out:   HL = STKTOP
SETSTK:
    LHLD VARTAB
    LXI B,$0178
    DAD B
    XCHG
    LHLD MEMSIZ
    RST 3
    JC SETSTK_1
    DCR H

SETSTK_1:
    SHLD STKTOP
    RET

;; Copies the function keys' texts, 128 bytes at FNKTXT, to BASIC's copy at FNKBAS.
FNKSAV:
    LXI H,FNKTXT
    LXI D,FNKBAS
    JMP FNKRST_1

;; Copies BASIC's function keys' texts from FNKBAS back to FNKTXT.
;;
;; Entry: FNKRST_1 = copies 128 bytes from HL to DE
FNKRST:
    LXI H,FNKBAS
    LXI D,FNKTXT

FNKRST_1:
    MVI B,$80
    JMP CPYMEM

;; Looks the word at HL up in a table of commands, each 4 characters and its routine's address, ended by $FF.
;;
;; Remarks: A match pushes the routine's address under the return address, so that the caller's own RET goes to it.
;;
;; In:    HL = the text, DE = the table
;; Out:   for a match, HL = the text after the word, zero = clear; for none, A = 0 and zero = set
CMDSRC:
    DCX H
    RST 2

CMDSRC_1:
    LDAX D
    INR A
    RZ
    PUSH H
    MVI B,$04

CMDSRC_2:
    LDAX D
    MOV C,A
    CALL MAKUPL
    CMP C
    INX D
    INX H
    JNZ CMDSRC_3
    DCR B
    JNZ CMDSRC_2
    POP PSW
    PUSH H
    XCHG
    MOV E,M
    INX H
    MOV D,M
    XCHG
    POP D
    XTHL
    PUSH H
    XCHG
    INR H
    DCR H
    RET

CMDSRC_3:
    INX D
    DCR B
    JNZ CMDSRC_3
    INX D
    POP H
    JMP CMDSRC_1
