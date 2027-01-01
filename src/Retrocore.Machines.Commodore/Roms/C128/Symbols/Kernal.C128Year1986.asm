; rom: $E000-$FFFF sha256=7bd5202d1b8fc7d9cdf778666e642c888459cd53b061daff80173fcfbb21188e
; data: $E04B-$E055
; data: $E073-$E092
; data: $E105-$E108
; data: $E2BC-$E33A
; data: $E33D-$E33D
; data: $E427-$E427
; data: $E525-$E525
; data: $E674-$E674
; data: $E70C-$E70C
; data: $E711-$E711
; data: $E714-$E714
; data: $E717-$E717
; data: $E850-$E877
; data: $EB9C-$EB9C
; data: $EEA8-$EEAF
; data: $F247-$F247
; data: $F39A-$F39A
; data: $F50C-$F50E
; data: $F5F5-$F5F5
; data: $F67E-$F67E
; data: $F681-$F681
; data: $F684-$F684
; data: $F687-$F687
; data: $F68A-$F68A
; data: $F68D-$F68D
; data: $F690-$F690
; data: $F693-$F693
; data: $F696-$F696
; data: $F6B0-$F71D
; data: $F7BE-$F7BE
; data: $F7CB-$F7CB
; data: $F7F0-$F7FF
; data: $F90B-$F914
; data: $F92F-$F933
; data: $F94A-$F94A
; data: $FA08-$FA16
; data: $FA80-$FC3F
; data: $FC74-$FF04
; data: $FF45-$FF46
; data: $FF80-$FF80
; data: $FFF6-$FFFF
; runs: $E263-$E26A at $0002
; runs: $F800-$F859 at $02A2
; runs: $F85A-$F866 at $03F0
; label: $E263 GO64_CODE
; label: $F800 FETCH
; label: $F80D STASH
; label: $F81C CMPARE
; label: $F82B JSRFAR
; label: $F841 JMPFAR
; label: $F843 JMPFAR_PUSH
; label: $F85A DO_DMA
;; The names of the Commodore 128's kernal, 1986, $E000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; BASIC's and the monitor's input buffer.
BUF = 512

;; The 8502's port's direction register.
D6510 = $00

;; The 8502's port: bits 0-2 the colour RAM and character ROM banks, 3 tape write, 4 tape keys (0 = a key down), 5
;; tape motor (0 = on), 6 CAPS LOCK.
R6510 = $01

;; The bank for JSRFAR and JMPFAR (0-15); also where C64MODE puts GO64_CODE and SECURE the SYSTEM vector.
BANK = $02

;; Runs at $02 (copied by C64MODE): sets the MMU's mode register to C64 mode (with the fast serial direction input)
;; and takes the reset vector, now the 64 kernal's.
GO64_CODE = $02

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

;; Tape reading's table of bad bytes' addresses (the stack page's bottom).
BAD = $0100

;; Runs at $02A2: reads a byte from any configuration, through the pointer whose zero page address is in FETVEC.
;; In: X = the MMU configuration, Y = the index
;; Out: A = the byte
FETCH = $02A2

;; FETCH's pointer's zero page address (the operand of FETCH's LDA).
FETVEC = $02AA

;; Runs at $02AF: stores a byte in any configuration, through the pointer whose zero page address is in STAVEC (a
;; write to ROM goes to the RAM under it).
;; In: A = the byte, X = the MMU configuration, Y = the index
;; Keeps: A, Y
STASH = $02AF

;; STASH's pointer's zero page address (the operand of STASH's STA).
STAVEC = $02B9

;; Runs at $02BE: compares a byte in any configuration, through the pointer whose zero page address is in CMPVEC.
;; In: A = the byte, X = the MMU configuration, Y = the index
;; Out: carry, zero, negative = as for CMP
CMPARE = $02BE

;; Runs at $02CD: calls a routine in any bank (JMPFAR), then saves the A, X, Y and flags it returns in A_REG, X_REG,
;; Y_REG and S_REG, and the stack pointer in STKPTR, and restores the system bank.
;; In: BANK, PC_HI/PC_LO, S_REG, A_REG, X_REG, Y_REG = the bank, address, flags and registers to call with
JSRFAR = $02CD

;; Runs at $02E3: jumps to PC_HI/PC_LO in bank BANK with the flags in S_REG and the registers in A_REG, X_REG and
;; Y_REG.
JMPFAR = $02E3

JMPFAR_PUSH = $02E5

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

;; Runs at $03F0: arms the DMA controller with the command in Y and switches to configuration A, which starts it; then
;; restores the configuration.
;; In: A = the configuration, Y = the command
DO_DMA = $03F0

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

;; The reset entry: sets up the stack, the MMU (MMUTBL) and the RAM code, runs SECURE, POLL and IOINIT, then, unless
;; the warm-start flag DEJAVU is $A5 with RUN/STOP held, RAMTAS; then RESTOR and the editor's CINT. With RUN/STOP held
;; it starts the monitor, with the Commodore key C64 mode, otherwise it goes through SYSTEM_VECTOR (BASIC's cold
;; start).
START = $E000

RESET_MMU = $E00C

COLD_INIT = $E031

WARM_INIT = $E034

START_NO_STOP_KEY = $E041

START_C64 = $E048

;; The MMU's registers $D500-$D50A at reset: configuration 0 (system ROMs, I/O, RAM 0), mode $BF, 1K common RAM at the
;; bottom, zero page and stack in RAM 0 pages 0 and 1.
MMUTBL = $E04B

;; Sets the kernal's indirect vectors (IIRQ to ISAVE) to their defaults, VECTSS.
RESTOR = $E056

;; Copies the kernal's indirect vectors (IIRQ to ISAVE, 32 bytes) to the table at X/Y (carry set), or sets them from
;; it (carry clear).
;; In: X/Y = the table's address (low/high), carry = set to read the vectors, clear to set them
;; Out: Y = $FF
VECTOR = $E05B

VECTOR_NEXT = $E061

VECTOR_STORE = $E068

VECTOR_STEP = $E06F

;; The kernal's indirect vectors' defaults, in IIRQ's order: IRQ, BRK (the monitor's), NMI, OPEN, CLOSE, CHKIN, CKOUT,
;; CLRCH, BASIN, BSOUT, STOP, GETIN, CLALL, the monitor's command parser, LOAD and SAVE.
VECTSS = $E073

;; Clears zero page from $02, points TAPE1, RIBUF and ROBUF at their buffers, sets the top of memory to $FF00 and the
;; bottom to RAMBOT, points SYSTEM_VECTOR at BASIC's cold start and sets DEJAVU to $A5 (warm).
RAMTAS = $E093

VECTSE = $E093

CLEAR_ZERO_PAGE = $E096

;; Copies the interrupt code at $FF05 and the processor's vectors into RAM banks 0 to 3 (writes go through the ROM to
;; the RAM under it), then the RAM code FETCH to JMPFAR to $02A2 and DO_DMA to $03F0.
INSTALL = $E0CD

INSTALL_BANK = $E0CF

COPY_INTERRUPT_CODE = $E0D7

COPY_HARDWARE_VECTORS = $E0E2

COPY_RAM_CODE = $E0F0

COPY_DMA_CODE = $E0FB

;; The MMU configurations INSTALL writes through: system ROMs with RAM 0, 1, 2 and 3.
INSTALL_CONFIGURATIONS = $E105

;; Sets up the CIAs (timers and interrupts off, keyboard, serial bus and VIC bank), the 8502's port, tells PAL from
;; NTSC by the VIC's raster (PALNTS), clears the tape and VIC flags, sets the default devices, and sets up the VIC,
;; the VDC (downloading its font on a reset, with a delay for the drives' own resets), the SID, the raster interrupt,
;; the fast serial port and timer B of CIA 1.
IOINIT = $E109

WAIT_FOR_BOTTOM = $E142

WAIT_FOR_TOP = $E147

SET_PAL_NTSC = $E154

INIT_VIC = $E170

CHECK_PAL_VDC = $E18A

CHECK_VDC_FONT = $E194

RESET_DELAY = $E1A8

INIT_SID = $E1AE

CLEAR_SID = $E1B2

;; The end of IOINIT: enables the VIC's raster interrupt, clears the fast serial and RS-232 flags, starts CIA 1's
;; timer B, toggles the fast serial port (input, output, input) and pulls the clock line low (CLKLO).
IOKEYS = $E1B8

;; Writes VDC registers from VDCTBL at X, as register/value pairs, until a byte with bit 7 set.
;; In: X = the offset in VDCTBL
;; Out: X = the offset after the end mark
VDC_INIT = $E1DC

VDC_INIT_NEXT = $E1EE

;; Looks for the CBM key at LOCKER in RAM 1. Without it (power-up) it goes on to C128MODE; with it, it goes through
;; RAM 1's SYSTEM vector (copied to $02), normally C128MODE, which returns to START.
SECURE = $E1F0

SECURE_CHECK_KEY = $E1FF

SECURE_COPY_VECTOR = $E216

;; Sets RAM 1's SYSTEM vector to this routine and plants the CBM key at LOCKER, so the next reset finds them, then
;; restores configuration 0.
;; Out: X = 0
C128MODE = $E224

PLANT_KEY = $E235

;; Starts C64 mode if a C64 cartridge pulls /GAME or /EXROM; otherwise goes on to POLL_128.
POLL = $E242

;; Switches to C64 mode: sets up the 8502's port, copies GO64_CODE to $02, sets 1 MHz and runs it. Doesn't return.
;; Also: C64_MODE (M128)
C64MODE = $E24B

COPY_GO64_CODE = $E255

;; GO64_CODE as stored in the ROM.
C64BEG = $E263

C64END = $E26B

;; Polls the four function ROM sockets (external low, external high, internal low, internal high) for the CBM key at
;; offset 7: logs each ROM's ID byte (offset 6) in PAT and calls the cold start (offset 0) of each whose ID is 1
;; (auto-start).
POLL_128 = $E26B

CLEAR_PAT = $E272

POLL_SLOT = $E27A

POLL_KEY_BYTE = $E289

POLL_NEXT_SLOT = $E2B6

;; POLL_128's ROM addresses' high bytes, by socket (PAT's order): internal high/low, external high/low ($C000 or
;; $8000).
FKADDR = $E2BC

;; POLL_128's banks for INDFET, by socket: 4 (internal function ROMs) or 8 (external).
FKBANK = $E2C0

;; The CBM key: POLL_128 looks for it in function ROMs, SECURE and C128MODE keep it at LOCKER in RAM 1.
CBMKEY = $E2C4

;; The VIC's registers $D000-$D030 at reset: sprites off, text mode, the screen at $0400, the border and background
;; colours, keyboard lines K0-K2 all high and 1 MHz.
VICTBL = $E2C7

;; The VDC's registers at reset, as register/value pairs ended by $FF: the NTSC set (for the 8563 R7), then from
;; offset $3B the change for later versions (R25 = $47).
VDCTBL = $E2F8

;; The VDC's register change for versions after R7 (IOINIT writes it when the version isn't 0).
VDCPAT = $E333

;; The VDC's registers for PAL (R4, the vertical total, and R7, the sync position), which IOINIT writes (in -05
;; through VDC_PATCH, which writes R0 first).
VDCPAL = $E336

