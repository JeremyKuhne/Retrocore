; COMMODORE 1581 DOS: THE LOADER COMMAND, THE SERIAL BUS AND ITS UTILITIES ($A86D-$AEF1)

; The message's end, the & command and the automatic start, the U0> utilities, the serial bus with its fast bytes, and
; the ROM's own test.

;; Builds the error message "nn,TEXT,tt,ss" in ERRBUF, with the current track and sector, and makes the error channel
;; ready to talk it. The message's first byte goes to the channel's byte, the low byte of its last byte's address to
;; the channel's last byte, and the channel's status is set to RDYTLK. The channel's read position, (CB+2), is left at
;; the message's second byte.
;; In: A = the error's number, in BCD
;; Out: CHNDAT+ERRCHN = the message's first byte, LSTCHR+ERRCHN = the low byte of the address of its last,
;; CHNRDY+ERRCHN = RDYTLK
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

;; Is the pointer past ETEND, the address after the table? Only then is the search over.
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

;; The command that loads the auto-boot file, whose name is COPYRIGHT CBM 86.
CBMFIL:
    .byte "&COPYRIGHT CBM 86",$0D

;; Loads and runs the disk's auto-boot file, as the & command does. BOOTVECTOR first makes any error end at
;; CBMBOOTRTN, so a disk without the file starts as usual. JCBMBOOT is its entry for programs in the drive.
CBMBOOT:
    JSR BOOTVECTOR
    PHP
    CLI
    LDY #LENF-1
    STY CMDSIZ
CBMBOOT_COPY_NAME:
    LDA CBMFIL,Y
    STA CMDBUF,Y
    DEY
    BPL CBMBOOT_COPY_NAME
    BMI UTLODR

;; The boot failed, or a booted program is done: the stack and the error vectors go back to normal, and the drive goes
;; idle with message 73. JCBMBOOTRTN is its entry for programs in the drive.
CBMBOOTRTN:
    LDX TOS
    TXS
    JSR RESVECTORS
    SEI
    JMP DIAGRTN

;; Loads a utility from the disk and runs it, as the & command: it never returns. The command's first name is looked
;; up, and opened as a user file (type 3). Then each record, a load address, a count, that many bytes and a checksum
;; byte, is stored, and the first record's address is jumped to, with the file count in F2CNT, 1, for the
;; utility. Errors: 39 = the disk is not the DOS's or the name is not found, 50 = a record's checksum is
;; wrong, 51 = the file ends within a record.
UTLODR:
    JSR AUTOI
    LDA PSECTORSIZ
    CMP #SYSIZ
    BNE UTLODR_NOT_FOUND
    LDA #1
    STA FILTBL
    JSR ONEDRV
    LDA F2CNT
    PHA
    LDA #1
    STA F2CNT
    LDA #$FF
    STA R0
    JSR LOOKUP
    LDA FILTRK
    BNE UTLD00
UTLODR_NOT_FOUND:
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

;; Saves the error vectors, and points VCMDER2 and VERROR at CBMBOOTRTN.
BOOTVECTOR:
    JSR SAVECTORS
    LDA #<CBMBOOTRTN
    STA VCMDER2
    LDA #>CBMBOOTRTN
    STA VCMDER2+1
    LDA #<CBMBOOTRTN
    STA VERROR
    LDA #>CBMBOOTRTN
    STA VERROR+1
    RTS

;; U0>S: sets the DOS's sector interleave for files, SECINC, from the command's fifth byte (CMDBUF+4).
CMDSEC:
    LDA CMDBUF+4
    STA SECINC
    RTS

;; U0>R: sets REVCNT, how often a failed job is tried again, from the command's fifth byte (CMDBUF+4).
CMDRET:
    LDA CMDBUF+4
    STA REVCNT
    RTS

;; U0>I: sets how long the bus must be quiet before a changed track cache is written to the disk, SIEEESET.
IEEES:
    LDA CMDBUF+4
    STA SIEEESET
    RTS

