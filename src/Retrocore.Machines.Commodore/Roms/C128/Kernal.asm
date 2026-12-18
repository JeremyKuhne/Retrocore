;; COMMODORE 128 KERNAL ($E000-$FFFF)
;;
;; The kernal, the last 8K of 318020 (the chip at $C000-$FFFF, after the screen editor and the Z80 BIOS): start-up
;; (the MMU, the RAM code, the function ROMs, C64 mode and the soft reset), the I/O chips' set-up, the serial bus with
;; the 1571's fast serial mode and burst loads, RS-232, the Datasette, the channels and files behind OPEN, CLOSE,
;; CHKIN, CKOUT, BASIN, BSOUT, GETIN, LOAD and SAVE, the jiffy clock, the messages and errors, the routines that reach
;; any bank (INDFET, JSRFAR...), disk booting, the interrupt entries, the keyboard decode tables the editor uses, and
;; the jump table. Much of the I/O code is the 64's kernal's, changed for the 128's banks and fast serial bus.
;;
;; THE LAYOUT
;;
;; - $E000: start-up, RESTOR, VECTOR, RAMTAS, INSTALL, IOINIT, SECURE, the function ROM poll and C64 mode, with their
;;   tables.
;; - $E33B: the serial bus. $E5FF: RS-232: sending, receiving, the channels ($E729) and the NMI ($E805).
;; - $E8D0: the tape: headers, the motor, reading and writing. $EEEB: the channels, OPEN, CLOSE, LOAD (with BURST),
;;   SAVE, the clock, the errors and the messages.
;; - $F731: the small calls (SETNAM to LKUPLA), the bank routines and CONFIG, and from $F800 the RAM code INSTALL
;;   copies to $02A2 and $03F0 (assembled for those addresses with .logicalorg).
;; - $F867: PHOENIX and disk booting. $FA17: PRIMM and the NMI and IRQ handlers (NNMI, NIRQ). $FA80: the keyboard
;;   decode tables.
;; - $FC40 (-05 only): patches. $FF05: the interrupt entries, copied to every RAM bank. $FF47: the jump table (the
;;   128's calls, then from $FF81 the 64's), the soft reset vector at $FFF8 and the processor's vectors.
;;
;; REVISION picks the chip: 3 (318020-03) or 5 (318020-05). -05 fixes BASIN from the screen, slow loads for BOOT, the
;; VDC's PAL set-up and RS-232's start-up, rewrites the x-line RS-232 open's DSR test (with the same results), routes
;; DMA_CALL's jump table entry to a patch in the editor ROM, shifts CAPS LOCK's Q, and sets the version byte at $FF80
;; to 1; its patches are at $FC40.
;;
;; Names follow Commodore's kernal listing (K128), the decode tables' Commodore's editor listing (E128); the names
;; Mapping the Commodore 128 (M128) gives that differ are kept with Also:, except where they would clash: M128 calls
;; START RESET, and the routines the kernal's vectors reach (NOPEN, NBASIN, NIRQ, NNMI...) by their vectors' names
;; (OPEN, BASIN, IRQ, NMI). The jump table's entries the listing leaves unnamed take M128's J names (JSPIN_SPOUT,
;; JSETBNK...), or J and the listing's routine name where M128 has none; the entries the listing names (GET_CFG, OPEN
;; to CLALL, CLOCK) keep its names, with M128's in Also:. The listing's numbered local labels are our own names, after
;; what the code does.
;;
;; Maintained by hand. C128RomSourceTests check that each revision assembles byte-identically to its chip.

.cpu Mos6502

.ifndef REVISION
REVISION = 5
.endif
.assert REVISION = 3 .or REVISION = 5, "REVISION is 3 (318020-03) or 5 (318020-05)."

; Constants.
;; Bank 0: RAM 0 alone.
RAM0 = $00
;; The configuration of bank 15: the system ROMs, I/O and RAM 0.
SYSBNK = $00
;; Tape header type: a relocatable program (BASIC).
BLF = $01
;; Tape block type: a data block.
BDF = $02
;; Tape header type: a program loaded at its own address.
PLF = $03
;; Tape header type: a data file.
BDFH = $04
;; Tape header type: the end-of-tape mark.
EOT = $05
;; Carriage return.
CR = $0D
;; Bank 15, the system bank.
ROMRAM0 = $0F
;; Space.
SPACE = $20
;; The tape buffer's size.
BUFSZ = $C0

; The 8502's port and the long call registers.
;; The 8502's port's direction register.
D6510 = $00
;; The 8502's port: bits 0-2 the colour RAM and character ROM banks, 3 tape write, 4 tape keys (0 = a key down), 5
;; tape motor (0 = on), 6 CAPS LOCK.
R6510 = $01
;; The bank for JSRFAR and JMPFAR (0-15); also where C64MODE puts GO64_CODE and SECURE the SYSTEM vector.
BANK = $02
;; JSRFAR's and JMPFAR's address, high byte.
PC_HI = $03
;; JSRFAR's and JMPFAR's address, low byte.
PC_LO = $04
;; The flags for JSRFAR and JMPFAR, and those JSRFAR returns.
S_REG = $05
;; A for JSRFAR and JMPFAR, and the A JSRFAR returns.
A_REG = $06
;; X for JSRFAR and JMPFAR, and the X JSRFAR returns.
X_REG = $07
;; Y for JSRFAR and JMPFAR, and the Y JSRFAR returns.
Y_REG = $08
;; The stack pointer JSRFAR returns.
STKPTR = $09

; The kernal's zero page.
;; The I/O status: for the serial bus bit 0/1 timeouts, 4 a verify error, 6 EOI, 7 device not present; for tape 2
;; short block, 3 long block, 4 read error, 5 checksum, 6 end of file.
STATUS = $90
;; The keyboard's last row, scanned by UD60: $7F while STOP is down.
STKEY = $91
;; Tape reading's pulse time correction; NCLOSE's carry.
SVXT = $92
;; 0 to load, 1 to verify.
VERCK = $93
;; Bit 7 set while CIOUT holds a byte in BSOUR.
C3P0 = $94
;; The byte waiting to be sent on the serial bus.
BSOUR = $95
;; Tape reading's block sync count.
SYNO = $96
;; BASIN's and GETIN's saved register.
XSAV = $97
;; The number of open files: the end of LAT, FAT and SAT.
LDTND = $98
;; The input device (0 = the keyboard).
DFLTN = $99
;; The output device (3 = the screen).
DFLTO = $9A
;; Tape's parity bit.
PRTY = $9B
;; Tape reading's flag to drop the next bit.
DPSW = $9C
;; Which messages the kernal shows: bit 7 the control messages, bit 6 the errors (SETMSG).
MSGFLG = $9D
;; Tape reading's count of first-pass errors (in BAD); POLL_128's and BOOT_CALL's pointer.
PTR1 = $9E
;; Temporary; CASOUT's byte.
T1 = $9E
;; Tape reading's count of second-pass corrections; BOOT_CALL's file name length.
PTR2 = $9F
;; Temporary; LDDISK's and BURST's file name length.
T2 = $9F
;; The jiffy clock, in 60ths of a second since midnight (three bytes, high first).
TIME = $A0
;; Tape's bit count.
PCNTR = $A3
;; Bit 7 set to send the next serial byte with EOI.
R2D2 = $A3
;; The serial byte being received.
BSOUR1 = $A4
;; Tape's half-bit (dipole) flag.
FIRT = $A4
;; Tape writing's count of a block's countdown bytes.
CNTDN = $A5
;; The serial bus's bit count; ACPTR's EOI flag; BURST's byte count.
COUNT = $A5
;; The offset in the tape buffer.
BUFPT = $A6
;; RS-232's received bit.
INBIT = $A7
;; Tape's sync count and pass count.
SHCNL = $A7
;; RS-232's received bit count.
BITCI = $A8
;; Tape's read error flag.
RER = $A8
;; Tape reading's count of zeros.
REZ = $A9
;; RS-232's flag waiting for a start bit.
RINONE = $A9
;; Tape reading's mode.
RDFLG = $AA
;; RS-232's byte being received.
RIDATA = $AA
;; RS-232's received parity.
RIPRTY = $AB
;; Tape's leader length; tape reading's checksum.
SHCNH = $AB
;; The current address for LOAD, SAVE and tape (low byte; SAH the high).
SAL = $AC
;; The current address, high byte.
SAH = $AD
;; The end address for SAVE and tape, the next address for LOAD (low byte; EAH the high).
EAL = $AE
;; The end address, high byte.
EAH = $AF
;; Tape reading's speed estimate.
CMP0 = $B0
;; Tape's temporary.
TEMP = $B1
;; The tape buffer's address.
TAPE1 = $B2
;; RS-232's bits left to send.
BITTS = $B4
;; Tape reading's byte sync flag.
SNSW1 = $B4
;; Tape reading's block sync flag.
DIFF = $B5
;; RS-232's next bit to send (bit 2).
NXTBIT = $B5
;; Tape's error flags for the byte; tape writing's end of block flag.
PRP = $B6
;; RS-232's byte being sent.
RODATA = $B6
;; The file name's length.
FNLEN = $B7
;; The current logical file.
LA = $B8
;; The current secondary address.
SA = $B9
;; The current device.
FA = $BA
;; The file name's address.
FNADR = $BB
;; Tape's byte being written or read.
OCHAR = $BD
;; RS-232's parity being sent.
ROPRTY = $BD
;; Tape's count of block copies left.
FSBLK = $BE
;; BOOT_CALL's drive number, as a digit.
DRIVE = $BF
;; Tape reading's byte being built.
MYCH = $BF
;; Nonzero while the kernal runs the cassette motor.
CAS1 = $C0
;; The start address for SAVE and tape (low byte; STAH the high).
STAL = $C1
;; BOOT_CALL's track.
TRACK = $C1
;; BOOT_CALL's sector.
SECTOR = $C2
;; The start address, high byte.
STAH = $C2
;; LOAD's address with secondary address 0 (LOADSP sets it).
MEMUSS = $C3
;; Temporary pointer.
TMP2 = $C3
;; Tape's checksum and half-bit value.
DATA = $C5
;; The bank for LOAD, SAVE and VERIFY (SETBNK).
BA = $C6
;; The file name's bank (SETBNK).
FNBANK = $C7
;; RS-232's input buffer's address.
RIBUF = $C8
;; RS-232's output buffer's address.
ROBUF = $CA
;; PRIMM's pointer into the text.
IMPARM = $CE
;; The keyboard buffer's count.
NDX = $D0
;; The function key text left to type.
KYNDX = $D1
;; Nonzero while the editor reads an input line back from the screen.
CRSW = $D6
;; The window's right margin.
SCRT = $E7
;; The input line's starting row.
LSXP = $E8
;; The input line's starting column.
LSTP = $E9
;; The input line's last column.
INDX = $EA
;; The cursor's row.
TBLX = $EB
;; The cursor's column.
PNTR = $EC

; Pages 1-3: buffers, the RAM code's pointers, the vectors and the file tables.
;; Tape reading's table of bad bytes' addresses (the stack page's bottom).
BAD = $0100
;; BASIC's and the monitor's input buffer.
BUF = $0200
;; FETCH's pointer's zero page address (the operand of FETCH's LDA).
FETVEC = $02AA
;; STASH's pointer's zero page address (the operand of STASH's STA).
STAVEC = $02B9
;; CMPARE's pointer's zero page address (the operand of CMPARE's CMP).
CMPVEC = $02C8
;; The IRQ vector.
IIRQ = $0314
;; The BRK vector.
IBRK = $0316
;; The NMI vector.
INMI = $0318
;; OPEN's vector.
IOPEN = $031A
;; CLOSE's vector.
ICLOSE = $031C
;; CHKIN's vector.
ICHKIN = $031E
;; CKOUT's vector.
ICKOUT = $0320
;; CLRCH's vector.
ICLRCH = $0322
;; BASIN's vector.
IBASIN = $0324
;; BSOUT's vector.
IBSOUT = $0326
;; STOP's vector.
ISTOP = $0328
;; GETIN's vector.
IGETIN = $032A
;; CLALL's vector.
ICLALL = $032C
;; LOAD's vector.
ILOAD = $0330
;; SAVE's vector.
ISAVE = $0332
;; The open files' logical numbers (10 entries).
LAT = $0362
;; The open files' devices.
FAT = $036C
;; The open files' secondary addresses.
SAT = $0376

; The kernal's variables and buffers from $0A00.
;; Where START and RUN/STOP-RESTORE go: BASIC's cold start after RAMTAS.
SYSTEM_VECTOR = $0A00
;; $A5 once RAMTAS has set up the system's RAM (a warm reset).
DEJAVU = $0A02
;; 0 for NTSC, $FF for PAL.
PALNTS = $0A03
;; Bit 7 set once the VDC's font is installed; bit 0 set once BASIC wants its IRQ (BASIRQ).
INIT_STATUS = $0A04
;; The bottom of memory (MEMBOT).
MEMSTR = $0A05
;; The top of memory (MEMTOP).
MEMSIZ = $0A07
;; The IRQ vector, saved during a tape operation; its high byte is 0 when none is under way.
IRQTMP = $0A09
;; CIA 1's control register A for tape (the TOD frequency bit kept).
CASTON = $0A0B
;; Tape reading's CIA 1 interrupt flags.
KIKA26 = $0A0C
;; Nonzero while tape reading waits for timer A.
STUPID = $0A0D
;; SETTMO's value (unused).
TIMOUT = $0A0E
;; RS-232's NMI enables.
ENABL = $0A0F
;; RS-232's control register: bit 7 two stop bits, 5-6 the word length, 0-3 the baud rate.
M51CTR = $0A10
;; RS-232's command register: bits 5-7 the parity, 4 half duplex, 0 x-line handshake.
M51CDR = $0A11
;; RS-232's half bit time less 100 cycles (from the user's rate or the table).
M51AJB = $0A12
;; RS-232's status (READSS).
RSSTAT = $0A14
;; RS-232's word length, plus 1.
BITNUM = $0A15
;; RS-232's bit time.
BAUDOF = $0A16
;; The end of RS-232's input buffer's data.
RIDBE = $0A18
;; The start of RS-232's input buffer's data.
RIDBS = $0A19
;; The start of RS-232's output buffer's data.
RODBS = $0A1A
;; The end of RS-232's output buffer's data.
RODBE = $0A1B
;; The fast serial flags: bit 7 set while the device in use is fast (cleared by UNLSN and errors), bit 6 set when a
;; device answered fast (LDDISK clears it, and bit 0, before a burst load).
SERIAL = $0A1C
;; A count down by UDTIM (three bytes, low first).
TIMER = $0A1D
;; The editor's last input row.
LINTMP = $0A30
;; FNADRY's saved X.
FNADRX = $0A35
;; UDTIM's PAL count: an extra tick every fifth call.
PALCNT = $0A36
;; The speed saved by GET_SP (bit 7 set while saved).
SPEED = $0A37
;; The sprite enables saved by GET_SP.
SPRITES = $0A38
;; The VIC's blanking bit, saved during a tape operation.
BLANKING = $0A39
;; Bit 7 set to keep the kernal from changing the VIC's speed and sprites.
HOLD_OFF = $0A3A
;; POLL_128's and PHOENIX's socket.
CURBNK = $0AC0
;; The function ROMs' IDs, by socket (0 for none).
PAT = $0AC1
;; The tape buffer.
TBUFFR = $0B00
;; RS-232's input buffer.
RS232I = $0C00
;; RS-232's output buffer.
RS232O = $0D00

; The other ROMs' entries.
;; The bottom of BASIC's memory, which RAMTAS sets.
RAMBOT = $1C00
; BASIC's cold start.
BASIC = $4000
;; BASIC's IRQ routine.
BASIRQ = $4006
;; The monitor's entry.
MONITR = $B000
;; The editor's start-up.
CINT = $C000
;; The editor's key from the keyboard buffer.
LP2 = $C006
;; The editor's input line reader.
LOOP5 = $C009
;; The editor's character output.
PRINT = $C00C
;; The editor's screen size.
SCRORG = $C00F
;; The editor's keyboard scan.
KEY = $C012
;; The editor's cursor position.
PLOT = $C018
;; The editor's function key definition.
PFKEY = $C021
;; The editor's IRQ routine.
EDIRQ = $C024
;; The editor's VDC font download.
DLCHR = $C027
;; The editor's 40/80 column switch.
SWAPPER = $C02A
;; The editor ROM's DMA_CALL patch (-05).
DMA_PATCH = $CF80

; The I/O chips.
;; The VIC's registers.
VICREG = $D000
;; The VIC's control register 1 (bit 7 the raster's bit 8, bit 4 the screen on).
SCROLY = $D011
;; The VIC's raster line.
RASTER = $D012
;; The VIC's sprite enables.
SPENA = $D015
;; The VIC's interrupt flags.
VICIRQ = $D019
;; The VIC's interrupt enables.
IRQMSK = $D01A
;; The VIC's 2 MHz bit (bit 0).
CLKRATE = $D030
;; The SID's registers.
SIDREG = $D400
;; The MMU's registers at $D500.
MMU_LO = $D500
;; The MMU's mode configuration register: bit 3 the fast serial direction (FSDIR), bits 4-5 /GAME and /EXROM in, 6
;; C64 mode.
MMUMCR = $D505
;; The VDC's register select and status.
VDCADR = $D600
;; The VDC's data register.
VDCDAT = $D601
;; CIA 1's port A: the keyboard's columns.
D1PRA = $DC00
;; CIA 1's port B: the keyboard's rows.
D1PRB = $DC01
;; CIA 1's port A direction.
D1DDRA = $DC02
;; CIA 1's port B direction.
D1DDRB = $DC03
;; CIA 1's timer A, low byte.
D1T1L = $DC04
;; CIA 1's timer A, high byte.
D1T1H = $DC05
;; CIA 1's timer B, low byte.
D1T2L = $DC06
;; CIA 1's timer B, high byte.
D1T2H = $DC07
;; CIA 1's serial port: the fast serial bus's data.
D1SDR = $DC0C
;; CIA 1's interrupt control.
D1ICR = $DC0D
;; CIA 1's control register A.
D1CRA = $DC0E
;; CIA 1's control register B.
D1CRB = $DC0F
;; CIA 2's port A: the serial bus (bits 3 ATN out, 4 clock out, 5 data out, 6 clock in, 7 data in), RS-232's transmit
;; (bit 2), the VIC's bank.
D2PRA = $DD00
;; CIA 2's port B: the user port, RS-232's handshake lines.
D2PRB = $DD01
;; CIA 2's port A direction.
D2DDRA = $DD02
;; CIA 2's port B direction.
D2DDRB = $DD03
;; CIA 2's timer A, low byte (RS-232 sending).
D2T1L = $DD04
;; CIA 2's timer A, high byte.
D2T1H = $DD05
;; CIA 2's timer B, low byte (RS-232 receiving).
D2T2L = $DD06
;; CIA 2's timer B, high byte.
D2T2H = $DD07
;; CIA 2's interrupt control (the NMIs).
D2ICR = $DD0D
;; CIA 2's control register A.
D2CRA = $DD0E
;; CIA 2's control register B.
D2CRB = $DD0F
;; An expansion RAM DMA controller's command register.
DMA_CMD = $DF01

; The MMU's configuration register.
;; The MMU's configuration register at $FF00, seen in every configuration.
MMUCR = $FF00
;; Where SECURE looks for the CBM key, in RAM 1.
LOCKER = $FFF5

.org $E000

;; The reset entry: sets up the stack, the MMU (MMUTBL) and the RAM code, runs SECURE, POLL and IOINIT, then, unless
;; the warm-start flag DEJAVU is $A5 with RUN/STOP held, RAMTAS; then RESTOR and the editor's CINT. With RUN/STOP held
;; it starts the monitor, with the Commodore key C64 mode, otherwise it goes through SYSTEM_VECTOR (BASIC's cold
;; start).
START:
    LDX #$FF
    SEI
    TXS
    CLD
    LDA #$00
    STA MMUCR
    LDX #$0A
RESET_MMU:
    LDA MMUTBL,X
    STA MMU_LO,X
    DEX
    BPL RESET_MMU
    STA INIT_STATUS
    JSR INSTALL
    JSR SECURE
    JSR POLL
    JSR IOINIT
    JSR UD60
    PHA
    BMI COLD_INIT
    LDA #$A5
    CMP DEJAVU
    BEQ WARM_INIT
COLD_INIT:
    JSR RAMTAS
WARM_INIT:
    JSR RESTOR
    JSR CINT
    PLA
    CLI
    BMI START_NO_STOP_KEY
    JMP MONITR
START_NO_STOP_KEY:
    CMP #$DF
    BEQ START_C64
    JMP (SYSTEM_VECTOR)
START_C64:
    JMP C64MODE
;; The MMU's registers $D500-$D50A at reset: configuration 0 (system ROMs, I/O, RAM 0), mode $BF, 1K common RAM at the
;; bottom, zero page and stack in RAM 0 pages 0 and 1.
MMUTBL:
    .byte $00,$00,$00,$00,$00,$BF,$04,$00,$00,$01,$00
;; Sets the kernal's indirect vectors (IIRQ to ISAVE) to their defaults, VECTSS.
RESTOR:
    LDX #<VECTSS
    LDY #>VECTSS
    CLC
;; Copies the kernal's indirect vectors (IIRQ to ISAVE, 32 bytes) to the table at X/Y (carry set), or sets them from
;; it (carry clear).
;; In: X/Y = the table's address (low/high), carry = set to read the vectors, clear to set them
;; Out: Y = $FF
VECTOR:
    STX TMP2
    STY TMP2+1
    LDY #$1F
VECTOR_NEXT:
    LDA IIRQ,Y
    BCS VECTOR_STORE
    LDA (TMP2),Y
VECTOR_STORE:
    STA IIRQ,Y
    BCC VECTOR_STEP
    STA (TMP2),Y
VECTOR_STEP:
    DEY
    BPL VECTOR_NEXT
    RTS
;; The kernal's indirect vectors' defaults, in IIRQ's order: IRQ, BRK (the monitor's), NMI, OPEN, CLOSE, CHKIN, CKOUT,
;; CLRCH, BASIN, BSOUT, STOP, GETIN, CLALL, the monitor's command parser, LOAD and SAVE.
VECTSS:
    .word NIRQ
    .word $B003
    .word NNMI
    .word NOPEN
    .word NCLOSE
    .word NCHKIN
    .word NCKOUT
    .word NCLRCH
    .word NBASIN
    .word NBSOUT
    .word NSTOP
    .word NGETIN
    .word NCLALL
    .word $B006
    .word NLOAD
    .word NSAVE
VECTSE:
;; Clears zero page from $02, points TAPE1, RIBUF and ROBUF at their buffers, sets the top of memory to $FF00 and the
;; bottom to RAMBOT, points SYSTEM_VECTOR at BASIC's cold start and sets DEJAVU to $A5 (warm).
RAMTAS:
    LDA #$00
    TAY
CLEAR_ZERO_PAGE:
    STA a:$0002,Y
    INY
    BNE CLEAR_ZERO_PAGE
    LDY #>TBUFFR
    STY TAPE1+1
    STA TAPE1
    LDY #>RS232I
    STY RIBUF+1
    STA RIBUF
    LDY #>RS232O
    STY ROBUF+1
    STA ROBUF
    CLC
    LDY #>MMUCR
    LDX #<MMUCR
    JSR SETTOP
    LDY #>RAMBOT
    LDX #<RAMBOT
    JSR SETBOT
    LDY #>BASIC
    LDX #<BASIC
    STY SYSTEM_VECTOR+1
    STX SYSTEM_VECTOR
    LDA #$A5
    STA DEJAVU
    RTS
;; Copies the interrupt code at $FF05 and the processor's vectors into RAM banks 0 to 3 (writes go through the ROM to
;; the RAM under it), then the RAM code FETCH to JMPFAR to $02A2 and DO_DMA to $03F0.
INSTALL:
    LDY #$03