;; Sends TALK to a serial device, flushing a byte still buffered for the last listener first (with EOI).
;; In: A = the device number
TALK = $E33B

;; Sends LISTEN to a serial device, flushing a byte still buffered first. Waits for RS-232 to finish (RSP232).
;; In: A = the device number
;; Also: LISTEN (M128)
LISTN = $E33E

;; Sends a command byte under ATN, after sending a byte still buffered in BSOUR with EOI: first, unless ATN is already
;; on, a fast serial $FF (announcing a fast host to 1571s); then ATN and the byte (ISOURA).
;; In: A = the command (TALK/LISTEN with the device, or UNTALK/UNLISTEN)
LIST1 = $E343

SEND_ATN_BYTE = $E352

DELAY_FOR_1571 = $E370

ASSERT_ATN = $E374

;; Sends BSOUR under ATN: pulls the clock low, waits about 1 ms, then sends it (ISOUR).
ISOURA = $E37C

ATN_DELAY = $E388

;; Sends BSOUR on the serial bus (with EOI when R2D2 bit 7 is set): fast, through CIA 1's serial port, when the device
;; answered as fast (SERIAL bit 7) and ATN is off, otherwise bit by bit. A device that answered the fast way is
;; flagged fast in SERIAL. Ends with DISK_CLI; errors go to FRMERR or NODEV.
;; Out: carry = clear
ISOUR = $E38C

ISOUR_CLEAR_PENDING = $E39A

ISOUR_WAIT_DATA_HIGH = $E3A4

ISOUR_WAIT_DATA_LOW = $E3A9

ISOUR_WAIT_READY = $E3AE

ISOUR_CLOCK_LOW = $E3C3

ISOUR_SLOW_BITS = $E3E2

ISOUR_NEXT_BIT = $E3E6

ISOUR_SEND_BIT = $E3FA

ISOUR_CLOCK_BIT = $E3FD

ISOUR_WAIT_ACK = $E412

ISOUR_ACK_LOOP = $E416

ISOUR_ACK_NEXT = $E420

;; Ends a serial operation with status bit 1 and 0 (a timeout writing) in STATUS: through CSBERR.
FRMERR = $E425

;; Ends a serial operation with the device-not-present status ($80): through CSBERR.
NODEV = $E428

;; Ends a serial operation with an error: clears the fast flag in SERIAL, ORs A into STATUS, restores interrupts and
;; releases the lines (DLABYE).
;; In: A = the status bits
;; Out: carry = clear
CSBERR = $E42A

;; Reads a byte from the serial bus's talker, fast (a byte in CIA 1's serial port, flagging the device fast) or bit by
;; bit, handling EOI (status bit 6) and timeouts (status 2).
;; Out: A = the byte, carry = clear
;; Keeps: X
ACPTR = $E43E

ACPTR_WAIT_CLOCK = $E44D

ACPTR_EOI_WAIT = $E452

ACPTR_WAIT_LOOP = $E45C

ACPTR_TIMEOUT = $E47D

ACPTR_SLOW_BYTE = $E484

ACPTR_CHECK_FAST = $E486

ACPTR_WAIT_BIT = $E48D

ACPTR_SHIFT_BIT = $E498

ACPTR_BIT_DONE = $E49A

ACPTR_NEXT_BIT = $E4A8

ACPTR_FAST_BYTE = $E4B5

ACPTR_GOT_BYTE = $E4BF

ACPTR_DONE = $E4CB

;; Sends a secondary address after LISTEN, then releases ATN.
;; In: A = the secondary address (OR $60)
;; Also: SECOND (M128)
SECND = $E4D2

;; Releases ATN.
SCATN = $E4D7

;; Sends a secondary address after TALK, then turns the bus around (TKATN): this computer listens, the device talks.
;; In: A = the secondary address (OR $60)
TKSA = $E4E0

;; Turns the bus around after TALK: data low, ATN released, clock released, then waits for the talker to pull the
;; clock low.
TKATN = $E4E9

TKATN_WAIT_CLOCK = $E4F5

;; Sends a byte to the serial bus's listener, one byte behind: the byte is buffered in BSOUR, and the one before it
;; sent.
;; In: A = the byte
;; Out: carry = clear
CIOUT = $E503

CIOUT_BUFFER = $E50C

CIOUT_STORE = $E511

;; Sends UNTALK, with ATN and the clock pulled first, then releases the lines.
UNTLK = $E515

;; Sends UNLISTEN (clearing the fast flag), then releases the lines.
UNLSN = $E526

;; Releases ATN, then the clock and data lines after a delay.
DLABYE = $E535

;; Releases the clock and data lines after about 60 microseconds.
;; Keeps: X
DLADLH = $E538

DLADLH_DELAY = $E53B

;; Releases the serial bus's clock line.
CLKHI = $E545

;; Pulls the serial bus's clock line low.
CLKLO = $E54E

;; Releases the serial bus's data line.
DATAHI = $E557

