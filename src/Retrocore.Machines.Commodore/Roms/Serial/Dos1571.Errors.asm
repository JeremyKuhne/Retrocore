; COMMODORE 1571 DOS 3.0: THE ERROR CHANNEL AND THE UTILITY LOADER ($E4FC-$E852)

; As in Dos1541.Errors.asm, with the 1571's message.

;; The error messages as "nn, text,tt,ss" is built from them: each entry has its BCD number or numbers, then its text,
;; whose first and last bytes have bit 7 set, with tokens (bytes below $20) for words that messages share. The entries
;; for the words themselves come last (tokens 3 to $B: FILE, OPEN, MISMATCH, NOT, FOUND, DISK, ERROR, WRITE, RECORD).
;; ERMOVE searches the table from its start for a number. A message may have several numbers (20 to 24 and 27 are all
;; READ ERROR). Message 73 is CBM DOS V3.0 1571.
ERRTAB:
    .byte 0,$A0,"O",$CB
    .byte $20,$21,$22,$23,$24,$27
    .byte $D2,"EAD",$89
    .byte $52,$83," TOO LARG",$C5
    .byte $50,$8B,6," PRESEN",$D4
    .byte $51,$CF,"VERFLOW "
    .byte "IN",$8B
    .byte $25,$28,$8A,$89
    .byte $26,$8A," PROTECT O",$CE
    .byte $29,$88," ID",$85
    .byte $30,$31,$32,$33,$34
    .byte $D3,"YNTAX",$89
    .byte $60,$8A,3,$84
    .byte $63,$83," EXIST",$D3
    .byte $64,$83," TYPE",$85
    .byte $65,$CE,"O BLOC",$CB
    .byte $66,$67,$C9,"LLEGAL TRACK"
    .byte " OR SECTO",$D2
    .byte $61,$83,6,$84
    .byte $39,$62,$83,6,$87
    .byte 1,$83,"S SCRATCHE",$C4
    .byte $70,$CE,"O CHANNE",$CC
    .byte $71,$C4,"IR",$89
    .byte $72,$88," FUL",$CC
    .byte $73,$C3,"BM DOS V3.0 157",$B1
    .byte $74,$C4,"RIVE",6," READ",$D9
    .byte 9,$C5,"RRO",$D2
    .byte $A,$D7,"RIT",$C5
    .byte 3,$C6,"IL",$C5
    .byte 4,$CF,"PE",$CE
    .byte 5,$CD,"ISMATC",$C8
    .byte 6,$CE,"O",$D4
    .byte 7,$C6,"OUN",$C4
    .byte 8,$C4,"IS",$CB
    .byte $B,$D2,"ECOR",$C4

; Sets the message for a job that failed, then ends the command like CMDER2, so it never returns. The 1571 enters
; through PTCH46: the job's number is stored in JOBNUM, and if bit 5 of POTA1 is set and bit 7 of FASTSR is set
; (apparently a fast-bus transfer in progress), that bit is cleared and the error goes to CTR_ERR, which runs HANDSK
; and CLOSE and then comes back here with the bit clear. Otherwise it continues at RTCH46.
; In: A = the job's error code, X = the job's number
; Errors: 20 to 29 and 74, by the code.
ERROR:
    JMP PTCH46

;; The 1541's ERROR, which the patch continues at. The job's track and sector, from HDRS, go in the message. The error
;; code, the low nybble of the code in A, becomes the DOS's number: codes 2 to 11 are 20 to 29, code 0 (the code $10)
;; is 24, and code $0F is 74, drive not ready. While VALIDATE runs, CMDNUM is set to $FF instead, the message is set,
;; the drive reinitialized and the command ended at CMDER3.
RTCH46:
    TXA
    ASL
    TAX
    LDA HDRS,X
    STA TRACK
    LDA HDRS+1,X
    STA SECTOR
    PLA
    AND #$F
    BEQ ERR1
    CMP #$F
    BNE ERR2
    LDA #NODRIV
    BNE ERR3

;; Code 0, which is $10 with its high nybble dropped: error 24.
ERR1:
    LDA #6

;; The code plus $20, less 2: 20 to 29 in BCD.
ERR2:
    ORA #$20
    TAX
    DEX
    DEX
    TXA

