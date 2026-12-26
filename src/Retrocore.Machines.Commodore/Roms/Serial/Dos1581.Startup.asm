; COMMODORE 1581 DOS: START-UP AND THE IDLE LOOP ($AEF2-$B17B)

; The self-test, the tables' set-up, and the loop that waits for commands.

;; The self-test's failure blinker: blinks both LEDs for ever, and never returns. The number of blinks says what
;; failed: one for zero page, two for the ROM checksum, three for the RAM, four for the ROM's signature. This entry is
;; zero page's; the others come in at PERR with the failed test's number in TEMP. The count is kept in the stack
;; pointer, since the RAM may be bad.
PEZRO:
    LDX #0
    .byte SKIP2

;; The other tests' entry: the count is the test's number in TEMP, and goes into the stack pointer.
PERR:
    LDX TEMP
    TXS

;; Starts the blinks again, with the whole count taken back from the stack pointer into X.
PE20:
    TSX

;; One blink: lights both LEDs.
PE30:
    LDA #PWR_LED+ACT_LED
    ORA PA
    STA PA
    TYA

;; The delay with the LED on: each outer pass starts the inner count from Y at first and from 0 after.
PD10:
    CLC

;; The inner count up to 256.
PD20:
    ADC #1
    BNE PD20
    DEY
    BNE PD10
    LDA PA
    AND #ALL-PWR_LED-ACT_LED
    STA PA

;; The same delay with the LEDs off. It also counts the blinks down in X: another blink while X stays 0 or more, then
;; six more waits (X down to $F9) before it starts over.
PE40:
    TYA

;; The outer pass of the off delay.
PD11:
    CLC

;; The inner count of the off delay.
PD21:
    ADC #1
    BNE PD21
    DEY
    BNE PD11
    DEX
    BPL PE30
    CPX #$F9
    BNE PE40
    BEQ PE20

;; The reset vector's target, which the UJ command also reaches: sets the 8520's ports, timer A for the fast bus's
;; clock and its interrupts up, tests the memory, sets the drive's tables up and falls into the idle loop. It never
;; returns. The tests are zero page (each byte takes its own address, counts up 256 times back to it, and clears), the
;; 32K ROM (a checksum) and the RAM from $0100 to $1FFF (an address-sensitive pattern, then its inverse). A failure
;; blinks the LEDs (PEZRO).
DSKINT:
    SEI
    CLD
    LDA #INIT_PRT_PA
    STA PA
    LDA #INIT_DD_PA
    STA DDPA
    LDA #INIT_PRT_PB
    STA PB
    LDA #INIT_DD_PB
    STA DDPB
    LDA #0
    STA TIMA_H
    LDA #6
    STA TIMA_L
    LDA #1
    STA CRA
    LDA #$9A
    STA ICR
    LDY #0
    LDX #0

;; Fills zero page, each byte with its own address.
PU10:
    TXA
    STA $0,X
    INX
    BNE PU10

;; Each byte: does it still hold its address? If not, zero page failed and the LED blinks once.
PU20:
    TXA
    CMP $0,X
    BNE PEZRO

;; Increments the byte 256 times, which must bring it back to the address, then zeroes it, which must read back 0.
PU30:
    INC $0,X
    INY
    BNE PU30
    CMP $0,X
    BNE PEZRO
    STY $0,X
    LDA $0,X
    BNE PEZRO
    INX
    BNE PU20

;; Tests the ROM: counts TEMP up for the failure blinks, then sums the ROM's bytes from $8002 to $FFFF, each carry
;; added into the next byte. The sum and its last carry must come to 1, which CCHKSM sees to.
RM10:
    INC TEMP
    LDX #127
    STX IP+1
    INX
    LDA #0
    STA IP
    LDY #2
    CLC

;; Each page, upwards.
RT10:
    INC IP+1

;; Each byte of the page (from 2 on the first page only). 318045-02 goes on whatever the result: its branch has a
;; displacement of 0. Its eight changed bytes were chosen to keep the sum right all the same.
RT20:
    ADC (IP),Y
    INY
    BNE RT20
    DEX
    BNE RT10
    ADC #255
    STA IP+1
.if REVISION = 1
    BNE PERR2
.else
    BNE CR20
.endif

;; The RAM test's first page, 1.
CR20:
    LDA #$01

;; Sets the page and counts TEMP up once more for the RAM's failure blinks.
CR30:
    STA IP+1
    INC TEMP

;; The RAM test: pages $01 to $1F, with their count in X.
RAMTST:
    LDX #31