INSTALL_BANK:
    LDA INSTALL_CONFIGURATIONS,Y
    STA MMUCR
    LDX #$3F
COPY_INTERRUPT_CODE:
    LDA NMI,X
    STA NMI,X
    DEX
    BPL COPY_INTERRUPT_CODE
    LDX #$05
COPY_HARDWARE_VECTORS:
    LDA NMI_VECTOR,X
    STA NMI_VECTOR,X
    DEX
    BPL COPY_HARDWARE_VECTORS
    DEY
    BPL INSTALL_BANK
    LDX #$59
COPY_RAM_CODE:
    LDA DL_BEG,X
    STA FETCH,X
    DEX
    BPL COPY_RAM_CODE
    LDX #$0C
COPY_DMA_CODE:
    LDA DL_END,X
    STA DO_DMA,X
    DEX
    BPL COPY_DMA_CODE
    RTS
;; The MMU configurations INSTALL writes through: system ROMs with RAM 0, 1, 2 and 3.
INSTALL_CONFIGURATIONS:
    .byte $00,$40,$80,$C0
;; Sets up the CIAs (timers and interrupts off, keyboard, serial bus and VIC bank), the 8502's port, tells PAL from
;; NTSC by the VIC's raster (PALNTS), clears the tape and VIC flags, sets the default devices, and sets up the VIC,
;; the VDC (downloading its font on a reset, with a delay for the drives' own resets), the SID, the raster interrupt,
;; the fast serial port and timer B of CIA 1.
IOINIT:
    LDA #$7F
    STA D1ICR
    STA D2ICR
    STA D1PRA
    LDA #$08
    STA D1CRA
    STA D2CRA
    STA D1CRB
    STA D2CRB
    LDX #$00
    STX D1DDRB
    STX D2DDRB
    DEX
    STX D1DDRA
    LDA #$07
    STA D2PRA
    LDA #$3F
    STA D2DDRA
    LDA #$E3
    STA R6510
    LDA #$2F
    STA D6510
    LDX #$FF
WAIT_FOR_BOTTOM:
    LDA SCROLY
    BPL WAIT_FOR_BOTTOM
WAIT_FOR_TOP:
    LDA #$08
    CMP RASTER
    BCC SET_PAL_NTSC
    LDA SCROLY
    BMI WAIT_FOR_TOP
    INX
SET_PAL_NTSC:
    STX PALNTS
    LDA #$00
.if REVISION = 3
    STA SPEED
.else
    JSR IOINIT_PAT
.endif
    STA BLANKING
    STA IRQTMP+1
    STA HOLD_OFF
    STA PALCNT
    STA DFLTN
    LDA #$03
    STA DFLTO
    LDX #$30
INIT_VIC:
    LDA VICTBL,X
    STA VICREG,X
    DEX
    BPL INIT_VIC
    LDX #$00
    JSR VDC_INIT
    LDA VDCADR
    AND #$07
    BEQ CHECK_PAL_VDC
    LDX #$3B
    JSR VDC_INIT
CHECK_PAL_VDC:
    BIT PALNTS
    BPL CHECK_VDC_FONT
    LDX #$3E
.if REVISION = 3
    JSR VDC_INIT
.else
    JSR VDC_PATCH
.endif
CHECK_VDC_FONT:
    LDA INIT_STATUS
    BMI INIT_SID
    JSR DLCHR
    LDA #$80
    ORA INIT_STATUS
    STA INIT_STATUS
    LDX #$FF
    LDY #$FF
RESET_DELAY:
    DEY
    BNE RESET_DELAY
    DEX
    BNE RESET_DELAY
INIT_SID:
    LDA #$00
    LDX #$18
CLEAR_SID:
    STA SIDREG,X
    DEX
    BPL CLEAR_SID
;; The end of IOINIT: enables the VIC's raster interrupt, clears the fast serial and RS-232 flags, starts CIA 1's
;; timer B, toggles the fast serial port (input, output, input) and pulls the clock line low (CLKLO).
IOKEYS:
    LDX #$01
    STX IRQMSK
    DEX
    STX SERIAL
    STX ENABL
    DEX
    STX D1T2L
    STX D1T2H
    LDX #$11
    STX D1CRB
    JSR SPINP
    JSR SPOUT
    JSR SPINP
    JMP CLKLO
;; Writes VDC registers from VDCTBL at X, as register/value pairs, until a byte with bit 7 set.
;; In: X = the offset in VDCTBL
;; Out: X = the offset after the end mark
VDC_INIT:
    LDY VDCTBL,X
    BMI VDC_INIT_NEXT
    INX
    LDA VDCTBL,X
    INX
    STY VDCADR
    STA VDCDAT
    BPL VDC_INIT
VDC_INIT_NEXT:
    INX
    RTS
;; Looks for the CBM key at LOCKER in RAM 1. Without it (power-up) it goes on to C128MODE; with it, it goes through
;; RAM 1's SYSTEM vector (copied to $02), normally C128MODE, which returns to START.
SECURE:
    LDX #<LOCKER
    LDY #>LOCKER
    STX TMP2
    STY TMP2+1
    LDA #TMP2
    STA FETVEC
    LDY #$02
SECURE_CHECK_KEY:
    LDX #$7F
    JSR FETCH
    CMP CBMKEY,Y
    BNE C128MODE
    DEY
    BPL SECURE_CHECK_KEY
    LDX #<SYSTEM
    LDY #>SYSTEM
    STX TMP2
    STY TMP2+1
    LDY #$01
SECURE_COPY_VECTOR:
    LDX #$7F
    JSR FETCH
    STA a:BANK,Y
    DEY
    BPL SECURE_COPY_VECTOR
    JMP (BANK)
;; Sets RAM 1's SYSTEM vector to this routine and plants the CBM key at LOCKER, so the next reset finds them, then
;; restores configuration 0.
;; Out: X = 0
C128MODE:
    LDA #$40
    STA MMUCR
    LDA #<C128MODE
    LDY #>C128MODE
    STA SYSTEM
    STY SYSTEM+1
    LDX #$03
PLANT_KEY:
    LDA CBMKEY-1,X
    STA LOCKER-1,X
    DEX
    BNE PLANT_KEY
    STX MMUCR
    RTS
;; Starts C64 mode if a C64 cartridge pulls /GAME or /EXROM; otherwise goes on to POLL_128.
POLL:
    LDA MMUMCR
    AND #$30
    CMP #$30
    BEQ POLL_128
;; Switches to C64 mode: sets up the 8502's port, copies GO64_CODE to $02, sets 1 MHz and runs it. Doesn't return.
;; Also: C64_MODE (M128)
C64MODE:
    LDA #$E3
    STA R6510
    LDA #$2F
    STA D6510
    LDX #$08
COPY_GO64_CODE:
    LDA C64BEG-1,X
    STA BANK-1,X
    DEX
    BNE COPY_GO64_CODE
    STX CLKRATE
    JMP BANK
;; GO64_CODE as stored in the ROM.
C64BEG:
.logicalorg $0002
;; Runs at $02 (copied by C64MODE): sets the MMU's mode register to C64 mode (with the fast serial direction input)
;; and takes the reset vector, now the 64 kernal's.
GO64_CODE:
    LDA #$F7
    STA MMUMCR
    JMP (RESET_VECTOR)
.logicalorg
C64END:
;; Polls the four function ROM sockets (external low, external high, internal low, internal high) for the CBM key at
;; offset 7: logs each ROM's ID byte (offset 6) in PAT and calls the cold start (offset 0) of each whose ID is 1
;; (auto-start).
POLL_128:
    LDX #$03
    STX CURBNK
    LDA #$00
CLEAR_PAT:
    STA PAT,X
    DEX
    BPL CLEAR_PAT
    STA PTR1
POLL_SLOT:
    LDY #$09
    LDX CURBNK
    LDA FKADDR,X
    STA PTR1+1
    LDA FKBANK,X
    STA BANK
POLL_KEY_BYTE:
    LDX BANK
    LDA #PTR1
    JSR INDFET
    CMP CBMKEY-7,Y
    BNE POLL_NEXT_SLOT
    DEY
    CPY #$07
    BCS POLL_KEY_BYTE
    LDX BANK
    LDA #PTR1
    JSR INDFET
    LDX CURBNK
    STA PAT,X
    CMP #$01
    BNE POLL_NEXT_SLOT
    LDA PTR1
    LDY PTR1+1
    STA PC_LO
    STY PC_HI
    JSR JSRFAR
POLL_NEXT_SLOT:
    DEC CURBNK
    BPL POLL_SLOT
    RTS
;; POLL_128's ROM addresses' high bytes, by socket (PAT's order): internal high/low, external high/low ($C000 or
;; $8000).
FKADDR:
    .byte $C0,$80,$C0,$80
;; POLL_128's banks for INDFET, by socket: 4 (internal function ROMs) or 8 (external).
FKBANK:
    .byte $04,$04,$08,$08
;; The CBM key: POLL_128 looks for it in function ROMs, SECURE and C128MODE keep it at LOCKER in RAM 1.
CBMKEY:
    .byte "CBM"
;; The VIC's registers $D000-$D030 at reset: sprites off, text mode, the screen at $0400, the border and background
;; colours, keyboard lines K0-K2 all high and 1 MHz.
VICTBL:
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    .byte $1B,$FF,$00,$00,$00,$08,$00,$14,$FF,$01,$00,$00,$00,$00,$00
    .byte $0D,$0B,$01,$02,$03,$01,$02,$00,$01,$02,$03,$04,$05,$06,$07
    .byte $FF,$FC
;; The VDC's registers at reset, as register/value pairs ended by $FF: the NTSC set (for the 8563 R7), then from
;; offset $3B the change for later versions (R25 = $47).
VDCTBL:
    .byte $00,$7E,$01,$50,$02,$66,$03,$49,$04,$20,$05,$00,$06,$19,$07,$1D
    .byte $08,$00,$09,$07,$0A,$20,$0B,$07,$0C,$00,$0D,$00,$0E,$00,$0F,$00
    .byte $14,$08,$15,$00,$17,$08,$18,$20,$19,$40,$1A,$F0,$1B,$00,$1C,$20
    .byte $1D,$07,$22,$7D,$23,$64,$24,$05,$16,$78,$FF
;; The VDC's register change for versions after R7 (IOINIT writes it when the version isn't 0).
VDCPAT:
    .byte $19,$47,$FF
;; The VDC's registers for PAL (R4, the vertical total, and R7, the sync position), which IOINIT writes (in -05
;; through VDC_PATCH, which writes R0 first).
VDCPAL:
.if REVISION = 3
    .byte $04,$27,$07,$20,$FF
.else
    .byte $04,$26,$07,$20,$FF
.endif
;; Sends TALK to a serial device, flushing a byte still buffered for the last listener first (with EOI).
;; In: A = the device number
TALK:
    ORA #$40
    .byte $2C
;; Sends LISTEN to a serial device, flushing a byte still buffered first. Waits for RS-232 to finish (RSP232).
;; In: A = the device number
;; Also: LISTEN (M128)
LISTN:
    ORA #$20
    JSR RSP232
;; Sends a command byte under ATN, after sending a byte still buffered in BSOUR with EOI: first, unless ATN is already
;; on, a fast serial $FF (announcing a fast host to 1571s); then ATN and the byte (ISOURA).
;; In: A = the command (TALK/LISTEN with the device, or UNTALK/UNLISTEN)
LIST1:
    PHA
    BIT C3P0
    BPL SEND_ATN_BYTE
    SEC
    ROR R2D2
    JSR ISOUR
    LSR C3P0
    LSR R2D2
SEND_ATN_BYTE:
    PLA
    STA BSOUR
    JSR DISK_SEI
    JSR DATAHI
    LDA D2PRA
    AND #$08
    BNE ASSERT_ATN
    JSR SPOUT
    LDA #$FF
    STA D1SDR
    JSR SLOWB
    TXA
    LDX #$14
DELAY_FOR_1571:
    DEX
    BNE DELAY_FOR_1571
    TAX
ASSERT_ATN:
    LDA D2PRA
    ORA #$08
    STA D2PRA
;; Sends BSOUR under ATN: pulls the clock low, waits about 1 ms, then sends it (ISOUR).
ISOURA:
    JSR DISK_SEI
    JSR CLKLO
    JSR DATAHI
    TXA
    LDX #$B8
ATN_DELAY:
    DEX
    BNE ATN_DELAY
    TAX
;; Sends BSOUR on the serial bus (with EOI when R2D2 bit 7 is set): fast, through CIA 1's serial port, when the device
;; answered as fast (SERIAL bit 7) and ATN is off, otherwise bit by bit. A device that answered the fast way is
;; flagged fast in SERIAL. Ends with DISK_CLI; errors go to FRMERR or NODEV.
;; Out: carry = clear
ISOUR:
    JSR DISK_SEI
    JSR DATAHI
    JSR DEBPIA
    BCC ISOUR_CLEAR_PENDING
    JMP NODEV
ISOUR_CLEAR_PENDING:
    BIT D1ICR
    JSR CLKHI
    BIT R2D2
    BPL ISOUR_WAIT_READY
ISOUR_WAIT_DATA_HIGH:
    JSR DEBPIA
    BCC ISOUR_WAIT_DATA_HIGH
ISOUR_WAIT_DATA_LOW:
    JSR DEBPIA
    BCS ISOUR_WAIT_DATA_LOW
ISOUR_WAIT_READY:
    LDA D2PRA
    CMP D2PRA
    BNE ISOUR_WAIT_READY
    PHA
    LDA D1ICR
    AND #$08
    BEQ ISOUR_CLOCK_LOW
    LDA #$C0
    STA SERIAL
ISOUR_CLOCK_LOW:
    PLA
    BPL ISOUR_WAIT_READY
    ORA #$10
    STA D2PRA
    AND #$08
    BNE ISOUR_SLOW_BITS
    BIT SERIAL
    BPL ISOUR_SLOW_BITS
    JSR SPOUT
    LDA BSOUR
    STA D1SDR
    JSR SLOWB
    JMP ISOUR_WAIT_ACK
ISOUR_SLOW_BITS:
    LDA #$08
    STA COUNT
