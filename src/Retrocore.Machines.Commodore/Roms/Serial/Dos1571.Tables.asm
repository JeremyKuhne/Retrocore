; COMMODORE 1571 DOS 3.0: THE TABLES AND THE VECTORS ($FE85-$FFFF)

; The ROM's tables, the patches the 1541 had here, and the vectors.

;; 18: the directory's and the side 0 BAM's track.
DIRTRK:
    .byte 18

;; 4: the BAM's bytes for each side 0 track.
BAMSIZ:
    .byte 4

;; 4: where the BAM's track entries start in its sector; nothing reads it.
MAPOFF:
    .byte 4

;; $90: the disk name's offset in the BAM sector.
DSKNAM:
    .byte $90

;; The DOS commands' letters, VIDMBUP&CRSN; a command's number is its index here.
CMDTBL:
    .byte "VIDMBUP&CRSN"

;; Each command's routine, low bytes, in CMDTBL's order. The vector table at $BF00 points programs at it.
CJUMPL:
    .byte <VERDIR,<INTDRV,<DUPLCT
    .byte <MEM,<BLOCK,<USER
    .byte <RECORD
    .byte <UTLODR
    .byte <DSKCPY
    .byte <RENAME,<SCRTCH,<NEW

;; The same routines' high bytes. The five bytes after it are the syntax images of copy, rename, scratch, new and
;; LOAD, the bits each forbids, which the parser reaches through STRUCT.
CJUMPH:
    .byte >VERDIR,>INTDRV,>DUPLCT
    .byte >MEM,>BLOCK,>USER
    .byte >RECORD
    .byte >UTLODR
    .byte >DSKCPY
    .byte >RENAME,>SCRTCH,>NEW
    .byte %01010001
    .byte %11011101
    .byte %00011100
    .byte %10011110
    .byte %00011100

;; OPEN's modes: R, W, A, M.
MODLST:
    .byte "RWAM"

;; The file types OPEN takes: D, S, P, U, L.
TPLST:
    .byte "DSPUL"

;; The types' names' first letters, DSPUR (DEL, SEQ, PRG, USR, REL).
TYPLST:
    .byte "DSPUR"

;; Their second letters, EERSE.
TP1LST:
    .byte "EERSE"

;; Their third letters, LQGRL.
TP2LST:
    .byte "LQGRL"

;; Each drive's LED bit: LED0, LED1.
LEDMSK:
    .byte LED0,LED1

;; 0: BIT with it clears negative and overflow and sets zero.
ER00:
    .byte 0

;; $3F: BIT with it clears negative and overflow.
ER0:
    .byte $3F

;; $7F: BIT with it sets overflow and clears negative.
ER1:
    .byte $7F

;; $BF: BIT with it sets negative and clears overflow.
ER2:
    .byte $BF

;; $FF: BIT with it sets negative and overflow.
ER3:
    .byte $FF

;; Each zone's sectors per track, 17, 18, 19 and 21, which the old (1541) controller and the free-block search use.
NUMSEC:
    .byte 17,18,19,21

;; FM4040, "A": the format NEW writes and a disk's BAM must have.
VERNUM:
    .byte FM4040

;; 4 zones; PTCH26 returns it for the zone search. In -03 the old controller also used it as the base of its zone
;; search, reading TRKNUM through it.
NZONES:
    .byte 4

;; Each zone's first track past it, 36, 31, 25, 18, searched down by MAXSEC to find a track's zone.
TRKNUM:
    .byte 36,31,25,18

; The head offsets the error recovery steps through, 1, -1, -1, 1, ended by 0.
OFFSET:
    .byte 1,$FF,$FF,1,0

;; Each buffer's page, $03-$07, by its number (the sixth byte repeats $07).
BUFIND:
    .byte $03,$04,$05,$06,$07,$07

;; $FF in both revisions; the listing leaves it to be defined. The checksum byte of this ROM is at $C000.
ECHKSM:
    .byte $FF

; Jumps through VNMI, which the reset sets to DIAGOK, so a plain UI command restarts the DOS without the self-test.
; Never returns.
NMI:
    JMP (VNMI)

;; The power-on blink's patch: lights the LEDs and sets VIA 2's port B direction so the LED is an output, then goes
;; back to REA7D.
;; In: A = LEDPRT with the LED bits set
PEA7A:
    STA LEDPRT
    STA LEDOUT
    JMP REA7D

;; Waits about 40 microseconds at 1 MHz, for a slow (VIC-20 speed) host: the 1541-mode talk routine calls it for each
;; bit when DRVTRK+1 is 0. Also in the jump table at $BF00.
;; Out: A = X
SLOWD:
    TXA
    LDX #5
SLOWE:
    DEX
    BNE SLOWE
    TAX
    RTS

;; Pulls the clock line (CLKLOW), then releases data (DATHI), which returns.
CLKDAT:
    JSR CLKLOW
    JMP DATHI