;; Fills the pages, each byte with its low address plus its page: a pattern in which no two bytes of a page share a
;; value.
RA10:
    TYA
    CLC
    ADC IP+1
    STA (IP),Y
    INY
    BNE RA10
    INC IP+1
    DEX
    BNE RA10
    LDX #31

;; Checks each page, downwards...
RA30:
    DEC IP+1

;; Each byte from the top: it must hold the pattern; then it gets the pattern's inverse, which must read back; then it
;; is left 0. Any difference blinks three times. After the tests bit 7 of DEJAVU asks for a boot from the disk.
RA40:
    DEY
    TYA
    CLC
    ADC IP+1
    CMP (IP),Y
    BNE PERR2
    EOR #$FF
    STA (IP),Y
    EOR (IP),Y
    STA (IP),Y
    BNE PERR2
    TYA
    BNE RA40
    DEX
    BNE RA30
    LDA #BIT7
    STA DEJAVU
    BNE DIAGOK

;; A ROM or RAM failure: on to PERR with the test's number in TEMP.
PERR2:
    JMP PERR

;; The tests passed, and VNMI points here, so a restart by UI comes with no self-test. The vectors and tables are set
;; up, and with bit 7 of DEJAVU set the disk's auto-boot file is run.
DIAGOK:
    SEI
    LDX #DTOS
    STX TOS
    TXS
    JSR VECTORS
    JSR RESTORE
    BIT DEJAVU
    BPL DIAGRTN
    JMP CBMBOOT

;; Goes idle, with message 73, the DOS's version.
DIAGRTN:
    LDA #$73
    JSR ERRTS0
    JSR TSTATN
    JMP JIDLE

;; Sets the drive's tables up: the device number, 8 to 11, from its two switches into TLKADR and LSNADR; then DSKIN0
;; on.
;; Out: A = the result of the controller's restore job, when its reset worked
RESTORE:
    LDA PA
    AND #DEV_SEL1+DEV_SEL2
    LSR
    LSR
    LSR
    ORA #$48
    STA TLKADR
    EOR #$60
    STA LSNADR
    LDX #NUMJOB
    LDA #>BAM2

;; Each buffer's page into BUFIND: 9 buffers from $0300 up, the last two for the BAM.
DSKIN0:
    STA BUFIND,X
    SEC
    SBC #1
    DEX
    BPL DSKIN0
    LDX #0
    LDY #0

;; Each buffer's pointer, its page from BUFIND; then the command buffer's and the error message's.
INTT1:
    LDA #0
    STA BUFTAB,X
    INX
    LDA BUFIND,Y
    STA BUFTAB,X
    INX
    INY
    CPY #BFCNT+2
    BNE INTT1
    LDA #<CMDBUF
    STA BUFTAB,X
    LDA #>CMDBUF
    STA BUFTAB+1,X
    LDA #<ERRBUF
    STA BUFTAB+2,X
    LDA #>ERRBUF
    STA BUFTAB+3,X
    LDA #$FF
    LDX #MAXSA

;; Marks every secondary address as having no channel, $FF in LINTAB.
DSKIN1:
    STA LINTAB,X
    DEX
    BPL DSKIN1
    LDX #MXCHNS-1

;; Frees each channel's buffers. Then the command and error channels take theirs; secondary address 15 is the command
;; channel (for writing, bit 7), the internal address 16 the error channel; the command channel is ready to listen and
;; the error channel to talk. BUFUSE leaves the first seven buffers free. The other defaults follow, and the
;; controller is reset and, if that worked, the head restored. A reset that fails sets the message 76 CONTROLLER
;; ERROR; the result of the restore isn't looked at.
DSKIN2:
    STA BUF0,X
    STA BUF1,X
    STA SS,X
    DEX
    BPL DSKIN2
    LDA #BFCNT+2
    STA BUF0+CMDCHN
    LDA #BFCNT+3
    STA BUF0+ERRCHN
    LDA #ERRCHN
    STA LINTAB+ERRSA
    LDA #CMDCHN+$80
    STA LINTAB+CMDSA
    LDA #LXINT
    STA LINUSE
    LDA #RDYLST
    STA CHNRDY+CMDCHN
    LDA #RDYTLK
    STA CHNRDY+ERRCHN
    LDA #$80
    STA BUFUSE
    LDA #1
    STA WPSW
    JSR USRINT
    JSR LRUINT
    LDA #1
    STA SECINC
    LDA #2
    STA REVCNT
    LDA #0
    STA DKORAMASK
    LDA #ALL
    STA DKANDMASK
    LDA #<BUFFCACHE
    STA CACHE
    LDA #>BUFFCACHE
    STA CACHE+1
    LDA #BIT3
    STA FSFLAG
    LDA #$33
    STA DOSVER
    LDA #$44
    STA VERNUM
    LDA #SYSIOB
    STA IOBYTE
    LDA #$50
    STA MOTORACC
    LDA #32
    STA SIEEESET
    LDX #0
    LDA #RESET_DV
    JSR STROBE_CONTROLLER
    CMP #2
    BCS DSKIN2_CONTROLLER_ERROR
    LDA #RESTORE_DV
    JMP STROBE_CONTROLLER