ISOUR_NEXT_BIT:
    LDA D2PRA
    CMP D2PRA
    BNE ISOUR_NEXT_BIT
    ASL
    BCC FRMERR
    ROR BSOUR
    BCS ISOUR_SEND_BIT
    JSR DATALO
    BNE ISOUR_CLOCK_BIT
ISOUR_SEND_BIT:
    JSR DATAHI
ISOUR_CLOCK_BIT:
    JSR CLKHI
    NOP
    NOP
    NOP
    NOP
    LDA D2PRA
    AND #$DF
    ORA #$10
    STA D2PRA
    DEC COUNT
    BNE ISOUR_NEXT_BIT
ISOUR_WAIT_ACK:
    TXA
    PHA
    LDX #$22
ISOUR_ACK_LOOP:
    JSR DEBPIA
    BCS ISOUR_ACK_NEXT
    PLA
    TAX
    JMP DISK_CLI
ISOUR_ACK_NEXT:
    DEX
    BNE ISOUR_ACK_LOOP
    PLA
    TAX
;; Ends a serial operation with status bit 1 and 0 (a timeout writing) in STATUS: through CSBERR.
FRMERR:
    LDA #$03
    .byte $2C
;; Ends a serial operation with the device-not-present status ($80): through CSBERR.
NODEV:
    LDA #$80
;; Ends a serial operation with an error: clears the fast flag in SERIAL, ORs A into STATUS, restores interrupts and
;; releases the lines (DLABYE).
;; In: A = the status bits
;; Out: carry = clear
CSBERR:
    PHA
    LDA SERIAL
    AND #$7F
    STA SERIAL
    PLA
    JSR UDST
    JSR DISK_CLI
    CLC
    JMP DLABYE
;; Reads a byte from the serial bus's talker, fast (a byte in CIA 1's serial port, flagging the device fast) or bit by
;; bit, handling EOI (status bit 6) and timeouts (status 2).
;; Out: A = the byte, carry = clear
;; Keeps: X
ACPTR:
    JSR DISK_SEI
    LDA #$00
    STA COUNT
    BIT D1ICR
    TXA
    PHA
    JSR CLKHI
ACPTR_WAIT_CLOCK:
    JSR DEBPIA
    BPL ACPTR_WAIT_CLOCK
ACPTR_EOI_WAIT:
    LDX #$0D
    LDA D2PRA
    AND #$DF
    STA D2PRA
ACPTR_WAIT_LOOP:
    LDA D2PRA
    CMP D2PRA
    BNE ACPTR_WAIT_LOOP
    ASL
    BPL ACPTR_SLOW_BYTE
    DEX
    BNE ACPTR_WAIT_LOOP
    LDA COUNT
    BNE ACPTR_TIMEOUT
    JSR DATALO
    JSR CLKHI
    LDA #$40
    JSR UDST
    INC COUNT
    BNE ACPTR_EOI_WAIT
ACPTR_TIMEOUT:
    PLA
    TAX
    LDA #$02
    JMP CSBERR
ACPTR_SLOW_BYTE:
    LDX #$08
ACPTR_CHECK_FAST:
    LDA D1ICR
    AND #$08
    BNE ACPTR_FAST_BYTE
ACPTR_WAIT_BIT:
    LDA D2PRA
    CMP D2PRA
    BNE ACPTR_WAIT_BIT
    ASL
    BPL ACPTR_CHECK_FAST
ACPTR_SHIFT_BIT:
    ROR BSOUR1
ACPTR_BIT_DONE:
    LDA D2PRA
    CMP D2PRA
    BNE ACPTR_BIT_DONE
    ASL
    BMI ACPTR_BIT_DONE
    DEX
    BEQ ACPTR_GOT_BYTE
ACPTR_NEXT_BIT:
    LDA D2PRA
    CMP D2PRA
    BNE ACPTR_NEXT_BIT
    ASL
    BPL ACPTR_NEXT_BIT
    BMI ACPTR_SHIFT_BIT
ACPTR_FAST_BYTE:
    LDA D1SDR
    STA BSOUR1
    LDA #$C0
    STA SERIAL
ACPTR_GOT_BYTE:
    PLA
    TAX
    JSR DATALO
    BIT STATUS
    BVC ACPTR_DONE
    JSR DLADLH
ACPTR_DONE:
    JSR DISK_CLI
    LDA BSOUR1
    CLC
    RTS
;; Sends a secondary address after LISTEN, then releases ATN.
;; In: A = the secondary address (OR $60)
;; Also: SECOND (M128)
SECND:
    STA BSOUR
    JSR ISOURA
;; Releases ATN.
SCATN:
    LDA D2PRA
    AND #$F7
    STA D2PRA
    RTS
;; Sends a secondary address after TALK, then turns the bus around (TKATN): this computer listens, the device talks.
;; In: A = the secondary address (OR $60)
TKSA:
    STA BSOUR
    JSR ISOURA
    BIT STATUS
    BMI DLABYE
;; Turns the bus around after TALK: data low, ATN released, clock released, then waits for the talker to pull the
;; clock low.
TKATN:
    JSR DISK_SEI
    JSR DATALO
    JSR SCATN
    JSR CLKHI
TKATN_WAIT_CLOCK:
    LDA D2PRA
    CMP D2PRA
    BNE TKATN_WAIT_CLOCK
    ASL
    BMI TKATN_WAIT_CLOCK
    JMP DISK_CLI
;; Sends a byte to the serial bus's listener, one byte behind: the byte is buffered in BSOUR, and the one before it
;; sent.
;; In: A = the byte
;; Out: carry = clear
CIOUT:
    BIT C3P0
    BMI CIOUT_BUFFER
    SEC
    ROR C3P0
    BNE CIOUT_STORE
CIOUT_BUFFER:
    PHA
    JSR ISOUR
    PLA
CIOUT_STORE:
    STA BSOUR
    CLC
    RTS
;; Sends UNTALK, with ATN and the clock pulled first, then releases the lines.
UNTLK:
    JSR DISK_SEI
    JSR CLKLO
    LDA D2PRA
    ORA #$08
    STA D2PRA
    LDA #$5F
    .byte $2C
;; Sends UNLISTEN (clearing the fast flag), then releases the lines.
UNLSN:
    LDA #$3F
    PHA
    LDA SERIAL
    AND #$7F
    STA SERIAL
    PLA
    JSR LIST1
;; Releases ATN, then the clock and data lines after a delay.
DLABYE:
    JSR SCATN
;; Releases the clock and data lines after about 60 microseconds.
;; Keeps: X
DLADLH:
    TXA
    LDX #$0A
DLADLH_DELAY:
    DEX
    BNE DLADLH_DELAY
    TAX
    JSR CLKHI
    JMP DATAHI
;; Releases the serial bus's clock line.
CLKHI:
    LDA D2PRA
    AND #$EF
    STA D2PRA
    RTS
;; Pulls the serial bus's clock line low.
CLKLO:
    LDA D2PRA
    ORA #$10
    STA D2PRA
    RTS
;; Releases the serial bus's data line.
DATAHI:
    LDA D2PRA
    AND #$DF
    STA D2PRA
    RTS
;; Pulls the serial bus's data line low.
DATALO:
    LDA D2PRA
    ORA #$20
    STA D2PRA
    RTS
;; Reads CIA 2's port A until two reads agree.
;; Out: carry = the data line in, negative = the clock line in
DEBPIA:
    LDA D2PRA
    CMP D2PRA
    BNE DEBPIA
    ASL
    RTS
;; Disables interrupts, then GET_SP.
DISK_SEI:
    SEI
;; Unless HOLD_OFF is set or it was already done, saves the speed (CLKRATE) and sprite enables in SPEED and SPRITES,
;; turns sprites off and sets 1 MHz for the time-critical serial and tape code, waiting for sprite DMA to end.
;; Keeps: X, Y
GET_SP:
    BIT HOLD_OFF
    BMI GET_SP_DONE
    BIT SPEED
    BMI GET_SP_DONE
    LDA CLKRATE
    STA SPEED
    LDA SPENA
    STA SPRITES
    LDA #$00
    STA SPENA
    STA CLKRATE
    LDA SPRITES
    BEQ GET_SP_DONE
    TXA
    LDX #$00
GET_SP_DELAY:
    DEX
    BNE GET_SP_DELAY
    TAX
GET_SP_DONE:
    RTS
;; Undoes GET_SP (unless HOLD_OFF is set): restores the sprites and speed, then enables interrupts.
;; Keeps: X, Y
DISK_CLI:
    BIT HOLD_OFF
    BMI DISK_CLI_DONE
    BIT SPEED
    BPL DISK_CLI_DONE
    LDA SPRITES
    STA SPENA
    LDA SPEED
    STA CLKRATE
    LDA #$00
    STA SPEED
DISK_CLI_DONE:
    CLI
    RTS
;; Waits for CIA 1's serial port to finish a byte, then sets it to input (SPINP).
SLOWB:
    LDA D1ICR
    AND #$08
    BEQ SLOWB
;; Sets the fast serial port for input: CIA 1's serial port in, the MMU's FSDIR bit clear.
;; Keeps: X, Y
;; Also: SPIN (M128)
SPINP:
    LDA D1CRA
    AND #$80
    ORA #$08
    STA D1CRA
    LDA MMUMCR
    AND #$F7
    STA MMUMCR
    RTS
;; Sets the fast serial port for output: FSDIR set, CIA 1's interrupts off and timer A running continuously, so the
;; serial port shifts out a bit every 8 microseconds.
;; Keeps: X, Y
SPOUT:
    LDA MMUMCR
    ORA #$08
    STA MMUMCR
    LDA #$7F
    STA D1ICR
    LDA #$00
    STA D1T1H
    LDA #$04
    STA D1T1L
    LDA D1CRA
    AND #$80
    ORA #$55
    STA D1CRA
    BIT D1ICR
    RTS
;; Sets the fast serial port for input (carry clear, SPINP) or output (carry set, SPOUT).
;; In: carry = clear for input, set for output
;; Keeps: X, Y
SPIN_SPOUT:
    BCC SPINP
    BCS SPOUT
;; RS-232's transmit bit: from the NMI on timer A, works out the next bit to send (data, parity, stop bits) into
;; NXTBIT, or starts the next byte (RSTBGN).
RSTRAB:
    LDA BITTS
    BEQ RSTBGN
    BMI RST050
    LSR RODATA
    LDX #$00
    BCC RSTRAB_SEND
    DEX
RSTRAB_SEND:
    TXA
    EOR ROPRTY
    STA ROPRTY
    DEC BITTS
    BEQ RST010
;; Stores the bit in X (0 or $FF) as the value for CIA 2's port A bit 2 in NXTBIT.
RSTEXT:
    TXA
    AND #$04
    STA NXTBIT
    RTS
RST010:
    LDA #$20
    BIT M51CDR
    BEQ RSPNO
    BMI RST040
    BVS RST030
    LDA ROPRTY
    BNE RSPEXT
RSWEXT:
    DEX
RSPEXT:
    DEC BITTS
    LDA M51CTR
    BPL RSTEXT
    DEC BITTS
    BNE RSTEXT
RSPNO:
    INC BITTS
    BNE RSWEXT
RST030:
    LDA ROPRTY
    BEQ RSPEXT
    BNE RSWEXT
RST040:
    BVS RSPEXT
    BVC RSWEXT
RST050:
    INC BITTS
    LDX #$FF
    BNE RSTEXT
;; Starts sending the next byte from RS-232's output buffer, checking DSR and CTS with x-line handshaking; with the
;; buffer empty, stops the transmitter (RSODNE).
RSTBGN:
    LDA M51CDR
    LSR
    BCC RSTBGN_START
    BIT D2PRB
    BPL DSRERR
    BVC CTSERR
RSTBGN_START:
    LDA #$00
    STA ROPRTY
    STA NXTBIT
    LDX BITNUM
    STX BITTS
    LDY RODBS
    CPY RODBE
    BEQ RSODNE
    LDA (ROBUF),Y
    STA RODATA
    INC RODBS
    RTS
;; Flags a lost DSR (status bit 6) and stops the transmitter.
DSRERR:
    LDA #$40
    .byte $2C
;; Flags a lost CTS (status bit 4) and stops the transmitter.
CTSERR:
    LDA #$10
    ORA RSSTAT
    STA RSSTAT
;; Stops the transmitter's timer A NMI.
RSODNE:
    LDA #$01
;; Toggles RS-232's NMI enables: the bits in A, in ENABL and CIA 2's interrupt mask.
;; In: A = the enables to toggle
OENABL:
    STA D2ICR
    EOR ENABL
    ORA #$80
    STA ENABL
    STA D2ICR
    RTS
;; Counts the bits of an RS-232 word from M51CTR: 5 to 8 data bits, plus 1.
;; Out: X = the count
BITCNT:
    LDX #$09
    LDA #$20
    BIT M51CTR
    BEQ BITCNT_LOOP
    DEX
BITCNT_LOOP:
    BVC BITCNT_DONE
    DEX
    DEX
BITCNT_DONE:
    RTS
;; RS-232's receive bit: shifts INBIT into RIDATA, with parity, and at the end of a byte checks the stop bits and
;; stores it (RSR030); errors set RSSTAT.
RSRCVR:
    LDX RINONE
    BNE RSRTRT
    DEC BITCI
    BEQ RSR030
    BMI RSR020
    LDA INBIT
    EOR RIPRTY
    STA RIPRTY
    LSR INBIT
    ROR RIDATA
RSREXT:
    RTS
RSR018:
    DEC BITCI
RSR020:
    LDA INBIT
    BEQ RSR060
    LDA M51CTR
    ASL
    LDA #$01
    ADC BITCI
    BNE RSREXT
;; Re-arms RS-232's receiver: waits for a start bit on FLAG, timer B off.
RSRABL:
    LDA #$90
    STA D2ICR
    ORA ENABL
    STA ENABL
    STA RINONE
    LDA #$02
    JMP OENABL
RSRTRT:
    LDA INBIT
    BNE RSRABL
    STA RINONE
    LDA #$01
    STA RIPRTY
    RTS
;; Stores a received byte in RS-232's input buffer (overrun is status bit 2) and checks its parity (status bit 0).
RSR030:
    LDY RIDBE
    INY
    CPY RIDBS
    BEQ RECERR
    STY RIDBE
    DEY
    LDA RIDATA
    LDX BITNUM
RSR030_CHECK_BITS:
    CPX #$09
    BEQ RSR030_STORE
    LSR
    INX
    BNE RSR030_CHECK_BITS
RSR030_STORE:
    STA (RIBUF),Y
    LDA #$20
    BIT M51CDR
    BEQ RSR018
    BMI RSREXT
    LDA INBIT
    EOR RIPRTY
    BEQ RSR030_PARITY
    BVS RSREXT
    .byte $2C
RSR030_PARITY:
    BVC RSREXT
    LDA #$01
    .byte $2C
;; Flags an RS-232 receive overrun (status bit 2) and re-arms the receiver.
RECERR:
    LDA #$04
    .byte $2C
;; Flags an RS-232 break (status bit 7) and re-arms the receiver.
BREAKE:
    LDA #$80
    .byte $2C
;; Flags an RS-232 framing error (status bit 1) and re-arms the receiver.
FRAMEE:
    LDA #$02
    ORA RSSTAT
    STA RSSTAT
    JMP RSRABL
RSR060:
    LDA RIDATA
    BNE FRAMEE
    BEQ BREAKE
;; Makes RS-232 the output channel: with x-line handshaking and RTS low, waits for the receiver to finish and for CTS
;; to drop, raises RTS and waits for CTS or a lost DSR; a missing DSR is an error.
;; Out: carry = clear
CKO232:
    STA DFLTO
    LDA M51CDR
    LSR
    BCC CKO100
    LDA #$02
    BIT D2PRB
    BPL CKDSRX
    BNE CKO100
CKO232_WAIT_INPUT:
    LDA ENABL
    AND #$02
    BNE CKO232_WAIT_INPUT
CKO232_WAIT_CTS:
    BIT D2PRB
    BVS CKO232_WAIT_CTS
    LDA D2PRB
    ORA #$02
    STA D2PRB
CKO232_CHECK_DSR:
    BIT D2PRB
    BVS CKO100
    BMI CKO232_CHECK_DSR
;; Flags a missing DSR (status bit 6).
;; Out: carry = clear
CKDSRX:
    LDA #$40
    STA RSSTAT
CKO100:
    CLC
    RTS
BSOBAD:
    JSR BSO100
;; Puts a byte in RS-232's output buffer (waiting while it is full) and starts the transmitter (BSO100).
;; In: T1 = the byte
BSO232:
    LDY RODBE
    INY
    CPY RODBS
    BEQ BSOBAD
    STY RODBE
    DEY
    LDA T1
    STA (ROBUF),Y
;; Starts RS-232's transmitter, unless already running: loads timer A with the bit time and sends the first byte.
BSO100:
    LDA ENABL
    LSR
    BCS BSO100_DONE
    LDA #$10
    STA D2CRA
    LDA BAUDOF
    STA D2T1L
    LDA BAUDOF+1
    STA D2T1H
    LDA #$81
    JSR OENABL
    JSR RSTBGN
    LDA #$11
    STA D2CRA
BSO100_DONE:
    RTS
