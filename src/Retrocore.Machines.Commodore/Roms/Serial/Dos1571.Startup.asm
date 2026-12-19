; COMMODORE 1571 DOS 3.0: START-UP AND THE IDLE LOOP ($EA6E-$EC9D)

; As in Dos1541.Startup.asm, with the 1571's tests and set-up.

;; The self-test's failure blinker: blinks the activity LED for ever, and never returns. The number of blinks says
;; what failed: one for zero page, two for the ROM checksum, three for the RAM. This entry is zero page's, with X = 0;
;; the others come in at PERR with the failed test's number in TEMP. The count is kept in the stack pointer, since the
;; RAM may be bad. After the blinks the LED stays dark for three more delays, and the series starts again. On entry at
;; the label: PERR = the failed test's number, from TEMP, becomes the count of blinks less one; REA7D = where the code
;; in the patch area (PEA7A) returns, with the LEDs on.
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

;; One blink: lights the activity LED (LED0; LED1 is 0 and adds nothing) through PEA7A, which also makes VIA 2's port
;; B drive it.
PE30:
    LDA #LED0+LED1
    ORA LEDPRT
    JMP PEA7A

;; Where PEA7A returns, the LED on: waits with it on, in a delay loop where Y counts the outer passes down to 0 and A
;; the inner ones up to 256. Then the LED goes off.
REA7D:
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
    LDA LEDPRT
    AND #$FF-LED0-LED1
    STA LEDPRT

;; The same delay with the LED off. It also counts the blinks down in X: another blink while X stays 0 or more, then
;; three more waits (X down to $FC) before it starts over.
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
    CPX #$FC
    BNE PE40
    BEQ PE20

;; The reset vector's target, which the UJ command also reaches: sets the processor up, tests the drive, sets its
;; tables up and falls into the idle loop. It never returns. The tests are zero page (each byte takes its own address,
;; counts up 256 times back to it, and clears), the 32K ROM (a checksum) and the RAM from $0100 to $07FF (an
;; address-sensitive pattern, then its inverse). A failure blinks the activity LED (PEZRO). With interrupts off and
;; binary mode set it first sets up the VIA 1 port directions and bus lines in a patch (PATCH5, PTCH22), which returns
;; at DKIT10.
DSKINT:
    SEI
    CLD
    LDX #$66
    JMP PATCH5

;; The self-test, after the ports' set-up. The INX has no effect, since X is loaded again at once.
DKIT10:
    INX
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

;; Tests the ROM: counts TEMP up for the failure blinks, then sums the ROM's bytes from $8002 up to $FFFF (Y starts at
;; 2 only on the first page, skipping the signature bytes), each carry added into the next byte. The final carry is
;; added in, and the total must be 0; the checksum byte at $C000 is chosen to make it so. In -03 the loop starts with
;; the page after $80: the pages summed are $81 to $FF (from $8102) and then page 0, which is zero page, where -05
;; sums $80 to $FF. The -03 bytes balance only with zero page included (all 0 but TEMP), so that is deliberate.
RM10:
    INC TEMP
.if REVISION = 3
    LDX #$80
    STX IP+1
    LDA #0
    STA IP
    LDY #2
    CLC

;; Each page, upwards.
RT10:
    INC IP+1

;; Each byte of the page (from 2 on the first page only).
RT20:
    ADC (IP),Y
    INY
    BNE RT20
    DEX
    BNE RT10
    ADC #$FF
    STA IP+1
    BNE PERR2
    NOP
.else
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

;; Each byte of the page (from 2 on the first page only).
RT20:
    ADC (IP),Y
    INY
    BNE RT20
    DEX
    BNE RT10
    ADC #255
    STA IP+1
    BNE PERR2
.endif
    NOP
    NOP
    NOP

;; After the ROM test: the RAM test's first page, 1. The ROM test falls into it through NOPs.
CR20:
    LDA #$01

;; Sets the page and counts TEMP up once more for the RAM's failure blinks.
CR30:
    STA IP+1
    INC TEMP

;; The RAM test: pages 1 to 7, with their count in X.
RAMTST:
    LDX #7

;; Fills pages 1 to 7, each byte with its low address plus its page: a pattern in which no two bytes of a page share a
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
    LDX #7

;; Checks each page, downwards...
RA30:
    DEC IP+1

;; ...each byte from the top: it must hold the pattern; then it gets the pattern's inverse, which must read back; then
;; it is left 0. Any difference blinks three times.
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
    BEQ DIAGOK