; U0>T: goes to SIGNATURE to test the ROM.
SIGN:
    JMP SIGNATURE

;; The U0> utility commands, by the fourth character: I (IEEES), B (BUSS), S (CMDSEC), R (CMDRET), T (SIGN), M (MEMB)
;; and V (VERIF). Otherwise it is a new device number, 4 to 30, which sets TLKADR to $40 plus it and LSNADR to $20
;; plus it. A command shorter than four characters, or a number out of range, gives 31 SYNTAX ERROR.
CHGUTL:
    SEI
    LDX CMDSIZ
    CPX #4
    BCC UTLBAD
    LDA CMDBUF+3
    CMP #'I'
    BEQ IEEES
    LDA CMDBUF+3
    CMP #'B'
    BEQ BUSS
    CMP #'S'
    BEQ CMDSEC
    CMP #'R'
    BEQ CMDRET
    CMP #'T'
    BEQ SIGN
    CMP #'M'
    BEQ MEMB
    CMP #'V'
    BEQ VERIF
    TAY
    CPY #4
    BCC UTLBAD
    CPY #31
    BCS UTLBAD
    LDA #$40
    STA TLKADR
    LDA #$20
    STA LSNADR
    TYA
    CLC
    ADC TLKADR
    STA TLKADR
    TYA
    CLC
    ADC LSNADR
    STA LSNADR
    RTS

;; Gives 31 SYNTAX ERROR (BADCMD through CMDERR) for a bad U0> utility command.
UTLBAD:
    LDA #BADCMD
    JMP CMDERR

;; U0>B0 and U0>B1: the slow serial bus only, or the fast one too, in bit 3 of FSFLAG.
BUSS:
    LDA FSFLAG
    AND #ALL-BIT3
    STA FSFLAG
    JSR BITIT
    LSR
    LSR
    LSR
    LSR
    ORA FSFLAG
    STA FSFLAG
    RTS

;; U0>V0 and U0>V1: bit 7 of IOBYTE, whether what is written is read back.
VERIF:
    LDA IOBYTE
    AND #ALL-BIT7
    STA IOBYTE
    JSR BITIT
    ORA IOBYTE
    STA IOBYTE
    RTS

;; U0>MR and U0>MW: reads or writes the drive's memory in whole pages over the fast bus, from page CMDBUF+5, CMDBUF+6
;; pages. Writing, the clock line changes for each byte wanted, and ATN is served while it waits.
MEMB:
    SEI
    LDA FSFLAG
    AND #ALL-CLKIN
    STA FSFLAG
    LDY #0
    STY IP
    LDA CMDBUF+5
    STA IP+1
    LDA CMDBUF+4
    CMP #'W'
    BEQ MEMB_ASK_BYTE
    CMP #'R'
    BNE MEMB_BAD
    JSR SPOUT
MEMB_SEND:
    LDA (IP),Y
    JSR HSKRD
    INY
    BNE MEMB_SEND
    INC IP+1
    DEC CMDBUF+6
    BNE MEMB_SEND
    BEQ MEMB_DONE
MEMB_ASK_BYTE:
    LDA PB
    EOR #CLKOUT
    BIT ICR
    STA PB
    LDA #8
MEMB_WAIT_BYTE:
    BIT PB
    BMI MEMB_ATN
    BIT ICR
    BEQ MEMB_WAIT_BYTE
    LDA SDR
    STA (IP),Y
    INY
    BNE MEMB_ASK_BYTE
    INC IP+1
    DEC CMDBUF+6
    BNE MEMB_ASK_BYTE
MEMB_DONE:
    JMP ENDCMD
MEMB_BAD:
    JMP UTLBAD
MEMB_ATN:
    JSR TSTATN
    JMP MEMB_WAIT_BYTE