;; Pulls the serial bus's data line low.
DATALO = $E560

;; Reads CIA 2's port A until two reads agree.
;; Out: carry = the data line in, negative = the clock line in
DEBPIA = $E569

;; Disables interrupts, then GET_SP.
DISK_SEI = $E573

;; Unless HOLD_OFF is set or it was already done, saves the speed (CLKRATE) and sprite enables in SPEED and SPRITES,
;; turns sprites off and sets 1 MHz for the time-critical serial and tape code, waiting for sprite DMA to end.
;; Keeps: X, Y
GET_SP = $E574

GET_SP_DELAY = $E59A

GET_SP_DONE = $E59E

;; Undoes GET_SP (unless HOLD_OFF is set): restores the sprites and speed, then enables interrupts.
;; Keeps: X, Y
DISK_CLI = $E59F

DISK_CLI_DONE = $E5BA

;; Waits for CIA 1's serial port to finish a byte, then sets it to input (SPINP).
SLOWB = $E5BC

;; Sets the fast serial port for input: CIA 1's serial port in, the MMU's FSDIR bit clear.
;; Keeps: X, Y
;; Also: SPIN (M128)
SPINP = $E5C3

;; Sets the fast serial port for output: FSDIR set, CIA 1's interrupts off and timer A running continuously, so the
;; serial port shifts out a bit every 8 microseconds.
;; Keeps: X, Y
SPOUT = $E5D6

;; Sets the fast serial port for input (carry clear, SPINP) or output (carry set, SPOUT).
;; In: carry = clear for input, set for output
;; Keeps: X, Y
SPIN_SPOUT = $E5FB

;; RS-232's transmit bit: from the NMI on timer A, works out the next bit to send (data, parity, stop bits) into
;; NXTBIT, or starts the next byte (RSTBGN).
RSTRAB = $E5FF

RSTRAB_SEND = $E60C

;; Stores the bit in X (0 or $FF) as the value for CIA 2's port A bit 2 in NXTBIT.
RSTEXT = $E615

RST010 = $E61B

RSWEXT = $E62A

RSPEXT = $E62B

RSPNO = $E636

RST030 = $E63A

RST040 = $E640

RST050 = $E644

;; Starts sending the next byte from RS-232's output buffer, checking DSR and CTS with x-line handshaking; with the
;; buffer empty, stops the transmitter (RSODNE).
RSTBGN = $E64A

RSTBGN_START = $E657

;; Flags a lost DSR (status bit 6) and stops the transmitter.
DSRERR = $E672

;; Flags a lost CTS (status bit 4) and stops the transmitter.
CTSERR = $E675

;; Stops the transmitter's timer A NMI.
RSODNE = $E67D

;; Toggles RS-232's NMI enables: the bits in A, in ENABL and CIA 2's interrupt mask.
;; In: A = the enables to toggle
OENABL = $E67F

;; Counts the bits of an RS-232 word from M51CTR: 5 to 8 data bits, plus 1.
;; Out: X = the count
BITCNT = $E68E

BITCNT_LOOP = $E698

BITCNT_DONE = $E69C

;; RS-232's receive bit: shifts INBIT into RIDATA, with parity, and at the end of a byte checks the stop bits and
;; stores it (RSR030); errors set RSSTAT.
RSRCVR = $E69D

RSREXT = $E6B1

RSR018 = $E6B2

RSR020 = $E6B4

;; Re-arms RS-232's receiver: waits for a start bit on FLAG, timer B off.
RSRABL = $E6C2

RSRTRT = $E6D4

;; Stores a received byte in RS-232's input buffer (overrun is status bit 2) and checks its parity (status bit 0).
RSR030 = $E6DF

RSR030_CHECK_BITS = $E6F1

RSR030_STORE = $E6F9

RSR030_PARITY = $E70D

;; Flags an RS-232 receive overrun (status bit 2) and re-arms the receiver.
RECERR = $E712

;; Flags an RS-232 break (status bit 7) and re-arms the receiver.
BREAKE = $E715

;; Flags an RS-232 framing error (status bit 1) and re-arms the receiver.
FRAMEE = $E718

RSR060 = $E723

;; Makes RS-232 the output channel: with x-line handshaking and RTS low, waits for the receiver to finish and for CTS
;; to drop, raises RTS and waits for CTS or a lost DSR; a missing DSR is an error.
;; Out: carry = clear
CKO232 = $E729

CKO232_WAIT_INPUT = $E73A

CKO232_WAIT_CTS = $E741

CKO232_CHECK_DSR = $E74E

;; Flags a missing DSR (status bit 6).
;; Out: carry = clear
CKDSRX = $E755

CKO100 = $E75A

BSOBAD = $E75C

;; Puts a byte in RS-232's output buffer (waiting while it is full) and starts the transmitter (BSO100).
;; In: T1 = the byte
BSO232 = $E75F

;; Starts RS-232's transmitter, unless already running: loads timer A with the bit time and sends the first byte.
BSO100 = $E770

BSO100_DONE = $E794