;; A ROM or RAM failure: on to PERR with the test's number in TEMP.
PERR2:
    JMP PERR

;; The tests passed, and the NMI vector points here (VNMI is set below), so a reinitialization comes with no
;; self-test. It goes through PTCH31 which sets the stack pointer to TOPWRT and returns at RTCH31.
DIAGOK:
    JMP PTCH31

;; Sets up everything the DOS keeps in RAM, in this order: the LED off, and ATN's interrupt on VIA 1's CA1 (PCR1 = 3,
;; IFR1 and IER1 = $82); the drive's talk and listen addresses from the device jumpers on port B bits 5 and 6 (talk
;; $48 plus the jumpers' number, and listen the talk address EOR $60); the buffers' pointers; the channels and
;; secondary addresses; the buffers' use; the disk changed flags; the user and LRU tables; the controller and its
;; mechanism (PTCH10); the NMI vector; the sector interleave (6) and the retries (5); message 73, the DOS version; the
;; bus lines; and then the burst-mode serial port (PTCH29). It does not return: it falls into the idle loop. -03 sets
;; WPSW to 1 itself. -05 does it in the patch PTCH72, which also sets SWAPFG to 1.
RTCH31:
    LDA LEDPRT
    AND #$FF-LED0-LED1
    STA LEDPRT
    LDA #3
    STA PCR1
    LDA #%10000010
    STA IFR1
    STA IER1
    LDA PB
    AND #%01100000
    ASL
    ROL
    ROL
    ROL
    ORA #$48
    STA TLKADR
    EOR #$60
    STA LSNADR

;; Sets up the buffer pointer table: BUFTAB gets the low byte 0 and the page from BUFIND for each of the BFCNT data
;; buffers, then the command buffer and error buffer.
INTTAB:
    LDX #0
    LDY #0

;; Each data buffer's pointer, its page from BUFIND.
INTT1:
    LDA #0
    STA BUFTAB,X
    INX
    LDA BUFIND,Y
    STA BUFTAB,X
    INX
    INY
    CPY #BFCNT
    BNE INTT1
    LDA #<CMDBUF
    STA BUFTAB,X
    INX
    LDA #>CMDBUF
    STA BUFTAB,X
    INX
    LDA #<ERRBUF
    STA BUFTAB,X
    INX
    LDA #>ERRBUF
    STA BUFTAB,X
    LDA #$FF
    LDX #MAXSA

;; Marks every secondary address as having no channel, $FF in LINTAB.
DSKIN1:
    STA LINTAB,X
    DEX
    BPL DSKIN1
    LDX #MXCHNS-1

;; Frees each channel's buffers: $FF in BUF0, BUF1 and SS for the six channels. Then the command and error channels
;; take their buffers, the BAM's channel has none, secondary address 15 is the command channel (for writing, bit 7),
;; the internal address 16 is the error channel, the command channel is ready to listen and the error channel ready to
;; talk. BUFUSE is set so that only the five data buffers are free.
DSKIN2:
    STA BUF0,X
    STA BUF1,X
    STA SS,X
    DEX
    BPL DSKIN2
    LDA #BFCNT
    STA BUF0+CMDCHN
    LDA #BFCNT+1
    STA BUF0+ERRCHN
    LDA #$FF
    STA BUF0+BLINDX
    STA BUF1+BLINDX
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
    LDA #$E0
    STA BUFUSE
    LDA #$FF
    STA BUFUSE+1
.if REVISION = 3
    LDA #1
    STA WPSW
.else
    JSR PTCH72
    NOP
.endif
    STA WPSW+1
    JSR USRINT
    JSR LRUINT
    JSR PTCH10
    LDA #<DIAGOK
    STA VNMI
    LDA #>DIAGOK
    STA VNMI+1
    LDA #6
    STA SECINC
    LDA #5
    STA REVCNT

;; Puts message 73, the DOS version, in the error channel, clears port B, sets VIA 1's port B direction to $1A, and
;; runs PTCH29, which clears the mode bit of VIA 1's port A, sets up the CIA's timer and serial port and tests ATN,
;; then returns into the idle loop.
SETERR:
    LDA #$73
    JSR ERRTS0
    LDA #$00
    STA PB
    LDA #%00011010
    STA DDRB1
    JSR PTCH29