;; Makes RS-232 the input channel. In x-line half duplex: a missing DSR is an error; with RTS (port B bit 1) already
;; low it is done; otherwise it waits for the transmitter to finish, lowers RTS, waits for port B bit 2 (DTR, an
;; output OPEN raised, so it doesn't wait) and enables the receiver. Otherwise it enables the receiver unless it is
;; running.
;; Out: carry = clear
CKI232:
    STA DFLTN
    LDA M51CDR
    LSR
    BCC CKI100
    AND #$08
    BEQ CKI100
    LDA #$02
    BIT D2PRB
    BPL CKDSRX
    BEQ CKI110
CKI232_WAIT_OUTPUT:
    LDA ENABL
    LSR
    BCS CKI232_WAIT_OUTPUT
    LDA D2PRB
    AND #$FD
    STA D2PRB
CKI232_SET_RTS:
    LDA D2PRB
    AND #$04
    BEQ CKI232_SET_RTS
CKI080:
    LDA #$90
    CLC
    JMP OENABL
CKI100:
    LDA ENABL
    AND #$12
    BEQ CKI080
CKI110:
    CLC
    RTS
;; Takes a byte from RS-232's input buffer.
;; Out: A = the byte, or 0 with status bit 3 set when the buffer is empty
BSI232:
    LDA RSSTAT
    LDY RIDBS
    CPY RIDBE
    BEQ BSI232_EMPTY
    AND #$F7
    STA RSSTAT
    LDA (RIBUF),Y
    INC RIDBS
    RTS
BSI232_EMPTY:
    ORA #$08
    STA RSSTAT
    LDA #$00
    RTS
;; Waits for RS-232 to finish sending and receiving, then disables its NMIs (the program must enable them again).
;; Keeps: A, X, Y
RSP232:
    PHA
    LDA ENABL
    BEQ RSP232_DONE
RSP232_WAIT:
    LDA ENABL
    AND #$03
    BNE RSP232_WAIT
    LDA #$10
    STA D2ICR
    LDA #$00
    STA ENABL
RSP232_DONE:
    PLA
    RTS
;; RS-232's NMI: sends a bit on timer A, receives one on timer B, or starts receiving on a FLAG edge.
;; In: Y = CIA 2's interrupt flags
NMI232:
    TYA
    AND ENABL
    TAX
    AND #$01
    BEQ NMI232_RECEIVE
    LDA D2PRA
    AND #$FB
    ORA NXTBIT
    STA D2PRA
    LDA ENABL
    STA D2ICR
    TXA
    AND #$12
    BEQ NMI232_SEND
    AND #$02
    BEQ NMI232_START_BIT
    JSR T2NMI
    JMP NMI232_SEND
NMI232_START_BIT:
    JSR FLNMI
NMI232_SEND:
    JSR RSTRAB
    JMP NMIRTI
NMI232_RECEIVE:
    TXA
    AND #$02
    BEQ NMI232_EDGE
    JSR T2NMI
    JMP NMIRTI
NMI232_EDGE:
    TXA
    AND #$10
    BEQ NMIRTI
    JSR FLNMI
;; Restores RS-232's NMI enables; NNMI then ends the NMI.
NMIRTI:
    LDA ENABL
    STA D2ICR
    RTS
;; The RS-232 half bit times less about 100 cycles (50 baud's about 50) for NTSC (CIA 2 timer counts; OPN232 makes the
;; bit time twice this plus 200) at 50, 75, 110, 134.5, 150, 300, 600, 1200, 1800 and 2400 baud.
BAUDO:
    .word $27C1
    .word $1A3E
    .word $11C5
    .word $0E74
    .word $0CED
    .word $0645
    .word $02F0
    .word $0146
    .word $00B8
    .word $0071
;; The RS-232 half bit times less 100 cycles for PAL, as BAUDO.
BAUDOP:
    .word $2619
    .word $1944
    .word $111A
    .word $0DE8
    .word $0C70
    .word $0606
    .word $02D1
    .word $0137
    .word $00AE
    .word $0069
;; Takes an RS-232 bit on timer B's NMI: reads it into INBIT, reloads the timer for the next bit and goes to RSRCVR.
T2NMI:
    LDA D2PRB
    AND #$01
    STA INBIT
    LDA D2T2L
    SBC #$28
    ADC BAUDOF
    STA D2T2L
    LDA D2T2H
    ADC BAUDOF+1
    STA D2T2H
    LDA #$11
    STA D2CRB
    LDA ENABL
    STA D2ICR
    LDA #$FF
    STA D2T2L
    STA D2T2H
    JMP RSRCVR
;; Starts RS-232 reception on a FLAG NMI (a start bit): timer B at half a bit time, FLAG off, timer B on.
FLNMI:
    LDA M51AJB
    STA D2T2L
    LDA M51AJB+1
    STA D2T2H
    LDA #$11
    STA D2CRB
    LDA #$12
    EOR ENABL
    STA ENABL
    LDA #$FF
    STA D2T2L
    STA D2T2H
    LDX BITNUM
    STX BITCI
    RTS
;; Reads tape headers until one of a file (BLF, PLF or BDFH) or the end-of-tape mark: shows FOUND and the name, and
;; waits about 9 to 13 seconds, or for a key (the space bar skips the file, others go on at once).
;; Out: carry = clear with X = the header's type for a file; carry set at the end-of-tape mark (zero clear) or when
;; stopped (zero set)
FAH:
    LDA VERCK
    PHA
    JSR RBLK
    PLA
    STA VERCK
    BCS FAH_DONE
    LDY #$00
    LDA (TAPE1),Y
    CMP #EOT
    BEQ FAH_GOOD
    CMP #BLF
    BEQ FAH_FOUND
    CMP #PLF
    BEQ FAH_FOUND
    CMP #BDFH
    BNE FAH
FAH_FOUND:
    TAX
    BIT MSGFLG
    BPL FAH_SUCCESS
    LDY #$63
    JSR MSG
    LDY #$05
FAH_PRINT_NAME:
    LDA (TAPE1),Y
    JSR BSOUT
    INY
    CPY #$15
    BNE FAH_PRINT_NAME
    LDA TIME+1
    ADC #$02
FAH_WAIT_KEY:
    LDY STKEY
    INY
    BNE FAH_CHECK_SPACE
    CMP TIME+1
    BNE FAH_WAIT_KEY
FAH_CHECK_SPACE:
    CPY #$F0
    BEQ FAH
FAH_SUCCESS:
    CLC
FAH_GOOD:
    DEY
FAH_DONE:
    RTS
;; Writes a tape header: the type, the start and end addresses and the file name, padded with spaces, keeping the
;; file's start and end addresses.
;; In: A = the header type
;; Out: carry = set when stopped
TAPEH:
    STA T1
    JSR TAPADR
    BCC TAPEH_DONE
    LDA STAH
    PHA
    LDA STAL
    PHA
    LDA EAH
    PHA
    LDA EAL
    PHA
    LDY #$BF
    LDA #SPACE
TAPEH_BLANK:
    STA (TAPE1),Y
    DEY
    BNE TAPEH_BLANK
    LDA T1
    STA (TAPE1),Y
    INY
    LDA STAL
    STA (TAPE1),Y
    INY
    LDA STAH
    STA (TAPE1),Y
    INY
    LDA EAL
    STA (TAPE1),Y
    INY
    LDA EAH
    STA (TAPE1),Y
    INY
    STY T2
    LDY #$00
    STY T1
TAPEH_NAME:
    LDY T1
    CPY FNLEN
    BEQ TAPEH_WRITE
    JSR FNADRY
    LDY T2
    STA (TAPE1),Y
    INC T1
    INC T2
    BNE TAPEH_NAME
TAPEH_WRITE:
    JSR LDAD1
    LDA #$69
    STA SHCNH
    JSR TWRT2
    TAY
    PLA
    STA EAL
    PLA
    STA EAH
    PLA
    STA STAL
    PLA
    STA STAH
    TYA
TAPEH_DONE:
    RTS
;; Gets the tape buffer's address.
;; Out: X/Y = the address (low/high), carry = clear when it has been taken away (below $0200)
TAPADR:
    LDX TAPE1
    LDY TAPE1+1
    CPY #>BUF
    RTS
;; Sets STAL/STAH and EAL/EAH to the tape buffer's start and end.
LDAD1:
    JSR TAPADR
    TXA
    STA STAL
    CLC
    ADC #BUFSZ
    STA EAL
    TYA
    STA STAH
    ADC #$00
    STA EAH
    RTS
;; Reads tape headers until one whose name begins with the file name (FAH, whose result it returns).
FAF:
    JSR FAH
    BCS FAF_DONE
    LDY #$05
    STY T2
    LDY #$00
    STY T1
FAF_COMPARE:
    CPY FNLEN
    BEQ FAF_SUCCESS
    JSR FNADRY
    LDY T2
    CMP (TAPE1),Y
    BNE FAF
    INC T1
    INC T2
    LDY T1
    BNE FAF_COMPARE
FAF_SUCCESS:
    CLC
FAF_DONE:
    RTS
;; Advances the tape buffer's pointer.
;; Out: Y = the new offset, zero = set when it reaches the buffer's end
JTP20:
    JSR TAPADR
    INC BUFPT
    LDY BUFPT
    CPY #BUFSZ
    RTS
;; Waits for PLAY (PRESS PLAY ON TAPE, then OK), unless a key is already down.
;; Out: carry = set when stopped
CSTE1:
    JSR CS10
    BEQ CS25
    LDY #$1B
;; Shows a message, waits for a cassette key (or STOP, which doesn't return), then shows OK.
;; In: Y = the message's offset in MSGTBL
CS30:
    JSR MSG
CS30_WAIT:
    JSR TSTOP
    JSR CS10
    BNE CS30_WAIT
    LDY #$6A
    JMP MSG
;; Tests the cassette keys.
;; Out: zero = set when a key is down, carry = clear
CS10:
    LDA #$10
    BIT R6510
    BNE CS25
    BIT R6510
CS25:
    CLC
    RTS
;; Waits for RECORD and PLAY (PRESS RECORD & PLAY ON TAPE, then OK), unless a key is already down.
;; Out: carry = set when stopped
CSTE2:
    JSR CS10
    BEQ CS25
    LDY #$2E
    BNE CS30
;; Reads a tape block into the tape buffer.
RBLK:
    LDA #$00
    STA STATUS
    STA VERCK
    JSR LDAD1
;; Reads a tape block from STAL/STAH to EAL/EAH (the IRQ goes to the read routine).
;; Out: carry = set when stopped
TRD:
    JSR CSTE1
    BCS TWRT3
    SEI
    LDA #$00
    STA RDFLG
    STA SNSW1
    STA CMP0
    STA PTR1
    STA PTR2
    STA DPSW
    LDA #$90
    LDX #$0E
    BNE TAPE
;; Writes the tape buffer as a tape block.
WBLK:
    JSR LDAD1
;; Writes a tape block from STAL/STAH to EAL/EAH, with a short leader.
TWRT:
    LDA #$14
    STA SHCNH
;; Writes a tape block, with the leader length in SHCNH.
TWRT2:
    JSR CSTE2
TWRT3:
    BCS STOP3
    SEI
    LDA #$82
    LDX #$08
;; Starts a tape operation: the VIC's interrupts and screen off, 1 MHz with no sprites (GET_SP), the IRQ vector moved
;; to IRQTMP and pointed at the tape routine, the motor on; then waits, scanning STOP, until the IRQ routine puts the
;; vector back.
;; In: A = CIA 1's interrupts to enable, X = the offset of the tape routine in BSIT
;; Out: carry = set when stopped
TAPE:
    LDY #$00
    STY IRQMSK
    DEY
    STY VICIRQ
    STA D1ICR
    LDA D1CRA
    ORA #$19
    STA D1CRB
    AND #$91
    STA CASTON
    JSR RSP232
    LDA SCROLY
    TAY
    AND #$10
    STA BLANKING
    TYA
    AND #$6F
    STA SCROLY
    JSR GET_SP
    LDA IIRQ
    STA IRQTMP
    LDA IIRQ+1
    STA IRQTMP+1
    JSR BSIV
    LDA #$02
    STA FSBLK
    JSR NEWCH
    LDA R6510
    AND #$1F
    STA R6510
    STA CAS1
    LDX #$FF
TAPE_DELAY_OUTER:
    LDY #$FF
TAPE_DELAY_INNER:
    DEY
    BNE TAPE_DELAY_INNER
    DEX
    BNE TAPE_DELAY_OUTER
    CLI
TAPE_WAIT:
    LDA IRQTMP+1
    CMP IIRQ+1
    CLC
    BEQ STOP3
    JSR TSTOP
    JSR UD60
    JMP TAPE_WAIT
;; Checks STOP during a tape operation: when it is down, turns the tape off (TNIF) and returns to the routine's caller
;; with carry set.
TSTOP:
    JSR STOP
    CLC
    BNE STOP4
    JSR TNIF
    SEC
    PLA
    PLA
;; Frees IRQTMP, marking the tape operation ended.
STOP3:
    LDA #$00
    STA IRQTMP+1
STOP4:
    RTS
;; Sets CIA 1's timer A to the time out for the next tape pulse, adjusted by the speed estimate CMP0.
;; In: X = the base time out
STT1:
    STX TEMP
    LDA CMP0
    ASL
    ASL
    CLC
    ADC CMP0
    CLC
    ADC TEMP
    STA TEMP
    LDA #$00
    BIT CMP0
    BMI STT1_SCALE
    ROL
STT1_SCALE:
    ASL TEMP
    ROL
    ASL TEMP
    ROL
    TAX
STT1_READ_TIMER:
    LDA D1T2L
    CMP #$16
    BCC STT1_READ_TIMER
    ADC TEMP
    STA D1T1L
    TXA
    ADC D1T2H
    STA D1T1H
    LDA CASTON
    STA D1CRA
    STA STUPID
    LDA D1ICR
    AND #$10
    BEQ STT4
    LDA #>STT4
    PHA
    LDA #<STT4
    PHA
    JMP SIMIRQ
;; Ends STT1 with interrupts enabled.
STT4:
    CLI
    RTS
;; The tape read IRQ: times the pulse since the last, classes it as short, long or long-long, and builds the bits,
;; bytes and blocks.
READ:
    LDX D1T2H
    LDY #$FF
    TYA
    SBC D1T2L
    CPX D1T2H
    BNE READ
    STX TEMP
    TAX
    STY D1T2L
    STY D1T2H
    LDA #$19
    STA D1CRB
    LDA D1ICR
    STA KIKA26
    TYA
    SBC TEMP
    STX TEMP
    LSR
    ROR TEMP
    LSR
    ROR TEMP
    LDA CMP0
    CLC
    ADC #$3C
    CMP TEMP
    BCS RDBK
    LDX DPSW
    BEQ READ_CHECK_BITS
    JMP RADJ
READ_CHECK_BITS:
    LDX PCNTR
    BMI JRAD2
    LDX #$00
    ADC #$30
    ADC CMP0
    CMP TEMP
    BCS RADX2
    INX
    ADC #$26
    ADC CMP0
    CMP TEMP
    BCS RADL
    ADC #$2C
    ADC CMP0
    CMP TEMP
    BCC SRER
;; Goes to RAD2, out of a branch's reach.
JRAD2:
    JMP RAD2
SRER:
    LDA SNSW1
    BEQ RDBK
    STA RER
    BNE RDBK
RADX2:
    INC REZ
    BCS RAD5
;; Handles a long pulse in a tape read: a one.
RADL:
    DEC REZ
RAD5:
    SEC
    SBC #$13
    SBC TEMP
    ADC SVXT
    STA SVXT
    LDA FIRT
    EOR #$01
    STA FIRT
    BEQ RAD3
    STX DATA
RDBK:
    LDA SNSW1
    BEQ RADBK
    LDA KIKA26
    AND #$01
    BNE RADKX
    LDA STUPID
    BNE RADBK
RADKX:
    LDA #$00
    STA FIRT
    STA STUPID
    LDA PCNTR
    BPL RAD4
    BMI JRAD2
RADP:
    LDX #$A6
    JSR STT1
    LDA PRTY
    BNE SRER
;; Ends a tape read interrupt (PREND).
RADBK:
    JMP PREND
RAD3:
    LDA SVXT
    BEQ RAD3_CLEAR
    BMI RAD3_MORE_TIME
    DEC CMP0
    .byte $2C
RAD3_MORE_TIME:
    INC CMP0
RAD3_CLEAR:
    LDA #$00
    STA SVXT
    CPX DATA
    BNE RAD4
    TXA
    BNE SRER
    LDA REZ
    BMI RDBK
    CMP #$10
    BCC RDBK
    STA SYNO
    BCS RDBK
RAD4:
    TXA
    EOR PRTY
    STA PRTY
    LDA SNSW1
    BEQ RADBK
    DEC PCNTR
    BMI RADP
    LSR DATA
    ROR MYCH
    LDX #$DA
    JSR STT1
    JMP PREND
;; Handles a long-long pulse: a byte marker.
RAD2:
    LDA SYNO
    BEQ RAD2_CHECK_BYTE
    LDA SNSW1
    BEQ RAD2_LONGLONG
RAD2_CHECK_BYTE:
    LDA PCNTR
    BMI RAD2_LONGLONG
    JMP RADL
RAD2_LONGLONG:
    LSR TEMP
    LDA #$93
    SEC
    SBC TEMP
    ADC CMP0
    ASL
    TAX
    JSR STT1
    INC DPSW
    LDA SNSW1
    BNE RAD2_SAVE_SYNC
    LDA SYNO
    BEQ RAD2_LAST_BYTE
    STA RER
    LDA #$00
    STA SYNO
    LDA #$81
    STA D1ICR
    STA SNSW1
RAD2_SAVE_SYNC:
    LDA SYNO
    STA DIFF
    BEQ RAD2_PASS_CHAR
    LDA #$00
    STA SNSW1
    LDA #$01
    STA D1ICR
RAD2_PASS_CHAR:
    LDA MYCH
    STA OCHAR
    LDA RER
    ORA REZ
    STA PRP
RAD2_LAST_BYTE:
    JMP PREND
;; Finishes a tape byte (after a long-long pulse) and hands it to the block handler.
RADJ:
    JSR NEWCH
    STA DPSW
    LDX #$DA
    JSR STT1
    LDA FSBLK
    BEQ RD15
    STA SHCNL
RD15:
    LDA #$0F
    BIT RDFLG
    BPL RD20
    LDA DIFF
    BNE RD12
    LDX FSBLK
    DEX
    BNE RD10
    LDA #$08
    JSR UDST
    BNE RD10
RD12:
    LDA #$00
    STA RDFLG
RD10:
    JMP PREND
RD20:
    BVS RD60
    BNE RD200
    LDA DIFF
    BNE RD10
    LDA PRP
    BNE RD10
    LDA SHCNL
    LSR
    LDA OCHAR
    BMI RD22
    BCC RD40
    CLC
RD22:
    BCS RD40
    AND #$0F
    STA RDFLG
RD200:
    DEC RDFLG
    BNE RD10
    LDA #$40
    STA RDFLG
    JSR RD300
    LDA #$00
    STA SHCNH
    BEQ RD10
RD40:
    LDA #$80
    STA RDFLG
    BNE RD10
RD60:
    LDA DIFF
    BEQ RD70
    LDA #$04
    JSR UDST
    LDA #$00
    JMP RD161
RD70:
    JSR CMPSTE
    BCC RD70_CHECK_PASS
    JMP RD160
RD70_CHECK_PASS:
    LDX SHCNL
    DEX
    BEQ RD58
    LDA VERCK
    BEQ RD80
    LDY #$00
    JSR SALLY
    CMP OCHAR
    BEQ RD80
    LDA #$01
    STA PRP
RD80:
    LDA PRP
    BEQ RD59
    LDX #$3D
    CPX PTR1
    BCC RD55
    LDX PTR1
    LDA SAH
    STA BAD+1,X
    LDA SAL
    STA BAD,X
    INX
    INX
    STX PTR1
    JMP RD59
RD58:
    LDX PTR2
    CPX PTR1
    BEQ RD90
    LDA SAL
    CMP BAD,X
    BNE RD90
    LDA SAH
    CMP BAD+1,X
    BNE RD90
    INC PTR2
    INC PTR2
    LDA VERCK
    BEQ RD52
    LDY #$00
    JSR SALLY
    CMP OCHAR
    BEQ RD90
    INY
    STY PRP
RD52:
    LDA PRP
    BEQ RD59
RD55:
    LDA #$10
    JSR UDST
    BNE RD90
RD59:
    LDA VERCK
    BNE RD90
    TAY
    LDA OCHAR
    JSR SALSY
RD90:
    JSR INCSAL
    BNE RD180
RD160:
    LDA #$80
RD161:
    STA RDFLG
    SEI
    LDX #$01
    STX D1ICR
    LDX D1ICR
    LDX FSBLK
    DEX
    BMI RD167
    STX FSBLK
RD167:
    DEC SHCNL
    BEQ RD175
    LDA PTR1
    BNE RD180
    STA FSBLK
    BEQ RD180
RD175:
    JSR TNIF
    JSR RD300
    LDY #$00
    STY SHCNH
;; Checks a block's checksum after its second copy: XORs its bytes and compares with the one read (status bit 5 when
;; they differ).
VPRTY:
    JSR SALLY
    EOR SHCNH
    STA SHCNH
    JSR INCSAL
    JSR CMPSTE
    BCC VPRTY
    LDA SHCNH
    EOR OCHAR
    BEQ RD180
    LDA #$20
    JSR UDST
RD180:
    JMP PREND
;; Sets SAL/SAH back to the block's start, STAL/STAH.
RD300:
    LDA STAH
    STA SAH
    LDA STAL
    STA SAL
    RTS
;; Clears the tape bit counters and flags for the next byte.
;; Out: A = 0
NEWCH:
    LDA #$08
    STA PCNTR
    LDA #$00
    STA FIRT
    STA RER
    STA PRTY
    STA REZ
    RTS
;; Writes half of a tape bit from OCHAR's bit 0: a short (0) or long (1) pulse.
WRITE:
    LDA OCHAR
    LSR
    LDA #$60
    BCC WRT1
;; Writes half of a long tape pulse.
WRTW:
    LDA #$B0
;; Writes half of a tape pulse of the length in A.
;; In: A = the half pulse's length (low byte; X = 0)
WRT1:
    LDX #$00
;; Starts CIA 1's timer B for a half pulse and toggles the tape write line.
;; In: A/X = the time (low/high)
;; Out: A = the write line's new state (bit 3), zero = set when it went low
WRTX:
    STA D1T2L
    STX D1T2H
    LDA D1ICR
    LDA #$19
    STA D1CRB
    LDA R6510
    EOR #$08
    STA R6510
    AND #$08
    RTS
WRTL3:
    SEC
    ROR PRP
    BMI WRT3
;; The tape write IRQ for data: writes the byte markers, bits, parity and checksum of a block.
WRTN:
    LDA RER
    BNE WRTN1
    LDA #$10
    LDX #$01
    JSR WRTX
    BNE WRT3
    INC RER
    LDA PRP
    BPL WRT3
    JMP WRNC
WRTN1:
    LDA REZ
    BNE WRTN2
    JSR WRTW
    BNE WRT3
    INC REZ
    BNE WRT3
WRTN2:
    JSR WRITE
    BNE WRT3
    LDA FIRT
    EOR #$01
    STA FIRT
    BEQ WRT2
    LDA OCHAR
    EOR #$01
    STA OCHAR
    AND #$01
    EOR PRTY
    STA PRTY
WRT3:
    JMP PREND
WRT2:
    LSR OCHAR
    DEC PCNTR
    LDA PCNTR
    BEQ WRT4
    BPL WRT3
WRTS:
    JSR NEWCH
    CLI
    LDA CNTDN
    BEQ WRT6
    LDX #$00
    STX DATA
    DEC CNTDN
    LDX FSBLK
    CPX #$02
    BNE WRT61
    ORA #$80
WRT61:
    STA OCHAR
    BNE WRT3
WRT6:
    JSR CMPSTE
    BCC WRT7
    BNE WRTL3
    INC SAH
    LDA DATA
    STA OCHAR
    BCS WRT3
WRT7:
    LDY #$00
    JSR SALLY
    STA OCHAR
    EOR DATA
    STA DATA
    JSR INCSAL
    BNE WRT3
WRT4:
    LDA PRTY
    EOR #$01
    STA OCHAR
WRTBK:
    JMP PREND
;; Ends a written block: turns the motor off after the second copy, then writes the trailing sync.
WRNC:
    DEC FSBLK
    BNE WREND
    JSR TNOF
WREND:
    LDA #$50
    STA SHCNL
    LDX #$08
    SEI
    JSR BSIV
    BNE WRTBK
;; The tape write IRQ for sync: writes the leader's short pulses, then switches to WRTN.
WRTZ:
    LDA #$78
    JSR WRT1
    BNE WRTBK
    DEC SHCNL
    BNE WRTBK
    JSR NEWCH
    DEC SHCNH
    BPL WRTBK
    LDX #$0A
    JSR BSIV
    CLI
    INC SHCNH
    LDA FSBLK
    BEQ STKY
    JSR RD300
    LDX #$09
    STX CNTDN
    STX PRP
    BNE WRTS
;; Ends a tape operation: unblanks the screen, restores the speed and sprites, turns the motor off, restores the I/O
;; (IOKEYS) and puts the IRQ vector back, leaving the interrupt flag as it found it.
TNIF:
    PHP
    SEI
    LDA SCROLY
    ORA BLANKING
    AND #$7F
    STA SCROLY
    BIT HOLD_OFF
    BMI TNIF_MOTOR_OFF
    BIT SPEED
    BPL TNIF_MOTOR_OFF
    LDA SPRITES
    STA SPENA
    LDA SPEED
    STA CLKRATE
    LDA #$00
    STA SPEED
TNIF_MOTOR_OFF:
    JSR TNOF
    JSR IOKEYS
    LDA IRQTMP+1
    BEQ TNIQ
    STA IIRQ+1
    LDA IRQTMP
    STA IIRQ
TNIQ:
    PLP
    RTS
;; Ends a tape operation from its interrupt: TNIF, then PREND.
STKY:
    JSR TNIF
    JMP PREND
;; Points the IRQ vector at a tape interrupt routine from BSIT.
;; In: X = 8 + twice the routine's index in BSIT
BSIV:
    LDA BSIT-8,X
    STA IIRQ
    LDA BSIT-7,X
    STA IIRQ+1
    RTS
;; The tape interrupt routines: WRTZ (sync), WRTN (data), NIRQ (none) and READ.
BSIT:
    .word WRTZ, WRTN, NIRQ, READ
;; Turns the cassette motor off.
TNOF:
    LDA R6510
    ORA #$20
    STA R6510
    RTS
;; Compares SAL/SAH with EAL/EAH.
;; Out: carry = set when SAL/SAH has reached the end
CMPSTE:
    SEC
    LDA SAL
    SBC EAL
    LDA SAH
    SBC EAH
    RTS
;; Advances SAL/SAH.
INCSAL:
    INC SAL
    BNE INCSAL_DONE
    INC SAH
INCSAL_DONE:
    RTS
;; Simulates an IRQ (the break flag clear) from a JSR: used when timer A ran out before the tape code started it.
SIMIRQ:
    PHP
    PLA
    AND #$EF
    PHA
    JMP IRQ
;; Called by the IRQ: turns the cassette motor on while a key is down (unless the kernal is running it) and off when
;; none is.
TAPEIRQ:
    LDA R6510
    AND #$10
    BEQ TAPEIRQ_SENSE
    LDY #$00
    STY CAS1
    LDA R6510
    ORA #$20
    BNE TAPEIRQ_MOTOR
TAPEIRQ_SENSE:
    LDA CAS1
    BNE TAPEIRQ_DONE
    LDA R6510
    AND #$DF
TAPEIRQ_MOTOR:
    STA R6510
TAPEIRQ_DONE:
    RTS
;; GETIN through IGETIN: a key from the keyboard buffer or function key, a byte from RS-232, or BASIN for other
;; devices.
;; Out: A = the byte (0 for none), carry = set on an error
NGETIN:
    LDA DFLTN
    BNE NGETIN_CHECK_RS232
    LDA NDX
    ORA KYNDX
    BEQ GETRTS
    SEI
    JMP LP2
NGETIN_CHECK_RS232:
    CMP #$02
    BNE BN10
;; Takes a byte from RS-232's input buffer.
;; Out: A = the byte, carry = clear
;; Keeps: X, Y
GET232:
    STY XSAV
    JSR BSI232
    LDY XSAV
;; Returns with carry clear.
GETRTS:
    CLC
    RTS
;; BASIN through IBASIN: a byte from the input channel: from the keyboard, a line typed on the screen (through the
;; editor's LOOP5); from the screen, the line under the cursor; from tape, RS-232 (waiting for one) or the serial bus.
;; Out: A = the byte, carry = set on an error (RS-232 returns its bytes with carry set)
NBASIN:
    LDA DFLTN
    BNE BN10
    LDA PNTR
    STA LSTP
    LDA TBLX
    STA LSXP
;; Goes to the editor's LOOP5 for BASIN.
BN05:
    JMP LOOP5
;; BASIN from devices other than the keyboard.
BN10:
    CMP #$03
    BNE BN20
.if REVISION = 3
    STA CRSW
.else
    JSR BASIN_PATCH
.endif
    LDA SCRT
    STA INDX
.if REVISION = 3
    JMP LOOP5
.else
    BCS BN05
.endif
BN20:
    BCS BN30
    CMP #$02
    BEQ BN50
    STX XSAV
    JSR JTGET
    BCS BN20_DONE
    PHA
    JSR JTGET
    BCS BN20_SAVE_ERROR
    BNE BN20_NEXT_CHAR
    LDA #$40
    JSR UDST
BN20_NEXT_CHAR:
    DEC BUFPT
    LDX XSAV
    PLA
    RTS
BN20_SAVE_ERROR:
    TAX
    PLA
    TXA
BN20_DONE:
    LDX XSAV
    RTS
;; Reads a byte from the tape buffer, reading the next block when it is used up.
;; Out: A = the byte, carry = set when stopped or on an error
JTGET:
    JSR JTP20
    BNE JTGET_CHAR
    JSR RBLK
    BCS JTGET_DONE
    LDA #$00
    STA BUFPT
    BEQ JTGET
JTGET_CHAR:
    LDA (TAPE1),Y
    CLC
JTGET_DONE:
    RTS
BN30:
    LDA STATUS
    BNE BN40
    JMP ACPTR
BN40:
    LDA #CR
BN41:
    CLC
BN42:
    RTS
BN50:
    JSR GET232
    BCS BN41
    CMP #$00
    BNE BN42
    LDA RSSTAT
    AND #$60
    BNE BN40
    BEQ BN50
;; BSOUT through IBSOUT: sends a byte to the output channel: the screen (the editor's PRINT), the serial bus (CIOUT),
;; RS-232 or tape.
;; In: A = the byte
;; Out: carry = set on an error
NBSOUT:
    PHA
    LDA DFLTO
    CMP #$03
    BNE NBSOUT_CHECK_SERIAL
    PLA
    JMP PRINT
NBSOUT_CHECK_SERIAL:
    BCC NBSOUT_RS232_OR_TAPE
    PLA
    JMP CIOUT
NBSOUT_RS232_OR_TAPE:
    LSR
    PLA
;; Sends a byte to tape (into the buffer, writing it when full) or RS-232 (OUT232).
;; In: A = the byte, carry = set for tape
;; Keeps: X, Y
CASOUT:
    STA T1
    TXA
    PHA
    TYA
    PHA
    BCC OUT232
    JSR JTP20
    BNE CASOUT_DONE
    JSR WBLK
    BCS RSTOR
    LDA #BDF
    LDY #$00
    STA (TAPE1),Y
    INY
    STY BUFPT
CASOUT_DONE:
    LDA T1
    STA (TAPE1),Y
RSTOA:
    CLC
;; Ends CASOUT: restores X and Y, and returns the byte, or 0 on an error.
;; Out: A = the byte, or 0 with carry set
RSTOR:
    PLA
    TAY
    PLA
    TAX
    LDA T1
    BCC RSTOR_DONE
    LDA #$00
RSTOR_DONE:
    RTS
;; Puts a byte in RS-232's output buffer for CASOUT.
OUT232:
    JSR BSO232
    JMP RSTOA
;; OPEN through IOPEN: opens logical file LA on device FA with secondary address SA (SETLFS) and name FNADR (SETNAM),
;; adding it to the file tables; tape files read or write a header, RS-232 files take their parameters from the name,
;; serial files send it.
;; Out: carry = set on an error, A = the error number (an x-line RS-232 open with DSR present also returns carry set)
NOPEN:
    LDX LA
    JSR LOOKUP
    BEQ ERR2
    LDX LDTND
    CPX #$0A
    BCS ERR1
    INC LDTND
    LDA LA
    STA LAT,X
    LDA SA
    ORA #$60
    STA SA
    STA SAT,X
    LDA FA
    STA FAT,X
    BEQ OPNRTS
    CMP #$02
    BEQ OPN232
    BCC OPNCAS
    CMP #$03
    BEQ OPNRTS
    JSR OPENI
;; Ends OPEN with no error.
;; Out: carry = clear
OPNRTS:
    CLC
    RTS
;; Too many files (error 1).
ERR1:
    JMP ERROR1
;; File already open (error 2).
ERR2:
    JMP ERROR2
;; Opens a tape file: for reading, finds the named (or next) file; for writing, writes a data file header.
OPNCAS:
    JSR TAPADR
    BCS OPNCAS_CHECK_MODE
    JMP ERROR9
OPNCAS_CHECK_MODE:
    LDA SA
    AND #$0F
    BNE OPNCAS_WRITE
    JSR CSTE1
    BCS OPNCAS_DONE
    JSR LUKING
    LDA FNLEN
    BEQ OPNCAS_FIND_ANY
    JSR FAF
    BCC OPNCAS_SET_TYPE
    BEQ OPNCAS_DONE
OPNCAS_NOT_FOUND:
    JMP ERROR4
OPNCAS_FIND_ANY:
    JSR FAH
    BCC OPNCAS_SET_TYPE
    BEQ OPNCAS_DONE
    BCS OPNCAS_NOT_FOUND
OPNCAS_WRITE:
    JSR CSTE2
    BCS OPNCAS_DONE
    LDA #BDFH
    JSR TAPEH
OPNCAS_SET_TYPE:
    LDA #$BF
    LDY SA
    CPY #$60
    BEQ OPNCAS_SET_BUFFER
    LDY #$00
    LDA #BDF
    STA (TAPE1),Y
    TYA
OPNCAS_SET_BUFFER:
    STA BUFPT
    CLC
OPNCAS_DONE:
    RTS
;; Opens RS-232: the name's first four bytes go to M51CTR, M51CDR and M51AJB; works out the bit count and the bit time
;; (from the table for the TV standard unless M51AJB gives it) and empties the buffers.
OPN232:
    JSR CLN232
    STY RSSTAT
OPN232_COPY_NAME:
    CPY FNLEN
    BEQ OPN232_BIT_COUNT
    JSR FNADRY
    STA M51CTR,Y
    INY
    CPY #$04
    BNE OPN232_COPY_NAME
OPN232_BIT_COUNT:
    JSR BITCNT
    STX BITNUM
    LDA M51CTR
    AND #$0F
    BEQ OPN232_BAUD
    ASL
    TAX
    LDA PALNTS
    BNE OPN232_PAL_RATE
    LDY BAUDO-1,X
    LDA BAUDO-2,X
    JMP OPN232_STORE_RATE
OPN232_PAL_RATE:
    LDY BAUDOP-1,X
    LDA BAUDOP-2,X
OPN232_STORE_RATE:
    STY M51AJB+1
    STA M51AJB
OPN232_BAUD:
    LDA M51AJB
    ASL
    TAX
    LDA M51AJB+1
    ROL
    TAY
    TXA
    ADC #$C8
    STA BAUDOF
    TYA
    ADC #$00
    STA BAUDOF+1
    LDA M51CDR
    LSR
    BCC OPN232_BUFFERS
    LDA D2PRB
.if REVISION = 3
    ASL
    BCS OPN232_BUFFERS
    JSR CKDSRX
.else
    BMI OPN232_BUFFERS
    JSR CKDSRX
    CLC
.endif
OPN232_BUFFERS:
    LDA RIDBE
    STA RIDBS
    LDA RODBE
    STA RODBS
    RTS
;; Resets RS-232: its NMIs off, DTR and RTS high, the transmit line idle.
;; Out: Y = 0
CLN232:
    LDA #$7F
    STA D2ICR
    LDA #$06
    STA D2DDRB
    STA D2PRB
    LDA #$04
    ORA D2PRA
    STA D2PRA
    LDY #$00
    STY ENABL
    RTS
;; Opens a serial file: sends LISTEN, the secondary address OR $F0 and the name, then UNLISTEN (CUNLSN).
;; Out: carry = clear; on a device-not-present status it pops the return into its caller, so OPEN, LOAD or SAVE
;; ends with error 5
OPENI:
    LDA SA
    BMI OPENI_DONE
    LDY FNLEN
    BNE OPENI_SEND
OPENI_DONE:
    CLC
    RTS
OPENI_SEND:
    LDA #$00
    STA STATUS
    LDA FA
    JSR LISTN
    BIT STATUS
    BMI OPENI_NO_DEVICE
    LDA SA
    ORA #$F0
    JSR SECND
    LDA STATUS
    BPL OPENI_CHECK_NAME
OPENI_NO_DEVICE:
    PLA
    PLA
    JMP ERROR5
OPENI_CHECK_NAME:
    LDA FNLEN
    BEQ OPENI_FINISH
    LDY #$00
OPENI_SEND_NAME:
    JSR FNADRY
    JSR CIOUT
    INY
    CPY FNLEN
    BNE OPENI_SEND_NAME
OPENI_FINISH:
    JMP CUNLSN
;; CHKIN through ICHKIN: makes logical file X the input channel (TALK and the secondary address for serial devices).
;; In: X = the logical file
;; Out: carry = set on an error, A = the error number
NCHKIN:
    JSR LOOKUP
    BNE ERR3
    JSR GETLFS
    BEQ CKIRTS
    CMP #$03
    BEQ CKIRTS
    BCS CKISER
    CMP #$02
    BNE CKITAP
    JMP CKI232
CKITAP:
    LDX SA
    CPX #$60
    BNE ERR6
;; Ends CHKIN: makes A the input device.
;; In: A = the device
CKIRTS:
    STA DFLTN
    CLC
    RTS
;; Makes serial device A the talker for CHKIN.
CKISER:
    TAX
    JSR TALK
    BIT STATUS
    BMI ERR5
    LDA SA
    BPL CKISER_TALK_SA
    JSR TKATN
    BPL CKISER_CHECK
CKISER_TALK_SA:
    JSR TKSA
CKISER_CHECK:
    TXA
    BIT STATUS
    BPL CKIRTS
;; Device not present (error 5).
ERR5:
    JMP ERROR5
;; Not an input file (error 6).
ERR6:
    JMP ERROR6
;; Not an output file (error 7).
ERR7:
    JMP ERROR7
;; File not open (error 3).
ERR3:
    JMP ERROR3
;; CKOUT through ICKOUT: makes logical file X the output channel (LISTEN and the secondary address for serial
;; devices).
;; In: X = the logical file
;; Out: carry = set on an error, A = the error number
NCKOUT:
    JSR LOOKUP
    BNE ERR3
    JSR GETLFS
    BEQ ERR7
    CMP #$03
    BEQ CKORTS
    BCS CKOSER
    CMP #$02
    BNE CKOTAP
    JMP CKO232
CKOTAP:
    LDX SA
    CPX #$60
    BEQ ERR7
;; Ends CKOUT: makes A the output device.
;; In: A = the device
CKORTS:
    STA DFLTO
;; Returns with carry clear.
CLRTS:
    CLC
    RTS
;; Makes serial device A the listener for CKOUT.
CKOSER:
    TAX
    JSR LISTN
    BIT STATUS
    BMI ERR5
    LDA SA
    BPL CKOSER_LISTEN_SA
    JSR SCATN
    BNE CKOSER_CHECK
CKOSER_LISTEN_SA:
    JSR SECND
CKOSER_CHECK:
    TXA
    BIT STATUS
    BPL CKORTS
    BMI ERR5
;; CLOSE through ICLOSE: closes logical file A: writes a tape file's last block (and the end-of-tape mark for
;; secondary address 2), resets RS-232, closes a serial file, and takes it out of the tables. With carry set on a
;; disk's command channel (secondary address 15), only takes it out of the tables (BASIC's DCLOSE).
;; In: A = the logical file, carry = set for the tables only
;; Out: carry = set on an error
NCLOSE:
    ROR SVXT
    JSR JLTLK
    BNE CLRTS
NCLOSE_FOUND:
    JSR GETLFS
    TXA
    PHA
    LDA FA
    BEQ JX150
    CMP #$03
    BEQ JX150
    BCS JX120
    CMP #$02
    BNE JX115
    PLA
    JSR JXRMV
    JMP CLN232
JX115:
    LDA SA
    AND #$0F
    BEQ JX150
    JSR TAPADR
    LDA #$00
    SEC
    JSR CASOUT
    JSR WBLK
    BCC JX115_CHECK_EOT
    PLA
    LDA #$00
    RTS
JX115_CHECK_EOT:
    LDA SA
    CMP #$62
    BNE JX150
    LDA #EOT
    JSR TAPEH
    JMP JX150
JX120:
    BIT SVXT
    BPL JX130
    LDA FA
    CMP #$08
    BCC JX130
    LDA SA
    AND #$0F
    CMP #$0F
    BEQ JX150
JX130:
    JSR CLSEI
JX150:
    PLA
;; Takes entry A out of the file tables, moving the last entry into its place.
;; In: A = the entry
;; Out: carry = clear
JXRMV:
    TAX
    DEC LDTND
    CPX LDTND
    BEQ JXRMV_DONE
    LDY LDTND
    LDA LAT,Y
    STA LAT,X
    LDA FAT,Y
    STA FAT,X
    LDA SAT,Y
    STA SAT,X
JXRMV_DONE:
    CLC
    RTS
;; Clears STATUS and looks a logical file up in LAT.
;; In: X = the logical file
;; Out: X = its entry, zero = set when found
LOOKUP:
    LDA #$00
    STA STATUS
    TXA
;; Looks a logical file up in LAT.
;; In: A = the logical file
;; Out: X = its entry, zero = set when found
JLTLK:
    LDX LDTND
JLTLK_NEXT:
    DEX
    BMI JLTLK_DONE
    CMP LAT,X
    BNE JLTLK_NEXT
JLTLK_DONE:
    RTS
;; Sets LA, SA and FA from entry X of the file tables.
;; In: X = the entry
;; Out: A = FA, zero = set for the keyboard
GETLFS:
    LDA LAT,X
    STA LA
    LDA SAT,X
    STA SA
    LDA FAT,X
    STA FA
    RTS
;; CLALL through ICLALL: forgets all files (without closing them) and restores the default channels (NCLRCH).
NCLALL:
    LDA #$00
    STA LDTND
;; CLRCH through ICLRCH: sends UNLISTEN or UNTALK to serial channels and restores the default channels, the keyboard
;; and the screen.
NCLRCH:
    LDX #$03
    CPX DFLTO
    BCS NCLRCH_INPUT
    JSR UNLSN
NCLRCH_INPUT:
    CPX DFLTN
    BCS NCLRCH_RESET
    JSR UNTLK
NCLRCH_RESET:
    STX DFLTO
    LDA #$00
    STA DFLTN
    RTS
;; Closes every file on device A, restoring the default output when it was on it, and the default input when it was on
;; it and the output wasn't (when the output was, the $2C byte makes the input's CMP a BIT $99C5, so the input is
;; reset only by chance).
;; In: A = the device
CLOSE_ALL:
    STA FA
    CMP DFLTO
    BNE CLOSE_ALL_CHECK_INPUT
    LDA #$03
    STA DFLTO
    .byte $2C