;; Turns the command's fifth character, '0' or '1', into bit 7. Anything else is 31 SYNTAX ERROR.
;; Out: A = 0 or $80
BITIT:
    LDA CMDBUF+4
    CMP #'1'
    BEQ BITIT_TO_BIT7
    CMP #'0'
    BEQ BITIT_TO_BIT7
    JMP UTLBAD
BITIT_TO_BIT7:
    AND #BIT0
    CLC
    ROR
    ROR
    RTS

;; U0>T, and JSIGNATURE: the ROM's self-test. Every byte from $8002 to $FFFF goes through a 16-bit CRC (the
;; polynomial's bits are 12, 5 and 0, the start value $FFFF), which must match SIGNATURE_LO and SIGNATURE_HI. The zero
;; page it uses is kept on the stack. On a mismatch the LEDs blink four times, over and over (PERR), and it never
;; returns. 318045-01 passes; 318045-02 changed eight bytes but not the signature, so the test fails there.
SIGNATURE:
    PHP
    SEI
    LDA ZPVAR
    PHA
    LDA ZPVAR+1
    PHA
    LDA ZPVAR+2
    PHA
    LDA ZPVAR+3
    PHA
    LDA ZPVAR+4
    PHA
    LDA ZPVAR+5
    PHA
    LDA ZPVAR+6
    PHA
    LDA ZPVAR+7
    PHA
    LDA ZPVAR+8
    PHA
    LDA #$FF
    STA ZPVAR+5
    STA ZPVAR+6
    LDA #<SIGNATURE_LO
    STA ZPVAR+7
    LDA #>SIGNATURE_LO
    STA ZPVAR+8
    LDY #2
SIGNATURE_NEXT_WORD:
    LDA (ZPVAR+7),Y
    STA ZPVAR+1
    TAX
    INY
    LDA (ZPVAR+7),Y
    STA ZPVAR
    TXA
    LDX #16
SIGNATURE_NEXT_BIT:
    STA ZPVAR+2
    CLC
    ROL ZPVAR
    ROL ZPVAR+1
    LDA #0
    STA ZPVAR+3
    STA ZPVAR+4
    BIT ZPVAR+2
    BPL SIGNATURE_TEST_CRC
    LDA #$21
    STA ZPVAR+3
    LDA #$10
    STA ZPVAR+4
SIGNATURE_TEST_CRC:
    BIT ZPVAR+6
    BPL SIGNATURE_SHIFT_CRC
    LDA ZPVAR+3
    EOR #$21
    STA ZPVAR+3
    LDA ZPVAR+4
    EOR #$10
    STA ZPVAR+4
SIGNATURE_SHIFT_CRC:
    CLC
    ROL ZPVAR+5
    ROL ZPVAR+6
    LDA ZPVAR+5
    EOR ZPVAR+3
    STA ZPVAR+5
    LDA ZPVAR+6
    EOR ZPVAR+4
    STA ZPVAR+6
    LDA ZPVAR+1
    DEX
    BNE SIGNATURE_NEXT_BIT
    INY
    BNE SIGNATURE_NEXT_WORD
    INC ZPVAR+8
    BNE SIGNATURE_NEXT_WORD
    LDY ZPVAR+5
    LDX ZPVAR+6
    PLA
    STA ZPVAR+8
    PLA
    STA ZPVAR+7
    PLA
    STA ZPVAR+6
    PLA
    STA ZPVAR+5
    PLA
    STA ZPVAR+4
    PLA
    STA ZPVAR+3
    PLA
    STA ZPVAR+2
    PLA
    STA ZPVAR+1
    PLA
    STA ZPVAR
    CPY SIGNATURE_LO
    BNE SIGNATURE_WRONG
    CPX SIGNATURE_HI
    BNE SIGNATURE_WRONG
    PLP
    RTS
SIGNATURE_WRONG:
    LDX #3
    STX TEMP
    JMP PERR