;; Makes RS-232 the input channel. In x-line half duplex: a missing DSR is an error; with RTS (port B bit 1) already
;; low it is done; otherwise it waits for the transmitter to finish, lowers RTS, waits for port B bit 2 (DTR, an
;; output OPEN raised, so it doesn't wait) and enables the receiver. Otherwise it enables the receiver unless it is
;; running.
;; Out: carry = clear
CKI232 = $E795

CKI232_WAIT_OUTPUT = $E7AA

CKI232_SET_RTS = $E7B8

CKI080 = $E7BF

CKI100 = $E7C5

CKI110 = $E7CC

;; Takes a byte from RS-232's input buffer.
;; Out: A = the byte, or 0 with status bit 3 set when the buffer is empty
BSI232 = $E7CE

BSI232_EMPTY = $E7E4

;; Waits for RS-232 to finish sending and receiving, then disables its NMIs (the program must enable them again).
;; Keeps: A, X, Y
RSP232 = $E7EC

RSP232_WAIT = $E7F2

RSP232_DONE = $E803

;; RS-232's NMI: sends a bit on timer A, receives one on timer B, or starts receiving on a FLAG edge.
;; In: Y = CIA 2's interrupt flags
NMI232 = $E805

NMI232_START_BIT = $E82D

NMI232_SEND = $E830

NMI232_RECEIVE = $E836

NMI232_EDGE = $E841

;; Restores RS-232's NMI enables; NNMI then ends the NMI.
NMIRTI = $E849

;; The RS-232 half bit times less about 100 cycles (50 baud's about 50) for NTSC (CIA 2 timer counts; OPN232 makes the
;; bit time twice this plus 200) at 50, 75, 110, 134.5, 150, 300, 600, 1200, 1800 and 2400 baud.
BAUDO = $E850

;; The RS-232 half bit times less 100 cycles for PAL, as BAUDO.
BAUDOP = $E864

;; Takes an RS-232 bit on timer B's NMI: reads it into INBIT, reloads the timer for the next bit and goes to RSRCVR.
T2NMI = $E878

;; Starts RS-232 reception on a FLAG NMI (a start bit): timer B at half a bit time, FLAG off, timer B on.
FLNMI = $E8A9

;; Reads tape headers until one of a file (BLF, PLF or BDFH) or the end-of-tape mark: shows FOUND and the name, and
;; waits about 9 to 13 seconds, or for a key (the space bar skips the file, others go on at once).
;; Out: carry = clear with X = the header's type for a file; carry set at the end-of-tape mark (zero clear) or when
;; stopped (zero set)
FAH = $E8D0

FAH_FOUND = $E8EF

FAH_PRINT_NAME = $E8FB

FAH_WAIT_KEY = $E909

FAH_CHECK_SPACE = $E912

FAH_SUCCESS = $E916

FAH_GOOD = $E917

FAH_DONE = $E918

;; Writes a tape header: the type, the start and end addresses and the file name, padded with spaces, keeping the
;; file's start and end addresses.
;; In: A = the header type
;; Out: carry = set when stopped
TAPEH = $E919

TAPEH_BLANK = $E930

TAPEH_NAME = $E954

TAPEH_WRITE = $E967

TAPEH_DONE = $E97F

;; Gets the tape buffer's address.
;; Out: X/Y = the address (low/high), carry = clear when it has been taken away (below $0200)
TAPADR = $E980

;; Sets STAL/STAH and EAL/EAH to the tape buffer's start and end.
LDAD1 = $E987

;; Reads tape headers until one whose name begins with the file name (FAH, whose result it returns).
FAF = $E99A

FAF_COMPARE = $E9A7

FAF_SUCCESS = $E9BC

FAF_DONE = $E9BD

;; Advances the tape buffer's pointer.
;; Out: Y = the new offset, zero = set when it reaches the buffer's end
JTP20 = $E9BE

;; Waits for PLAY (PRESS PLAY ON TAPE, then OK), unless a key is already down.
;; Out: carry = set when stopped
CSTE1 = $E9C8

;; Shows a message, waits for a cassette key (or STOP, which doesn't return), then shows OK.
;; In: Y = the message's offset in MSGTBL
CS30 = $E9CF

CS30_WAIT = $E9D2

;; Tests the cassette keys.
;; Out: zero = set when a key is down, carry = clear
CS10 = $E9DF

CS25 = $E9E7

;; Waits for RECORD and PLAY (PRESS RECORD & PLAY ON TAPE, then OK), unless a key is already down.
;; Out: carry = set when stopped
CSTE2 = $E9E9

;; Reads a tape block into the tape buffer.
RBLK = $E9F2

;; Reads a tape block from STAL/STAH to EAL/EAH (the IRQ goes to the read routine).
;; Out: carry = set when stopped
TRD = $E9FB

;; Writes the tape buffer as a tape block.
WBLK = $EA15

;; Writes a tape block from STAL/STAH to EAL/EAH, with a short leader.
TWRT = $EA18

;; Writes a tape block, with the leader length in SHCNH.
TWRT2 = $EA1C

TWRT3 = $EA1F

;; Starts a tape operation: the VIC's interrupts and screen off, 1 MHz with no sprites (GET_SP), the IRQ vector moved
;; to IRQTMP and pointed at the tape routine, the motor on; then waits, scanning STOP, until the IRQ routine puts the
;; vector back.
;; In: A = CIA 1's interrupts to enable, X = the offset of the tape routine in BSIT
;; Out: carry = set when stopped
TAPE = $EA26

TAPE_DELAY_OUTER = $EA74

TAPE_DELAY_INNER = $EA76

TAPE_WAIT = $EA7D

;; Checks STOP during a tape operation: when it is down, turns the tape off (TNIF) and returns to the routine's caller
;; with carry set.
TSTOP = $EA8F

;; Frees IRQTMP, marking the tape operation ended.
STOP3 = $EA9B

STOP4 = $EAA0

;; Sets CIA 1's timer A to the time out for the next tape pulse, adjusted by the speed estimate CMP0.
;; In: X = the base time out
STT1 = $EAA1

STT1_SCALE = $EAB6

STT1_READ_TIMER = $EABD

;; Ends STT1 with interrupts enabled.
STT4 = $EAE9

;; The tape read IRQ: times the pulse since the last, classes it as short, long or long-long, and builds the bits,
;; bytes and blocks.
READ = $EAEB

READ_CHECK_BITS = $EB28

;; Goes to RAD2, out of a branch's reach.
JRAD2 = $EB47

SRER = $EB4A

RADX2 = $EB52

;; Handles a long pulse in a tape read: a one.
RADL = $EB56

RAD5 = $EB58

RDBK = $EB6B

RADKX = $EB7B

RADP = $EB88

;; Ends a tape read interrupt (PREND).
RADBK = $EB91

RAD3 = $EB94

RAD3_MORE_TIME = $EB9D

RAD3_CLEAR = $EB9F

RAD4 = $EBB6

;; Handles a long-long pulse: a byte marker.
RAD2 = $EBCF

RAD2_CHECK_BYTE = $EBD7

RAD2_LONGLONG = $EBDE

RAD2_SAVE_SYNC = $EC03

RAD2_PASS_CHAR = $EC12

RAD2_LAST_BYTE = $EC1C

;; Finishes a tape byte (after a long-long pulse) and hands it to the block handler.
RADJ = $EC1F

RD15 = $EC2F

RD12 = $EC45

RD10 = $EC49

RD20 = $EC4C

RD22 = $EC62

RD200 = $EC68

RD40 = $EC79

RD60 = $EC7F

RD70 = $EC8D

RD70_CHECK_PASS = $EC95

RD80 = $ECAB

RD58 = $ECC8

RD52 = $ECF0

RD55 = $ECF4

RD59 = $ECFB

RD90 = $ED05

RD160 = $ED0A

RD161 = $ED0C

RD167 = $ED1E

RD175 = $ED2A

;; Checks a block's checksum after its second copy: XORs its bytes and compares with the one read (status bit 5 when
;; they differ).
VPRTY = $ED34

RD180 = $ED4E

;; Sets SAL/SAH back to the block's start, STAL/STAH.
RD300 = $ED51

;; Clears the tape bit counters and flags for the next byte.
;; Out: A = 0
NEWCH = $ED5A

;; Writes half of a tape bit from OCHAR's bit 0: a short (0) or long (1) pulse.
WRITE = $ED69

;; Writes half of a long tape pulse.
WRTW = $ED70

;; Writes half of a tape pulse of the length in A.
;; In: A = the half pulse's length (low byte; X = 0)
WRT1 = $ED72

;; Starts CIA 1's timer B for a half pulse and toggles the tape write line.
;; In: A/X = the time (low/high)
;; Out: A = the write line's new state (bit 3), zero = set when it went low
WRTX = $ED74

WRTL3 = $ED8B

;; The tape write IRQ for data: writes the byte markers, bits, parity and checksum of a block.
WRTN = $ED90

WRTN1 = $EDA6

WRTN2 = $EDB3

WRT3 = $EDCC

WRT2 = $EDCF

WRTS = $EDD9

WRT61 = $EDEF

WRT6 = $EDF3

WRT7 = $EE02

WRT4 = $EE12

WRTBK = $EE18

;; Ends a written block: turns the motor off after the second copy, then writes the trailing sync.
WRNC = $EE1B

WREND = $EE22

;; The tape write IRQ for sync: writes the leader's short pulses, then switches to WRTN.
WRTZ = $EE2E

;; Ends a tape operation: unblanks the screen, restores the speed and sprites, turns the motor off, restores the I/O
;; (IOKEYS) and puts the IRQ vector back, leaving the interrupt flag as it found it.
TNIF = $EE57

TNIF_MOTOR_OFF = $EE7F

TNIQ = $EE93

;; Ends a tape operation from its interrupt: TNIF, then PREND.
STKY = $EE95

;; Points the IRQ vector at a tape interrupt routine from BSIT.
;; In: X = 8 + twice the routine's index in BSIT
BSIV = $EE9B

;; The tape interrupt routines: WRTZ (sync), WRTN (data), NIRQ (none) and READ.
BSIT = $EEA8

;; Turns the cassette motor off.
TNOF = $EEB0

;; Compares SAL/SAH with EAL/EAH.
;; Out: carry = set when SAL/SAH has reached the end
CMPSTE = $EEB7

;; Advances SAL/SAH.
INCSAL = $EEC1

INCSAL_DONE = $EEC7

;; Simulates an IRQ (the break flag clear) from a JSR: used when timer A ran out before the tape code started it.
SIMIRQ = $EEC8

;; Called by the IRQ: turns the cassette motor on while a key is down (unless the kernal is running it) and off when
;; none is.
TAPEIRQ = $EED0

TAPEIRQ_SENSE = $EEE0

TAPEIRQ_MOTOR = $EEE8

TAPEIRQ_DONE = $EEEA

;; GETIN through IGETIN: a key from the keyboard buffer or function key, a byte from RS-232, or BASIN for other
;; devices.
;; Out: A = the byte (0 for none), carry = set on an error
NGETIN = $EEEB

NGETIN_CHECK_RS232 = $EEF9

;; Takes a byte from RS-232's input buffer.
;; Out: A = the byte, carry = clear
;; Keeps: X, Y
GET232 = $EEFD

;; Returns with carry clear.
GETRTS = $EF04

;; BASIN through IBASIN: a byte from the input channel: from the keyboard, a line typed on the screen (through the
;; editor's LOOP5); from the screen, the line under the cursor; from tape, RS-232 (waiting for one) or the serial bus.
;; Out: A = the byte, carry = set on an error (RS-232 returns its bytes with carry set)
NBASIN = $EF06

;; Goes to the editor's LOOP5 for BASIN.
BN05 = $EF12

;; BASIN from devices other than the keyboard.
BN10 = $EF15

BN20 = $EF22

BN20_NEXT_CHAR = $EF3C

BN20_SAVE_ERROR = $EF42

BN20_DONE = $EF45

;; Reads a byte from the tape buffer, reading the next block when it is used up.
;; Out: A = the byte, carry = set when stopped or on an error
JTGET = $EF48

JTGET_CHAR = $EF58

JTGET_DONE = $EF5B

BN30 = $EF5C

BN40 = $EF63

BN41 = $EF65

BN42 = $EF66

BN50 = $EF67

;; BSOUT through IBSOUT: sends a byte to the output channel: the screen (the editor's PRINT), the serial bus (CIOUT),
;; RS-232 or tape.
;; In: A = the byte
;; Out: carry = set on an error
NBSOUT = $EF79

NBSOUT_CHECK_SERIAL = $EF84

NBSOUT_RS232_OR_TAPE = $EF8A

;; Sends a byte to tape (into the buffer, writing it when full) or RS-232 (OUT232).
;; In: A = the byte, carry = set for tape
;; Keeps: X, Y
CASOUT = $EF8C

CASOUT_DONE = $EFA7

RSTOA = $EFAB

;; Ends CASOUT: restores X and Y, and returns the byte, or 0 on an error.
;; Out: A = the byte, or 0 with carry set
RSTOR = $EFAC

RSTOR_DONE = $EFB6

;; Puts a byte in RS-232's output buffer for CASOUT.
OUT232 = $EFB7

;; OPEN through IOPEN: opens logical file LA on device FA with secondary address SA (SETLFS) and name FNADR (SETNAM),
;; adding it to the file tables; tape files read or write a header, RS-232 files take their parameters from the name,
;; serial files send it.
;; Out: carry = set on an error, A = the error number (an x-line RS-232 open with DSR present also returns carry set)
NOPEN = $EFBD

;; Ends OPEN with no error.
;; Out: carry = clear
OPNRTS = $EFEE

;; Too many files (error 1).
ERR1 = $EFF0

;; File already open (error 2).
ERR2 = $EFF3

;; Opens a tape file: for reading, finds the named (or next) file; for writing, writes a data file header.
OPNCAS = $EFF6

OPNCAS_CHECK_MODE = $EFFE

OPNCAS_NOT_FOUND = $F017

OPNCAS_FIND_ANY = $F01A

OPNCAS_WRITE = $F023

OPNCAS_SET_TYPE = $F02D

OPNCAS_SET_BUFFER = $F03C

OPNCAS_DONE = $F03F

;; Opens RS-232: the name's first four bytes go to M51CTR, M51CDR and M51AJB; works out the bit count and the bit time
;; (from the table for the TV standard unless M51AJB gives it) and empties the buffers.
OPN232 = $F040

OPN232_COPY_NAME = $F046

OPN232_BIT_COUNT = $F055

OPN232_PAL_RATE = $F072

OPN232_STORE_RATE = $F078

OPN232_BAUD = $F07E

OPN232_BUFFERS = $F0A3

;; Resets RS-232: its NMIs off, DTR and RTS high, the transmit line idle.
;; Out: Y = 0
CLN232 = $F0B0

;; Opens a serial file: sends LISTEN, the secondary address OR $F0 and the name, then UNLISTEN (CUNLSN).
;; Out: carry = clear; on a device-not-present status it pops the return into its caller, so OPEN, LOAD or SAVE
;; ends with error 5
OPENI = $F0CB

OPENI_DONE = $F0D3

OPENI_SEND = $F0D5

OPENI_NO_DEVICE = $F0ED

OPENI_CHECK_NAME = $F0F2

OPENI_SEND_NAME = $F0F8

OPENI_FINISH = $F103

;; CHKIN through ICHKIN: makes logical file X the input channel (TALK and the secondary address for serial devices).
;; In: X = the logical file
;; Out: carry = set on an error, A = the error number
NCHKIN = $F106

CKITAP = $F11D

;; Ends CHKIN: makes A the input device.
;; In: A = the device
CKIRTS = $F123

;; Makes serial device A the talker for CHKIN.
CKISER = $F127

CKISER_TALK_SA = $F138

CKISER_CHECK = $F13B

;; Device not present (error 5).
ERR5 = $F140

;; Not an input file (error 6).
ERR6 = $F143

;; Not an output file (error 7).
ERR7 = $F146

;; File not open (error 3).
ERR3 = $F149

;; CKOUT through ICKOUT: makes logical file X the output channel (LISTEN and the secondary address for serial
;; devices).
;; In: X = the logical file
;; Out: carry = set on an error, A = the error number
NCKOUT = $F14C

CKOTAP = $F163

;; Ends CKOUT: makes A the output device.
;; In: A = the device
CKORTS = $F169

;; Returns with carry clear.
CLRTS = $F16B

;; Makes serial device A the listener for CKOUT.
CKOSER = $F16D

CKOSER_LISTEN_SA = $F17E

CKOSER_CHECK = $F181

;; CLOSE through ICLOSE: closes logical file A: writes a tape file's last block (and the end-of-tape mark for
;; secondary address 2), resets RS-232, closes a serial file, and takes it out of the tables. With carry set on a
;; disk's command channel (secondary address 15), only takes it out of the tables (BASIC's DCLOSE).
;; In: A = the logical file, carry = set for the tables only
;; Out: carry = set on an error
NCLOSE = $F188

NCLOSE_FOUND = $F18F

JX115 = $F1A9

JX115_CHECK_EOT = $F1C1

JX120 = $F1CF

JX130 = $F1E1

JX150 = $F1E4

;; Takes entry A out of the file tables, moving the last entry into its place.
;; In: A = the entry
;; Out: carry = clear
JXRMV = $F1E5

JXRMV_DONE = $F200

;; Clears STATUS and looks a logical file up in LAT.
;; In: X = the logical file
;; Out: X = its entry, zero = set when found
LOOKUP = $F202

;; Looks a logical file up in LAT.
;; In: A = the logical file
;; Out: X = its entry, zero = set when found
JLTLK = $F207

JLTLK_NEXT = $F209

JLTLK_DONE = $F211

;; Sets LA, SA and FA from entry X of the file tables.
;; In: X = the entry
;; Out: A = FA, zero = set for the keyboard
GETLFS = $F212

;; CLALL through ICLALL: forgets all files (without closing them) and restores the default channels (NCLRCH).
NCLALL = $F222

;; CLRCH through ICLRCH: sends UNLISTEN or UNTALK to serial channels and restores the default channels, the keyboard
;; and the screen.
NCLRCH = $F226

NCLRCH_INPUT = $F22F

NCLRCH_RESET = $F236

;; Closes every file on device A, restoring the default output when it was on it, and the default input when it was on
;; it and the output wasn't (when the output was, the $2C byte makes the input's CMP a BIT $99C5, so the input is
;; reset only by chance).
;; In: A = the device
CLOSE_ALL = $F23D