CLOSE_ALL_CHECK_INPUT:
    CMP DFLTN
    BNE CLOSE_ALL_FILES
    LDA #$00
    STA DFLTN
CLOSE_ALL_FILES:
    LDA FA
    LDX LDTND
CLOSE_ALL_NEXT:
    DEX
    BMI CLOSE_ALL_DONE
    CMP FAT,X
    BNE CLOSE_ALL_NEXT
    LDA LAT,X
    JSR CLOSE
    BCC CLOSE_ALL_FILES
CLOSE_ALL_DONE:
    RTS
;; LOAD with the load address in X/Y (sets MEMUSS) through ILOAD.
;; In: A = 0 to load, 1 to verify, X/Y = the address
LOADSP:
    STX MEMUSS
    STY MEMUSS+1
;; LOAD through ILOAD.
LOAD:
    JMP (ILOAD)
;; LOAD through ILOAD: loads or verifies a file from tape or a serial device (a burst load on fast drives), to its own
;; address or, with secondary address 0, to MEMUSS, in bank BA.
;; In: A = 0 to load, 1 to verify
;; Out: carry = set on an error (A = the error number), otherwise clear with X/Y = the end address
NLOAD:
    STA VERCK
    LDA #$00
    STA STATUS
    LDA FA
    CMP #$04
    BCS LDDISK
    JMP LDTAPE