;; Serves ATN: the computer is sending commands. VATNSRV points here. It abandons what the drive was doing, starts the
;; stack again at TOS, answers by pulling DATA, and takes the command bytes with ACPTR: UNLSN and UNTLK, the drive's
;; own talk and listen addresses, and a secondary address, which for a CLOSE ($Ex) closes the channel at once. When
;; ATN ends it goes to LISTEN, to TALK, or with nothing addressed to ILERR. It never returns. FSFLAG keeps the state:
;; bit 1 while ATN is served, bit 7 for talk, bit 6 for listen, bit 5 when the computer uses the fast bus.
ATNSRV:
    SEI
    LDA SIEEESET
    STA SIEEETIM
    LDA FSFLAG
    AND #ALL-BIT7-BIT6-BIT0
    STA FSFLAG
    LDX TOS
    TXS
    JSR SPINP
    LDA #$80
    STA EOIFLG
    LDA FSFLAG
    ORA #BIT1
    STA FSFLAG
    JSR CLKHI
    JSR DATLOW
    LDA PB
    AND #ALL-ATNA
    STA PB
ATNSRV_WAIT_CLOCK:
    LDA PB
    BPL A2
    AND #CLKIN
    BNE ATNSRV_WAIT_CLOCK

;; Each command byte: UNLSN ends listening.
A3:
    JSR ACPTR
    CMP #UNLSN
    BNE A4
    LDA FSFLAG
    AND #ALL-BIT5-BIT6
    STA FSFLAG
    JMP A6

;; UNTLK ends talking.
A4:
    CMP #UNTLK
    BNE A5
    LDA FSFLAG
    AND #ALL-BIT5-BIT7
    STA FSFLAG
A6:
    JMP A9

;; This drive's talk address.
A5:
    CMP TLKADR
    BNE A7
    LDA FSFLAG
    ORA #BIT7
    AND #ALL-BIT6
    STA FSFLAG
    BNE A8

;; This drive's listen address.
A7:
    CMP LSNADR
    BNE A10
    LDA FSFLAG
    ORA #BIT6
    AND #ALL-BIT7
    STA FSFLAG
    BNE A8

;; A secondary address; the low four bits go into SA, and a CLOSE is done now.
A10:
    TAX
    AND #$60
    CMP #$60
    BNE A11
    TXA
    STA ORGSA
    AND #$0F
    STA SA
    LDA ORGSA
    AND #$F0
    CMP #$E0
    BNE A9
    CLI
    JSR CLOSE
    SEI
A8:
    BIT PB
    BMI A3

;; ATN has ended: sets ATNA again, so that the gate answers the next ATN, and goes on as listener, talker, or to
;; ILERR. A listener whose computer uses the fast bus first sends a byte on it, to say that the drive can too (DRQ).
A2:
    LDA FSFLAG
    AND #ALL-BIT1
    STA FSFLAG
    LDA PB
    ORA #ATNA
    STA PB
    BIT FSFLAG
    BVC A12
    LDA #BIT5
    BIT FSFLAG
    BEQ A14
    JSR DRQ
A14:
    JSR JLISTEN
    JMP XIDLE

;; The talker: the drive takes over the clock line and sends.
A12:
    BIT FSFLAG
    BPL A13
    JSR DATHI
    JSR CLKLO
    JSR DELAY40
    JSR JTALK
    JSR DELAY40

;; Neither.
A13:
    JMP ILERR

;; A byte under ATN that is none of the drive's addresses nor a secondary address: releases every bus line and waits
;; for ATN to end.
A11:
    LDA #0
    STA PB

;; Waits for ATN to be released, then goes to A2.
A9:
    BIT PB
    BPL A2
    BMI A9

;; Tells the computer that this is a fast drive, by sending a 0 on the fast bus once the clock line is released.
DRQ:
    JSR TSTATN
    JSR DEBNC
    AND #CLKIN
    BNE DRQ
    JSR SPOUT
    LDA #0
    STA SDR