CLOSE_ALL_CHECK_INPUT = $F248

CLOSE_ALL_FILES = $F250

CLOSE_ALL_NEXT = $F254

CLOSE_ALL_DONE = $F264

;; LOAD with the load address in X/Y (sets MEMUSS) through ILOAD.
;; In: A = 0 to load, 1 to verify, X/Y = the address
LOADSP = $F265

;; LOAD through ILOAD.
LOAD = $F269

;; LOAD through ILOAD: loads or verifies a file from tape or a serial device (a burst load on fast drives), to its own
;; address or, with secondary address 0, to MEMUSS, in bank BA.
;; In: A = 0 to load, 1 to verify
;; Out: carry = set on an error (A = the error number), otherwise clear with X/Y = the end address
NLOAD = $F26C

;; Loads from a serial device: a burst load first, then the slow way.
LDDISK = $F27B

LDDISK_BURST = $F28E

LDDISK_SLOW = $F29B

LDDISK_LOADING = $F2CC

LDDISK_NEXT_BYTE = $F2CF

LDDISK_STORE = $F2FB

LDDISK_ADVANCE = $F2FE

LDDISK_CHECK_EOI = $F30A

;; File not found (error 4).
ERR4 = $F317

;; Missing file name (error 8).
ERR8 = $F31A