;; Loads from a serial device: a burst load first, then the slow way.
LDDISK:
    LDA SERIAL
    AND #$BE
    STA SERIAL
    LDX SA
    STX T1
    LDY FNLEN
    BNE LDDISK_BURST
    JMP ERR8
LDDISK_BURST:
    STY T2
    JSR LUKING
    JSR BURST
    BCS LDDISK_SLOW
    JMP LDDONE
LDDISK_SLOW:
    LDY T2
    STY FNLEN
    LDA #$60
    STA SA
    JSR OPENI
    LDA FA
    JSR TALK
    LDA SA
    JSR TKSA
    JSR ACPTR
    STA EAL
    JSR ACPTR
    STA EAH
    LDA STATUS
    LSR
    LSR
    BCS ERR4
    LDA T1
    BNE LDDISK_LOADING
    LDA MEMUSS
    STA EAL
    LDA MEMUSS+1
    STA EAH
LDDISK_LOADING:
.if REVISION = 3
    JSR LODING
.else
    JSR LOAD_PATCH
.endif
LDDISK_NEXT_BYTE:
    LDA #$FD
    AND STATUS
    STA STATUS
    JSR STOP
    BEQ BRKERR
    JSR ACPTR
    TAX
    LDA STATUS
    LSR
    LSR
    BCS LDDISK_NEXT_BYTE
    TXA
    LDY VERCK
    BEQ LDDISK_STORE
    STA OCHAR
    LDY #$00
    JSR EALLY
    CMP OCHAR
    BEQ LDDISK_ADVANCE
    LDA #$10
    JSR UDST
    BNE LDDISK_ADVANCE
LDDISK_STORE:
    JSR EALSY
LDDISK_ADVANCE:
    INC EAL
    BNE LDDISK_CHECK_EOI
    INC EAH
    LDA EAH
    CMP #$FF
    BEQ ERR16
LDDISK_CHECK_EOI:
    BIT STATUS
    BVC LDDISK_NEXT_BYTE
    JSR UNTLK
    JSR CLSEI
    JMP LDDONE
;; File not found (error 4).
ERR4:
    JMP ERROR4
;; Missing file name (error 8).
ERR8:
    JMP ERROR8
;; Illegal device (error 9).
ERR9:
    JMP ERROR9
;; Out of memory (error 16).
ERR16:
    JMP ERROR16
;; Stopped (BREAK).
BRKERR:
    JMP BREAK
;; Loads from tape: finds the named (or next) file and reads it to its own address or MEMUSS.
LDTAPE:
    CMP #$01
    BNE ERR9
    JSR TAPADR
    BCC ERR9
    JSR CSTE1
    BCS LDRTS
    JSR LUKING
LDTAPE_NAME:
    LDA FNLEN
    BEQ LDTAPE_FIND
    JSR FAF
    BCC LDTAPE_CHECK_HEADER
    BEQ LDRTS
    BCS ERR4
LDTAPE_FIND:
    JSR FAH
    BEQ LDRTS
    BCS ERR4
LDTAPE_CHECK_HEADER:
    SEC
    LDA STATUS
    AND #$10
    BNE LDRTS
    CPX #BLF
    BEQ LDTAPE_RELOCATABLE
    CPX #PLF
    BNE LDTAPE_NAME
LDTAPE_ABSOLUTE:
    LDY #$01
    LDA (TAPE1),Y
    STA MEMUSS
    INY
    LDA (TAPE1),Y
    STA MEMUSS+1
    BCS LDTAPE_LENGTH
LDTAPE_RELOCATABLE:
    LDA SA
    BNE LDTAPE_ABSOLUTE
LDTAPE_LENGTH:
    LDY #$03
    LDA (TAPE1),Y
    LDY #$01
    SBC (TAPE1),Y
    TAX
    LDY #$04
    LDA (TAPE1),Y
    LDY #$02
    SBC (TAPE1),Y
    TAY
    CLC
    TXA
    ADC MEMUSS
    STA EAL
    TYA
    ADC MEMUSS+1
    STA EAH
    CMP #$FF
    BEQ ERR16
    LDA MEMUSS
    STA STAL
    LDA MEMUSS+1
    STA STAH
    JSR LODING
    JSR TRD
    .byte $24
;; Ends LOAD with no error.
;; Out: carry = clear, X/Y = the end address
LDDONE:
    CLC
    LDX EAL
    LDY EAH
;; Returns.
LDRTS:
    RTS
;; Tries a burst (fast serial) load: sends "U0" with the burst load command and the name on the command channel, then,
;; if the drive answers fast, reads the status, the load address and the blocks. A slow drive or a directory ("$")
;; returns carry set, for a slow load; a missing file, a read error, STOP or running out of memory end LOAD
;; themselves.
;; Out: carry = set to load the slow way
BURST:
    LDY #$00
    JSR FNADRY
    CMP #$24
    BEQ LDRTS
    LDX FA
    LDY #$0F
    LDA #$00
    JSR SETLFS
    STA FNLEN
    JSR OPEN
    LDX LA
    JSR CKOUT
    BCC BURST_SEND_COMMAND
    JSR BURST_END
    PLA
    PLA
    JMP ERROR5
BURST_SEND_COMMAND:
    LDY #$03
BURST_COMMAND_BYTE:
    LDA BURST_CMD-1,Y
    JSR BSOUT
    DEY
    BNE BURST_COMMAND_BYTE
BURST_NAME_BYTE:
    JSR FNADRY
    JSR BSOUT
    INY
    CPY T2
    BNE BURST_NAME_BYTE
    JSR CLRCH
    BIT SERIAL
    BVS BURST_START
    JSR BURST_END
    SEC
    RTS
BURST_START:
    LDA T2
    STA FNLEN
    SEI
    JSR CLKHI
    JSR SPINP
    BIT D1ICR
    JSR WIGGLE
    JSR BURST_BYT
    CMP #$02
    BNE BURST_STATUS_OK
    JSR BURST_END
    PLA
    PLA
    JMP ERROR4
BURST_STATUS_OK:
    PHA
    CMP #$1F
    BNE BURST_CHECK_STATUS
    JSR WIGGLE
    JSR BURST_BYT
    STA COUNT
    JMP BURST_LOADING
BURST_CHECK_STATUS:
    CMP #$02
    BCC BURST_LOADING
    PLA
    BCS BURST_ERR
BURST_LOADING:
    JSR LODING
    JSR WIGGLE
    JSR BURST_BYT
    STA EAL
    JSR WIGGLE
    JSR BURST_BYT
    STA EAH
    LDX T1
    BNE BURST_ADDRESS
    LDA MEMUSS
    LDX MEMUSS+1
    STA EAL
    STX EAH
BURST_ADDRESS:
    LDA EAL
    LDX EAH
    STA SAL
    STX SAH
    PLA
    CMP #$1F
    BEQ BURST_EOI
BURST_FIRST_BLOCK:
    JSR WIGGLE
    LDA #$FC
    STA COUNT
BURST_NEXT_BLOCK:
    JSR UD60
    JSR STOP
    BEQ BURST_BRK
    JSR BURST_BLK
    BCS BURST_ERRM
    JSR BURST_BYT
    CMP #$02
    BCC BURST_MIDDLE_BLOCK
    CMP #$1F
    BEQ BURST_LAST_BLOCK
    BNE BURST_ERR
BURST_MIDDLE_BLOCK:
    JSR WIGGLE
    LDA #$FE
    STA COUNT
    BNE BURST_NEXT_BLOCK
BURST_LAST_BLOCK:
    JSR WIGGLE
    JSR BURST_BYT
    STA COUNT
BURST_EOI:
    JSR WIGGLE
    JSR BURST_BLK
    BCS BURST_ERRM
    LDA #$40
    JSR UDST
;; Ends a burst load: clock released, interrupts on, the command channel taken out of the tables.
;; Out: carry = clear
BURST_END:
    JSR CLKHI
    CLI
    LDA LA
    SEC
    JSR CLOSE
    CLC
    RTS
;; Ends a failed burst load with a timeout (status 2), abandoning LOAD: returns to LOAD's caller.
;; Out: carry = set, A = $29
BURST_ERR:
    LDA #$02
    JSR UDST
    JSR BURST_END
    PLA
    PLA
    LDA #$29
    SEC
    RTS
BURST_BRK:
    JSR BURST_END
    LDA #$00
    STA SA
    PLA
    PLA
    JMP BREAK
BURST_ERRM:
    JSR BURST_END
    PLA
    PLA
    JMP ERROR16
;; Waits for a byte at CIA 1's serial port.
;; Out: A = the byte
BURST_BYT:
    LDA #$08
BURST_BYT_WAIT:
    BIT D1ICR
    BEQ BURST_BYT_WAIT
    LDA D1SDR
    RTS
;; Reads COUNT bytes of a burst block from CIA 1's serial port, toggling the clock after each, and stores (or
;; verifies) them at EAL/EAH in bank BA.
;; Out: carry = set when it ran out of memory
BURST_BLK:
    LDA #$08
BURST_BLK_WAIT:
    BIT D1ICR
    BEQ BURST_BLK_WAIT
    LDY D1SDR
    LDA D2PRA
    EOR #$10
    STA D2PRA
    TYA
    LDY VERCK
    BEQ BURST_BLK_STORE
    STA OCHAR
    LDY #$00
    JSR EALLY
    CMP OCHAR
    BEQ BURST_BLK_ADVANCE
    LDA #$10
    JSR UDST
    BNE BURST_BLK_ADVANCE
BURST_BLK_STORE:
    JSR EALSY
BURST_BLK_ADVANCE:
    INC EAL
    BNE BURST_BLK_COUNT
    INC EAH
    LDA EAH
    CMP #$FF
    BEQ BURST_BLK_DONE
BURST_BLK_COUNT:
    DEC COUNT
    BNE BURST_BLK
    CLC
BURST_BLK_DONE:
    RTS
;; Toggles the serial bus's clock line (the burst handshake).
WIGGLE:
    LDA D2PRA
    EOR #$10
    STA D2PRA
    RTS
;; The burst load command, "U0" and $1F (fast load), stored backwards for BURST's count down.
BURST_CMD:
    .byte $1F,"0U"
;; Shows SEARCHING, and FOR and the name when there is one, if messages are on.
LUKING:
    LDA MSGFLG
    BPL LURTS
    LDY #$0C
    JSR MSG
    LDA FNLEN
    BEQ LURTS
    LDY #$17
    JSR MSG
;; Prints the file name.
OUTFN:
    LDY FNLEN
    BEQ LURTS
    LDY #$00
OUTFN_NEXT:
    JSR FNADRY
    JSR BSOUT
    INY
    CPY FNLEN
    BNE OUTFN_NEXT
;; Returns.
LURTS:
    RTS
;; Shows LOADING, or VERIFYING, if messages are on.
LODING:
    LDY #$49
    LDA VERCK
    BEQ LODING_PRINT
    LDY #$59
LODING_PRINT:
    JMP SPMSG
;; SAVE: saves from the address in the zero page pointer at A to the end address X/Y, through ISAVE.
;; In: A = the pointer's zero page address, X/Y = the end address (one past the last byte)
SAVESP:
    STX EAL
    STY EAH
    TAX
    LDA D6510,X
    STA STAL
    LDA R6510,X
    STA STAH
;; SAVE through ISAVE.
SAVE:
    JMP (ISAVE)
;; SAVE through ISAVE: saves STAL/STAH to EAL/EAH, from bank BA, to tape or a serial device.
;; Out: carry = set on an error, A = the error number
NSAVE:
    LDA FA
    CMP #$01
    BEQ SVTAPE
    CMP #$04
    BCS SVDISK
;; Illegal device (error 9).
ERR9S:
    JMP ERROR9
;; Missing file name (error 8).
ERR8S:
    JMP ERROR8
;; File not found (error 4).
ERR4S:
    JMP ERROR4
;; Saves to a serial device: opens the file with secondary address 1, sends the start address and the bytes.
SVDISK:
    LDY FNLEN
    BEQ ERR8S
    LDA #$61
    STA SA
    JSR OPENI
    JSR SAVING
    LDA FA
    JSR LISTN
    LDA SA
    JSR SECND
    LDY #$00
    JSR RD300
    JSR CIOUT
    LDA SAH
    JSR CIOUT
SVDISK_NEXT_BYTE:
    JSR CMPSTE
    BCS SVDISK_DONE
    JSR SALLY
    JSR CIOUT
    JSR STOP
    BEQ BREAK
SVDISK_ADVANCE:
    JSR INCSAL
    BNE SVDISK_NEXT_BYTE
SVDISK_DONE:
    JSR UNLSN
;; Closes a serial file: LISTEN, the secondary address as a close command ($E0), UNLISTEN.
;; Out: carry = clear
CLSEI:
    BIT SA
    BMI CLSRTS
    LDA FA
    JSR LISTN
    LDA SA
    AND #$EF
    ORA #$E0
    JSR SECND
;; Sends UNLISTEN.
;; Out: carry = clear
CUNLSN:
    JSR UNLSN
;; Returns with carry clear.
CLSRTS:
    CLC
    RTS
;; Ends a serial load or save stopped by STOP: closes the file.
;; Out: carry = set, A = 0
BREAK:
    JSR CLSEI
    LDA #$00
    SEC
    RTS
;; Shows SAVING and the name, if messages are on.
SAVING:
    LDA MSGFLG
    BPL SVRTS
    LDY #$51
    JSR MSG
    JMP OUTFN
;; Saves to tape: a header (program type PLF for odd secondary addresses, BLF otherwise), the data, and for secondary
;; addresses 2 and 3 an end-of-tape mark.
SVTAPE:
    JSR TAPADR
    BCC ERR9S
    JSR CSTE2
    BCS SVRTS
    JSR SAVING
    LDX #PLF
    LDA SA
    AND #$01
    BNE SVTAPE_WRITE
    LDX #BLF