;; Validating? Then the message is set, the drive initialised and the command ended at CMDER3, skipping CMDER2.
ERR3:
    PHA
    LDA CMDNUM
    CMP #VAL
    BNE ERR4
    LDA #$FF
    STA CMDNUM
    PLA
    JSR ERRMSG
    JSR INITDR
    JMP CMDER3

;; Not validating: the number back, and on into CMDER2.
ERR4:
    PLA

;; Sets the message for an error, with the current track and sector, and ends the command with CMDER3: it never
;; returns.
;; In: A = the error's number, in BCD
;; Errors: the number in A.
CMDER2:
    JSR ERRMSG

;; Ends a failed command and goes idle: it never returns. It clears the command buffer and the deferred BAM write,
;; starts the error LED flashing, frees the internal channels, and resets the stack pointer to TOPWRT. For a data
;; channel it then frees the channel, unless it is a relative or direct one, of the listener or talker the bus had.
;; The calls at TLKERR and LSNERR are followed by three NOPs, as in the 1541's -05 DOS; the earlier 1541 builds had a
;; call to the bus error routine there, which released the bus and went idle without returning.
CMDER3:
    JSR CLRCB
    LDA #0
    STA WBAM
    JSR ERRON
    JSR FREICH
    LDA #0
    STA BUFTAB+CBPTR
    LDX #TOPWRT
    TXS
    LDA ORGSA
    AND #$F
    STA SA
    CMP #$F
    BEQ ERR10
    SEI
    LDA LSNACT
    BNE LSNERR
    LDA TLKACT
    BNE TLKERR
    LDX SA
    LDA LINTAB,X
    CMP #$FF
    BEQ ERR10
    AND #$F
    STA LINDX
    JMP TLERR

;; Talking: the read channel (FNDRCH).
TLKERR:
    JSR FNDRCH
    .byte $EA,$EA,$EA
    BNE TLERR

;; Listening: the write channel (FNDWCH).
LSNERR:
    JSR FNDWCH
    .byte $EA,$EA,$EA

;; Frees the channel in LINDX unless its file is a relative or direct one, whose type TYPFIL gives as RELTYP or above.
TLERR:
    JSR TYPFIL
    CMP #RELTYP
    BCS ERR10
    JSR FRECHN

;; On to the idle loop, which never returns.
ERR10:
    JMP XIDLE

;; Makes a number below 100 BCD by counting up in decimal mode, then puts its digits like BCDDEC. In -03 the counting
;; runs with the interrupt flag as the caller left it; -05 goes through PTCH67, which saves the flags, disables
;; interrupts for the count and restores them, so an interrupt cannot run in decimal mode.
;; In: A = a number from 0 to 99, Y = the offset into the message being built, at (CB+2)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2, decimal = clear
HEXDEC:
    TAX
.if REVISION = 3
    LDA #0
    SED
.else
    JMP PTCH67
.endif

;; One count up, for each unit of the number.
HEX0:
    CPX #0
    BEQ HEX5
    CLC
    ADC #1
    DEX
    JMP HEX0

;; The count is done: binary mode again. Falls into BCDDEC.
HEX5:
    CLD

;; Puts a BCD number's two digits, as characters, at the message's end.
;; In: A = the BCD number, Y = the offset into the message being built, at (CB+2)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2
BCDDEC:
    TAX
    LSR
    LSR
    LSR
    LSR
    JSR BCD2
    TXA

;; Puts a digit's character at the message's end. X is preserved.
;; In: A = the digit, in the low nybble, Y = the offset into the message being built, at (CB+2)
;; Out: A = the character, Y = advanced by 1
BCD2:
    AND #$F
    ORA #$30
    STA (CB+2),Y
    INY
    RTS

;; Stops the error LED's flashing and sets the message 00, OK,00,00, as ERRMSG does.
OKERR:
    JSR ERROFF
    LDA #0

;; Sets the message for an error with no block: its track and sector are 0.
;; In: A = the error's number, in BCD
ERRTS0:
    LDY #0
    STY TRACK
    STY SECTOR