DSKIN2_CONTROLLER_ERROR:
    LDA #CNTRER
    JMP ERRTS0

;; Sets the disk's own limits, which leaving a partition does too: tracks 1 to 80 as the DOS counts them (0 to 79 for
;; the controller), the directory on track SYSTRACK, from sector SYSDIRSEC.
SETDEF:
    LDA #0
    STA PSTARTRK
    LDA #1
    STA STARTRK
    LDA #SYSDIRSEC
    STA DIRST
    LDA #81
    STA MAXTRK
    LDA #79
    STA PMAXTRK
    LDA #SYSTRACK
    STA DIRTRK
    RTS

;; Sets the disk's format: 40 of the DOS's sectors a track, which are 10 of 512 bytes on each side, numbered from 1,
;; and the fill byte and gap for formatting.
PSETDEF:
    LDA #40
    STA NUMSEC
    LDY #SYSIZ
    STY PSECTORSIZ
    LDA NSECKS,Y
    STA PNUMSEC
    STA PENDSEC
    STA MAXSEK
    DEY
    STY PSTARTSEC
    STY MINSEK
    LDA #$F5
    STA FILLBYTE
    LDA #35
    STA GAP3
    RTS

;; The idle loop, which the DOS runs when the bus has nothing for it. Entering it releases the bus lines and runs a
;; command that is waiting in the command channel (CMDWAT). Each pass serves ATN when the interrupt has left it
;; pending (bit 0 of FSFLAG), lights the activity LED while a file is open, a job waits or the track cache is changed,
;; closes the channels when the disk was changed, sets the error LED's bit while there is an error, and writes the
;; track cache out once SIEEETIM has run down. It never returns.
IDLE:
    SEI
    LDA #ATNA
    STA PB
    CLI
    LDA CMDWAT
    BEQ IDLE_PASS
    LDA #0
    STA CMDWAT
    JSR PARSXQ
    JSR SPINP
IDLE_PASS:
    CLI
    LDA #BIT0
    BIT FSFLAG
    BEQ IDLE_TEST_ACTIVITY
    JMP JATNSRV
IDLE_TEST_ACTIVITY:
    LDA DIRTY
    BNE IDLE_ACTIVE
    LDY #NUMJOB+1
    LDX #14
IDLE_TEST_CHANNEL:
    LDA LINTAB,X
    CMP #$FF
    BNE IDLE_ACTIVE
    DEY
    BMI IDLE_NEXT_CHANNEL
    LDA a:JOBS,Y
    BMI IDLE_ACTIVE
IDLE_NEXT_CHANNEL:
    DEX
    BPL IDLE_TEST_CHANNEL
    LDA LEDPRINT
    AND #ALL-ACT_LED
    STA LEDPRINT
    JMP IDLE_TEST_DISK_CHANGE
IDLE_ACTIVE:
    LDA LEDPRINT
    ORA #ACT_LED
    STA LEDPRINT
IDLE_TEST_DISK_CHANGE:
    LDA WPSW
    BEQ IDLE_TEST_ERROR
    JSR CLDCHN
IDLE_TEST_ERROR:
    LDX ERWORD
    BEQ IDLE_NO_ERROR
    LDA LEDPRINT
    ORA #PWR_LED
    STA LEDPRINT
    BNE IDLE_TEST_CACHE
IDLE_NO_ERROR:
    LDA LEDPRINT
    AND #ALL-PWR_LED
    STA LEDPRINT
IDLE_TEST_CACHE:
    LDA SIEEETIM
    BNE IDLE_AGAIN
    JSR IEEEDUMPTRK
IDLE_AGAIN:
    JMP IDLE_PASS

;; Writes the track cache to the disk if it is changed, keeping JOBNUM, TRACK and SECTOR.
IEEEDUMPTRK:
    LDA DIRTY
    BEQ IEEEDUMPTRK_RETURN
    LDA #BIT6
    STA JOBRTN
    LDA JOBNUM
    PHA
    LDA TRACK
    PHA
    LDA SECTOR
    PHA
    LDX #$07
    JSR JDUMPTRK
    PLA
    STA SECTOR
    PLA
    STA TRACK
    PLA
    STA JOBNUM
IEEEDUMPTRK_RETURN:
    RTS