SVTAPE_WRITE:
    TXA
    JSR TAPEH
    BCS SVRTS
    JSR TWRT
    BCS SVRTS
    LDA SA
    AND #$02
    BEQ SVTAPE_DONE
    LDA #EOT
    JSR TAPEH
    .byte $24
SVTAPE_DONE:
    CLC
;; Returns.
SVRTS:
    RTS
;; Advances the jiffy clock TIME (wrapping at 24 hours) and counts TIMER down; on PAL, every fifth call counts twice
;; (6 ticks for 5 calls), to keep 60 a second. Then UD60.
UDTIM:
    INC TIME+2
    BNE UDTIM_CHECK_DAY
    INC TIME+1
    BNE UDTIM_CHECK_DAY
    INC TIME
UDTIM_CHECK_DAY:
    SEC
    LDA TIME+2
    SBC #$01
    LDA TIME+1
    SBC #$1A
    LDA TIME
    SBC #$4F
    BCC UDTIM_TIMER
    LDX #$00
    STX TIME
    STX TIME+1
    STX TIME+2
UDTIM_TIMER:
    LDA TIMER
    BNE UDTIM_TIMER_LOW
    LDA TIMER+1
    BNE UDTIM_TIMER_MIDDLE
    DEC TIMER+2
UDTIM_TIMER_MIDDLE:
    DEC TIMER+1
UDTIM_TIMER_LOW:
    DEC TIMER
    BIT PALNTS
    BPL UD60
    DEC PALCNT
    BPL UD60
    LDA #$05
    STA PALCNT
    BNE UDTIM
;; Scans the keyboard's last row for STOP into STKEY (with no other key of that row down).
;; Out: A = the row
UD60:
    LDA D1PRB
    CMP D1PRB
    BNE UD60
    TAX
    BMI UD60_STORE
    LDX #$BD
    STX D1PRA
UD60_SETTLE:
    LDX D1PRB
    CPX D1PRB
    BNE UD60_SETTLE
    STA D1PRA
    INX
    BNE UD60_DONE
UD60_STORE:
    STA STKEY
UD60_DONE:
    RTS
;; Reads the jiffy clock.
;; Out: A/X/Y = TIME (low, middle, high)
RDTIM:
    SEI
    LDA TIME+2
    LDX TIME+1
    LDY TIME
;; Sets the jiffy clock.
;; In: A/X/Y = the time (low, middle, high)
SETTIM:
    SEI
    STA TIME+2
    STX TIME+1
    STY TIME
    CLI
    RTS
;; STOP through ISTOP: tests STKEY; when STOP is down, restores the default channels and empties the keyboard buffer.
;; Out: zero = set when STOP is down
NSTOP:
    LDA STKEY
    CMP #$7F
    BNE NSTOP_DONE
    PHP
    JSR CLRCH
    STA NDX
    PLP
NSTOP_DONE:
    RTS
;; Kernal error 1, too many files. The errors from ERROR1 to ERROR16 restore the default channels, show I/O ERROR #
;; and the number ORed with $30 (its digit, but 0 for 16) when messages are on, and return it with carry set.
ERROR1:
    LDA #$01
    .byte $2C
;; Kernal error 2, file already open.
ERROR2:
    LDA #$02
    .byte $2C
;; Kernal error 3, file not open.
ERROR3:
    LDA #$03
    .byte $2C
;; Kernal error 4, file not found.
ERROR4:
    LDA #$04
    .byte $2C
;; Kernal error 5, device not present.
ERROR5:
    LDA #$05
    .byte $2C
;; Kernal error 6, not an input file.
ERROR6:
    LDA #$06
    .byte $2C
;; Kernal error 7, not an output file.
ERROR7:
    LDA #$07
    .byte $2C
;; Kernal error 8, missing file name.
ERROR8:
    LDA #$08
    .byte $2C
;; Kernal error 9, illegal device number.
ERROR9:
    LDA #$09
    .byte $2C
;; Kernal error 16, out of memory.
ERROR16:
    LDA #$10
    PHA
    JSR CLRCH
    LDY #$00
    BIT MSGFLG
    BVC ERROR16_CODE
    JSR MSG
    PLA
    PHA
    ORA #$30
    JSR BSOUT
ERROR16_CODE:
    PLA
    SEC
    RTS
;; The kernal's messages, each ended by a character with bit 7 set.
MSGTBL:
MS1:
    .byte $0D,"I/O ERROR ",'#'+$80
MS5:
    .byte $0D,"SEARCHING",' '+$80
MS6:
    .byte "FOR",' '+$80
MS7:
    .byte $0D,"PRESS PLAY ON TAP",'E'+$80
MS8:
    .byte "PRESS RECORD & PLAY ON TAP",'E'+$80
MS10:
    .byte $0D,"LOADIN",'G'+$80
MS11:
    .byte $0D,"SAVING",' '+$80
MS21:
    .byte $0D,"VERIFYIN",'G'+$80
MS17:
    .byte $0D,"FOUND",' '+$80
MS18:
    .byte $0D,"OK",$8D
;; Shows a kernal message if messages are on (MSGFLG bit 7).
;; In: Y = its offset in MSGTBL
;; Out: carry = clear
SPMSG:
    BIT MSGFLG
    BPL MSGRTS
;; Shows a kernal message.
;; In: Y = its offset in MSGTBL
;; Out: carry = clear
MSG:
    LDA MSGTBL,Y
    PHP
    AND #$7F
    JSR BSOUT
    INY
    PLP
    BPL MSG
;; Returns with carry clear.
MSGRTS:
    CLC
    RTS
;; Sets the file name.
;; In: A = its length, X/Y = its address
SETNAM:
    STA FNLEN
    STX FNADR
    STY FNADR+1
    RTS
;; Sets the logical file, the device and the secondary address.
;; In: A = the logical file, X = the device, Y = the secondary address
SETLFS:
    STA LA
    STX FA
    STY SA
    RTS
;; Sets the banks for LOAD and SAVE (BA) and the file name (FNBANK).
;; In: A = the data's bank, X = the name's
SETBNK:
    STA BA
    STX FNBANK
    RTS
;; Reads the status: RS-232's (RSSTAT, which is then cleared) when FA is 2, otherwise STATUS.
;; Out: A = the status
READSS:
    LDA FA
    CMP #$02
    BNE READST
    LDA RSSTAT
    PHA
    LDA #$00
    STA RSSTAT
    PLA
    RTS
;; Reads STATUS.
;; Out: A = STATUS
READST:
    LDA STATUS
;; ORs bits into STATUS.
;; In: A = the bits
;; Out: A = the new STATUS
UDST:
    ORA STATUS
    STA STATUS
    RTS
;; Sets which messages the kernal shows: bit 7 the control messages (SEARCHING, LOADING...), bit 6 the error messages.
;; In: A = the flags
SETMSG:
    STA MSGFLG
    RTS
;; Sets TIMOUT (unused: from the IEEE-488 kernals).
;; In: A = the value
SETTMO:
    STA TIMOUT
    RTS
;; Reads (carry set) or sets (carry clear) the top of memory, MEMSIZ.
;; In: carry = set to read, X/Y = the top to set
;; Out: X/Y = the top
MEMTOP:
    BCC SETTOP
;; Reads the top of memory.
;; Out: X/Y = MEMSIZ
GETTOP:
    LDX MEMSIZ
    LDY MEMSIZ+1
;; Sets the top of memory.
;; In: X/Y = the top
SETTOP:
    STX MEMSIZ
    STY MEMSIZ+1
    RTS
;; Reads (carry set) or sets (carry clear) the bottom of memory, MEMSTR.
;; In: carry = set to read, X/Y = the bottom to set
;; Out: X/Y = the bottom
MEMBOT:
    BCC SETBOT
;; Reads the bottom of memory.
;; Out: X/Y = MEMSTR
GETBOT:
    LDX MEMSTR
    LDY MEMSTR+1
;; Sets the bottom of memory.
;; In: X/Y = the bottom
SETBOT:
    STX MEMSTR
    STY MEMSTR+1
    RTS
;; Returns the I/O block's address.
;; Out: X/Y = $D000
IOBASE:
    LDX #$00
    LDY #$D0
    RTS
;; Looks up the file with secondary address Y.
;; In: Y = the secondary address
;; Out: carry = clear when found, with A = its logical file, X = its device and Y = its secondary address
LKUPSA:
    TYA
    LDX LDTND
LKUPSA_NEXT:
    DEX
    BMI LKUPNG
    CMP SAT,X
    BNE LKUPSA_NEXT
;; Ends LKUPSA and LKUPLA with the file's entry.
LKUPOK:
    JSR GETLFS
    TAX
    LDA LA
    LDY SA
    CLC
    RTS
;; Ends LKUPSA and LKUPLA with carry set (not found).
LKUPNG:
    SEC
    RTS
;; Looks up logical file A.
;; In: A = the logical file
;; Out: carry = clear when found, with A = the logical file, X = its device and Y = its secondary address
LKUPLA:
    TAX
    JSR LOOKUP
    BEQ LKUPOK
    BNE LKUPNG
;; Starts an external RAM expansion's DMA (DO_DMA) with bank X's configuration, I/O visible. -05's jump table entry
;; goes to the editor ROM's patch at $CF80 instead.
;; In: X = the bank, Y = the DMA command
DMA_CALL:
    LDA CONFIG,X
    AND #$FE
    TAX
    JMP DO_DMA
;; Reads a byte of the file name from bank FNBANK.
;; In: Y = the index
;; Out: A = the byte
;; Keeps: X, Y
FNADRY:
    STX FNADRX
    LDX FNBANK
    LDA #FNADR
    JSR INDFET
    LDX FNADRX
    RTS
;; Stores A at (SAL),Y in bank BA.
;; In: A = the byte, Y = the index
SALSY:
    LDX #SAL
    .byte $2C
;; Stores A at (EAL),Y in bank BA.
;; In: A = the byte, Y = the index
EALSY:
    LDX #EAL
    STX STAVEC
    LDX BA
    JMP INDSTA
;; Reads (EAL),Y from bank BA.
;; In: Y = the index
;; Out: A = the byte
EALLY:
    LDA #EAL
    .byte $2C
;; Reads (SAL),Y from bank BA.
;; In: Y = the index
;; Out: A = the byte
SALLY:
    LDA #SAL
    LDX BA
;; Reads a byte from any bank (through FETCH).
;; In: A = the zero page pointer's address, X = the bank (0-15), Y = the index
;; Out: A = the byte
INDFET:
    STA FETVEC
    LDA CONFIG,X
    TAX
    JMP FETCH
;; Stores a byte in any bank (through STASH), at the pointer whose address is in STAVEC.
;; In: A = the byte, X = the bank (0-15), Y = the index
INDSTA:
    PHA
    LDA CONFIG,X
    TAX
    PLA
    JMP STASH
;; Compares a byte in any bank (through CMPARE), at the pointer whose address is in CMPVEC.
;; In: A = the byte, X = the bank (0-15), Y = the index
;; Out: carry, zero, negative = as for CMP
INDCMP:
    PHA
    LDA CONFIG,X
    TAX
    PLA
    JMP CMPARE
;; Converts a bank number into an MMU configuration.
;; In: X = the bank (0-15)
;; Out: A = the configuration
GETCFG:
    LDA CONFIG,X
    RTS
;; The MMU configurations of banks 0 to 15: RAM 0-3 alone (0-3), the internal function ROM with RAM 0-3 and I/O (4-7),
;; the external ROM with RAM 0-3 and I/O (8-11), the kernal with the internal or external low ROM (12, 13), the kernal
;; and BASIC with the character ROM (14) or I/O (15, the system bank).
CONFIG:
    .byte $3F
    .byte $7F
    .byte $BF
    .byte $FF
    .byte $16
    .byte $56
    .byte $96
    .byte $D6
    .byte $2A
    .byte $6A
    .byte $AA
    .byte $EA
    .byte $06
    .byte $0A
    .byte $01
    .byte $00
;; The RAM code FETCH to JMPFAR, as stored in the ROM; INSTALL copies it to $02A2.
DL_BEG:
.logicalorg $02A2
;; Runs at $02A2: reads a byte from any configuration, through the pointer whose zero page address is in FETVEC.
;; In: X = the MMU configuration, Y = the index
;; Out: A = the byte
FETCH:
    LDA MMUCR
    STX MMUCR
    TAX
    LDA ($FF),Y
    STX MMUCR
    RTS
;; Runs at $02AF: stores a byte in any configuration, through the pointer whose zero page address is in STAVEC (a
;; write to ROM goes to the RAM under it).
;; In: A = the byte, X = the MMU configuration, Y = the index
;; Keeps: A, Y
STASH:
    PHA
    LDA MMUCR
    STX MMUCR
    TAX
    PLA
    STA ($FF),Y
    STX MMUCR
    RTS
;; Runs at $02BE: compares a byte in any configuration, through the pointer whose zero page address is in CMPVEC.
;; In: A = the byte, X = the MMU configuration, Y = the index
;; Out: carry, zero, negative = as for CMP
CMPARE:
    PHA
    LDA MMUCR
    STX MMUCR
    TAX
    PLA
    CMP ($FF),Y
    STX MMUCR
    RTS
;; Runs at $02CD: calls a routine in any bank (JMPFAR), then saves the A, X, Y and flags it returns in A_REG, X_REG,
;; Y_REG and S_REG, and the stack pointer in STKPTR, and restores the system bank.
;; In: BANK, PC_HI/PC_LO, S_REG, A_REG, X_REG, Y_REG = the bank, address, flags and registers to call with
JSRFAR:
    JSR JMPFAR
    STA A_REG
    STX X_REG
    STY Y_REG
    PHP
    PLA
    STA S_REG
    TSX
    STX STKPTR
    LDA #SYSBNK
    STA MMUCR
    RTS
;; Runs at $02E3: jumps to PC_HI/PC_LO in bank BANK with the flags in S_REG and the registers in A_REG, X_REG and
;; Y_REG.
JMPFAR:
    LDX #$00
JMPFAR_PUSH:
    LDA PC_HI,X
    PHA
    INX
    CPX #$03
    BCC JMPFAR_PUSH
    LDX BANK
    JSR GET_CFG
    STA MMUCR
    LDA A_REG
    LDX X_REG
    LDY Y_REG
    RTI
.logicalorg
;; DO_DMA as stored in the ROM; INSTALL copies it to $03F0.
DL_END:
.logicalorg $03F0
;; Runs at $03F0: arms the DMA controller with the command in Y and switches to configuration A, which starts it; then
;; restores the configuration.
;; In: A = the configuration, Y = the command
DO_DMA:
    LDX MMUCR
    STY DMA_CMD
    STA MMUCR
    STX MMUCR
    RTS
.logicalorg
;; The end of DO_DMA in the ROM.
DL_DMA:
;; Calls the cold start of each function ROM POLL_128 logged in PAT, then BOOT.
PHOENIX:
    SEI
    LDX #$03
    STX CURBNK
PHOENIX_NEXT:
    LDX CURBNK
PHOENIX_CALL:
    LDA PAT,X
    BEQ PHOENIX_STEP
    LDY #$00
    LDA FKADDR,X
    STA PC_HI
    STY PC_LO
    LDA FKBANK,X
    STA BANK
    JSR JSRFAR
PHOENIX_STEP:
    DEC CURBNK
    BPL PHOENIX_NEXT
    CLI
;; Boots from drive 0 of device 8 (BOOT_CALL).
BOOT:
    LDX #$08
    LDA #$30
;; Boots a disk: reads track 1 sector 0, and if it starts with the CBM key, shows BOOTING and the disk's name, loads
;; the blocks it lists into its bank and address, loads the file it names, if any, and calls the code after the name
;; in the tape buffer, in bank 15 (RAM 0 with the system ROMs). Returns if the disk isn't a boot disk or on an error.
;; In: A = the drive's number as a digit, X = the device
BOOT_CALL:
    STA DRIVE
    STX FA
    TXA
    JSR CLOSE_ALL
    LDX #$00
    STX PTR2
    STX SECTOR
    INX
    STX TRACK
BOOT_DELAY:
    INY
    BNE BOOT_DELAY
    INX
    BNE BOOT_DELAY
    LDX #$0C
BOOT_READ_COMMAND:
    LDA BLOCK_DATA,X
    STA BAD,X
    DEX
    BPL BOOT_READ_COMMAND
    LDA DRIVE
    STA BAD+6
    LDA #RAM0
    LDX #ROMRAM0
    JSR SETBNK
    LDA #$01
    LDX #<DISK_INIT
    LDY #>DISK_INIT
    JSR SETNAM
    LDA #$00
    LDY #$0F
    LDX FA
    JSR SETLFS
    JSR OPEN
    BCS BOOT_ERROR
    LDA #$01
    LDX #<DISK_BUFR
    LDY #>DISK_BUFR
    JSR SETNAM
    LDA #$0D
    TAY
    LDX FA
    JSR SETLFS
    JSR OPEN
    BCC BOOT_READ_SECTOR
BOOT_ERROR:
    JMP BOOT_CLOSE
BOOT_READ_SECTOR:
    LDA #<TBUFFR
    LDY #>TBUFFR
    STA SAL
    STY SAL+1
    JSR BLOCK_READ
    LDX #$00
BOOT_CHECK_KEY:
    LDA TBUFFR,X
    CMP CBMKEY,X
    BNE BOOT_ERROR
    INX
    CPX #$03
    BCC BOOT_CHECK_KEY
    JSR PRIMM
    .byte $0D,"BOOTING ",$00
BOOT_SET_LOAD:
    LDA TBUFFR,X
    STA SAL-3,X
    INX
    CPX #$07
    BCC BOOT_SET_LOAD
BOOT_PRINT_NAME:
    LDA TBUFFR,X
    BEQ BOOT_NAME_DONE
    JSR BSOUT
    INX
    BNE BOOT_PRINT_NAME
BOOT_NAME_DONE:
    STX PTR1
    JSR PRIMM
    .byte "...",$0D,$00
    LDA SAL+2
    STA BA
BOOT_LOAD_BLOCKS:
    LDA SAL+3
    BEQ BOOT_BLOCKS_DONE
    DEC SAL+3
    JSR BLOCK_NEXT
    INC SAL+1
    BNE BOOT_LOAD_BLOCKS
BOOT_BLOCKS_DONE:
    JSR BOOT_CLOSE
    LDX PTR1
    .byte $2C
BOOT_FIND_NAME_END:
    INC PTR2
    INX
    LDA TBUFFR,X
    BNE BOOT_FIND_NAME_END
    INX
    STX PC_LO
    LDX PTR1
    LDA #$3A
    STA TBUFFR,X
    DEX
    LDA DRIVE
    STA TBUFFR,X
    STX PTR1
    LDX PTR2
    BEQ BOOT_RUN
    INX
    INX
    TXA
    LDX PTR1
    LDY #>TBUFFR
    JSR SETNAM
    LDA #RAM0
    TAX
    JSR SETBNK
    LDA #$00
    JSR LOAD