;; Builds the error message "nn,TEXT,tt,ss" in ERRBUF, with the current track and sector, and makes the error channel
;; ready to talk it. The message's first byte goes to the channel's byte, its last byte's offset to the channel's last
;; byte, and the channel's status is set to RDYTLK. The channel's read position, (CB+2), is left at the message's
;; second byte.
;; In: A = the error's number, in BCD
;; Out: CHNDAT+ERRCHN = the message's first byte, LSTCHR+ERRCHN = the offset of the message's end, CHNRDY+ERRCHN =
;; RDYTLK
ERRMSG:
    LDY #0
    LDX #<ERRBUF
    STX CB+2
    LDX #>ERRBUF
    STX CB+3
    JSR BCDDEC
    LDA #','
    STA (CB+2),Y
    INY
    LDA ERRBUF
    STA CHNDAT+ERRCHN
    TXA
    JSR ERMOVE

;; The track, then the sector, each after a comma, and the channel's end and status.
ERMSG2:
    LDA #','
    STA (CB+2),Y
    INY
    LDA TRACK
    JSR HEXDEC
    LDA #','
    STA (CB+2),Y
    INY
    LDA SECTOR
    JSR HEXDEC
    DEY
    TYA
    CLC
    ADC #<ERRBUF
    STA LSTCHR+ERRCHN
    INC CB+2
    LDA #RDYTLK
    STA CHNRDY+ERRCHN
    RTS

;; Finds an error's entry in ERRTAB and copies its text to the message being built, with its tokens expanded: it calls
;; itself for each. It copies nothing when no entry has the number. R0 is preserved.
;; In: A = a BCD error number or a word token, Y = the offset into the message, at (CB+2)
;; Out: X = 0, Y = advanced past the text
ERMOVE:
    TAX
    LDA R0
    PHA
    LDA R0+1
    PHA
    LDA #<ERRTAB
    STA R0
    LDA #>ERRTAB
    STA R0+1
    TXA
    LDX #0

;; Does the byte at the pointer match the number?
E10:
    CMP (R0,X)
    BEQ E50
    PHA
    JSR EADV2
    BCC E30

;; No: past the entry's text, to its last byte.
E20:
    JSR EADV2
    BCC E20

;; Is the pointer past ETEND, which is the address of ERROR? Only then it is the table's end: a byte at it is still
;; compared, so one byte past the table may be compared as well, harmless while no message has that number.
E30:
    LDA R0+1
    CMP #>ETEND
    BCC E40
    BNE E45
    LDA #<ETEND
    CMP R0
    BCC E45

;; The next byte, with the number back.
E40:
    PLA
    JMP E10

;; Not in the table.
E45:
    PLA
    JMP E90

;; The entry: past its other numbers, to its text's first byte, which has bit 7 set.
E50:
    JSR EADV1
    BCC E50

;; Each byte of the text, to the last, which has bit 7 set.
E55:
    JSR E60
    JSR EADV1
    BCC E55
    JSR E60

;; R0 back.
E90:
    PLA
    STA R0+1
    PLA
    STA R0
    RTS

;; Puts a byte of a message's text at the message's end: a character as it is, a token as a space and then its word.
;; In: A = the byte without bit 7, Y = the offset into the message, at (CB+2)
;; Out: Y = advanced
E60:
    CMP #$20
    BCS E70
    TAX
    LDA #$20
    STA (CB+2),Y
    INY
    TXA
    JSR ERMOVE
    RTS

;; A character: put as it is.
E70:
    STA (CB+2),Y
    INY
    RTS

;; Moves the table pointer on one byte, then reads it as EA10 does.
;; In: X = 0, R0 = the pointer
;; Out: A = the byte without bit 7, carry = bit 7, which a text's first and last byte have set
EADV1:
    INC R0
    BNE EA10
    INC R0+1

;; Reads the table's byte at the pointer without moving it.
;; In: X = 0, R0 = the pointer
;; Out: A = the byte without bit 7, carry = bit 7
EA10:
    LDA (R0,X)
    ASL
    LDA (R0,X)
    AND #$7F
    RTS

;; Reads the byte at the table pointer as EA10 does, then moves the pointer on one byte.
;; In: X = 0, R0 = the pointer
;; Out: A = the byte without bit 7, carry = bit 7
EADV2:
    JSR EA10
    INC R0
    BNE EA20
    INC R0+1