;; Waits until the serial port has sent the byte, then goes on into SPINP. The NOPs are the listing's.
FS_WAIT:
    LDA #8
FS_WAIT_SENT:
    BIT ICR
    BEQ FS_WAIT_SENT
    .byte $EA,$EA,$EA,$EA,$EA

;; Turns the fast serial bus around to input: the 8520's serial port to input (CRA bit 6 clear) and the bus driver
;; (FSDIR), through SPIN_PATCH. Interrupts are masked inside and the caller's flags are restored.
SPINP:
    PHP
    SEI
    LDA CRA
    AND #%10111111
    JSR SPIN_PATCH
    LDA PB
    AND #ALL-FSDIR
    STA PB
    PLP
    RTS
    .byte $EA,$EA,$EA,$EA,$EA

;; Turns the fast serial bus around to output: the bus driver (FSDIR) and the 8520's serial port (CRA bit 6 set),
;; through SPOUT_PATCH. Interrupts are masked inside and the caller's flags are restored.
SPOUT:
    PHP
    SEI
    LDA PB
    ORA #FSDIR
    STA PB
    LDA CRA
    ORA #%01000000
    JSR SPOUT_PATCH
    PLP
    RTS

;; Releases DATA: clears its output bit in PB, so the line floats high.
;; Out: A = the value written to PB
;; Keeps: X, Y
DATHI:
    LDA PB
    AND #ALL-DATOUT
    STA PB
    RTS

;; Pulls DATA low: sets its output bit in PB.
;; Out: A = the value written to PB
;; Keeps: X, Y
DATLOW:
    LDA PB
    ORA #DATOUT
    STA PB
    RTS

;; Pulls CLK low: sets its output bit in PB.
;; Out: A = the value written to PB
;; Keeps: X, Y
CLKLO:
    LDA PB
    ORA #CLKOUT
    STA PB
    RTS

;; Releases CLK: clears its output bit in PB, so the line floats high.
;; Out: A = the value written to PB
;; Keeps: X, Y
CLKHI:
    LDA PB
    AND #$FF-CLKOUT
    STA PB
    RTS

;; Reads the bus lines steadily: reads PB until two reads in a row agree. A line's input bit is set while it is
;; pulled: DATIN, CLKIN, and ATN in bit 7.
;; Out: A = the PB value
;; Keeps: X, Y
DEBNC:
    LDA PB
    CMP PB
    BNE DEBNC
    RTS

;; Checks ATN for every wait in the bus code and acts on a change at once. While ATN is being served (bit 1 of FSFLAG)
;; it returns as long as ATN is pulled and goes to A2 when it is released; otherwise it returns as long as ATN is
;; released and, once it is pulled, goes to the ATN server, which drops the caller.
;; Keeps: X, Y
TSTATN:
    LDA #BIT1
    BIT FSFLAG
    BEQ TSTATN_NOT_SERVING
    LDA PB
    BPL TSTATN_ENDED
TSTATN_RETURN:
    RTS
TSTATN_NOT_SERVING:
    LDA PB
    BPL TSTATN_RETURN
    BIT ICR
    JMP JATNSRV
TSTATN_ENDED:
    JMP A2

;; Waits about 40 microseconds: enters DELAY16's loop with a longer count.
;; Keeps: X, Y
DELAY40:
    TXA
    LDX #$0C
    BNE DELAY16+3

;; Waits about 16 microseconds.
;; Keeps: X, Y
DELAY16:
    TXA
    LDX #3
DELAY16_COUNT:
    DEX
    BNE DELAY16_COUNT
    TAX
    RTS

;; The NMI vector's target, which the UI command reaches through the user table. UI alone goes to JNMI, a restart
;; without the tests. UI+ and UI- are meant to set the slow bus's timing in bit 4 of FSFLAG, but the bit that is
;; looked at is 0 in both, so either clears it, which is the 64's timing.
NNMI:
    LDA CMDBUF+2
    CMP #'-'
    BEQ NNMI_SET_TIMING
    SEC
    SBC #'+'
    BNE NNMI_RESTART