;; Illegal device (error 9).
ERR9 = $F31D

;; Out of memory (error 16).
ERR16 = $F320

;; Stopped (BREAK).
BRKERR = $F323

;; Loads from tape: finds the named (or next) file and reads it to its own address or MEMUSS.
LDTAPE = $F326

LDTAPE_NAME = $F337

LDTAPE_FIND = $F344

LDTAPE_CHECK_HEADER = $F34B

LDTAPE_ABSOLUTE = $F35A

LDTAPE_RELOCATABLE = $F367

LDTAPE_LENGTH = $F36B

;; Ends LOAD with no error.
;; Out: carry = clear, X/Y = the end address
LDDONE = $F39B

;; Returns.
LDRTS = $F3A0

;; Tries a burst (fast serial) load: sends "U0" with the burst load command and the name on the command channel, then,
;; if the drive answers fast, reads the status, the load address and the blocks. A slow drive or a directory ("$")
;; returns carry set, for a slow load; a missing file, a read error, STOP or running out of memory end LOAD
;; themselves.
;; Out: carry = set to load the slow way
BURST = $F3A1

BURST_SEND_COMMAND = $F3C7

BURST_COMMAND_BYTE = $F3C9

BURST_NAME_BYTE = $F3D2

BURST_START = $F3EA

BURST_STATUS_OK = $F40A

BURST_CHECK_STATUS = $F41A

BURST_LOADING = $F421

BURST_ADDRESS = $F440

BURST_FIRST_BLOCK = $F44D

BURST_NEXT_BLOCK = $F454

BURST_MIDDLE_BLOCK = $F46E

BURST_LAST_BLOCK = $F477

BURST_EOI = $F47F

;; Ends a burst load: clock released, interrupts on, the command channel taken out of the tables.
;; Out: carry = clear
BURST_END = $F48C

;; Ends a failed burst load with a timeout (status 2), abandoning LOAD: returns to LOAD's caller.
;; Out: carry = set, A = $29
BURST_ERR = $F498

BURST_BRK = $F4A6

BURST_ERRM = $F4B2

;; Waits for a byte at CIA 1's serial port.
;; Out: A = the byte
BURST_BYT = $F4BA

BURST_BYT_WAIT = $F4BC

;; Reads COUNT bytes of a burst block from CIA 1's serial port, toggling the clock after each, and stores (or
;; verifies) them at EAL/EAH in bank BA.
;; Out: carry = set when it ran out of memory
BURST_BLK = $F4C5

BURST_BLK_WAIT = $F4C7

BURST_BLK_STORE = $F4EE

BURST_BLK_ADVANCE = $F4F1

BURST_BLK_COUNT = $F4FD

BURST_BLK_DONE = $F502

;; Toggles the serial bus's clock line (the burst handshake).
WIGGLE = $F503

;; The burst load command, "U0" and $1F (fast load), stored backwards for BURST's count down.
BURST_CMD = $F50C

;; Shows SEARCHING, and FOR and the name when there is one, if messages are on.
LUKING = $F50F

;; Prints the file name.
OUTFN = $F521

OUTFN_NEXT = $F527

;; Returns.
LURTS = $F532

;; Shows LOADING, or VERIFYING, if messages are on.
LODING = $F533

LODING_PRINT = $F53B

;; SAVE: saves from the address in the zero page pointer at A to the end address X/Y, through ISAVE.
;; In: A = the pointer's zero page address, X/Y = the end address (one past the last byte)
SAVESP = $F53E

;; SAVE through ISAVE.
SAVE = $F54B

;; SAVE through ISAVE: saves STAL/STAH to EAL/EAH, from bank BA, to tape or a serial device.
;; Out: carry = set on an error, A = the error number
NSAVE = $F54E

;; Illegal device (error 9).
ERR9S = $F558

;; Missing file name (error 8).
ERR8S = $F55B

;; File not found (error 4).
ERR4S = $F55E

;; Saves to a serial device: opens the file with secondary address 1, sends the start address and the bytes.
SVDISK = $F561

SVDISK_NEXT_BYTE = $F586

SVDISK_ADVANCE = $F596

SVDISK_DONE = $F59B

;; Closes a serial file: LISTEN, the secondary address as a close command ($E0), UNLISTEN.
;; Out: carry = clear
CLSEI = $F59E

;; Sends UNLISTEN.
;; Out: carry = clear
CUNLSN = $F5B0

;; Returns with carry clear.
CLSRTS = $F5B3

;; Ends a serial load or save stopped by STOP: closes the file.
;; Out: carry = set, A = 0
BREAK = $F5B5

;; Shows SAVING and the name, if messages are on.
SAVING = $F5BC

;; Saves to tape: a header (program type PLF for odd secondary addresses, BLF otherwise), the data, and for secondary
;; addresses 2 and 3 an end-of-tape mark.
SVTAPE = $F5C8

SVTAPE_WRITE = $F5DF

SVTAPE_DONE = $F5F6

;; Returns.
SVRTS = $F5F7

;; Advances the jiffy clock TIME (wrapping at 24 hours) and counts TIMER down; on PAL, every fifth call counts twice
;; (6 ticks for 5 calls), to keep 60 a second. Then UD60.
UDTIM = $F5F8

UDTIM_CHECK_DAY = $F602

UDTIM_TIMER = $F619

UDTIM_TIMER_MIDDLE = $F626

UDTIM_TIMER_LOW = $F629

;; Scans the keyboard's last row for STOP into STKEY (with no other key of that row down).
;; Out: A = the row
UD60 = $F63D

UD60_SETTLE = $F64D

UD60_STORE = $F65B

UD60_DONE = $F65D

;; Reads the jiffy clock.
;; Out: A/X/Y = TIME (low, middle, high)
RDTIM = $F65E

;; Sets the jiffy clock.
;; In: A/X/Y = the time (low, middle, high)
SETTIM = $F665

;; STOP through ISTOP: tests STKEY; when STOP is down, restores the default channels and empties the keyboard buffer.
;; Out: zero = set when STOP is down
NSTOP = $F66E

NSTOP_DONE = $F67B

;; Kernal error 1, too many files. The errors from ERROR1 to ERROR16 restore the default channels, show I/O ERROR #
;; and the number ORed with $30 (its digit, but 0 for 16) when messages are on, and return it with carry set.
ERROR1 = $F67C

;; Kernal error 2, file already open.
ERROR2 = $F67F

;; Kernal error 3, file not open.
ERROR3 = $F682

;; Kernal error 4, file not found.
ERROR4 = $F685

;; Kernal error 5, device not present.
ERROR5 = $F688

;; Kernal error 6, not an input file.
ERROR6 = $F68B

;; Kernal error 7, not an output file.
ERROR7 = $F68E

;; Kernal error 8, missing file name.
ERROR8 = $F691

;; Kernal error 9, illegal device number.
ERROR9 = $F694

;; Kernal error 16, out of memory.
ERROR16 = $F697

ERROR16_CODE = $F6AD

MS1 = $F6B0

;; The kernal's messages, each ended by a character with bit 7 set.
MSGTBL = $F6B0

MS5 = $F6BC

MS6 = $F6C7

MS7 = $F6CB

MS8 = $F6DE

MS10 = $F6F9

MS11 = $F701

MS21 = $F709

MS17 = $F713

MS18 = $F71A

;; Shows a kernal message if messages are on (MSGFLG bit 7).
;; In: Y = its offset in MSGTBL
;; Out: carry = clear
SPMSG = $F71E