;; The NMI vector's target, which the UI command reaches through the user table: UI- sets DRVTRK+1 non-zero (no extra
;; delay, the 64's speed), UI+ sets it to 0 (the VIC-20's), and UI alone goes to NMI.
NNMI:
    LDA CMDBUF+2
    CMP #'-'
    BEQ NNMI10
    SEC
    SBC #'+'
    BNE NMI
NNMI10:
    STA DRVTRK+1
    RTS

;; The reset's VIA 1 set-up: stores X in port A's direction register, then sets the ports through PTCH22 and PTCH22R.
;; In: X = port A's directions ($66)
PATCH5:
    STX DDRA1
    LDA #$02
    JMP PTCH22

;; Sets VIA 1's port B direction to $1A and goes back to DKIT10.
PTCH22R:
    LDA #$1A
    STA DDRB1
    JMP DKIT10

;; Fixes EOI's timing: waits until the data line reads released, every listener ready, before starting VIA 1's timer
;; 1, then goes back to ACP00.
PATCH6:
    LDA PB
    AND #$01
    BNE PATCH6
    LDA #$01
    STA T1HC1
    JMP ACP00

;; NEW's format step: sets FTNUM to $FF, MAXTRK to 36 in 1541 mode or 71 in 1571 mode, then formats through PTCH28.
PATCH7:
    LDA #$FF
    STA FTNUM
    LDA POTA1
    AND #$20
    BNE PATCH7_DOUBLE_SIDED
    LDA #36
    .byte SKIP2
PATCH7_DOUBLE_SIDED:
    LDA #71
    STA MAXTRK
    JMP PTCH28

;; The stepper's outward step (STPOUT): samples the track 0 sensor (POTA1's bit 0) in pairs: a pair that disagrees
;; steps on at once, and when 100 pairs in a row agree and the last reads 0 (the head on track 0, by the book's port
;; table) with the stepper phase at 0 and no micro-stepping (ADRSED), it clears STEPS and ends at END33. Otherwise it
;; counts the step and steps on at PPPPPP.
PATCH9:
    TYA
    PHA
    LDY #100
PATCH9_SAMPLE_SENSOR:
    LDA POTA1
    ROR
    PHP
    LDA POTA1
    ROR
    ROR
    PLP
    AND #$80
    BCC PATCH9_FIRST_READ_LOW
    BPL PATCH9_KEEP_STEPPING
    BMI PATCH9_READS_AGREE
PATCH9_FIRST_READ_LOW:
    BMI PATCH9_KEEP_STEPPING
PATCH9_READS_AGREE:
    DEY
    BNE PATCH9_SAMPLE_SENSOR
    BCS PATCH9_KEEP_STEPPING
    LDA DSKCNT
    AND #$03
    BNE PATCH9_KEEP_STEPPING
    LDA ADRSED
    BNE PATCH9_KEEP_STEPPING
    PLA
    TAY
    LDA #$00
    STA STEPS
    JMP END33
PATCH9_KEEP_STEPPING:
    PLA
    TAY
    INC STEPS
    LDX DSKCNT
    DEX
    JMP PPPPPP

;; Sets up the old (1541) controller, at reset and for U0>M0: CNTINT, the CP/M interleave CPMIT to 5, IRQJMP to IRQ,
;; MAXTRK to 36, then side 0 (SET_SIDE with carry clear).
PTCH10:
    JSR CNTINT
    LDA #5
    STA CPMIT
    LDA #<IRQ
    STA IRQJMP
    LDA #>IRQ
    STA IRQJMP+1
    LDA #36
    STA MAXTRK
    CLC
    JMP SET_SIDE

;; NEW's drive set-up: stores A in NODRV and sets the LEDs (SETLDS).
;; In: A = DRVNUM's bit 0
PTCH11:
    STA NODRV
    JMP SETLDS

;; The error recovery's head offset: sets ADRSED (micro-stepping) to the offset and moves the head (HEDOFF).
;; In: A = the offset
PTCH12:
    STA ADRSED
    JMP HEDOFF

;; Moves the head back after the recovery (HEDOFF) and clears ADRSED.
;; In: A = the offset to undo
PTCH13:
    JSR HEDOFF
    LDA #$00
    STA ADRSED
    RTS

;; The end of B-W: Y = LINDX, then RNDGET to fetch the channel's next byte.
PTCH15:
    LDY LINDX
    JMP RNDGET
    .res $FFE6-*,$FF
    .word FORMAT
    .word TRNOFF

;; The U commands' vectors: U1 (UBLKRD), U2 (UBLKWT), U3-U8 into buffer 2 at $0500-$050F, then the processor's NMI,
;; RESET and IRQ vectors, which U9, U: and U; reach. Before it are the vectors to FORMAT and TRNOFF.
UBLOCK:
    .word UBLKRD
    .word UBLKWT
    .word $0500
    .word $0503
    .word $0506
    .word $0509
    .word $050C
    .word $050F
    .word NNMI
    .word DSKINT
    .word SYSIRQ