NNMI_SET_TIMING:
    AND #BIT1
    ASL
    ASL
    ASL
    STA TMP
    SEI
    LDA FSFLAG
    AND #ALL-BIT4
    ORA TMP
    STA FSFLAG
    RTS
NNMI_RESTART:
    JMP JNMI

;; The drive as talker, once it is addressed to talk: sends the bytes of the channel that SA names, taking each next
;; one from the file with GET, the last one with EOI, until ATN comes. It returns when the secondary address has no
;; channel ready to talk or the channel has no more to send. When the computer uses the fast bus (bit 5 of FSFLAG) the
;; 8520's serial port sends the byte; otherwise it goes out bit by bit. Interrupts are off except across GET, which
;; can wait for a disk job.
;; In: SA = the secondary address, as FNDRCH takes it
TALK:
    SEI
    JSR FNDRCH
    BCS TALK_RETURN
TALK_NEXT_BYTE:
    LDX LINDX
    LDA CHNRDY,X
    BMI TALK_READY
TALK_RETURN:
    RTS
TALK_READY:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    PHP
    JSR CLKHI
    PLP
    BEQ TALK_EOI_ACK
TALK_WAIT_LISTENER:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BNE TALK_WAIT_LISTENER
    LDX LINDX
    LDA CHNRDY,X
    AND #EOI
    BNE TALK_START_BYTE
TALK_EOI_ACK:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BNE TALK_EOI_ACK
TALK_EOI_ACK_END:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BEQ TALK_EOI_ACK_END
TALK_START_BYTE:
    JSR CLKLO
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BNE TALK_START_BYTE
    LDA #BIT5
    BIT FSFLAG
    BEQ TALK_SLOW
    LDA PB
    ORA #FSDIR
    STA PB
    LDA CRA
    ORA #%01000000
    STA CRA
    BIT ICR
    LDX LINDX
    LDA CHNDAT,X
    STA SDR
    LDA #8
TALK_FAST_SENT:
    BIT ICR
    BEQ TALK_FAST_SENT
    LDA CRA
    AND #%10111111
    STA CRA
    LDA PB
    AND #ALL-FSDIR
    STA PB
    BNE TALK_WAIT_TAKEN
TALK_SLOW:
    LDA #8
    STA CONT
TALK_NEXT_BIT:
    JSR DEBNC
    AND #DATIN
    BNE TALK_NO_LISTENER
    LDX LINDX
    LDA CHNDAT,X
    ROR
    STA CHNDAT,X
    BCS TALK_BIT_ONE
    JSR DATLOW
    BNE TALK_BIT_SETUP
TALK_BIT_ONE:
    JSR DATHI
TALK_BIT_SETUP:
    JSR DELAY16
    LDA #BIT4
    BIT FSFLAG
    BNE TALK_BIT_VALID
    JSR DELAY40
TALK_BIT_VALID:
    JSR CLKHI
    JSR DELAY16
    LDA #BIT4
    BIT FSFLAG
    BNE TALK_BIT_END
    JSR DELAY40
TALK_BIT_END:
    JSR CLKLO
    JSR DATHI
    DEC CONT
    BNE TALK_NEXT_BIT
TALK_WAIT_TAKEN:
    JSR TSTATN
    JSR DEBNC
    AND #DATIN
    BEQ TALK_WAIT_TAKEN
    CLI
    JSR GET
    SEI
    JSR TSTATN
    JMP TALK_NEXT_BYTE
TALK_NO_LISTENER:
    JMP FRMERR