BOOT_RUN:
    LDA #>TBUFFR
    STA PC_HI
    LDA #ROMRAM0
    STA BANK
    JSR JSRFAR
    CLC
    RTS
;; Ends BOOT_CALL: closes the data channel, sends UI (reset) on the command channel and takes it out of the tables.
;; Keeps: A, carry
BOOT_CLOSE:
    PHP
    PHA
    JSR CLRCH
    LDA #$0D
    CLC
    JSR CLOSE
    LDX #$00
    JSR CKOUT
    BCS BOOT_CLOSE_CHANNELS
    LDA #$55
    JSR BSOUT
    LDA #$49
    JSR BSOUT
BOOT_CLOSE_CHANNELS:
    JSR CLRCH
    LDA #$00
    SEC
    JSR CLOSE
    PLA
    PLP
    RTS
;; Moves to the next sector (21 a track, as the 1541's tracks 1 to 17) and reads it (BLOCK_READ).
BLOCK_NEXT:
    LDX SECTOR
    INX
    CPX #$15
    BCC BLOCK_NEXT_SECTOR
    LDX #$00
    INC TRACK
BLOCK_NEXT_SECTOR:
    STX SECTOR
    TXA
    JSR DEC_ASC
    STA BAD
    STX BAD+1
    LDA TRACK
    JSR DEC_ASC
    STA BAD+3
    STX BAD+4
;; Reads a sector with U1 into SAL/SAH in bank BA.
BLOCK_READ:
    LDX #$00
    JSR CKOUT
    LDX #$0C
BLOCK_READ_COMMAND:
    LDA BAD,X
    JSR BSOUT
    DEX
    BPL BLOCK_READ_COMMAND
    JSR CLRCH
    LDX #$0D
    JSR CHKIN
    LDY #$00
BLOCK_READ_BYTE:
    JSR BASIN
    JSR SALSY
    INY
    BNE BLOCK_READ_BYTE
    JMP CLRCH
;; Converts a number below 100 into two ASCII decimal digits.
;; In: A = the number
;; Out: X = the tens digit, A = the ones digit
DEC_ASC:
    LDX #$30
    SEC
DEC_ASC_TENS:
    SBC #$0A
    BCC DEC_ASC_ONES
    INX
    BCS DEC_ASC_TENS
DEC_ASC_ONES:
    ADC #$3A
    RTS
;; The U1 command BLOCK_READ sends, stored backwards: "U1:13 0 tt ss", with the drive, track and sector filled in.
BLOCK_DATA:
    .byte "00 10 0 31:1U"
;; The command BOOT_CALL opens the command channel with: I (initialise).
DISK_INIT:
    .byte "I"
DISK_BUFR:
    .byte "#"
;; Prints the text after the JSR that called it, up to a 0 byte, and returns after the 0 byte. The text must be in the
;; system bank.
;; Keeps: A, X, Y
PRIMM:
    PHA
    TXA
    PHA
    TYA
    PHA
    LDY #$00
PRIMM_NEXT:
    TSX
    INC $0104,X
    BNE PRIMM_CHAR
    INC $0105,X
PRIMM_CHAR:
    LDA $0104,X
    STA IMPARM
    LDA $0105,X
    STA IMPARM+1
    LDA (IMPARM),Y
    BEQ PRIMM_DONE
    JSR BSOUT
    BCC PRIMM_NEXT
PRIMM_DONE:
    PLA
    TAY
    PLA
    TAX
    PLA
    RTS
;; The NMI through INMI: RS-232's NMIs (NMI232); RESTORE with STOP down restores the vectors, the I/O and the screens
;; and goes through SYSTEM_VECTOR.
NNMI:
    CLD
    LDA #$7F
    STA D2ICR
    LDY D2ICR
    BMI NNMI_RS232
    JSR UD60
    JSR STOP
    BNE NNMI_RS232
    JSR RESTOR
    JSR IOINIT
    JSR CINT
    JMP (SYSTEM_VECTOR)
NNMI_RS232:
    JSR NMI232
    JMP PREND
;; The IRQ through IIRQ: the editor's EDIRQ, then, unless the IRQ was only for the split screen, the jiffy clock and
;; STOP (UDTIM), the cassette keys and BASIC's IRQ (BASIRQ); ends through PREND.
NIRQ:
    CLD
    JSR EDIRQ
    BCC NIRQ_DONE
    JSR UDTIM
    JSR TAPEIRQ
    LDA D1ICR
    LDA INIT_STATUS
    LSR
    BCC NIRQ_DONE
    JSR BASIRQ
NIRQ_DONE:
    JMP PREND
;; The keyboard decode tables, 89 bytes each, one byte per key in the scan's order (the K line times 8 plus the row,
;; the extra keys K0-K2 after the 64's), then $FF: no modifier (and ALT), SHIFT, Commodore, CONTROL and CAPS LOCK. $FF
;; is no key.
;; Also: MODE1 (E128)
NORMAL_KEYS:
    .byte $14,$0D,$1D,$88,$85,$86,$87,$11
    .byte $33,$57,$41,$34,$5A,$53,$45,$01
    .byte $35,$52,$44,$36,$43,$46,$54,$58
    .byte $37,$59,$47,$38,$42,$48,$55,$56
    .byte $39,$49,$4A,$30,$4D,$4B,$4F,$4E
    .byte $2B,$50,$4C,$2D,$2E,$3A,$40,$2C
    .byte $5C,$2A,$3B,$13,$01,$3D,$5E,$2F
    .byte $31,$5F,$04,$32,$20,$02,$51,$03
    .byte $84,$38,$35,$09,$32,$34,$37,$31
    .byte $1B,$2B,$2D,$0A,$0D,$36,$39,$33
    .byte $08,$30,$2E,$91,$11,$9D,$1D,$FF
    .byte $FF
;; The SHIFT decode table.
;; Also: MODE2 (E128)
SHIFT_KEYS:
    .byte $94,$8D,$9D,$8C,$89,$8A,$8B,$91
    .byte $23,$D7,$C1,$24,$DA,$D3,$C5,$01
    .byte $25,$D2,$C4,$26,$C3,$C6,$D4,$D8
    .byte $27,$D9,$C7,$28,$C2,$C8,$D5,$D6
    .byte $29,$C9,$CA,$30,$CD,$CB,$CF,$CE
    .byte $DB,$D0,$CC,$DD,$3E,$5B,$BA,$3C
    .byte $A9,$C0,$5D,$93,$01,$3D,$DE,$3F
    .byte $21,$5F,$04,$22,$A0,$02,$D1,$83
    .byte $84,$38,$35,$18,$32,$34,$37,$31
    .byte $1B,$2B,$2D,$0A,$8D,$36,$39,$33
    .byte $08,$30,$2E,$91,$11,$9D,$1D,$FF
    .byte $FF
;; The Commodore key decode table.
;; Also: MODE3 (E128)
COMMODORE_KEYS:
    .byte $94,$8D,$9D,$8C,$89,$8A,$8B,$91
    .byte $96,$B3,$B0,$97,$AD,$AE,$B1,$01
    .byte $98,$B2,$AC,$99,$BC,$BB,$A3,$BD
    .byte $9A,$B7,$A5,$9B,$BF,$B4,$B8,$BE
    .byte $29,$A2,$B5,$30,$A7,$A1,$B9,$AA
    .byte $A6,$AF,$B6,$DC,$3E,$5B,$A4,$3C
    .byte $A8,$DF,$5D,$93,$01,$3D,$DE,$3F
    .byte $81,$5F,$04,$95,$A0,$02,$AB,$03
    .byte $84,$38,$35,$18,$32,$34,$37,$31
    .byte $1B,$2B,$2D,$0A,$8D,$36,$39,$33
    .byte $08,$30,$2E,$91,$11,$9D,$1D,$FF
    .byte $FF
;; The CONTROL decode table.
;; Also: MODE4 (E128)
CONTROL_KEYS:
    .byte $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
    .byte $1C,$17,$01,$9F,$1A,$13,$05,$FF
    .byte $9C,$12,$04,$1E,$03,$06,$14,$18
    .byte $1F,$19,$07,$9E,$02,$08,$15,$16
    .byte $12,$09,$0A,$92,$0D,$0B,$0F,$0E
    .byte $FF,$10,$0C,$FF,$FF,$1B,$00,$FF
    .byte $1C,$FF,$1D,$FF,$FF,$1F,$1E,$FF
    .byte $90,$06,$FF,$05,$FF,$FF,$11,$FF
    .byte $84,$38,$35,$18,$32,$34,$37,$31
    .byte $1B,$2B,$2D,$0A,$8D,$36,$39,$33
    .byte $08,$30,$2E,$91,$11,$9D,$1D,$FF
    .byte $FF
;; The CAPS LOCK decode table (letters shifted, the rest as without modifiers). -03 has Q's unshifted, $51; -05 shifts
;; it, $D1.
;; Also: MODE5 (E128)
CAPS_KEYS:
    .byte $14,$0D,$1D,$88,$85,$86,$87,$11
    .byte $33,$D7,$C1,$34,$DA,$D3,$C5,$01
    .byte $35,$D2,$C4,$36,$C3,$C6,$D4,$D8
    .byte $37,$D9,$C7,$38,$C2,$C8,$D5,$D6
    .byte $39,$C9,$CA,$30,$CD,$CB,$CF,$CE
    .byte $2B,$D0,$CC,$2D,$2E,$3A,$40,$2C
    .byte $5C,$2A,$3B,$13,$01,$3D,$5E,$2F
.if REVISION = 3
    .byte $31,$5F,$04,$32,$20,$02,$51,$03
.else
    .byte $31,$5F,$04,$32,$20,$02,$D1,$03
.endif
    .byte $84,$38,$35,$09,$32,$34,$37,$31
    .byte $1B,$2B,$2D,$0A,$0D,$36,$39,$33
    .byte $08,$30,$2E,$91,$11,$9D,$1D,$FF
    .byte $FF
    .res $FC40-*,$FF
.if REVISION = 5
;; -05's fix for BASIN from the screen: sets bits 0 and 1 of CRSW keeping the others (-03 stored 3, losing the
;; editor's end-of-line flag), and sets LINTMP to the cursor's row.
;; In: A = 3
;; Out: carry = set
BASIN_PATCH:
    ORA CRSW
    STA CRSW
    LDA TBLX
    STA LINTMP
    RTS
;; -05's fix for slow loads: copies the load address to SAL/SAH, where BASIC's BOOT finds the address to call, then
;; LODING.
LOAD_PATCH:
    LDA EAL
    LDY EAH
    STA SAL
    STY SAH
    JMP LODING
;; -05's addition to IOINIT: clears SPEED and RS-232's command register and user baud rate, and sets its control
;; register to 8 bits, 1 stop bit, 300 baud.
;; In: A = 0
IOINIT_PAT:
    STA SPEED
    STA M51CDR
    STA M51AJB
    STA M51AJB+1
    LDX #$06
    STX M51CTR
    RTS
;; -05's PAL set-up for the VDC: R0 (the horizontal total) $7F, then VDCPAL through VDC_INIT.
;; In: X = VDCPAL's offset in VDCTBL
VDC_PATCH:
    LDY #$00
    LDA #$7F
    STY VDCADR
    STA VDCDAT
    JMP VDC_INIT
.endif
    .res $FF05-*,$FF
;; The NMI's entry, copied to $FF05 of every RAM bank by INSTALL: saves the registers and configuration, switches to
;; the system bank and goes through INMI.
;; Also: JNMI (M128)
NMI:
    SEI
    PHA
    TXA
    PHA
    TYA
    PHA
    LDA MMUCR
    PHA
    LDA #SYSBNK
    STA MMUCR
    JMP (INMI)
; The IRQ's and BRK's entry, copied to every RAM bank: saves the registers and configuration, switches to the system
; bank and goes through IBRK for a BRK, IIRQ for an IRQ. M128 calls it JIRQ.
IRQ:
    PHA
    TXA
    PHA
    TYA
    PHA
    LDA MMUCR
    PHA
    LDA #SYSBNK
    STA MMUCR
    TSX
    LDA $0105,X
    AND #$10
    BEQ IRQ_VECTORED
    JMP (IBRK)
IRQ_VECTORED:
    JMP (IIRQ)
;; Ends an interrupt: restores the configuration and registers saved by NMI or IRQ, and returns from it.
;; Also: CRTI (M128)
PREND:
    PLA
    STA MMUCR
    PLA
    TAY
    PLA
    TAX
    PLA
    RTI
;; The reset's entry, copied to every RAM bank: switches to the system bank and goes to START.
;; Also: JRESET (M128)
RESET:
    LDA #SYSBNK
    STA MMUCR
    JMP START
    .res $FF47-*,$FF
;; The jump table's entry for SPIN_SPOUT.
JSPIN_SPOUT:
    JMP SPIN_SPOUT
;; The jump table's entry for CLOSE_ALL.
JCLOSE_ALL:
    JMP CLOSE_ALL
;; The jump table's entry for C64MODE.
JC64MODE:
    JMP C64MODE
;; The jump table's entry for DMA_CALL (-03) or the editor ROM's patch of it (-05).
JDMA_CALL:
.if REVISION = 3
    JMP DMA_CALL
.else
    JMP DMA_PATCH
.endif
;; The jump table's entry for BOOT_CALL.
JBOOT_CALL:
    JMP BOOT_CALL
;; The jump table's entry for PHOENIX.
JPHOENIX:
    JMP PHOENIX
;; The jump table's entry for LKUPLA.
JLKUPLA:
    JMP LKUPLA
;; The jump table's entry for LKUPSA.
JLKUPSA:
    JMP LKUPSA
;; The jump table's entry for SWAPPER.
JSWAPPER:
    JMP SWAPPER
;; The jump table's entry for DLCHR.
JDLCHR:
    JMP DLCHR
;; The jump table's entry for PFKEY.
JPFKEY:
    JMP PFKEY
;; The jump table's entry for SETBNK.
JSETBNK:
    JMP SETBNK
;; The jump table's entry for GETCFG.
;; Also: JGETCFG (M128)
GET_CFG:
    JMP GETCFG
;; The jump table's entry for JSRFAR.
JJSRFAR:
    JMP JSRFAR
;; The jump table's entry for JMPFAR.
JJMPFAR:
    JMP JMPFAR
;; The jump table's entry for INDFET.
JINDFET:
    JMP INDFET
;; The jump table's entry for INDSTA.
JINDSTA:
    JMP INDSTA
;; The jump table's entry for INDCMP.
JINDCMP:
    JMP INDCMP
;; The jump table's entry for PRIMM.
JPRIMM:
    JMP PRIMM
; The kernal's release: 0 in -03, 1 in -05.
VERSION:
.if REVISION = 3
    .byte $00
.else
    .byte $01
.endif
;; The jump table's entry for CINT.
JCINT:
    JMP CINT
;; The jump table's entry for IOINIT.
JIOINIT:
    JMP IOINIT
;; The jump table's entry for RAMTAS.
JRAMTAS:
    JMP RAMTAS
;; The jump table's entry for RESTOR.
JRESTOR:
    JMP RESTOR
;; The jump table's entry for VECTOR.
JVECTOR:
    JMP VECTOR
;; The jump table's entry for SETMSG.
JSETMSG:
    JMP SETMSG
;; The jump table's entry for SECND.
;; Also: JSECOND (M128)
JSECND:
    JMP SECND
;; The jump table's entry for TKSA.
JTKSA:
    JMP TKSA
;; The jump table's entry for MEMTOP.
JMEMTOP:
    JMP MEMTOP
;; The jump table's entry for MEMBOT.
JMEMBOT:
    JMP MEMBOT
;; The jump table's entry for KEY.
JKEY:
    JMP KEY
;; The jump table's entry for SETTMO.
JSETTMO:
    JMP SETTMO
;; The jump table's entry for ACPTR.
JACPTR:
    JMP ACPTR
;; The jump table's entry for CIOUT.
JCIOUT:
    JMP CIOUT
;; The jump table's entry for UNTLK.
JUNTLK:
    JMP UNTLK
;; The jump table's entry for UNLSN.
JUNLSN:
    JMP UNLSN
;; The jump table's entry for LISTN.
JLISTN:
    JMP LISTN
;; The jump table's entry for TALK.
JTALK:
    JMP TALK
;; The jump table's entry for READSS.
JREADSS:
    JMP READSS
;; The jump table's entry for SETLFS.
JSETLFS:
    JMP SETLFS
;; The jump table's entry for SETNAM.
JSETNAM:
    JMP SETNAM
;; The jump table's entry for OPEN, through IOPEN.
;; Also: JOPEN (M128)
OPEN:
    JMP (IOPEN)
;; The jump table's entry for CLOSE, through ICLOSE.
;; Also: JCLOSE (M128)
CLOSE:
    JMP (ICLOSE)
;; The jump table's entry for CHKIN, through ICHKIN.
;; Also: JCHKIN (M128)
CHKIN:
    JMP (ICHKIN)
;; The jump table's entry for CKOUT, through ICKOUT.
;; Also: JCKOUT (M128)
CKOUT:
    JMP (ICKOUT)
;; The jump table's entry for CLRCH, through ICLRCH.
;; Also: JCLRCH (M128)
CLRCH:
    JMP (ICLRCH)
;; The jump table's entry for BASIN, through IBASIN.
;; Also: JBASIN (M128)
BASIN:
    JMP (IBASIN)
;; The jump table's entry for BSOUT, through IBSOUT.
;; Also: JBSOUT (M128)
BSOUT:
    JMP (IBSOUT)
;; The jump table's entry for LOADSP.
JLOAD:
    JMP LOADSP
;; The jump table's entry for SAVESP.
JSAVE:
    JMP SAVESP
;; The jump table's entry for SETTIM.
JSETTIM:
    JMP SETTIM
;; The jump table's entry for RDTIM.
JRDTIM:
    JMP RDTIM
;; The jump table's entry for STOP, through ISTOP.
;; Also: JSTOP (M128)
STOP:
    JMP (ISTOP)
;; The jump table's entry for GETIN, through IGETIN.
;; Also: JGETIN (M128)
GETIN:
    JMP (IGETIN)
;; The jump table's entry for CLALL, through ICLALL.
;; Also: JCLALL (M128)
CLALL:
    JMP (ICLALL)
;; The jump table's entry for UDTIM.
;; Also: JUDTIM (M128)
CLOCK:
    JMP UDTIM
;; The jump table's entry for SCRORG.
JSCRORG:
    JMP SCRORG
;; The jump table's entry for PLOT.
JPLOT:
    JMP PLOT
;; The jump table's entry for IOBASE.
JIOBASE:
    JMP IOBASE
    .res $FFF8-*,$FF
; The soft reset vector, C128MODE: SECURE takes a reset through its copy in RAM 1.
SYSTEM:
    .word C128MODE
;; The processor's NMI vector.
NMI_VECTOR:
    .word NMI
;; The processor's reset vector.
RESET_VECTOR:
    .word RESET
;; The processor's IRQ and BRK vector.
IRQ_VECTOR:
    .word IRQ