EA20:
    RTS

;; The boot loader's exit; nothing reaches it now.
BOOT2:
    RTS

; The 1541's boot loader is gone: this is an RTS, 33 bytes of NOPs and another RTS, as in the 1541's -05 DOS. BOOT3 is
; the same address.
BOOT:
BOOT3:
    .byte $60,$EA,$EA,$EA,$EA,$EA,$EA,$EA
    .byte $EA,$EA,$EA,$EA,$EA,$EA,$EA,$EA
    .byte $EA,$EA,$EA,$EA,$EA,$EA,$EA,$EA
    .byte $EA,$EA,$EA,$EA,$EA,$EA,$EA,$EA
    .byte $EA,$EA,$60

;; Loads a utility from the disk and runs it, as the & command: it never returns. The 1571 enters through PTCH18,
;; which with bit 5 of POTA1 set takes only the first name (ONEDRV with FILTBL = 1) and otherwise scans for a shifted
;; RETURN as the 1541 did, then continues at RTCH18. The command's first name is looked up, and opened as a user file
;; (type 3). Then each record, a load address, a count, that many bytes and a checksum byte, is stored, and the first
;; record's address is jumped to, with the file count in F2CNT as the command left it for the utility. Errors: 39 =
;; the name is not found, 50 = a record's checksum is wrong, 51 = the file ends within a record.
UTLODR:
    JMP PTCH18
    NOP
    NOP

;; Where PTCH18 comes back: F2CNT is kept on the stack and set to 1, and the directory is searched.
RTCH18:
BOOT4:
    JSR KILLP
    LDA F2CNT
    PHA
    LDA #1
    STA F2CNT
    LDA #$FF
    STA R0
    JSR LOOKUP
    LDA FILTRK
    BNE UTLD00
    LDA #NOCFIL
    JSR CMDERR

;; F2CNT back; the file's first block, from its entry, and opened as a user file.
UTLD00:
    PLA
    STA F2CNT
    LDA FILTRK
    STA TRACK
    LDA FILSEC
    STA SECTOR
    LDA #USRTYP
    JSR OPNTYP

;; The checksum, in R1, cleared; the record's address into R2 and R3, kept on the stack for the first record (R0 flags
;; it).
UTLD10:
    LDA #$00
    STA R1
    JSR GTABYT
    STA R2
    JSR ADDSUM
    JSR GTABYT
    STA R3
    JSR ADDSUM
    LDA R0
    BEQ UTLD20
    LDA R2
    PHA
    LDA R3
    PHA
    LDA #$00
    STA R0

;; The byte count into R4.
UTLD20:
    JSR GTABYT
    STA R4
    JSR ADDSUM

;; Each byte to the address, and into the checksum.
UTLD30:
    JSR GTABYT
    LDY #$00
    STA (R2),Y
    JSR ADDSUM
    LDA R2
    CLC
    ADC #$01
    STA R2
    BCC UTLD35
    INC R3

;; R4 down; after the last byte, the checksum byte is compared with the sum, and a mismatch is 50.
UTLD35:
    DEC R4
    BNE UTLD30
    JSR GIBYTE
    LDA DATA
    CMP R1
    BEQ UTLD50
    JSR GETHDR
    LDA #NOREC
    JSR CMDER2

;; Not the file's end: the next record; at the end, a jump to the first record's address.
UTLD50:
    LDA EOIFLG
    BNE UTLD10
    PLA
    STA R3
    PLA
    STA R2
    JMP (R2)

;; Gets the next byte of the file (GIBYTE). A record's bytes never include the file's last byte, which is read as its
;; checksum with GIBYTE alone: reaching it here (EOIFLG 0) is error 51, with the block's track and sector.
;; Out: A = the byte
;; Errors: 51 = the record overran the file.
GTABYT:
    JSR GIBYTE
    LDA EOIFLG
    BNE GTABYE
    JSR GETHDR
    LDA #RECOVF
    JSR CMDER2

;; The byte.
GTABYE:
    LDA DATA
    RTS

;; Adds a byte to the checksum, with the carry added back in.
;; In: A = the byte
;; Out: A = R1 = the new sum
ADDSUM:
    CLC
    ADC R1
    ADC #$00
    STA R1
    RTS
