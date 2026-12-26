; COMMODORE 1581 DOS: THE ERROR MESSAGES ($A602-$A86C)

; As in Dos1541.Errors.asm, with the messages for partitions and the controller.

;; The error messages as "nn, text,tt,ss" is built from them: each entry has its BCD number or numbers, then its text,
;; whose first and last bytes have bit 7 set, with tokens (bytes below $20) for words that messages share. The entries
;; for the words themselves come last (tokens 3 to $B: FILE, OPEN, MISMATCH, NOT, FOUND, DISK, ERROR, WRITE, RECORD).
;; ERMOVE searches the table from its start for a number. A message may have several numbers (20 to 24 and 27 are all
;; READ ERROR). 02 and 77 are the partition command's; 79 and 7A are the texts that B-? and B-* show.
ERRTAB:
    .byte 0,$A0,"O",$CB
    .byte 2,$A0,"SELECTED PARTITIO",$CE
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
    .byte $73,$C3,"OPYRIGHT CBM DOS V10 158",$B1
    .byte $74,$C4,"RIVE",6," READ",$D9
    .byte $75,$C6,"ORMAT ERRO",$D2
    .byte $76,$C3,"ONTROLLER ERRO",$D2
    .byte $77,$D3,"ELECTED PARTITION ILLEGA",$CC
    .byte $79,$D3,"OFTWARE DAVID SIRACUSA. HARDWARE GREG BERLI",$CE
    .byte $7A,$C4,"EDICATED TO MY WIFE LIS",$C1
    .byte 9,$C5,"RRO",$D2
    .byte $A,$D7,"RIT",$C5
    .byte 3,$C6,"IL",$C5
    .byte 4,$CF,"PE",$CE
    .byte 5,$CD,"ISMATC",$C8
    .byte 6,$CE,"O",$D4
    .byte 7,$C6,"OUN",$C4
    .byte 8,$C4,"IS",$CB
    .byte $B,$D2,"ECOR",$C4

;; Reports a job's result as a DOS error; VERROR points here. The job's header goes into TRACK and SECTOR for the
;; message. Codes 3, 14 and 15 are 74 DRIVE NOT READY; 2 and 4 to 11 are 20 and 22 to 29.
;; In: A = the job's result code, X = the job
JERROR:
    PHA
    STX JOBNUM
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
    CMP #$3
    BEQ JERROR_NOT_READY
    CMP #$E
    BEQ JERROR_NOT_READY
    CMP #$F
    BNE ERR2
JERROR_NOT_READY:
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

;; Sets the message for error A, with TRACK and SECTOR, and falls into CMDER3; VCMDER2 points here.
;; In: A = the error number, in BCD
JCMDER2:
    JSR ERRMSG

;; Ends a failed command and goes idle: it never returns. It clears the command buffer and WBAM, starts the error LED
;; flashing, frees the internal channels, and resets the stack pointer to TOS. For a data channel it then frees the
;; channel, unless it is a relative or direct one, of the listener or talker the bus had.
CMDER3:
    JSR CLRCB
    LDA #0
    STA WBAM
    JSR ERRON
    JSR FREICH
    LDA #0
    STA BUFTAB+CBPTR
    LDX TOS
    TXS
    LDA ORGSA
    AND #$F
    STA SA
    CMP #$F
    BEQ ERR10
    SEI
    BIT FSFLAG
    BVS LSNERR
    BMI TLKERR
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
    JMP TLERR

;; Listening: the write channel (FNDWCH).
LSNERR:
    JSR FNDWCH

;; Frees the channel in LINDX unless its file is a relative or direct one, whose type TYPFIL gives as RELTYP or above.
TLERR:
    JSR TYPFIL
    CMP #RELTYP
    BCS ERR10
    JSR FRECHN

;; On to the idle loop, which never returns.
ERR10:
    JMP JIDLE

;; Makes a number below 100 BCD by counting up in decimal mode, with interrupts off, then puts its digits like BCDDEC.
;; In: A = a number from 0 to 99, Y = the offset into the message being built, at (CB+2)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2, decimal = clear
HEXDEC:
    PHP
    SEI
    TAX
    LDA #0
    SED

;; One count up, for each unit of the number.
HEX0:
    CPX #0
    BEQ HEX5
    CLC
    ADC #1
    DEX
    JMP HEX0

;; The count is done: binary mode again, and the caller's flags. Falls into BCDDEC.
HEX5:
    CLD
    PLP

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