; The idle loop, which the DOS runs when the bus and the controller have nothing for it. Entering it at IDLE releases
; CLK, DATA and ATNA and runs a command that is waiting in the command channel (CMDWAT, through PTCH19 which parses
; and runs it, then sets the serial port to input). Every pass ends by jumping to IDL1, so only the IDLE entry does
; those two things. Each pass serves ATN when the interrupt has left it pending (PTCH30, which picks the fast or the
; 1541-mode service), lights the activity LED while a file is open or a job runs, and flashes the error LED. It never
; returns.
IDLE:
    CLI
    LDA PB
    AND #$E5
    STA PB
    LDA CMDWAT
    BEQ IDL1
    LDA #0
    STA CMDWAT
    NOP
    NOP
    JMP PTCH19

;; Where the patch returns after running the command, then falls into IDL1.
RTCH19:

;; Each pass starts here: has ATN set ATNPND? Then the computer wants the bus.
IDL1:
    CLI
    LDA ATNPND
    BEQ IDL01
    JMP PTCH30

;; Counts, for each drive, its open files and its running jobs: drive 0's in TEMP, drive 1's in TEMP+1. The secondary
;; addresses go first, 14 down to 0, counted in TEMP+3.
IDL01:
    CLI
    LDA #14
    STA TEMP+3
    LDA #0
    STA TEMP
    STA TEMP+1

;; Each LINTAB entry that is not $FF is a file open: its channel's active buffer's last job (LSTJOB) says which drive
;; it is on.
IDL2:
    LDX TEMP+3
    LDA LINTAB,X
    CMP #$FF
    BEQ IDL3
    AND #$3F
    STA LINDX
    JSR GETACT
    TAX
    LDA LSTJOB,X
    AND #1
    TAX
    INC TEMP,X

;; The next secondary address; then the jobs.
IDL3:
    DEC TEMP+3
    BPL IDL2
    LDY #BFCNT-1

;; Each job in the queue (JOBS) with its top bit set is still running: its drive bit says which drive it is for.
IDL4:
    LDA a:JOBS,Y
    BPL IDL5
    AND #1
    TAX
    INC TEMP,X

;; The next job. Then the LEDs, with interrupts off since an interrupt changes LEDPRT: the new value is built on the
;; stack from the current one less the drive's LED, and DRVNUM is kept in R0. Drive 0 is busy if TEMP is nonzero; if
;; its disk changed flag WPSW is also set, its channels are closed first (CLDCHN).
IDL5:
    DEY
    BPL IDL4
    SEI
    LDA LEDPRT
    AND #$FF-LED0
    PHA
    LDA DRVNUM
    STA R0
    LDA #0
    STA DRVNUM
    LDA TEMP
    BEQ IDL7
    LDA WPSW
    BEQ IDL6
    JSR CLDCHN

;; The busy drive's LED on.
IDL6:
    PLA
    ORA #LED0
    PHA

;; Drive 1, the same with its own counter and flag; its LED bit LED1 is 0 in this source, so it lights nothing.
IDL7:
    INC DRVNUM
    LDA TEMP+1
    BEQ IDL9
    LDA WPSW+1
    BEQ IDL8
    JSR CLDCHN

;; The busy drive's LED bit on (a bit that is 0).
IDL8:
    PLA
    ORA #LED1
    PHA

;; Puts DRVNUM back and takes the LEDs from the stack. While ERWORD is nonzero the error LED is flashing, and the
;; LEDs' current state is used instead, so the flash is not lost. A count of $80 skips the timer test and counts at
;; once.
IDL9:
    LDA R0
    STA DRVNUM
    PLA
    LDX ERWORD
    BEQ IDL12
    LDA LEDPRT
    CPX #$80
    BNE IDL10
    JMP IDL11

;; Times one unit of the flash: VIA 1's timer 1 high byte, started at $A0, falls below $80 in some milliseconds. While
;; it is above, nothing counts; once it has fallen it is started again and one unit counts.
IDL10:
    LDX TIMER1
    BMI IDL12
    LDX #$A0
    STX TIMER1

;; One unit counted off ERWORD. When it reaches 0 the error LED's bit (ERLED) is toggled, and the count starts again
;; from 16 units.
IDL11:
    DEC ERWORD
    BNE IDL12
    EOR ERLED
    LDX #16
    STX ERWORD

;; Sets the LEDs in LEDPRT and starts the next pass.
IDL12:
    STA LEDPRT
    JMP IDL1