;; Receives a byte from the talker, over the slow bus or the fast one, whichever brings it. On the slow bus, for each
;; of eight bits it waits for CLK released, which says that DATA holds the bit, and shifts it in, low bit first; if
;; the serial port gets a whole byte meanwhile, that is the byte. A talker that holds CLK back before the first bit
;; marks the byte as the last (EOI): the drive acknowledges by pulsing DATA and clears EOIFLG.
;; Out: A = the byte, EOIFLG = 0 when the byte came with EOI
;; Keeps: Y
ACPTR:
    BIT ICR
    LDA #8
    STA CONT
ACPTR_WAIT_READY:
    JSR TSTATN
    JSR DEBNC
    AND #CLKIN
    BNE ACPTR_WAIT_READY
    JSR DATHI
    LDA #DATIN
ACPTR_WAIT_LISTENERS:
    BIT PB
    BNE ACPTR_WAIT_LISTENERS
    LDX #$0A
ACPTR_WAIT_CLOCK:
    JSR TSTATN
    DEX
    BEQ ACPTR_EOI
    JSR DEBNC
    AND #CLKIN
    BEQ ACPTR_WAIT_CLOCK
    BNE ACPTR_WAIT_BIT
ACPTR_EOI:
    JSR DATLOW
    LDX #24
ACPTR_EOI_PULSE:
    DEX
    BNE ACPTR_EOI_PULSE
    JSR DATHI
ACPTR_EOI_WAIT:
    JSR TSTATN
    JSR DEBNC
    AND #CLKIN
    BEQ ACPTR_EOI_WAIT
    LDA #0
    STA EOIFLG
ACPTR_WAIT_BIT:
    LDA PB
    EOR #1
    TAX
    LDA ICR
    AND #8
    BEQ ACPTR_SLOW_BIT
    LDA SDR
    STA DATA
    JMP ACPTR_DONE
ACPTR_SLOW_BIT:
    TXA
    LSR
    AND #$02
    BNE ACPTR_WAIT_BIT
    ROR DATA
ACPTR_BIT_END:
    JSR TSTATN
    JSR DEBNC
    AND #CLKIN
    BEQ ACPTR_BIT_END
    DEC CONT
    BNE ACPTR_WAIT_BIT
ACPTR_DONE:
    JSR DATLOW
    LDA DATA
    RTS

;; The drive as listener, once it is addressed to listen: receives each byte the computer sends with ACPTR and hands
;; it to PUT for the channel that SA names. If there is no write channel ready and the secondary address is not an
;; OPEN ($Fx), whose bytes are a file name, it is a bus error. It never returns: it loops for each byte and leaves
;; through ILERR or, when ATN comes, ATNSRV.
;; In: SA = the secondary address, ORGSA = the whole byte
LISTEN:
    SEI
    JSR FNDWCH
    BCS LISTEN_TEST_OPEN
    LDA CHNRDY,X
    ROR
    BCS LISTEN_TAKE_BYTE
LISTEN_TEST_OPEN:
    LDA ORGSA
    AND #$F0
    CMP #$F0
    BEQ LISTEN_TAKE_BYTE
    JMP ILERR
LISTEN_TAKE_BYTE:
    JSR ACPTR
    CLI
    JSR PUT
    JMP LISTEN

;; The computer did not take a bit: the fast-bus flag is cleared too.
FRMERR:
    LDA FSFLAG
    AND #ALL-BIT5
    STA FSFLAG

;; How the drive gives up on the bus: releases DATA and CLK and goes to the idle loop. The computer sees the lines
;; released and takes it as a device error.
ILERR:
    LDA #ATNA
    STA PB

;; Turns the fast serial port to input with SPINP and goes to the idle loop.
XIDLE:
    JSR SPINP
    JMP JIDLE

;; Sets the fast bus's direction, for programs in the drive (JSPINOUT).
;; In: carry = set for output, clear for input
SPINOUT:
    BCS SPINOUT_OUTPUT
    JMP SPINP
SPINOUT_OUTPUT:
    JMP SPOUT