;; Shows a kernal message.
;; In: Y = its offset in MSGTBL
;; Out: carry = clear
MSG = $F722

;; Returns with carry clear.
MSGRTS = $F72F

;; Sets the file name.
;; In: A = its length, X/Y = its address
SETNAM = $F731

;; Sets the logical file, the device and the secondary address.
;; In: A = the logical file, X = the device, Y = the secondary address
SETLFS = $F738

;; Sets the banks for LOAD and SAVE (BA) and the file name (FNBANK).
;; In: A = the data's bank, X = the name's
SETBNK = $F73F

;; Reads the status: RS-232's (RSSTAT, which is then cleared) when FA is 2, otherwise STATUS.
;; Out: A = the status
READSS = $F744

;; Reads STATUS.
;; Out: A = STATUS
READST = $F755

;; ORs bits into STATUS.
;; In: A = the bits
;; Out: A = the new STATUS
UDST = $F757

;; Sets which messages the kernal shows: bit 7 the control messages (SEARCHING, LOADING...), bit 6 the error messages.
;; In: A = the flags
SETMSG = $F75C

;; Sets TIMOUT (unused: from the IEEE-488 kernals).
;; In: A = the value
SETTMO = $F75F

;; Reads (carry set) or sets (carry clear) the top of memory, MEMSIZ.
;; In: carry = set to read, X/Y = the top to set
;; Out: X/Y = the top
MEMTOP = $F763

;; Reads the top of memory.
;; Out: X/Y = MEMSIZ
GETTOP = $F765

;; Sets the top of memory.
;; In: X/Y = the top
SETTOP = $F76B

;; Reads (carry set) or sets (carry clear) the bottom of memory, MEMSTR.
;; In: carry = set to read, X/Y = the bottom to set
;; Out: X/Y = the bottom
MEMBOT = $F772

;; Reads the bottom of memory.
;; Out: X/Y = MEMSTR
GETBOT = $F774

;; Sets the bottom of memory.
;; In: X/Y = the bottom
SETBOT = $F77A

;; Returns the I/O block's address.
;; Out: X/Y = $D000
IOBASE = $F781

;; Looks up the file with secondary address Y.
;; In: Y = the secondary address
;; Out: carry = clear when found, with A = its logical file, X = its device and Y = its secondary address
LKUPSA = $F786

LKUPSA_NEXT = $F789

;; Ends LKUPSA and LKUPLA with the file's entry.
LKUPOK = $F791

;; Ends LKUPSA and LKUPLA with carry set (not found).
LKUPNG = $F79B

;; Looks up logical file A.
;; In: A = the logical file
;; Out: carry = clear when found, with A = the logical file, X = its device and Y = its secondary address
LKUPLA = $F79D

;; Starts an external RAM expansion's DMA (DO_DMA) with bank X's configuration, I/O visible. -05's jump table entry
;; goes to the editor ROM's patch at $CF80 instead.
;; In: X = the bank, Y = the DMA command
DMA_CALL = $F7A5

;; Reads a byte of the file name from bank FNBANK.
;; In: Y = the index
;; Out: A = the byte
;; Keeps: X, Y
FNADRY = $F7AE

;; Stores A at (SAL),Y in bank BA.
;; In: A = the byte, Y = the index
SALSY = $F7BC

;; Stores A at (EAL),Y in bank BA.
;; In: A = the byte, Y = the index
EALSY = $F7BF

;; Reads (EAL),Y from bank BA.
;; In: Y = the index
;; Out: A = the byte
EALLY = $F7C9

;; Reads (SAL),Y from bank BA.
;; In: Y = the index
;; Out: A = the byte
SALLY = $F7CC

;; Reads a byte from any bank (through FETCH).
;; In: A = the zero page pointer's address, X = the bank (0-15), Y = the index
;; Out: A = the byte
INDFET = $F7D0

;; Stores a byte in any bank (through STASH), at the pointer whose address is in STAVEC.
;; In: A = the byte, X = the bank (0-15), Y = the index
INDSTA = $F7DA

;; Compares a byte in any bank (through CMPARE), at the pointer whose address is in CMPVEC.
;; In: A = the byte, X = the bank (0-15), Y = the index
;; Out: carry, zero, negative = as for CMP
INDCMP = $F7E3

;; Converts a bank number into an MMU configuration.
;; In: X = the bank (0-15)
;; Out: A = the configuration
GETCFG = $F7EC

;; The MMU configurations of banks 0 to 15: RAM 0-3 alone (0-3), the internal function ROM with RAM 0-3 and I/O (4-7),
;; the external ROM with RAM 0-3 and I/O (8-11), the kernal with the internal or external low ROM (12, 13), the kernal
;; and BASIC with the character ROM (14) or I/O (15, the system bank).
CONFIG = $F7F0

;; The RAM code FETCH to JMPFAR, as stored in the ROM; INSTALL copies it to $02A2.
DL_BEG = $F800

;; DO_DMA as stored in the ROM; INSTALL copies it to $03F0.
DL_END = $F85A

;; The end of DO_DMA in the ROM.
DL_DMA = $F867

;; Calls the cold start of each function ROM POLL_128 logged in PAT, then BOOT.
PHOENIX = $F867

PHOENIX_NEXT = $F86D

PHOENIX_CALL = $F870

PHOENIX_STEP = $F886

;; Boots from drive 0 of device 8 (BOOT_CALL).
BOOT = $F88C

;; Boots a disk: reads track 1 sector 0, and if it starts with the CBM key, shows BOOTING and the disk's name, loads
;; the blocks it lists into its bank and address, loads the file it names, if any, and calls the code after the name
;; in the tape buffer, in bank 15 (RAM 0 with the system ROMs). Returns if the disk isn't a boot disk or on an error.
;; In: A = the drive's number as a digit, X = the device
BOOT_CALL = $F890

BOOT_DELAY = $F8A1

BOOT_READ_COMMAND = $F8A9

BOOT_ERROR = $F8EB

BOOT_READ_SECTOR = $F8EE

BOOT_CHECK_KEY = $F8FB

BOOT_SET_LOAD = $F915

BOOT_PRINT_NAME = $F91F

BOOT_NAME_DONE = $F92A

BOOT_LOAD_BLOCKS = $F938

BOOT_BLOCKS_DONE = $F945

BOOT_FIND_NAME_END = $F94B

BOOT_RUN = $F97E

;; Ends BOOT_CALL: closes the data channel, sends UI (reset) on the command channel and takes it out of the tables.
;; Keeps: A, carry
BOOT_CLOSE = $F98B

BOOT_CLOSE_CHANNELS = $F9A7

;; Moves to the next sector (21 a track, as the 1541's tracks 1 to 17) and reads it (BLOCK_READ).
BLOCK_NEXT = $F9B3

BLOCK_NEXT_SECTOR = $F9BE

;; Reads a sector with U1 into SAL/SAH in bank BA.
BLOCK_READ = $F9D5

BLOCK_READ_COMMAND = $F9DC

BLOCK_READ_BYTE = $F9EF

;; Converts a number below 100 into two ASCII decimal digits.
;; In: A = the number
;; Out: X = the tens digit, A = the ones digit
DEC_ASC = $F9FB

DEC_ASC_TENS = $F9FE

DEC_ASC_ONES = $FA05

;; The U1 command BLOCK_READ sends, stored backwards: "U1:13 0 tt ss", with the drive, track and sector filled in.
BLOCK_DATA = $FA08

;; The command BOOT_CALL opens the command channel with: I (initialise).
DISK_INIT = $FA15

DISK_BUFR = $FA16

;; Prints the text after the JSR that called it, up to a 0 byte, and returns after the 0 byte. The text must be in the
;; system bank.
;; Keeps: A, X, Y
PRIMM = $FA17

PRIMM_NEXT = $FA1E

PRIMM_CHAR = $FA27

PRIMM_DONE = $FA3A

;; The NMI through INMI: RS-232's NMIs (NMI232); RESTORE with STOP down restores the vectors, the I/O and the screens
;; and goes through SYSTEM_VECTOR.
NNMI = $FA40

NNMI_RS232 = $FA5F

;; The IRQ through IIRQ: the editor's EDIRQ, then, unless the IRQ was only for the split screen, the jiffy clock and
;; STOP (UDTIM), the cassette keys and BASIC's IRQ (BASIRQ); ends through PREND.
NIRQ = $FA65

NIRQ_DONE = $FA7D

;; The keyboard decode tables, 89 bytes each, one byte per key in the scan's order (the K line times 8 plus the row,
;; the extra keys K0-K2 after the 64's), then $FF: no modifier (and ALT), SHIFT, Commodore, CONTROL and CAPS LOCK. $FF
;; is no key.
;; Also: MODE1 (E128)
NORMAL_KEYS = $FA80

;; The SHIFT decode table.
;; Also: MODE2 (E128)
SHIFT_KEYS = $FAD9

;; The Commodore key decode table.
;; Also: MODE3 (E128)
COMMODORE_KEYS = $FB32

;; The CONTROL decode table.
;; Also: MODE4 (E128)
CONTROL_KEYS = $FB8B

;; The CAPS LOCK decode table (letters shifted, the rest as without modifiers). -03 has Q's unshifted, $51; -05 shifts
;; it, $D1.
;; Also: MODE5 (E128)
CAPS_KEYS = $FBE4

;; -05's fix for BASIN from the screen: sets bits 0 and 1 of CRSW keeping the others (-03 stored 3, losing the
;; editor's end-of-line flag), and sets LINTMP to the cursor's row.
;; In: A = 3
;; Out: carry = set
BASIN_PATCH = $FC40

;; -05's fix for slow loads: copies the load address to SAL/SAH, where BASIC's BOOT finds the address to call, then
;; LODING.
LOAD_PATCH = $FC4A

;; -05's addition to IOINIT: clears SPEED and RS-232's command register and user baud rate, and sets its control
;; register to 8 bits, 1 stop bit, 300 baud.
;; In: A = 0
IOINIT_PAT = $FC55

;; -05's PAL set-up for the VDC: R0 (the horizontal total) $7F, then VDCPAL through VDC_INIT.
;; In: X = VDCPAL's offset in VDCTBL
VDC_PATCH = $FC67

;; The MMU's configuration register at $FF00, seen in every configuration.
MMUCR = $FF00

;; The NMI's entry, copied to $FF05 of every RAM bank by INSTALL: saves the registers and configuration, switches to
;; the system bank and goes through INMI.
;; Also: JNMI (M128)
NMI = $FF05

IRQ = $FF17

IRQ_VECTORED = $FF30

;; Ends an interrupt: restores the configuration and registers saved by NMI or IRQ, and returns from it.
;; Also: CRTI (M128)
PREND = $FF33

;; The reset's entry, copied to every RAM bank: switches to the system bank and goes to START.
;; Also: JRESET (M128)
RESET = $FF3D

;; The jump table's entry for SPIN_SPOUT.
JSPIN_SPOUT = $FF47

;; The jump table's entry for CLOSE_ALL.
JCLOSE_ALL = $FF4A

;; The jump table's entry for C64MODE.
JC64MODE = $FF4D

;; The jump table's entry for DMA_CALL (-03) or the editor ROM's patch of it (-05).
JDMA_CALL = $FF50

;; The jump table's entry for BOOT_CALL.
JBOOT_CALL = $FF53

;; The jump table's entry for PHOENIX.
JPHOENIX = $FF56

;; The jump table's entry for LKUPLA.
JLKUPLA = $FF59

;; The jump table's entry for LKUPSA.
JLKUPSA = $FF5C

;; The jump table's entry for SWAPPER.
JSWAPPER = $FF5F

;; The jump table's entry for DLCHR.
JDLCHR = $FF62

;; The jump table's entry for PFKEY.
JPFKEY = $FF65

;; The jump table's entry for SETBNK.
JSETBNK = $FF68

;; The jump table's entry for GETCFG.
;; Also: JGETCFG (M128)
GET_CFG = $FF6B

;; The jump table's entry for JSRFAR.
JJSRFAR = $FF6E

;; The jump table's entry for JMPFAR.
JJMPFAR = $FF71

;; The jump table's entry for INDFET.
JINDFET = $FF74

;; The jump table's entry for INDSTA.
JINDSTA = $FF77

;; The jump table's entry for INDCMP.
JINDCMP = $FF7A

;; The jump table's entry for PRIMM.
JPRIMM = $FF7D

VERSION = $FF80

;; The jump table's entry for CINT.
JCINT = $FF81

;; The jump table's entry for IOINIT.
JIOINIT = $FF84

;; The jump table's entry for RAMTAS.
JRAMTAS = $FF87

;; The jump table's entry for RESTOR.
JRESTOR = $FF8A

;; The jump table's entry for VECTOR.
JVECTOR = $FF8D

;; The jump table's entry for SETMSG.
JSETMSG = $FF90

;; The jump table's entry for SECND.
;; Also: JSECOND (M128)
JSECND = $FF93

;; The jump table's entry for TKSA.
JTKSA = $FF96

;; The jump table's entry for MEMTOP.
JMEMTOP = $FF99

;; The jump table's entry for MEMBOT.
JMEMBOT = $FF9C

;; The jump table's entry for KEY.
JKEY = $FF9F

;; The jump table's entry for SETTMO.
JSETTMO = $FFA2

;; The jump table's entry for ACPTR.
JACPTR = $FFA5

;; The jump table's entry for CIOUT.
JCIOUT = $FFA8

;; The jump table's entry for UNTLK.
JUNTLK = $FFAB

;; The jump table's entry for UNLSN.
JUNLSN = $FFAE

;; The jump table's entry for LISTN.
JLISTN = $FFB1

;; The jump table's entry for TALK.
JTALK = $FFB4

;; The jump table's entry for READSS.
JREADSS = $FFB7

;; The jump table's entry for SETLFS.
JSETLFS = $FFBA

;; The jump table's entry for SETNAM.
JSETNAM = $FFBD

;; The jump table's entry for OPEN, through IOPEN.
;; Also: JOPEN (M128)
OPEN = $FFC0

;; The jump table's entry for CLOSE, through ICLOSE.
;; Also: JCLOSE (M128)
CLOSE = $FFC3

;; The jump table's entry for CHKIN, through ICHKIN.
;; Also: JCHKIN (M128)
CHKIN = $FFC6

;; The jump table's entry for CKOUT, through ICKOUT.
;; Also: JCKOUT (M128)
CKOUT = $FFC9

;; The jump table's entry for CLRCH, through ICLRCH.
;; Also: JCLRCH (M128)
CLRCH = $FFCC

;; The jump table's entry for BASIN, through IBASIN.
;; Also: JBASIN (M128)
BASIN = $FFCF

;; The jump table's entry for BSOUT, through IBSOUT.
;; Also: JBSOUT (M128)
BSOUT = $FFD2

;; The jump table's entry for LOADSP.
JLOAD = $FFD5

;; The jump table's entry for SAVESP.
JSAVE = $FFD8

;; The jump table's entry for SETTIM.
JSETTIM = $FFDB

;; The jump table's entry for RDTIM.
JRDTIM = $FFDE

;; The jump table's entry for STOP, through ISTOP.
;; Also: JSTOP (M128)
STOP = $FFE1

;; The jump table's entry for GETIN, through IGETIN.
;; Also: JGETIN (M128)
GETIN = $FFE4

;; The jump table's entry for CLALL, through ICLALL.
;; Also: JCLALL (M128)
CLALL = $FFE7

;; The jump table's entry for UDTIM.
;; Also: JUDTIM (M128)
CLOCK = $FFEA

;; The jump table's entry for SCRORG.
JSCRORG = $FFED

;; The jump table's entry for PLOT.
JPLOT = $FFF0

;; The jump table's entry for IOBASE.
JIOBASE = $FFF3

SYSTEM = $FFF8

;; The processor's NMI vector.
NMI_VECTOR = $FFFA

;; The processor's reset vector.
RESET_VECTOR = $FFFC

;; The processor's IRQ and BRK vector.
IRQ_VECTOR = $FFFE

