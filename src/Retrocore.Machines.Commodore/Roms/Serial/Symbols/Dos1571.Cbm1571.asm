; rom: $8000-$FFFF sha256=1fd73459b54a72a737609a879c283645acc37835de2c121633153db9fac81d45
; data: $8000-$802F
; data: $806E-$80CD
; data: $837E-$837E
; data: $83F7-$83F7
; data: $84B1-$84B1
; data: $84E8-$84E8
; data: $8640-$8640
; data: $86B9-$86E5
; data: $8914-$8914
; data: $89E6-$89E6
; data: $8A72-$8A85
; data: $8B60-$8B60
; data: $8C4C-$8C4C
; data: $8C4F-$8C56
; data: $8D5E-$8D5E
; data: $8F0F-$8F0F
; data: $8F56-$8F56
; data: $8F9C-$8F9C
; data: $90E6-$90E6
; data: $913E-$913E
; data: $91C4-$91C4
; data: $9225-$9225
; data: $93C7-$93C7
; data: $93F7-$93F7
; data: $9409-$944E
; data: $94B3-$94B3
; data: $94B6-$94B6
; data: $9562-$95FF
; data: $9706-$9706
; data: $9709-$9709
; data: $98D3-$98D3
; data: $9ACA-$9ADB
; data: $9B38-$9B38
; data: $9D3C-$9D3C
; data: $9E1A-$9FB5
; data: $9FBD-$A40C
; data: $A4D6-$A4E6
; data: $A5DB-$A5FD
; data: $A6DC-$A6DC
; data: $A723-$A723
; data: $A75E-$A75E
; data: $A770-$A770
; data: $A992-$A99C
; data: $AA13-$AA13
; data: $AAB5-$AAB5
; data: $ABB0-$BEFF
; data: $BF78-$C037
; data: $C048-$C074
; data: $C098-$C0FF
; data: $C440-$C44E
; data: $C7E4-$C7E4
; data: $C817-$C822
; data: $CC5D-$CC6E
; data: $CCF2-$CCF4
; data: $CE70-$CE70
; data: $E4FC-$E609
; data: $E683-$E685
; data: $E68B-$E68D
; data: $E780-$E7A2
; data: $EA70-$EA70
; data: $EFE9-$EFF0
; data: $F41A-$F41A
; data: $F41D-$F41D
; data: $F504-$F504
; data: $F77F-$F78E
; data: $F8A0-$F8DF
; data: $FE85-$FEE6
; data: $FF3C-$FF3C
; data: $FFB3-$FFFF
;; The names of the 1571's DOS, 310654-05, $8000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; The bus's UNLISTEN command, $3F.
UNLSN = 63

;; The bus's UNTALK command, $5F.
UNTLK = 95

READ = 128

;; The jobs' headers, two bytes a buffer: track, sector.
HDRS = $06

;; Each drive's disk ID, two bytes.
DSKID = $12

HEADER = $16

;; The GCR format: the offset of the next header to write in the header buffer. Shares its byte with INFO.
FMHDPT = $1B

INFO = $1B

;; Each drive's disk-changed flag, set when the write-protect sense changes.
WPSW = $1C

;; The write-protect sense at the last interrupt.
LWPT = $1E

;; The drive's state: bit 7 accelerating, 6 stepping, 5 motor running, 4 running out.
DRVST = $20

;; The head's track; the next byte is the serial speed flag, 0 for the slow (VIC-20) timing.
DRVTRK = $22

;; The last MFM ID field read: track, side, sector, size.
MFMHDR = $24

STAB = $24

;; The buffer being encoded to GCR, kept while BUFPNT moves.
SAVPNT = $2E

;; The job's buffer pointer.
BUFPNT = $30

;; The job's header pointer in HDRS.
HDRPNT = $32

;; The next GCR byte's index in the buffer being converted.
GCRPNT = $34

;; The motor run-out's second count, 6, so the motor stops after 255 x 6 interrupts.
ACLTIM2 = $35

;; The next binary byte's index in the buffer being converted.
BYTCNT = $36

;; The fast serial bus's state: bit 7 an error to hand the host, bit 6 the host talks fast, bit 2 the handshake
;; clock's state, bit 0 the fast load's first block.
FASTSR = $37

;; The block ID read from a block's first byte.
BID = $38

;; The header's ID byte, $08.
HBID = $39

;; A data block's checksum.
CHKSUM = $3A

SWITCH = $3B

;; The GCR format: bit 7 set until the motor's speed has been measured. Shares its byte with SWITCH.
TSTTRK = $3B

;; The MFM interleave, 5 after reset, set by the burst interleave command.
CPMIT = $3C

DRIVE = $3D

;; The drive whose motor is on, $FF for none.
CDRIVE = $3E

;; The job queue entry being served.
JOBN = $3F

;; The track of the job being served.
TRACC = $40

;; The job to seek for next.
NXTJOB = $41

;; Its distance from the head in tracks.
NXTRK = $42

;; The sectors on the job's track; for MFM, the sector being worked on.
SECTR = $43

;; The MFM sector size's high byte, its pages. Shares its byte with WORK.
MFMSIZ_HI = $44

WORK = $44

JOB = $45

;; The byte to hand the host over the fast serial bus: a status, a parameter. Shares its byte with the old
;; controller's CTRACK.
CTL_DAT = $46

;; The data block's ID byte, $07.
DBID = $47

;; The motor's interrupt count, to come up to speed or to run out.
ACLTIM = $48

;; The stack pointer at the controller's start.
SAVSP = $49

;; The half-track steps left, signed.
STEPS = $4A

;; A controller work byte: the stepper phase, headers left.
TMP = $4B

;; The best job's distance in sectors.
CSECT = $4C

;; The first sector the head can still serve.
NEXTS = $4D

;; The page GCR decoding continues in.
NXTBF = $4E

;; The index it continues at.
NXTPNT = $4F

;; Set while the buffer holds GCR.
GCRFLG = $50

;; The track being formatted, $FF for none.
FTNUM = $51

;; Four binary bytes for GCR conversion.
BTAB = $52

;; Eight bytes for GCR conversion.
GTAB = $56

AS = $5E

;; The MFM state: bit 7 set once an MFM command has run, the low bits an error code (the book says the last CP/M
;; error). Shares its byte with AS.
DKMODE = $5E

AF = $5F

;; The job code the MFM routines and the fast load give the controller. Shares its byte with AF.
CTL_CMD = $5F

;; The steps left in the stepper's phase. Shares its byte with MINSEK.
ACLSTP = $60

;; The lowest sector number on the MFM track.
MINSEK = $60

;; The highest sector number on the MFM track. Shares its byte with RSTEPS.
MAXSEK = $61

;; The stepper's run steps at full speed.
RSTEPS = $61

;; The stepper's next routine, two bytes.
NXTST = $62

;; The MFM head's current track. Shares its byte with MINSTP.
CUR_TRK = $64

;; The fewest steps the stepper accelerates for.
MINSTP = $64

;; The NMI's vector, which UI jumps through.
VNMI = $65

;; The track a burst or MFM command asks for.
CMD_TRK = $67

;; Non-zero to stop a changed disk being initialized automatically.
AUTOFG = $68

;; The interleave the free-block search uses for a file's next block.
SECINC = $69

;; A failed job's recovery count and flags.
REVCNT = $6A

;; A pointer to the U commands' vectors, UBLOCK.
USRJMP = $6B

;; A pointer into the BAM: a track's entry, or the side 1 free counts.
BMPNT = $6D

;; The first temporary byte, the same as TEMP.
T0 = $6F

TEMP = $6F

;; The second temporary byte.
T1 = $70

;; The third temporary byte.
T2 = $71

;; The fourth temporary byte.
T3 = $72

;; The fifth temporary byte.
T4 = $73

IP = $75

;; The drive's LISTEN command, $20 plus the device number.
LSNADR = $77

;; The drive's TALK command, $40 plus the device number.
TLKADR = $78

;; Set while the drive is a listener.
LSNACT = $79

;; Set while the drive is a talker.
TLKACT = $7A

;; Set while the error recovery has the head off track (micro-stepping), so stepping out does not stop at the track 0
;; sensor.
ADRSED = $7B

;; Set when ATN needs serving.
ATNPND = $7C

;; Set while serving ATN.
ATNMOD = $7D

;; The first track of the last program loaded.
PRGTRK = $7E

;; The drive the DOS is working on.
DRVNUM = $7F

TRACK = $80

SECTOR = $81

;; The channel being worked on.
LINDX = $82

SA = $83

;; The secondary address byte as received.
ORGSA = $84

DATA = $85

R0 = $86

R1 = $87

R2 = $88

R3 = $89

R4 = $8A

RESULT = $8B

ACCUM = $8F

;; A pointer into a buffer: a directory entry, a side sector.
DIRBUF = $94

;; The first MFM sector read, to tell when the track has gone round.
CMD_SEC = $96

;; The MFM sectors per track.
CPMSEK = $97

CONT = $98

;; Each buffer's pointer, seven of them: data buffers, command, error.
BUFTAB = $99

CB = $A3

;; A relative channel's record number, low byte.
RECL = $B5

;; A relative channel's record number, high byte.
RECH = $BB

RS = $C7

;; The file name being set up.
F1PTR = $D3

;; The position within the record.
RECPTR = $D4

;; The side sector that lists the record's block.
SSNUM = $D5

;; The block pointer's index in that side sector.
SSIND = $D6

;; The place of the wanted byte of the record in its block (FNDREL).
RELPTR = $D7

;; Each name's directory sector.
ENTSEC = $D8

;; Each name's entry offset in it.
ENTIND = $DD

;; Each name's drive, bit 7 for a default.
FILDRV = $E2

;; Each name's pattern flag, then its entry's type byte.
PATTYP = $E7

;; Each channel's ready state.
CHNRDY = $F2

;; 0 when the last byte was the last.
EOIFLG = $F8

;; The buffer whose job is set up or waited for.
JOBNUM = $F9

;; Each drive's not-ready flag; its second byte is $0100, so code indexes it absolutely.
NODRV = $FF

;; The stack page; its top holds a block's GCR beyond 256.
OVRBUF = $0100

;; Each drive's format letter from the BAM.
DSKVER = $0101

;; $80 when the side 1 BAM was read, 0 if it failed.
DSIDE = $01AF

;; The result of the last WD1770 command; below 2 for success.
MFMCMD = $01B0

SIDE = $01B1

;; The side the GCR format works on, 0 or 1.
FMTSID = $01B2

;; Non-zero to skip the verify after a write (U0>V1); 0 to verify.
VERTOG = $01B3

;; Non-zero when the side 1 BAM must be read again.
SWAPFG = $01B4

;; The command channel's text.
CMDBUF = $0200

;; The command's index in CMDTBL.
CMDNUM = $022A

;; Each secondary address's channel.
LINTAB = $022B

;; Each channel's next byte.
CHNDAT = $023E

;; Each channel's last byte's position.
LSTCHR = $0244

TYPE = $024A

;; The length of the name being moved.
STRSIZ = $024B

;; OPEN's secondary address, kept.
TEMPSA = $024C

CMD = $024D

;; The free-block search's last sector.
LSTSEC = $024E

;; The buffers in use, a bit each.
BUFUSE = $024F

;; Each drive's BAM-changed flag.
MDIRTY = $0251

;; The directory search's last match.
ENTFND = $0253

;; Set while the directory is read as a file.
DIRLST = $0254

;; Set when a command is waiting.
CMDWAT = $0255

;; The free channels, a bit each.
LINUSE = $0256

;; The active buffer's slot.
LBUSED = $0257

REC = $0258

;; The first side sector's track.
TRKSS = $0259

;; Its sector.
SECSS = $025A

;; The last job of each buffer.
LSTJOB = $025B

;; Each channel's directory sector.
DSEC = $0260

;; Each channel's directory entry offset.
DIND = $0266

;; The error LED's flash count, and the held error: nonzero when a command's error is still to be reported (ENDCMD,
;; the relative read and write).
ERWORD = $026C

;; The LED bit to flash.
ERLED = $026D

;; The last program's drive.
PRGDRV = $026E

;; The last program's first sector.
PRGSEC = $026F

;; The write channel.
WLINDX = $0270

;; The MFM sector size's low byte. Shares its byte with RLINDX.
MFMSIZ_LO = $0271

;; Two bytes, a block count.
NBTEMP = $0272

;; The command's length.
CMDSIZ = $0274

CHAR = $0275

LIMIT = $0276

;; The names before the equals sign.
F1CNT = $0277

;; The names in all.
F2CNT = $0278

;; The first name after the equals sign.
F2PTR = $0279

;; Each name's start in the command buffer.
FILTBL = $027A

;; Each name's file's first track.
FILTRK = $0280

;; Each name's file's first sector.
FILSEC = $0285

;; Counts the wildcards in a name.
PATFLG = $028A

IMAGE = $028B

;; The drives still to search.
DRVCNT = $028C

;; Set while the search goes on to the other drive.
DRVFLG = $028D

;; The last drive used without error.
LSTDRV = $028E

FOUND = $028F

;; The directory sector being searched.
DIRSEC = $0290

;; The first free entry's sector.
DELSEC = $0291

;; The first free entry's offset.
DELIND = $0292

;; 0 at the directory's last block.
LSTBUF = $0293

INDEX = $0294

;; The entries left in the sector.
FILCNT = $0295

;; The type a search must match.
TYPFLG = $0296

MODE = $0297

;; Set to return a job's error instead of reporting it.
JOBRTN = $0298

;; The recovery's next head offset entry.
EPTR = $0299

;; The recovery's total head offset.
TOFF = $029A

;; Each drive's last BAM image.
UBAM = $029B

;; The tracks of the BAM images.
TBAM = $029D

BAM = $02A1

;; The interrupt's vector: IRQ (the old controller) or JIRQ (the 1571's).
IRQJMP = $02A9

;; The interrupts left before the motor stops after a disk change.
MTRCNT = $02AB

;; One past the last track: 36 single-sided, 71 double-sided.
MAXTRK = $02AC

;; BMPNT, kept by SAV_PNT.
SAVBM = $02AD

LOCK = $02AF

CHANNEL = $02B0

;; The directory line being built.
NAMBUF = $02B1

;; The error message buffer.
ERRBUF = $02D5

;; Non-zero to defer writing the BAM.
WBAM = $02F9

;; Each drive's free blocks, low byte.
NDBL = $02FA

;; Each drive's free blocks, high byte.
NDBH = $02FC

PHASE = $02FE

;; Buffer 0.
BUFF0 = $0300

;; Buffer 2.
BUFF2 = $0500

CNT = $0620

NUM = $0621

;; The format's header read tries left.
TRYS = $0623

;; The format's track length.
TRAL = $0624

;; The format's sector gap.
DTRCK = $0626

;; The format's leftover bytes.
REMDR = $0627

SECT = $0628

PB = $1800

;; VIA 1's port A with handshake: reading it clears the port A interrupt flag.
PA1 = $1801

;; VIA 1's port B direction register.
DDRB1 = $1802

;; VIA 1's port A direction register.
DDRA1 = $1803

;; VIA 1's timer 1, low byte.
T1LC1 = $1804

;; VIA 1's timer 1, high byte.
T1HC1 = $1805

;; The same register as T1HC1.
TIMER1 = $1805

;; VIA 1's timer 1 latch, low byte.
T1LL1 = $1806

;; VIA 1's timer 1 latch, high byte.
T1HL1 = $1807

;; VIA 1's auxiliary control register.
ACR1 = $180B

;; VIA 1's peripheral control register.
PCR1 = $180C

;; VIA 1's interrupt flags.
IFR1 = $180D

;; VIA 1's interrupt enable register.
IER1 = $180E

;; VIA 1's port A: bit 0 track 0 (0 on track 0), 1 fast bus direction, 2 side, 5 2 MHz, 7 byte ready.
POTA1 = $180F

;; VIA 2's port B, read to clear the byte ready latch.
BYT_CLR = $1C00

;; VIA 2's port B: stepper, motor, LED, write protect, density, sync.
DSKCNT = $1C00

;; The same register as DSKCNT, for the LED.
LEDPRT = $1C00

;; VIA 2's port A, the GCR byte.
DATA2 = $1C01

;; VIA 2's port B direction register.
DDRB2 = $1C02

;; The same register as DDRB2, for the LED.
LEDOUT = $1C02

;; VIA 2's port A direction register.
DDRA2 = $1C03

;; VIA 2's timer 1, low byte.
T1LC2 = $1C04

;; VIA 2's timer 1, high byte.
T1HC2 = $1C05

;; VIA 2's timer 1 latch, low byte.
T1LL2 = $1C06

;; VIA 2's timer 1 latch, high byte.
T1HL2 = $1C07

;; VIA 2's auxiliary control register.
ACR2 = $1C0B

;; VIA 2's peripheral control register.
PCR2 = $1C0C

;; VIA 2's interrupt flags.
IFR2 = $1C0D

;; VIA 2's interrupt enable register.
IER2 = $1C0E

;; The WD1770's command and status register.
WDSTAT = $2000

;; The WD1770's track register.
WDTRK = $2001

;; The WD1770's sector register.
WDSEC = $2002

;; The WD1770's data register.
WDDAT = $2003

;; The CIA's timer A, low byte: the fast serial bus's clock.
TIMA_L = $4004

;; The CIA's timer A, high byte.
TIMA_H = $4005

;; The CIA's serial data register.
SDR = $400C

;; The CIA's interrupt control register.
ICR = $400D

;; The CIA's control register A.
CRA = $400E

;; The ROM signature's low byte, at $8000.
SIGNATURE_LO = $8000

;; The ROM signature's high byte, at $8001.
SIGNATURE_HI = $8001

;; The U0 command, reached by a jump from USER: the burst command dispatcher. With a command of three or more
;; characters, the third (the burst command byte) goes to SWITCH, and its low five bits pick a handler from CMDTBB and
;; a job code or flag byte from CMDCTL, which replaces the command byte in CMDBUF. In 1541 mode (1 MHz) only entry 30,
;; the U0> utility commands, is taken; every other command, and a plain U0, falls to REALUS. FASTSR's bits 2 and 4 are
;; cleared before the handler runs. In -03 the handler was entered by a plain JMP (IP), so it returned straight to the
;; command level without ENDCMD; -05 calls it through PTCH65, which ends with ENDCMD.
BURST_ROUTINES = $8030

BURST_ROUTINES_DISPATCH = $8056

;; Points USRJMP back at UBLOCK, the ROM's table of user command vectors, and returns: what a plain U0 does, as on the
;; 1541, and what any burst command does in 1541 mode.
REALUS = $8065

UNUSED = $806D

;; One byte per burst command index 0-31 (the command byte's low five bits), stored over CMDBUF+2 before the handler
;; runs and passed to it in A: a job code with bit 0 for the drive (READ $80, WRITE $90, SEEK $B0, $F0 for format),
;; which FSTRD and FSTWRT put in CMD and which STBRET issues again when it retries a failed job. Query disk format has
;; SEEK ($B0) and the fast load READ ($80); the other slots hold just the drive bit.
CMDCTL = $806E

;; The burst command handlers, one word per command index 0-31: read, write, inquire disk, format, interleave, query
;; disk format, inquire status and backup, each for drive 0 and drive 1 (drive 1 of read, write, seek and query gets
;; NDKRD or NDKWRT, the no-drive answer), first with bit 4 clear and then with it set. Index 30 is CHGUTL (the U0>
;; utilities) and 31 is FSTLOAD. The -03 jump table at $BF00 has a JMP CMDTBB, a jump into this data; -05 replaced it
;; with LDA CMDTBB.
CMDTBB = $808E

;; The 1571-mode ATN handler, reached from PTCH30 when the drive runs at 2 MHz; the 1541-mode one is ATNSRV. It does
;; what the 1541's ATN service does (resets the stack, acknowledges ATN, takes the bus commands with JACPTR, closes a
;; channel on a CLOSE secondary address), with these additions: the fast serial port is set to input, and UNLISTEN and
;; UNTALK clear the fast-host flag (FASTSR bit 6). When ATN ends, a listener whose host has said it is fast first
;; answers with REQFST, then listens with JLISTEN; a talker talks with JTALK, with JSLOWD delays around it for slower
;; hosts. It never returns.
JATNSRV = $80CE

JATNSRV_WAIT_CLK_HIGH = $80F1

A3 = $80FA

A4 = $810D

A6 = $811B

A5 = $811E

A7 = $812C

A10 = $813A

A8 = $8155

;; The point where ATN has ended: clears ATNMOD, releases the ATN acknowledge and goes on as listener, talker, or to
;; JILERR. PTCH45 jumps here in 1571 mode.
A2 = $815A

A14 = $8171

A12 = $8177

A13 = $818A

;; A byte under ATN that is none of the drive's addresses nor a secondary address: releases every bus line (PB = $10
;; keeps only the ATN acknowledge) and waits for ATN to end.
A11 = $818D

;; Waits for ATN to be released, then goes to A2.
A9 = $8192

;; Tells a C128 that this drive is fast: waits for the host to release CLK, switches the fast serial port to output
;; and shifts out a $00 byte, then waits for it to be sent and switches back to input (falls into SLOWB and SPINP).
;; Called by JATNSRV before listening when the host has sent a fast byte under ATN.
REQFST = $8199

;; Waits for the 6526 to finish shifting out a byte (its serial-port interrupt flag), then falls into SPINP.
SLOWB = $81AB

SLOWB_WAIT_SENT = $81AD

;; Turns the fast serial bus around to input: the 6526's serial port to input (CRA bit 6 clear), the bus driver
;; direction in VIA 1 (POTA1 bit 1 clear), then enables the 6526 serial-port interrupt and clears any pending one.
;; Interrupts are masked inside and the caller's flags are restored. In -03 it wrote $84 to ICR, which enables the
;; time-of-day alarm interrupt rather than the serial-port one ($88, -05).
SPINP = $81B2

;; Turns the fast serial bus around to output: the bus driver direction (POTA1 bit 1 set) and the 6526's serial port
;; to output (CRA bit 6 set), then disables the serial-port interrupt and clears any pending one. Interrupts are
;; masked inside and the caller's flags are restored.
SPOUT = $81CE

;; The drive as talker in 1571 mode, the counterpart of the 1541's TALK: sends the bytes of the channel the secondary
;; address names, getting each next byte with GET, until ATN comes or the channel has nothing ready. For each byte it
;; first does the ready/EOI handshake on DATA as the 1541 does; if the listener has already released DATA when the
;; drive releases CLK, it waits for the EOI-style acknowledge (DATA pulled, then released) before going on, which the
;; listing describes as a fix for verify errors. Then, to a fast host (FASTSR bit 6), the byte is shifted out by the
;; 6526 in one go; to a slow one it is clocked out bit by bit, with JSLOWER delays and, unless the UI- flag DRVTRK+1
;; is set, JSLOWD delays for the host. DATA low before a bit means a frame error (JFRMERR). In -03 the slow loop
;; branched back to the next bit, without clocking the current one and without counting it, whenever DRVTRK+1 was set:
;; it looks as if the drive would hang sending to a slow host after UI-. -05 only skips the JSLOWD delay, as intended.
;; In: SA = the secondary address, as FNDRCH takes it
JTALK = $81EA

JTALK_NEXT_BYTE = $81F0

JTALK_RETURN = $81F6

JTALK_SEND_BYTE = $81F7

JTALK_WAIT_LISTENER_READY = $8206

JTALK_EOI_WAIT_DATA_HIGH = $8218

JTALK_EOI_WAIT_ACK = $8222

JTALK_START_BYTE = $822C

JTALK_FAST_WAIT_SENT = $8258

JTALK_SLOW = $8276

JTALK_SLOW_BIT = $827A

JTALK_SLOW_SET_BIT = $8281

JTALK_SEND_ONE = $8291

JTALK_BIT_SETTLE = $8294

JTALK_CLOCK_BIT = $829E

JTALK_BIT_DONE = $82AB

JTALK_WAIT_ACCEPT = $82B2

JTALK_FRAME_ERROR = $82C4

;; Receives one byte as listener in 1571 mode, the counterpart of the 1541's ACPTR. It waits for the talker to release
;; CLK, releases DATA, waits for the line, then starts VIA 1 timer 1 for the EOI timeout: a talker that does not pull
;; CLK before it runs out sends EOI, which is acknowledged by a DATA pulse and clears EOIFLG. Bits are then shifted in
;; low first on each CLK release, but if the 6526's serial-port flag shows that a whole byte arrived on the fast bus,
;; that byte is taken from SDR instead. JATNSRV enters at JACPTR+3, skipping the read of ICR that clears a pending
;; fast byte. In -03 the timer's high byte was loaded with 1 (about 128 microseconds at 2 MHz); -05 loads 2 through
;; PTCH59 (about 256 microseconds, as on the 1541).
;; Out: A = the byte, DATA = the byte, EOIFLG = 0 when the byte came with EOI
JACPTR = $82C7

JACPTR_WAIT_CLK_HIGH = $82CE

JACPTR_WAIT_DATA_HIGH = $82DD

JACPTR_WAIT_CLK_OR_EOI = $82E5

JACPTR_EOI = $82F8

JACPTR_EOI_PULSE = $82FD

JACPTR_EOI_WAIT_CLK = $8303

JACPTR_NEXT_BIT = $8311

JACPTR_RECEIVE = $8311

JACPTR_SLOW_BIT = $8326

JACPTR_WAIT_CLK_LOW = $832E

JACPTR_DONE = $833C

;; The drive as listener in 1571 mode, the counterpart of the 1541's LISTEN: receives each byte with JACPTR and gives
;; it to PUT for the channel the secondary address names. With no write channel ready and a secondary address that is
;; not an OPEN ($Fx) it goes to JILERR. It never returns; ATN ends it.
;; In: SA = the secondary address, ORGSA = the whole secondary address byte
JLISTEN = $8342

JLISTEN_CHECK_OPEN = $834D

JLISTEN_ACCEPT = $8358

;; Frame error on the bus: clears FASTSR (so the host counts as slow again), then falls into JILERR.
JFRMERR = $8362

;; Releases every bus line (PB = 0) and falls into XIDLE.
JILERR = $8366

;; Turns the fast serial port to input with SPINP and goes to the idle loop (IDLE).
XIDLE = $836B

;; Burst command 0, read: reads sectors from track CMDBUF+3 starting at sector CMDBUF+4, CMDBUF+5 of them, and for
;; each sends a status byte and then the 256 bytes over the fast bus with the clock handshake (HSKRD). The switches in
;; SWITCH: bit 7 set sends no data, bit 6 set ignores errors, bit 5 set only sends the buffer at $0300 again without
;; reading. An MFM disk (DKMODE bit 7) goes to MFM command 9 through PRCMD. If the disk has been changed since it was
;; logged in (IFR1 bit 0) the status is $0B. GCR sectors after the first are read with the next sector given by SEKTR,
;; and an optional CMDBUF+6 moves the head to a next track at the end (CHKSEE).
;; In: A = the job code from CMDCTL
FSTRD = $8371

;; Drive 1 asked for (the 1571 has none): status %01001111, drive 1 and no drive present, then FAIL. It handles drive
;; 1 of read, seek, query disk format and inquire status; write has NDKWRT, and drive 1 of format, interleave and
;; backup go to the same handlers as drive 0.
NDKRD = $837F

FAIL = $8381

;; Sends the status byte with STATQY, then FINAL.
;; In: X = controller status
FINBAD = $8384

FINAL = $8387

;; Reports a controller error on the error channel: ERROR with the status's low four bits for job 0. It does not
;; return.
;; In: X = controller status
EXBAD = $838C

;; Burst read once the disk-change check has passed: turns the fast port to output, and sends MFM disks to PRCMD.
FRD_00 = $8394

;; Burst read of a GCR disk: initialises the drive if needed (AUTOI) and runs the sector loop.
RDGCR = $83A0

FRD_01 = $83A3

IGERR = $83C9

BFONLY = $83D0

FRD_02 = $83D2

NOTRAN = $83DD

EXRD = $83E8

;; Burst command 1, write: takes 256 bytes from the host for each sector (the drive toggles CLK for each byte and the
;; 6526 shifts it in to $0300), writes it to track CMDBUF+3 at the sector CMDBUF+4 with a WRITE job, then sends a
;; status byte and waits for the host's clock answer (BURST). Repeats for CMDBUF+5 sectors with the next sector from
;; SEKTR, then CHKSEE. SWITCH bit 7 set takes no data from the host, bit 6 ignores errors, bit 5 receives the data but
;; does not write it. MFM disks go to MFM command 10 through PRCMD. A changed disk (IFR1 bit 0) still takes the host's
;; data and then fails with status $0B.
;; In: A = the job code from CMDCTL
FSTWRT = $83EC

;; Burst write for drive 1: remembers the no-drive status %01001111 in CTL_DAT and sets SWITCH bit 3, so that the
;; host's data is still received before the write fails with that status.
NDKWRT = $83F8

FWRT_0 = $8402

WRTGCR = $840B

FWRT_1 = $8412

FWRT_2 = $8415

FWRT_4 = $8420

FWRT_3 = $8428

NOTRX = $843B

NOTRX0 = $844D

NOWRT = $8479

FWRT_5 = $8484

FWRT_6 = $8487

;; Burst command 2, inquire disk: logs a disk in. It first tries MFM command 5 (read address) through PRCMD; if that
;; succeeds the disk is MFM. Otherwise DKMODE is set to GCR, drive 0, and a SEEK job is run on job 0, which reads a
;; header of the disk. Either way the status goes to the host as a burst status byte (FAIL), and an error ends at
;; EXBAD. Writing 1 to IFR1 clears the disk-change flag. Also called by QUERDK. In -03 the SEEK job's track (HDRS) was
;; left as it was; -05 sets it to 1 in PTCH0C.
FSTSEK = $848B

FSTSEK_NO_DRIVE = $84B2

FSTSEK_REPORT = $84B4

;; Burst command 3, format: with CMDBUF+3 bit 7 set it formats MFM through PRCMD command 8. Otherwise it formats GCR
;; without writing a BAM or directory: the ID from CMDBUF+4 and CMDBUF+5, channels 1 to 14 closed, the format job run
;; from track 1 with JOBRTN set, so its error comes back instead of being reported. The result goes into DKMODE (no
;; status byte is sent) and an error ends at EXBAD. In -03 the format was called through PTCH42 directly; -05 goes
;; through PTCH55, which also sets FTNUM and lights the LED during the format.
FSTFMT = $84B7

FSTFMT_GCR = $84C8

FSTFMT_NO_DRIVE = $84E9

;; Burst command 4, soft interleave: with SWITCH bit 7 set it sends the current interleave CPMIT to the host as one
;; burst byte; otherwise it sets CPMIT from CMDBUF+3, or with no such byte gives 31 SYNTAX ERROR. CPMIT is the step
;; SEKTR uses between sectors of a multi-sector burst read or write. The listing and the User's Guide put the
;; interleave in byte 04; the code reads byte 03.
CPMINT = $84F1

CPMINT_SET = $8500

CPMINT_STORE = $8511

;; Burst command 5, query disk format: logs the disk in with FSTSEK, which sends the first status byte. For an MFM
;; disk it then builds the track's sector table (PRCMD command 13), finds the lowest and highest sector (MAXMIN) and
;; the hard interleave (FN_INT), and sends a second status byte followed, when there was no error, by the number of
;; sectors, the logical track, the lowest sector, the highest sector and the interleave. A GCR disk gets only the
;; first status byte. New in -05 (PTCH63): with SWITCH bit 5 set the sector table itself (CPMSEK bytes from CMDBUF+11)
;; follows. When the sector table could not be built, the error path pulls a byte that was never pushed; it is
;; harmless, because EXBAD does not return.
QUERDK = $8517

QUERDK_SEND_STATUS = $8532

QUERDK_RETURN = $8566

QUERDK_ERROR = $8567

;; Burst command 6, inquire status: with SWITCH bit 7 clear the status is written (WRSTAT); with it set the status
;; byte DKMODE is sent (STATQY), and with bit 6 also set a changed disk (IFR1 bit 0) first turns its low four bits
;; into $0B.
INQST = $856B

;; Sends DKMODE to the host as a burst status byte, clears ERWORD, turns the fast port back to input and enables
;; interrupts. Used by FAIL (through FINBAD) and by the status query INQST; successful reads, writes and queries send
;; their status with HSKRD instead.
STATQY = $8581

;; The end of STATQY: turns the fast port to input, enables interrupts and returns.
EXCHNL = $8591

;; Enables interrupts and returns.
EXCHN2 = $8594

;; Inquire status with SWITCH bit 7 clear: sets DKMODE from CMDBUF+3, and with SWITCH bit 6 set also clears the
;; disk-change flag (writes 1 to IFR1), so that the disk counts as logged in.
WRSTAT = $8596

WRSTAT_RETURN = $85A4

;; Burst command 7, backup: not implemented. Puts the syntax status $0E in DKMODE and gives 31 SYNTAX ERROR.
DUPLC1 = $85A5

;; After a multi-sector burst read or write of a GCR disk, moves the head to the optional next track in CMDBUF+6, if
;; the command has seven bytes, so that the next command finds it already there. DRVTRK takes the new track, and
;; CUR_TRK and CMD_TRK are set from the current track (HDRS) and the new one, with 35 added or taken away when the
;; move crosses sides so that the step count is by cylinder; SEKE then steps the head.
CHKSEE = $85AF

CHKSEE_FROM_SIDE0 = $85DC

CHKSEE_STEP = $85E5

CHKSEE_RETURN = $85E8

;; ORs a controller status into DKMODE with its low four bits cleared (a status of %01001111 also sets bit 6), and
;; leaves the result in CTL_DAT ready to send.
;; In: X = controller status
;; Out: A = DKMODE, CTL_DAT = DKMODE
UPINST = $85E9

;; HSKRD's ATN check: calls TSTATN, which does not return if ATN is pulled, then waits on.
HSKTST = $85F6

;; Sends CTL_DAT to the host over the fast bus with the burst handshake: waits (checking ATN) until the host's CLK
;; differs from the state remembered in FASTSR bit 2, then shifts the byte out of the 6526 (HSKSND). The port must
;; already be set to output (SPOUT).
;; In: CTL_DAT = the byte
HSKRD = $85F9

HSKRD_WAIT_CLOCK = $85F9

;; HSKRD's send: writes CTL_DAT to SDR, flips FASTSR bit 2 to the new clock state, and waits for the 6526 to finish
;; shifting. In -05 this goes through PTCH68, which does the same with interrupts masked.
HSKSND = $860B

HSKSND_WAIT_SENT = $8618

;; Advances the burst command's sector CMDBUF+4 by the soft interleave CPMIT, wrapping round the number of sectors on
;; track CMDBUF+3 (from NUM_SEC; side-1 tracks 36-70 count as 1-35), and sets CTL_CMD to FREAD so the next sector is
;; read without seeking.
;; Out: CTL_CMD = FREAD
SEKTR = $861E

SEKTR_SECTORS = $8627

;; SEKTR when the sum is exactly the highest sector number: keeps it.
OKSEC = $8641

;; SEKTR's end: stores the new sector in CMDBUF+4.
GTSEC = $8643

;; Runs the job already in JOBS for job JOBNUM (STBCTL) with interrupts allowed; on an error it retries once with
;; error recovery through STBRET. Used by the fast loader.
;; Out: X = the job's status
STBCTR = $864B

STBCTR_RETURN = $865B

;; Runs the job already in JOBS for job 0 like STBCTR, with the activity LED on while it runs.
;; Out: X = the job's status
STBCTT = $865E

STBCTT_LED_OFF = $8675

;; Retries a failed job with error recovery: JOBRTN = $FF, then the command from CMDBUF+2 again into CTL_CMD, CMD,
;; LSTJOB and the job's queue entry, run with STBCTL and finished with WATJOB.
;; In: X = job number
;; In -03 the retry was always put into job 0's slot (JOBS) rather than job X's, which is wrong for the fast loader's
;; job.
STBRET = $8683

;; BURST's ATN check: calls TSTATN, then waits on.
BURTST = $869D

BURST = $86A0

BURST_WAIT_CLOCK = $86A0

;; Setup flags for each MFM controller command, indexed by command number 0-14 and read by PRCMD. From bit 7 down:
;; load CMD_TRK from the command's track byte, load SECTR from its sector byte, refuse the job if the disk is write
;; protected, start the motor, seek, wait for the motor to reach speed, seek by reading a header, and (bit 0) let the
;; caller handle errors instead of jumping to EXBAD.
CMDINF = $86B9

;; Address table of the 15 MFM controller commands: reset, restore, write-protect status, set track counters,
;; reserved, read address, seek, format track, format disk, read sector, write sector, verify written sector, verify
;; formatted sector, build sector table, and disk-present test.
CMDJMP = $86C8

;; Runs MFM controller command A: marks DKMODE as MFM, performs the preparation steps that CMDINF selects for the
;; command (track and sector, write-protect check, motor, seek, spin-up wait, side select, logical seek), calls the
;; command through CMDJMP and then starts the motor turn-off delay. Called by the burst read, write, seek, format and
;; query commands and through the jump table at $BF00. On entry: the command's parameters are in CMDBUF and SWITCH
;; holds its switch byte. If the command's CMDINF bit 0 is clear and it ended with an error, PRCMD does not return but
;; leaves through EXBAD.
;; In: A = command number 0-14
;; Out: X = MFMCMD, carry = clear when MFMCMD is below 2 (no error)
PRCMD = $86E6

PRC00 = $86FD

PRC01 = $8706

PRC02 = $871B

PRC03 = $8722

PRC04 = $8729

PRC05 = $8730

PRC06 = $873A

PRC07 = $875F

PRC08 = $8760

;; Jumps through TEMP, so that PRCMD can JSR to the command it has looked up.
DO_THE_COMMAND = $8761

;; Turns the spindle motor on by setting bit 2 of DSKCNT, with interrupts masked. Interrupt and other flags are kept.
MOTON = $8764

;; Turns the spindle motor off by clearing bit 2 of DSKCNT, with interrupts masked. Interrupt and other flags are
;; kept.
MOTOFF = $8770

;; Turns the drive's activity LED on by setting bit 3 of DSKCNT, with interrupts masked.
LED_ON = $877C

;; Turns the drive's activity LED off by clearing bit 3 of DSKCNT, with interrupts masked.
LED_OFF = $8788

;; Starts the motor for an MFM command. If DRVST says the motor is accelerating it does nothing; if it is running or
;; in its turn-off delay it marks the drive ready again ($20); if it is off it starts it through TURNON with CDRIVE =
;; 0. In -03 the routine instead started the motor itself (CDRIVE from bit 0 of the command's drive byte, DRVST = $A0)
;; whenever DRVST was not exactly $20, so a motor in its turn-off delay had to accelerate again, and it always reset
;; ACLTIM to $32.
STMTR = $8794

STMTR_EXIT = $87A2

STMTR_TURN_ON = $87A4

;; Waits, with interrupts enabled so the motor timer keeps running, until DRVST says the drive is up to speed ($20).
WTMTR = $87B0

WTMTR1 = $87B2

;; Seeks the head to track CMD_TRK by stepping in or out half a track at a time, then lets it settle for 16 ms. Also
;; command 6 of CMDJMP. Runs with interrupts enabled for the motor timing.
;; In: CMD_TRK = wanted track, CUR_TRK = current position in half tracks
;; Out: CUR_TRK = 2 * CMD_TRK
SEKE = $87BA

SEKLOP = $87C3

SEKDN = $87CC

SEKUP = $87D2

SEKDUN = $87D8

SEKRTN = $87DD

;; Steps the head one half track inward: adds 1 to CUR_TRK and puts its low two bits on the stepper phases.
STIN = $87DF

;; Steps the head one half track outward. It first reads the track-0 sensor (bit 0 of POTA1) 99 times, two reads at a
;; time; if the sensor reads steadily active and the stepper phases are 0, the head is at track 0 and it sets CUR_TRK
;; to 0 without stepping.
STOUT = $87E7

STOUT_POLL_TRACK0 = $87E9

STOUT_SENSOR_ON = $87FC

STOUT_NEXT_POLL = $87FE

STOUT_STEP_OUT = $880F

;; Stores A in CUR_TRK, writes its low two bits to the stepper phase bits of DSKCNT and waits 6 ms.
STPFIN = $8814

;; Waits about Y milliseconds by calling ONEMS Y times.
;; In: Y = number of milliseconds
XMS = $8829

;; Busy-waits about 1 ms at 2 MHz. In -03 A started at 0 instead of $6F, which made the wait about a quarter longer.
ONEMS = $8830

ONEMS1 = $8834

;; Turns the WD1770's CRC-error and record-not-found status bits into a controller job code through MFMER.
;; Out: X = job code, MFMCMD = job code
CVSTAT = $883C

;; Turns the LED on, sends command A to the WD1770 and waits until the chip reports busy, then waits a few more
;; microseconds through JSLOWER (the listing suspects a 1770 timing problem).
;; In: A = WD1770 command
STRTWD = $884E

STRTWD_WAIT_BUSY = $8859

;; Turns the LED off and waits until the WD1770 is no longer busy.
WAITDN = $8861

WAITDN_WAIT_IDLE = $8866

;; Advances the burst command's sector number to the next sector to transfer: adds CPMIT and wraps back into the range
;; MINSEK..MAXSEK. Used between sectors of a multi-sector MFM read or write.
;; In: CPMIT = sector step, MINSEK = lowest sector, MAXSEK = highest sector
SECTNX = $886C

SECTNX_STORE = $8884

;; Builds the format's interleaved sector table at CMDBUF+11 from the format command's parameters: starting sector
;; (low 6 bits of byte 3, also stored in MINSEK), interleave (byte 4) and number of sectors (byte 7). Sets CPMSEK and
;; MAXSEK. It catches only some unusable interleaves: positions of 32 or more or landing on the end slot too early;
;; other interleaves that reuse a slot are not detected.
;; Out: carry = set for an unusable interleave or starting sector
SECTCV = $8888

SECTOP = $889E

BD_INT = $88BE

SECLMO = $88CB

SECLES = $88D1

;; Verifies a freshly formatted track: reads every sector named in the sector table through CMDTWV and checks it holds
;; only the fill byte. MFMCMD, which holds the logical track number during a format, is saved and restored.
;; Out: carry = set if a sector failed
VERFMT = $88F0

VER_FM = $88F8

VER_00 = $8915

NO_TRK = $891A

;; If the burst read or write command gave its optional next-track byte (CMDSIZ at least 7), seeks to that track after
;; the transfer.
CHCSEE = $891B

;; Logical seek: reads a sector header to learn which track the head is on (setting CUR_TRK), restores to track 0 and
;; tries again if that fails, then seeks to CMD_TRK if the head is elsewhere. Keeps MFMCMD.
S_LOG = $892A

S_LOG_SEEK_TARGET = $8945

S_LOG_EXIT = $894F

;; Selects the head side given by bit 4 of SWITCH through SET_SIDE, with interrupts masked.
SEL_SID = $8954

;; Finds the lowest and highest sector numbers in the CPMSEK-entry sector table at CMDBUF+11 (as built by CMDTHI) and
;; stores them in MINSEK and MAXSEK. Called by the burst query-disk-format command.
MAXMIN = $8961

MINIM = $8966

NO_MIN = $896E

MAXIM = $8978

NO_MAX = $8980

;; Finds a track's hard interleave from the sector table at CMDBUF+11: counts how many positions after sector MINSEK
;; the sector MINSEK+1 comes, wrapping around. Called by the burst query-disk-format command after MAXMIN. If MINSEK+1
;; is not in the table (a track with one sector, or a missing sector) the search never ends.
;; Out: X = interleave, 0 for consecutive sectors
FN_INT = $8986

FN_000 = $898A

FN_001 = $8996

FNLOOK = $89A1

FN_002 = $89B2

;; Command 14: checks for a disk by watching the index-pulse status bit of the WD1770 for about 1.4 revolutions after
;; a seek-in-place command. Keeps TEMP.
;; Out: carry = clear if the index bit changed (a disk is turning), set if not
DISKIN = $89B3

DISKIN_WATCH_INDEX = $89D1

DISKIN_COUNT_DOWN = $89DE

DISKIN_PRESENT = $89E7

;; Command 0: resets the drive through DSKINT.
CMDZER = $89EC

;; Command 1, restore: sets the WD1770 track register and CMD_TRK to 0 and seeks there from an assumed position of 180
;; half tracks, so that STOUT steps until the track-0 sensor stops it.
CMDONE = $89EF

;; Command 2: returns the write-protect sense.
;; Out: A = nonzero if the disk is writable, 0 if it is write protected
CMDTWO = $89FD

;; Command 3: sets the wanted and current head positions directly.
;; In: Y = new CMD_TRK, X = new CUR_TRK in half tracks
CMDTHR = $8A03

;; Command 4: reserved, does nothing.
CMDFOR = $8A08

;; Command 5, read address: restores the head, checks a disk is present and reads the first sector header that comes
;; by through CMDFIV, then assumes the standard number of sectors for its size (CPMSEK and MAXSEK from NSECTK, MINSEK
;; = 1). With no disk it sets MFMCMD to $0D.
CMDFVE = $8A09

CMDFVE_NO_DISK = $8A20

;; Reads the next sector header with the WD1770's read-address command into MFMHDR (track, side, sector, size code and
;; two CRC bytes), converts the status, sets CUR_TRK from the header's track and falls into CONSEK.
;; Out: MFMCMD = job code, X = size code, CUR_TRK = 2 * header track
CMDFIV = $8A27

MSEEK1 = $8A37

MRCNF = $8A4A

MSEEK3 = $8A50

;; Sets MFMSIZ_LO and MFMSIZ_HI for sector size code A (MFMSIZ_LO is the last index on the final page, MFMSIZ_HI the
;; page count) and falls into ABRSK.
;; In: A = size code, 0-3 for 128-1024 bytes
;; Out: X = size code
CONSEK = $8A57

;; Rebuilds DKMODE from its MFM bit, the status in MFMCMD and the sector size code X shifted to bits 4-5.
ABRSK = $8A65

;; For each MFM size code: the index of the last byte on a sector's final page.
SECTLO = $8A72

;; For each MFM size code: how many pages a sector takes (128-byte sectors count as one).
SECTHI = $8A76

;; For each MFM size code: the code shifted into bits 4-5 for DKMODE.
SECKZZ = $8A7A

;; For each MFM size code: the standard number of sectors per track (26, 16, 9, 5), assumed by CMDFVE.
NSECTK = $8A7E

;; Controller job codes for the WD1770's CRC-error and record-not-found bits: OK (1), checksum error (9), sector not
;; found (2), and both together (3, treated as no address mark).
MFMER = $8A82

;; Command 7, format track: writes one MFM track with the WD1770's write-track command. With bit 6 of SWITCH set it
;; begins with an index mark (gap, sync, $C2 marks, $FC), otherwise with 60 gap bytes. Then for each sector it writes
;; the ID field (track from MFMCMD, side from bit 4 of SWITCH, sector from the table at CMDBUF+11, size code from byte
;; 5), gap 2, and a data field filled with the fill byte from byte 10, followed by a gap 3 from GAPMFM. After the last
;; of CMDBUF+7 sectors it writes gap bytes until the chip ends the track at the index.
;; Out: carry = set if the WD1770 stopped before the track was written
CMDSEV = $8A86

CMDSEV_INDEX_GAP = $8A91

CMDSEV_INDEX_SYNC = $8AA5

CMDSEV_INDEX_C2 = $8AB9

CMDSEV_INDEX_MARK = $8ACB

CMDSEV_GAP1 = $8ADD

;; Format-track path without an index address mark: 60 gap bytes before the first sector.
NO_IND = $8AF1

CMD7 = $8AF3

V6 = $8AF9

INNER = $8B05

MAIN7 = $8B07

CMD70 = $8B09

CMD71 = $8B1D

V1 = $8B23

CMD7N = $8B2F

CMD7F = $8B3E

CMD7E = $8B4E

CMD7E_SIDE_ONE = $8B61

CMD7D = $8B66

CMD7C = $8B76

V2 = $8B7C

CMD7B = $8B86

CMD72 = $8B97

CMD73 = $8BAB

V3 = $8BB1

CMD74 = $8BBF

CMD7A = $8BD1

CMD750 = $8BE5

V4 = $8BEB

CMD75X = $8BFE

CMD7FF = $8C02

CMD7FE = $8C1A

;; Pads the rest of the formatted track with gap bytes until the WD1770 stops.
FINMFM = $8C35

VFIN = $8C48

V5 = $8C4D

;; Gap 3 length for each MFM size code (7, 12, 23, 44 bytes); the smallest gaps that still work on a drive turning 2
;; percent fast.
GAPMFM = $8C4F

;; Default number of sectors per track for each MFM size code (26, 16, 9, 5), used by CMDEIG.
NUMSEK = $8C53

;; Command 8, format disk (the burst Format MFM command). If PRCMD found the disk write protected it returns the error
;; at once. Otherwise it frees the channels of secondary addresses 1 to 14 and fills in defaults for the parameters
;; the command left out: interleave 0, 256-byte sectors, last track 39, the standard sector count for the size,
;; logical starting track 0, track offset 0 and fill byte $E5. Then it formats side 0 and, if bit 5 of SWITCH asks for
;; a double-sided disk, side 1, and restores the head. On entry: CMDBUF holds the burst command, byte 3 the mode and
;; starting sector, bytes 4-10 the optional interleave, size, last track, sector count, starting track, offset and
;; fill byte, then an optional sector table.
;; Out: carry = set when refused for write protection
CMDEIG = $8C57

CMDEIG_PARSE = $8C64

;; Format default chain: each entry point fills in one omitted parameter and falls through to the next (CP00
;; interleave, SZ00 size, LT00 last track, NS00 sector count, ST00 starting track, S00 offset, FL00 fill byte).
CP00 = $8C90

SZ00 = $8C95

LT00 = $8CA2

NS00 = $8CA7

ST00 = $8CAD

S00 = $8CB5

FL00 = $8CBA

;; Formats side 0, then side 1 when bit 5 of SWITCH asks for a double-sided disk and side 0 went well, and finally
;; restores the head. The LDA MFMCMD before the error test has no effect; the test uses X from GO_FMT.
START8 = $8CBF

START8_RESTORE = $8CDB

;; Formats every track of one side: checks a disk is present, restores, builds the sector table unless the command
;; supplied one (bit 6 of byte 3), steps the optional track offset, then formats and verifies each track from the
;; starting to the last logical track, stopping if the disk is changed (bit 0 of IFR1). With bit 7 of SWITCH set and
;; fewer than 40 tracks formatted it also steps one track further and erases it with the GCR routine JCLEAR. -03
;; called JCLEAR and KILL directly; -05 calls PTCH0D, which also sets the CA2 control bits of PCR2 around them (for
;; the SO line, by the listing's note).
;; Out: X = MFMCMD = 0 if all went well, 6 for an error
GO_FMT = $8CDE

GO_FMT_OFFSET = $8CFE

C_800 = $8D0D

C_802 = $8D40

C_803 = $8D5C

C_801 = $8D5F

;; Command 9, read sector (the burst Read command on an MFM disk). For each requested sector it reads the sector into
;; the buffer at $0300 (unless bit 5 of SWITCH asks for the buffer only), stores the status, gives up through FINBAD
;; on an error unless bit 6 of SWITCH says to ignore errors, sends the status byte to the host and, unless bit 7 of
;; SWITCH is set, the sector's bytes with HSKRD. It steps through CMDBUF+5 sectors with SECTNX and finally seeks to
;; the optional next track.
CMDNIN = $8D67

C_900 = $8D89

C_901 = $8DA2

C_902 = $8DAB

C_905 = $8DBF

C_904 = $8DC6

C_907 = $8DD0

C_908 = $8DDF

C_906 = $8DE8

CMD9EX = $8DF3

;; Command 10, write sector (the burst Write command on an MFM disk). For each sector it receives the data from the
;; host over the fast serial bus into $0300 (unless bit 7 of SWITCH is set), then, unless bit 5 of SWITCH asks for the
;; buffer only, writes it to the disk and verifies it. It fails through FAIL if PRCMD found the disk write protected,
;; reports error 7 if the disk was changed or the verify failed, and sends the status to the host after every sector,
;; stopping on an error unless bit 6 of SWITCH says to ignore errors. In -03 the verify through CMDELE was always
;; done; -05 goes through PTCH60, which skips it when VERTOG is nonzero.
CMDTEN = $8DF6

C_101 = $8E04

C_103 = $8E0F

C_102 = $8E17

C_104 = $8E2B

C_100 = $8E34

C_112 = $8E45

CMD10 = $8E66

CMD100 = $8E7F

C_108 = $8E88

C_110 = $8E93

C_109 = $8E9A

C_111 = $8EA0

C_105 = $8EB7

C_106 = $8EC2

C_107 = $8EC5

;; Command 11: reads back the sector just written and compares it with the buffer at $0300, aborting the WD1770 on the
;; first difference. Track and sector come from CMDBUF+3 and CMDBUF+4. The carry it returns does not reflect the
;; result: as the code reads, a good compare leaves carry set, which CMDTEN treats as a verify error (it looks like a
;; bug in the ROM, but that is not certain).
;; Out: MFMCMD = 0 if equal, 7 for a difference
CMDELE = $8EC6

CMD_11 = $8EDC

C_1100 = $8EE1

C_1102 = $8EFC

C_1103 = $8EFE

C_1101 = $8F05

C_1104 = $8F10

;; Command 12: reads the sector whose number is already in the WD1770's sector register and checks every byte equals
;; the format fill byte in CMDBUF+10. Used by VERFMT. In -03 the byte count ran Y down from MFMSIZ_LO and stopped when
;; it went negative, so for sectors of 256 bytes or more only the first byte of each page was checked.
;; Out: MFMCMD = 0 if the sector holds only fill bytes, 7 otherwise
CMDTWV = $8F18

CMD_12 = $8F22

C_1200 = $8F27

C_1202 = $8F43

C_1203 = $8F45

C_1201 = $8F4C

C_1204 = $8F57

;; Command 13: builds the table of a track's sector numbers for the burst query-disk-format command. It restores,
;; seeks to track CMDBUF+3 if bit 7 of SWITCH is set, reads one header to know where to stop, then reads headers and
;; stores their sector numbers at CMDBUF+11 until that sector comes round again (at most 31). Sets CPMSEK to the count
;; and CMD_TRK to the logical track from the last header.
;; Out: X = MFMCMD = 0 if all went well, 2 if no header could be read or the track has too many sectors
CMDTHI = $8F5F

CMDTHI_READ_FIRST = $8F70

CMDTHI_NEXT_HEADER = $8F82

CMDTHI_FAIL = $8F9D

;; U0>S: sets the DOS's sector interleave for files, SECINC, from the command's fifth byte (CMDBUF+4).
CMDSEC = $8FA4

;; U0>R: sets the number of read retries, REVCNT, from the command's fifth byte (CMDBUF+4).
CMDRET = $8FAA

SIGN = $8FB0

HEADS = $8FB3

HEADS_SIDE1 = $8FD4

HEADS_INIT = $8FE1

HEADS_RETURN = $8FE4

;; The U0> burst command (CMDTBB index 30, the third character '>'), the U0> utility commands, dispatched on the
;; fourth character: S (CMDSEC), R (CMDRET), T (SIGN), M (MODES), H (HEADS), and otherwise a new device number 4-30,
;; which sets TLKADR to $40 plus it and LSNADR to $20 plus it. A command shorter than four characters, or a number out
;; of range, gives 31 SYNTAX ERROR. It is the one burst command taken in 1541 mode too. New in -05 (PTCH61): U0>V0 and
;; U0>V1 set the write-verify switch VERTOG, in 1571 mode only; -03 went straight to the device-number test.
CHGUTL = $8FE5

;; The device-number check, where PTCH61 returns: with the carry from CPY #4, refuses numbers below 4 and from 31 up.
;; In: Y = the new device number, carry = clear when it is below 4
RTCH61 = $9006

;; Gives 31 SYNTAX ERROR (BADCMD through CMDERR) for a bad U0> utility command.
UTLBAD = $9021

MODES = $9026

MODES_1571 = $904E

MODES_INIT = $907C

MODES_RETURN = $907F

;; The U0? burst command (CMDTBB index 31, the third character '?'), the fast load: finds the file named after "U0?"
;; and sends it to the host over the fast bus. Each block goes as a status byte (the job's status, 0 or 1 when good)
;; and then its 254 data bytes; the last block goes as $1F, a byte count and the data. A name of "*" loads the file
;; loaded last again, from PRGTRK and PRGSEC. The file must be a program file unless bit 7 of the command byte
;; (SWITCH) is set. A missing file or drive sends status 2 and gives 62 FILE NOT FOUND or 74 DRIVE NOT READY
;; (SYS_ERR); a disk error sends the job's status and reports it (CTR_ERR). While the file is looked up FASTSR bit 7
;; is set (patches use it to report a directory error to the host), and bit 0 marks the first block: it is cleared
;; before the status byte of a first block that is not the last, and END_OF_FILE tests it to leave out a one-block
;; file's load address. In -03 PATTYP was compared with 2 as it stands, so a locked or unclosed program file, or a
;; name with wildcards, counted as not found unless bit 7 was set; -05 masks the type with TYPMSK in PTCH56.
FSTLOAD = $9080

FSTLOAD_FIND_FILE = $90AE

FSTLOAD_CHECK_FOUND = $90DF

FSTLOAD_NOT_FOUND = $90E4

FSTLOAD_NO_DRIVE = $90E7

FSTLOAD_START = $90EC

FSTLOAD_READ_BLOCK = $9107

FSTLOAD_SEND_BLOCK = $9118

FSTLOAD_SEND_DATA = $912A

FSTLOAD_SAME_TRACK = $913F

;; The fast load's last block (its link track is 0): sends $1F, then the count and the data. When the last block is
;; also the first, the count sent leaves out the two load-address bytes, which follow it, and then the data; otherwise
;; the count is the number of data bytes and the data follow. Then closes the load channel and ends with ENDCMD. A
;; one-block file holding only its load address would send a count of 0 and then 256 bytes, since the loop counts down
;; before testing (not checked on hardware).
END_OF_FILE = $914E

END_OF_FILE_COUNT = $9177

END_OF_FILE_SEND_DATA = $9184

;; A disk error during the fast load: sends the job's status as the block's status byte, closes the channel on
;; secondary address 0 and reports the error with ERROR. Also reached from PTCH46.
;; In: X = the job's status, JOBNUM = the job
CTR_ERR = $9199

;; The fast load could not start: sends status 2 to the host whatever the cause, closes the channel on secondary
;; address 0, and gives 62 FILE NOT FOUND for status 2 or 74 DRIVE NOT READY for any other.
;; In: X = 2 for file not found, $0F for no drive
SYS_ERR = $91AD

SYS_ERR_NOT_FOUND = $91C5

;; Opens a read channel with one buffer on secondary address 0, as a LOAD does, and points DIRBUF+1 at its buffer's
;; page.
;; Out: DIRBUF+1 = the buffer's page
FINDBUF = $91CA

;; Derives the fast load's job from its buffer: JOBNUM is the buffer page less 3, CHANNEL is twice that (the job's
;; offset in HDRS), and DIRBUF's low byte is 0.
SET_BUF = $91DA

;; Turns the fast load command into a plain file name for LOOKUP: drops the "U0?" (or "U0?:") from the front of CMDBUF
;; and shortens CMDSIZ to match. A name that starts with "1:" asks for drive 1, which is refused.
;; Out: carry = set when drive 1 was named
SET_FIL = $91EA

SET_FIL_CHECK_COLON = $920A

SET_FIL_COPY = $9215

SET_FIL_COPY_LOOP = $9217

SET_FIL_DRIVE1 = $9226

;; Sends X to the host over the fast bus with the burst handshake, like HSKRD: waits until the host's CLK differs from
;; the state kept in FASTSR bit 2, writes the byte to SDR, flips FASTSR bit 2 and waits for the 6526 to finish. If ATN
;; is pulled meanwhile it goes to the ATN handler through PTCH30 and does not return.
;; In: X = the byte
HANDSK = $9228

HANDSK_WAIT_CLOCK = $9228

HANDSK_WAIT_SENT = $9245

HANDSK_ATN = $924B

SIGNATURE = $924E

SIGNATURE_NEXT_BYTE = $925F

SIGNATURE_NEXT_BIT = $9265

SIGNATURE_TAP_BIT8 = $9271

SIGNATURE_TAP_BIT11 = $9276

SIGNATURE_TAP_BIT6 = $927D

SIGNATURE_SHIFT = $9285

;; The ROM signature does not match: blinks the LED four times over and over through PERR (TEMP = 3) until the drive
;; is reset.
SIG_ERR = $92B3

;; One pass of the 1571-mode GCR controller, the rewrite of the 1541's LCC that JIRQ calls on VIA 2's timer interrupt
;; (every 8 ms at 2 MHz) and on a BRK from STBCTL. It saves the stack pointer for JERRR, clears the timer's interrupt
;; and sets VIA 2's CA2 high to enable byte-ready, then falls into JTOP.
;; In: JOBS = the job queue, HDRS = the jobs' tracks and sectors
;; Out: JOBS = the result codes of the jobs served
JLCC = $92BA

;; Scans the queue from job 5 down and serves the first pending job (bit 7 set); JERRR comes back here after each job,
;; so one pass can serve several. A fast-read job (FREAD, $88, from the burst and fast-load code for the next sector
;; on the same track) goes straight to JREAD01, a jump job to EXDO, a job for drive 1 fails with 15. With the motor
;; off, it turns it on; while the motor spins up or the head steps, the pass ends. Otherwise a job on the head's track
;; is served by its type (bump, execute, format or JSEAK); with none there, the head is sent toward the track of the
;; lowest-numbered pending job. On entry: tracks 36 to 70 are side 1's tracks 1 to 35; when the head and the job are
;; on different sides, DRVTRK is moved by 35 before the distance is taken, and on the job's track SET_SIDE selects the
;; side and the zone's density and SECTR come from the physical track. -03 took the density from WORKTBL, which ends
;; at track 35, so a physical track above 35 (logical 71 and up) read its density from NUM_SEC's bytes; -05 reads
;; WORKTABLE in the patch area, which has six more entries. Both take SECTR from NUM_SEC, which has no entries past
;; 35. The fast-read and jump paths do not load the job (no JSETJB): they use the JOBN, HDRPNT and BUFPNT left from
;; the job served before, which looks deliberate for FREAD (the same slot is reused) but makes a jump job run buffer
;; JOBN rather than its own.
;; In: JOBS = the jobs, CDRIVE = the active drive, DRVST = the drive's state, DRVTRK = the head's track
JTOP = $92C8

JTOP_FIND_JOB = $92CA

JTOP_JOB_FOUND = $92D5

JTOP_NOT_FAST_READ = $92DC

JTOP_CHECK_DRIVE = $92E3

JTOP_DRIVE_ZERO = $92EE

JTOP_CHECK_READY = $92FB

JTOP_NOT_READY = $9302

JTOP_SCAN_TRACKS = $9305

JTOP_NEXT_JOB = $930D

JTOP_SKIP_JOB = $9312

JTOP_PENDING_JOB = $932C

JTOP_ON_SIDE_0 = $9350

JTOP_DISTANCE = $9358

JTOP_ON_TRACK = $9368

JTOP_SET_ZONE = $9379

;; Sends a format job on to JFORMT.
JFMT = $939F

;; Runs an execute or jump job: jumps to the start of buffer JOBN.
;; In: JOBN = the job
EXDO = $93A2

;; A bump job: steps the head 46 tracks outward (STEPS = -92 half-tracks) from phase 0, sets DRVTRK to 1 or 36 by the
;; side in SIDE, and ends the job with 1. The track-0 sensor check in JEND stops the stepping at track 0.
;; In: SIDE = the side selected
JBMP = $93B0

JBMP_SIDE_1 = $93C8

;; Loads job JOBN: when it is pending, its type into JOB, its header pointer and its buffer page.
;; In: JOBN = the job, 0 to 5
;; Out: A = its queue byte, negative = pending, Y = 0, BUFPNT = 0 in its low byte; when pending, JOB = its type ($00
;; read to $70 format), HDRPNT = its header, BUFPNT = its buffer
JSETJB = $93D1

;; The same as JSETJB for job Y, leaving JOBN alone.
;; In: Y = the job
JSETJB1 = $93D3

JSETJB1_DONE = $93ED

;; Selects the head's side: side 1 when carry is set, side 0 when clear, in SIDE ($84 for side 1, 0 for side 0) and
;; VIA 1's port A bit 2.
;; In: carry = set for side 1
;; Out: SIDE = $84 or 0, A = the new port A value
SET_SIDE = $93F3

SET_SIDE_ONE = $93F8

;; The density bits for DSKCNT (bits 5-6) of physical tracks 1 to 35: $60 for 1-17 down to $00 for 31-35. -03 reads
;; it; -05 reads WORKTABLE instead.
WORKTBL = $9409

;; The number of sectors of physical tracks 1 to 35: 21, 19, 18 and 17 by zone.
NUM_SEC = $942C

;; Serves a job on the head's track: after each sync looks for a header ($52), trying the next sync when the byte is
;; not one; the first header found must have a good checksum, which sets DRVTRK from it, and finishes a seek job ($30)
;; by taking the disk's ID into DSKID. For the other types it checks the ID and then picks, of the pending jobs for
;; this drive and track, the one whose sector comes soonest after the header's sector + 2, and hands it to JREAD. A
;; read is taken under RDMAX (6) sectors away; a write, verify or sector seek only from WRTMIN to WRTMAX - 1 (4 to 7)
;; away. -03 used 9 to 11, the 1541's window. With nothing in its window the pass ends. It never returns. On exit: the
;; job ends with 1 for a seek job, 2 (message 20) when 90 syncs bring no header, 3 (21) when no sync comes, 9 (27) for
;; a bad header checksum, 11 (29) for another disk's ID.
;; In: JOB = the job's type, CDRIVE = the drive, TRACC = the track, SECTR = its sectors, DSKID = the disk's ID
JSEAK = $944F

JSEAK_NEXT_SYNC = $9453

JSEAK_WAIT_ID = $9456

JSEAK_READ_HEADER = $9466

JSEAK_CHECKSUM = $947D

JSEAK_NOT_HEADER = $94A0

JSEAK_SEEK_DONE = $94A9

JSEAK_ID_MISMATCH = $94B4

JSEAK_BAD_CHECKSUM = $94B7

JSEAK_CHOOSE = $94BC

JSEAK_SET_NEXT = $94CB

JSEAK_CHECK_JOB = $94D3

JSEAK_COMPARE = $94F8

JSEAK_BEST = $950A

JSEAK_READ_WINDOW = $9516

JSEAK_NEXT_JOB = $951B

JSEAK_DISPATCH = $9525

;; Decodes the 8 GCR bytes of a header in STAB into HEADER: the ID's two bytes, the track, the sector and the
;; checksum.
;; In: STAB = the header's GCR
;; Out: HEADER = the decoded header
JCNVBIN = $952F

;; Finds the job's header with JSRCH, then the sync of its data block.
;; Out: Y = 0
JDSTRT = $9600

;; Serves the job if it is a read (A = 0), else passes it to JWRIGHT.
;; In: A = JOB, the job's type
JREAD = $9606

;; Reads a sector's data block and decodes the GCR on the fly, byte by byte as it comes off the disk, straight into
;; the buffer; the 1541 stored the GCR and decoded it afterwards. The block ID is checked against DBID and the
;; checksum against CHKBLK's. Also the entry for the FREAD job, which skips JSEAK and JSETJB but still searches for
;; the header. It never returns. On exit: the job ends with 1, 4 (message 22) when the block ID is wrong, 5 (23) for a
;; bad checksum, or JSRCH's 2 and JSYNC's 3.
;; In: HDRPNT = the job's header, BUFPNT = its buffer
JREAD01 = $960D

JREAD01_WAIT_ID_HIGH = $9610

JREAD01_WAIT_ID_LOW = $9623

JREAD01_WAIT_GROUP = $963B

JREAD01_WAIT_SECOND = $964E

JREAD01_DECODE_THIRD = $9667

JREAD01_WAIT_THIRD = $9674

JREAD01_WAIT_FOURTH = $9691

JREAD01_WAIT_FIFTH = $96B5

JREAD01_CHECKSUM = $96D7

JREAD01_WAIT_CHECKSUM = $96E4

JREAD01_BAD_ID = $9707

JREAD01_OK = $970A

;; Finds the job's header: builds the header it should be from DSKID and the job's track and sector, encodes it with
;; CONHDR, and compares the 8 GCR bytes after each sync with it, for up to 90 syncs. When none matches, the job ends
;; with 2 through JERRR.
;; In: HDRPNT = the job's header, DSKID = the disk's ID
;; Out: Y = 8, HEADER = the header
JSRCH = $970F

JSRCH_NEXT_SYNC = $9735

JSRCH_COMPARE = $9738

JSRCH_WAIT_BYTE = $973B

JSRCH_MISMATCH = $974B

;; Waits for a sync, polling VIA 2's sync bit 15 x 256 times (about 21 ms at 2 MHz) rather than timing it with a VIA
;; timer as the 1541 does; then reads the data port to clear byte-ready. When no sync comes, the job ends with 3
;; through JERRR.
;; Out: Y = 0, A = the byte read
JSYNC = $9754

JSYNC_POLL = $9758

JSYNC_FOUND = $9768

;; Serves the job if it is a write ($10), else passes it to JVRFY. It takes the buffer's checksum, fails on a
;; write-protected disk, encodes the buffer (BINGCR) and finds the header; after GAP1 - 2 more bytes it switches the
;; head to writing, writes NUMSYN bytes of sync and the 325 GCR bytes (the overflow buffer's 69 first), and switches
;; back to reading. Then it decodes the buffer back with JWTOBIN, turns the job into a verify and goes back to JSEAK.
;; In -05 the last step is PTCH62, which ends the job with 0 instead of verifying when VERTOG is set (U0>V1); -03
;; always verifies. On exit: the job ends with 8 (message 26) on a write-protected disk, or JSRCH's 2 and JSYNC's 3.
;; In: A = JOB, BUFPNT = the buffer
JWRIGHT = $976E

JWRIGHT_WRITE = $9775

JWRIGHT_WRITABLE = $9786

JWRIGHT_SKIP_GAP = $978E

JWRIGHT_WRITE_SYNC = $97AF

JWRIGHT_OVERFLOW = $97BC

JWRIGHT_WAIT_OVERFLOW = $97BF

JWRIGHT_BUFFER = $97CA

JWRIGHT_WAIT_BUFFER = $97CC

JWRIGHT_LAST_BYTE = $97D7

;; Decodes a buffer left as a write image (the overflow buffer's 69 GCR bytes and the buffer's 256) back to its 256
;; bytes in place, as the 1541's WTOBIN does, using JGET4GB.
;; In: BUFPNT = the buffer's page in its high byte
;; Out: BID = the block ID, GCRFLG = 0
JWTOBIN = $97F9

JWTOBIN_OVERFLOW_GROUP = $982B

JWTOBIN_CROSS_PAGE = $984A

JWTOBIN_BUFFER_GROUP = $9856

JWTOBIN_MOVE_UP = $987F

JWTOBIN_COPY_OVERFLOW = $988C

;; Serves a verify ($20): compares the data block on the disk with the buffer's write image, the overflow buffer's 69
;; GCR bytes and the buffer's first 253. Any other type left (a sector seek) just finds the header and ends with 1. It
;; never returns. On exit: the job ends with 1, 7 (message 25) at a difference, or JSRCH's 2 and JSYNC's 3.
;; In: A = JOB, BUFPNT = the buffer
JVRFY = $9898

JVRFY_VERIFY = $989E

JVRFY_OVERFLOW = $98AB

JVRFY_WAIT_OVERFLOW = $98AE

JVRFY_BUFFER = $98BB

JVRFY_WAIT_BUFFER = $98BD

JVRFY_SECTOR_SEEK = $98CE

JVRFY_DONE = $98D1

JVRFY_MISMATCH = $98D4

;; Decodes 5 GCR bytes from the buffer at BUFPNT, from GCRPNT, into 4 bytes in BTAB, by splitting them in GTAB and
;; looking each part up in the tables GCRTB1 to GCRTB4 and GCRTBA to GCRTBG. When the index passes the page's end
;; after the first or the fourth byte, it goes on in page NXTBF from NXTPNT (after the fourth it also sets BUFPNT's
;; low byte to NXTPNT, after the first it does not). Codes that are not GCR are not reported.
;; In: BUFPNT = the buffer, GCRPNT = the first GCR byte's index, NXTBF = the next page, NXTPNT = the index there
;; Out: BTAB = the 4 bytes, GCRPNT = the index after the group
JGET4GB = $98D9

JGET4GB_SECOND_BYTE = $98EC

JGET4GB_FIFTH_BYTE = $9927

;; Decodes a data block's read image (the buffer's 256 GCR bytes, then the overflow buffer's from byte 186) into the
;; buffer in place: the block ID and the 256 bytes; the checksum is dropped. No code in the ROM calls it; it is
;; reached through the $BF00 jump table.
;; In: BUFPNT = the buffer's page in its high byte
;; Out: BID = the block ID
JGCRBIN = $9965

JGCRBIN_GROUP = $9991

JGCRBIN_DONE = $99B0

;; Ends job JOBN with the code in A, then scans the queue again; it never returns. A buffer left in GCR (GCRFLG) is
;; decoded back first, the motor's timeout starts (TRNOFF), and the stack goes back to where JLCC found it.
;; In: A = the result code, JOBN = the job
JERRR = $99B5

JERRR_STOP_MOTOR = $99C1

;; Ends each controller pass. It restarts VIA 2's timer, notes a change of the write-protect sense (a disk going in or
;; out) by setting WPSW and running the motor for 255 passes, counts the motor down and stops it when idle, and takes
;; a step request from the DOS in PHASE. For the active drive it counts the spin-up and the timeout (ACLTIM, ACLTIM2)
;; and runs the stepper: one half-track per pass, then 2 passes to settle. Stepping outward it reads the track-0
;; sensor (VIA 1's port A bit 0) in pairs; a pair that disagrees steps on, and when 99 pairs in a row agree, the last
;; reading 0, ADRSED is 0 and the phase is 0, the stepping stops there. -03 then simply returns; -05 sets the phase
;; through PTCH0A and ends every pass through PTCH0B, which also sets CA2 low to turn byte-ready off, and its PTCH72
;; sets SWAPFG with WPSW so the DOS checks the disk's sides again after a change.
;; In: STEPS = half-tracks to step (negative for outward), DRVST = the drive's state, PHASE = a step request
JEND = $99CA

JEND_WP_CHANGED = $99E2

JEND_MOTOR_COUNT = $99F0

JEND_STEP_REQUEST = $99FE

JEND_TAKE_REQUEST = $9A0E

JEND_ACTIVE_DRIVE = $9A18

JEND_IDLE = $9A23

JEND_DRIVE_TIMER = $9A26

JEND_CHECK_TIMEOUT = $9A31

JEND_CHECK_STEPPING = $9A46

JEND_STEPPING = $9A4E

JEND_STEP = $9A56

JEND_TRACK0_POLL = $9A5E

JEND_FIRST_READ_LOW = $9A71

JEND_READS_AGREE = $9A73

JEND_STEP_OUT = $9A8C

JEND_SETTLE = $9A99

JEND_SETTLING = $9AA2

JEND_STEP_IN = $9AB3

JEND_SET_PHASE = $9ABB

JEND_FINISH = $9AC6

JEND_RETURN = $9AC9

;; The 9 speed counts SPDCHK can accept, $21 to $29 (higher means a slower disk).
GAPTBL = $9ACA

;; The gap after each sector, in bytes, for each count in GAPTBL: 2 for the fastest up to 22 for the slowest.
GP2TBL = $9AD3

;; Measures the disk's speed on the first track formatted of each side: writes $55 for 28 x 256 bytes and then sync
;; for 20 x 256, more than a turn, switches to reading and counts the time from the end of the sync to its start
;; again. The count's high byte must be one of GAPTBL's; GP2TBL's matching entry becomes DTRCK, the gap TOPTST writes
;; after each sector. TSTTRK is cleared so the check is not repeated. A missing sync or an unknown count ends the
;; format with 2 through JFMTE10.
;; Out: DTRCK = the gap, TSTTRK = 0
SPDCHK = $9ADC

SPDCHK_WAIT_OUTER = $9AEB

SPDCHK_WAIT_SYNC = $9AED

SPDCHK_FAIL = $9AF8

SPDCHK_GOT_SYNC = $9AFD

SPDCHK_SYNC_END = $9B01

SPDCHK_COUNT = $9B06

SPDCHK_TEST_SYNC = $9B0D

SPDCHK_LOOKUP = $9B18

SPDCHK_FOUND = $9B22

;; The format job (FRMT), one track per pass. The first time (FTNUM negative) it bumps the head toward track 1 or 36
;; by FMTSID, selects the side, allows 10 errors (CNT) and ends the pass. After that it puts FTNUM in the job's header
;; so that JTOP steps there, and once on the track it fails on a write-protected disk and goes on to TOPTST; a
;; write-protected disk is error 8 through JFMTERR.
;; In: FTNUM = the track being formatted, FMTSID = the side, HDRPNT = the job's header
JFORMT = $9B29

JFORMT_SIDE_1 = $9B39

JFORMT_STARTED = $9B58

JFORMT_ON_TRACK = $9B67

;; Writes $FF, 20 x 256 bytes, to a head already writing.
;; In: Y = 0
FIL_SYN = $9B73

FIL_SYN_WRITE = $9B77

;; Writes track FTNUM. It measures the speed first if TSTTRK asks (SPDCHK), builds the sectors' headers in buffer 0
;; (block ID, checksum, sector, track, ID, $0F, $0F), encodes them with FBTOG and gathers their GCR at the buffer's
;; start, 10 bytes each, and encodes a data block of zeros from buffer 2. Then it writes 6 x 256 bytes of $55 and, for
;; each sector, a sync, the header, GAP1 - 2 bytes of $55, a sync, the data block and DTRCK bytes of $55, and switches
;; back to reading. Unlike the 1541 it does not measure each track to size its gap (SPDCHK sets DTRCK from one speed
;; measurement). Falls into VFMT.
;; In: FTNUM = the track, SECTR = its sectors, DSKID = the ID, DTRCK = the gap
TOPTST = $9B89

TOPTST_BUILD = $9B90

TOPTST_HEADER = $9BA1

TOPTST_HEADER_SUM = $9BD0

TOPTST_MOVE_UP = $9BF1

TOPTST_COPY_OVERFLOW = $9C04

TOPTST_ZERO_DATA = $9C16

TOPTST_SECTOR = $9C2C

TOPTST_HEADER_SYNC = $9C2E

TOPTST_WRITE_HEADER = $9C42

TOPTST_HEADER_GAP = $9C55

TOPTST_DATA_SYNC = $9C69

TOPTST_WRITE_OVERFLOW = $9C79

TOPTST_WRITE_DATA = $9C8A

TOPTST_TAIL_GAP = $9C9F

TOPTST_LAST_BYTE = $9CBC

TOPTST_FLUSH = $9CC4

;; Verifies the track just written: from the first sync, each sector's 10 header bytes and its data block's 325 GCR
;; bytes are compared; a mismatch starts again from sector 0, up to 200 times, then fails with NOTFND through JFMTERR.
;; A good track sends the format on to the next one; after track 35 (or 70 on side 1) it ends the job with 1. A
;; missing sync ends the job with 3 through JSYNC, leaving FTNUM as it is.
;; In: SECTR = the track's sectors, FTNUM = the track
;; Out: FTNUM = the next track, or $FF when done
VFMT = $9CCF

VFMT_RESTART = $9CD4

VFMT_SECTOR = $9CDD

VFMT_HEADER_BYTE = $9CE4

VFMT_WAIT_HEADER = $9CE6

VFMT_MISMATCH = $9CFE

VFMT_DATA = $9D08

VFMT_OVERFLOW_BYTE = $9D0D

VFMT_WAIT_OVERFLOW = $9D10

VFMT_DATA_BYTE = $9D1D

VFMT_WAIT_DATA = $9D1F

VFMT_SIDE_1_END = $9D3D

VFMT_DONE = $9D44

;; A format error with code A: while CNT allows, ends the pass so the next pass tries the track again; at the last,
;; branches to JFMTE10.
;; In: A = the code
JFMTERR = $9D51

;; Ends the format: FTNUM = $FF, GCRFLG = 0, and the job ends with A.
;; In: A = the code
JFMTE10 = $9D59

;; Switches the head to writing (VIA 2's CB2 low, port A output) and writes $55 for X x 256 bytes, leaving it writing.
;; Also used by the MFM code and a patch.
;; In: X = rounds of 256 bytes
;; Out: Y = 0
JCLEAR = $9D63

JCLEAR_WRITE = $9D76

IRQ = $9D88

IRQ_NOT_FAST = $9DBA

IRQ_CHECK_TIMER = $9DC4

IRQ_CHECK_BREAK = $9DCD

IRQ_RETURN = $9DD8

;; The IRQ handler in 1571 mode. A fast serial byte sets FASTSR's bit 6 and ends the interrupt. Otherwise ATN only
;; sets ATNPND (after reading PA1 to clear it) for the main loop to handle, and a BRK (STBCTL) or VIA 2's timer runs a
;; pass of JLCC.
JIRQ = $9DDE

;; Flags a fast serial byte in FASTSR's bit 6 and returns from the interrupt; IRQ comes here after switching to 1571
;; mode.
IRQ_0 = $9DEA

;; JIRQ with no fast serial byte: checks ATN, BRK and the timer.
IRQ_1 = $9DF2

JIRQ_CHECK_BREAK = $9E00

JIRQ_CHECK_TIMER = $9E0B

;; Restores Y, X and A and returns from the interrupt.
IRQ_2 = $9E14

JIRQ_DONE = $9E14

;; The start of the page of interleaved GCR decoding tables. No code uses this label; no table index reaches the bytes
;; before GCRTBA.
GCRTBH = $9F00

;; Decoding table for the second 5-bit code of a group (the low nibble of the first byte), indexed by the first GCR
;; byte's low 3 bits and the second's top 2 bits. Its entries are interleaved with the other tables of this page.
GCRTBA = $9F0D

;; A label from the listing inside the interleaved tables; no code uses it.
GCRTBF = $9F0E

;; Decoding table for the fourth code (the low nibble of the second byte), indexed by the second GCR byte's bit 0 and
;; the third's top 4 bits.
GCRTBD = $9F0F

;; Decoding table for the fifth code (the high nibble of the third byte), indexed by the third GCR byte's low 4 bits
;; and the fourth's bit 7.
GCRTBE = $9F1D

;; Decoding table for the seventh code (the high nibble of the fourth byte), indexed by the fourth GCR byte's low 2
;; bits and the fifth's top 3 bits. Its highest entries run into GCRTB1's page.
GCRTBG = $9F2A

;; Runs the controller now and waits for job X: a BRK makes the IRQ handler run a controller pass at once (the NOP
;; after it is the BRK's skipped byte), then STBKNT waits. It sits in an unused gap of the GCR table page. Interrupts
;; must be enabled.
;; In: X = the job
;; Out: A = the job's result code
STBCTL = $9FB6

;; Waits until job X's queue byte has bit 7 clear.
;; In: X = the job
;; Out: A = the job's result code
STBKNT = $9FB8

;; Decoding table for the first code of a group, indexed by the whole first GCR byte (its top 5 bits): the nibble in
;; the high half.
GCRTB1 = $A00D

;; Decoding table for the third code, indexed by the whole second GCR byte (bits 1-5): the nibble in the high half.
GCRTB2 = $A10D

;; Decoding table for the sixth code, indexed by the whole fourth GCR byte (bits 2-6): the nibble in the low half.
GCRTB3 = $A20D

;; Decoding table for the eighth code, indexed by the whole fifth GCR byte (its low 5 bits): the nibble in the low
;; half.
GCRTB4 = $A30D

;; Formats a double-sided GCR disk with the 1571's own controller: sets MAXTRK to 71, then gives buffer 3 the format
;; job $F0 for side 0 (FMTSID = 0), reads back track 1 sector 0 (four tries), formats side 1 (FMTSID = 1) and reads
;; back track 36 sector 0 (four tries). Called by PTCH28 (NEW in 1571 mode) and PTCH42 (the burst format). On a
;; failure it clears JOBRTN and, unless JOBRTN had bit 7 set, reports the error through ERROR with X = 0.
;; Out: A = the last job's result, carry = set for an error
JFORMAT = $A40D

JFORMAT_READ_SIDE0 = $A42D

JFORMAT_SIDE1 = $A445

JFORMAT_READ_SIDE1 = $A459

JFORMAT_RETRY_SIDE1 = $A46D

JFORMAT_FAILED = $A470

JFORMAT_REPORT_ERROR = $A47B

;; A shorter delay than JSLOWD, five rounds of its loop, about 22 microseconds at 2 MHz with the call; JTALK calls it
;; after each bit.
;; Out: A = X
JSLOWER = $A47E

;; Waits about 40 microseconds at 2 MHz (thirteen rounds of a DEX loop with the call and return): the 1571-mode
;; counterpart of SLOWD, used for the slow serial bus and after switching clock speeds.
;; Out: A = X
JSLOWD = $A483

JSLOWD_WAIT = $A486

;; Saves BMPNT in SAVBM.
SAV_PNT = $A48B

;; Restores BMPNT from SAVBM.
RES_PNT = $A496

;; Prepares a side 1 track (36-70) for allocation and returns its free count: reports DRIVE NOT READY through CMDER2
;; if NODRV is set for the drive, reads the BAM if it is not in memory, and fetches TRACK's count from the side 1
;; count table at $DD-$FF of the BAM sector. -03 reported the error through CMDER3 and also wrote the BAM at once when
;; WBAM was 0 (or set its pending bit otherwise); -05 skips that, since side 1's map is always in memory. The 17 bytes
;; after it are $FF in -03 and the programmer's name in ASCII in -05.
;; In: TRACK = a track above 35, DRVNUM = the drive
;; Out: A = TRACK's free blocks, zero = set for none
SET_BM = $A4A1

SET_BM_READ_BAM = $A4AD

SET_BM_WRITE_BAM = $A4BF

SET_BM_GET_COUNT = $A4C2

;; Finds TRACK and SECTOR's bit in the side 1 map at BAM_ONE (three bytes a track, located with BMINDX).
;; In: TRACK = a track above 35, SECTOR = the sector
;; Out: A = the map byte, X = the bit's index into BMASK, Y = the byte's offset from BAM_ONE, zero = set if the block
;; is in use
BAM_PT = $A4E7

;; Adds one to TRACK's side 1 free count, keeping BMPNT.
;; In: TRACK = a track above 35
DEALL_B = $A508

;; Subtracts one from TRACK's side 1 free count, keeping BMPNT.
;; In: TRACK = a track above 35
ALLOC_B = $A51E

WHERE = $A534

;; Checks that TRACK's side 1 free count matches the free bits in its three map bytes, and reports 71 DIR ERROR
;; through CMDER2 if not; keeps TEMP and BMPNT. -05 first rebuilds every side 1 count from the map (PTCH71), so on a
;; double-sided disk the comparison then matches; -03 only saved BMPNT.
;; In: TRACK = a track above 35
;; Out: Y = TRACK minus 36
CHK_BLK = $A545

CHK_BLK_NEXT_BYTE = $A56A

CHK_BLK_NEXT_BIT = $A56C

CHK_BLK_BIT_DONE = $A575

CHK_BLK_RESTORE = $A585

;; Writes the BAM. In 1541 mode, or with a single-sided disk (MAXTRK below 37), it is DOWRIT of 18/0 alone; otherwise
;; it writes 18/0, then puts the side 1 map from BAM_ONE into the cleared buffer and writes it to track 53 (same
;; sector), then reads 18/0 back, keeping LSTJOB for the buffer.
WRT_BAM = $A58D

WRT_BAM_SIDE0_ONLY = $A594

WRT_BAM_CHECK_SIDES = $A597

WRT_BAM_COPY_SIDE1 = $A5BA

;; Each side 1 track's offset in BAM_ONE, three bytes a track: 0, 3, ... 102 for tracks 36-70.
BMINDX = $A5DB

;; The & (utility loader) command's start: in 1571 mode it takes the name from position 1 with FILTBL = 1 and sets the
;; drive with ONEDRV; in 1541 mode it parses the command as before (PARSE with $8D). Returns to RTCH18.
PTCH18 = $A5FE

PTCH18_PARSE_1541 = $A614

;; The idle loop's command step: runs the waiting command with PARSXQ, turns the fast serial bus back to input with
;; SPINP and clears FASTSR's bit 7 (the fast error report), then returns to RTCH19.
PTCH19 = $A61C

;; TRNOFF's end: sets ACLTIM to 255 and ACLTIM2 to 6, so the motor runs on for 255 x 6 interrupts before it stops.
PTCH20 = $A62B

;; The old (1541) controller's motor handling at END, jumped to with zero clear when the write-protect sense changed:
;; then it sets MTRCNT to 255, starts the motor and sets WPSW (-05 also sets SWAPFG, through PTCH72). Otherwise it
;; counts MTRCNT down and stops the motor when it reaches 0 while DRVST is 0. Returns to RTCH21.
PTCH21 = $A634

PTCH21_DISK_CHANGED = $A63D

PTCH21_COUNT_DOWN = $A64B

PTCH21_RETURN = $A657

;; The reset's port set-up, reached from PATCH5: VIA 1's port B = $02 and port A = $20 (2 MHz, side 0, fast serial bus
;; in), then PTCH22R.
PTCH22 = $A65A

;; Reads the BAM for RBM10 (and INITDR). In 1541 mode or with MAXTRK below 37 it reads 18/0 alone. Otherwise, with
;; BMPNT on the job's buffer, it reads the side 1 BAM from track 53 (RTCH70), then 18/0 (RTCH70A), and sets MAXTRK
;; from both. -03 always read track 53; -05 goes through PTCH70, which reads it only when SWAPFG says side 1's map is
;; out of memory.
PTCH23 = $A667

PTCH23_READ_SIDE0_ONLY = $A66E

PTCH23_CHECK_SIDES = $A671

;; Reads track 53 (same sector) into the job's buffer, sets DSIDE to $80 if that worked (0 if not) and, if it did,
;; copies its 105 map bytes to BAM_ONE.
RTCH70 = $A68B

RTCH70_COPY_SIDE1 = $A6A4

RTCH70_READ_SIDE0 = $A6AC

;; Reads the BAM sector 18/0 with JOBRTN set. On an error it sets MAXTRK to 36 and reports the error through ERROR,
;; ending at REC7. Otherwise MAXTRK becomes 71 when both the BAM's double-sided flag (byte 3, bit 7) and DSIDE are
;; set, else 36. -05 then rebuilds the side 1 counts (PTCH69); -03 only restored BMPNT.
RTCH70A = $A6B1

RTCH70A_SET_LIMIT = $A6D1

RTCH70A_DOUBLE_SIDED = $A6DD

;; Initialize's seek to the directory track (IT30): runs the seek job with DOJOB, and in 1571 mode, if it worked,
;; seeks track 53 too with MAXTRK at 71 and JOBRTN set; if that works and finds the same disk ID, MAXTRK stays 71,
;; else it is 36. It restores HEADER's ID and the job's track to DIRTRK. -03 ran the second seek with DOJOB; -05 uses
;; PTCH64, a sector seek started directly.
;; Out: A = the first seek's result
PTCH24 = $A6E5

PTCH24_SINGLE_SIDED = $A724

PTCH24_RETURN = $A736

;; CLRBAM's start: sets the BAM pointer with SETBPT and, in 1571 mode, clears the 105 bytes of BAM_ONE; returns to
;; RTCH25.
PTCH25 = $A738

PTCH25_CLEAR_SIDE1 = $A746

PTCH25_RETURN = $A74C

;; MAXSEC's start: in 1571 mode a track above 35 is folded to its side 0 equivalent (minus 35) before the zone search.
;; In: A = the track
;; Out: A = the track on side 0, X = NZONES
PTCH26 = $A74F

PTCH26_1541_MODE = $A75F

PTCH26_GET_ZONES = $A760

;; NEW's BAM set-up: clears the BAM (CLRBAM) and sets MAXTRK to 36 in 1541 mode or 71 in 1571 mode; returns to RTCH27.
PTCH27 = $A764

PTCH27_DOUBLE_SIDED = $A771

;; Chooses the format routine: FORMAT (the 1541's, run as an execute job in buffer 3) in 1541 mode, JFORMAT in 1571
;; mode.
PTCH28 = $A779

PTCH28_1571_MODE = $A783

;; The end of the reset (from SETERR): switches to 1 MHz, waits, stops the CIA's interrupts and timers, loads timer A
;; with 6 (the fast serial bus's clock) and starts it, turns the fast bus to input with SPINP, and ends through
;; TSTATN.
PTCH29 = $A786

;; Serves ATN with the routine for the clock speed: JATNSRV at 2 MHz, ATNSRV at 1 MHz. -05 reads the speed through
;; PTCH57, which also clears VIA 1's port A interrupt flag; -03 read POTA1 alone.
PTCH30 = $A7B3

PTCH30_1541_MODE = $A7BD

;; DIAGOK's start: disables interrupts and sets the stack pointer to TOPWRT, then RTCH31.
PTCH31 = $A7C0

;; Builds a new BAM (NEW, and validate in -03): tests the speed and goes on into PTCH32A.
PTCH32 = $A7C7

;; Builds the BAM for the disk's sides. In 1541 mode or with a single-sided disk it clears the double-sided flag (BAM
;; byte 3) and goes to NEWMAP. Otherwise it fills BAM_ONE with free bits for tracks 36-70, leaving track 53 allocated,
;; builds side 0 with NEWMAP, sets byte 3 to $80, copies the sectors per track from NUM_SEC into the side 1 counts at
;; $DD-$FF, sets track 53's count to 0 and ends at NFCALC.
;; In: zero = set for 1541 mode
PTCH32A = $A7CC

PTCH32A_SINGLE_SIDED = $A7CE

PTCH32A_CHECK_SIDES = $A7D7

PTCH32A_NEXT_TRACK = $A7E2

PTCH32A_SET_BIT = $A7F4

PTCH32A_TRACK_DONE = $A81A

PTCH32A_COPY_COUNTS = $A82C

;; FRETS for a double-sided disk: in 1541 mode or below track 36 it frees the block as before (FREUSE, FRETS2).
;; Otherwise it sets the block's bit in BAM_ONE, marks the BAM dirty, adds one to the track's count and, except on
;; track 53, adds one to the disk's free total at FRE20.
;; In: TRACK = the track, SECTOR = the sector
;; Out: carry = set when the block was already free (when it frees the block the carry means nothing)
PTCH33 = $A83E

PTCH33_SIDE0 = $A845

PTCH33_CHECK_TRACK = $A84B

PTCH33_ALREADY_FREE = $A872

PTCH33_RETURN = $A873

;; USEDTS for a double-sided disk: in 1541 mode or below track 36 it goes on as before (FREUSE, RTCH34). Otherwise, if
;; the block is free, it clears its bit in BAM_ONE, marks the BAM dirty, subtracts one from the track's count and,
;; except on track 53, from the disk's free total at USE30.
;; In: TRACK = the track, SECTOR = the sector
PTCH34 = $A874

PTCH34_SIDE0 = $A87B

PTCH34_CHECK_TRACK = $A881

PTCH34_RETURN = $A8A8

;; GETSEC for side 1: in 1541 mode or below track 36 it goes on as before (SETBAM, RTCH35). Otherwise it checks the
;; track's count (CHK_BLK), sets LSTSEC to the track's sector count and searches up from SECTOR for a free block.
;; In: TRACK = the track, SECTOR = the first sector to try
;; Out: SECTOR = the free sector, zero = set for none found
PTCH35 = $A8A9

PTCH35_SIDE0 = $A8B0

PTCH35_CHECK_TRACK = $A8B6

PTCH35_NEXT_SECTOR = $A8C8

PTCH35_NONE_FREE = $A8D8

PTCH35_RETURN = $A8DA

;; NXTDS for side 1: below track 36 or in 1541 mode it goes on at RTCH36. Otherwise it returns 0 for track 53 and the
;; track's free count (SET_BM) for the others, keeping TEMP, at RTCH36A.
;; Out: A = the track's free blocks
PTCH36 = $A8DB

PTCH36_SIDE0 = $A8E2

PTCH36_CHECK_TRACK = $A8E8

PTCH36_TRACK53_FULL = $A900

;; The interleave search's track step (ITS1) for side 1: SETBAM and RTCH37 below track 36 or in 1541 mode, otherwise
;; SET_BM and RTCH37A with the track's free count.
PTCH37 = $A905

PTCH37_SIDE0 = $A90C

PTCH37_CHECK_TRACK = $A912

;; The same as PTCH37 for ITS3: SETBAM and RTCH38, or SET_BM and RTCH38A.
PTCH38 = $A91E

PTCH38_SIDE0 = $A925

PTCH38_CHECK_TRACK = $A92B

;; The block count check for one track (SB20): AVCK in 1541 mode, on a single-sided disk or below track 36; CHK_BLK
;; for side 1's tracks.
PTCH39 = $A937

PTCH39_SIDE0 = $A93E

PTCH39_CHECK_TRACK = $A941

;; Adds the side 1 counts to the free total: stores the low byte in NDBL,X and, in 1571 mode with a double-sided disk,
;; adds the 35 counts at $DD-$FF to NDBL and NDBH.
;; In: A = the side 0 free blocks' low byte, X = the drive
PTCH40 = $A951

PTCH40_ADD_TRACK = $A96D

PTCH40_NEXT_TRACK = $A978

PTCH40_RETURN = $A97E

;; INITP's end: clears the channel's block count (NBKL and NBKH) and its LSTCHR.
;; In: A = 0, X = the channel
PTCH41 = $A97F

;; Formats with JFORMAT for the burst format command, then clears JOBRTN.
;; Out: A = JFORMAT's result, carry = set for an error
PTCH42 = $A989

;; SCREN1's NODRV clear for the drive, with absolute indexing because NODRV's second byte is $0100 (zero-page indexing
;; would wrap to $00); then RTCH43.
;; In: X = the drive
PTCH43 = $A99D

;; AUTO1's NODRV store, absolute indexed for the same reason; then RTCH44.
;; In: X = the drive, Y = the value
PTCH44 = $A9A5

;; ATN's end, when ATN has gone: A2 at 2 MHz, ATNS20 at 1 MHz.
PTCH45 = $A9AC

PTCH45_1541_MODE = $A9B6

;; ERROR's start for the fast serial bus: in 1571 mode with FASTSR's bit 7 set (a fast load or burst transfer under
;; way) it clears the bit and goes to CTR_ERR, which hands the error to the host before reporting it; otherwise
;; RTCH46.
;; In: A = the error, X = the job number
PTCH46 = $A9B9

PTCH46_RETURN = $A9D2

;; CMDERR's fast serial part: in 1571 mode with FASTSR's bit 7 set it clears the bit, hands the host status 2 (HANDSK)
;; and closes secondary address 0; then reports the error through CMDER2.
;; In: A = the error
PTCH47 = $A9D5

PTCH47_REPORT = $A9F4

;; CNTINT's DRVST clear, then the PCR2 read it replaced; returns to RTCH48.
PTCH48 = $A9F8

;; CMDSET's read of the command buffer, which ignores the end of a burst (U0) command: its binary bytes may hold a
;; carriage return.
;; In: Y = the index
;; Out: A = the character at CMDBUF+Y (0 for a U0 command)
PTCH49 = $AA02

PTCH49_GET_CHAR = $AA10

PTCH49_RETURN = $AA14

;; AUTO2's read of NODRV for the drive, absolute indexed.
;; Out: X = DRVNUM, A = the drive's NODRV byte, zero = set for a ready drive
PTCH50 = $AA17

;; INITDR's clear of WPSW and NODRV for the drive, absolute indexed; then RTCH51.
;; In: A = 0, X = the drive
PTCH51 = $AA1D

;; SETBAM's read of NODRV for the drive, absolute indexed; then RTCH52.
;; Out: X = DRVNUM, A = the drive's NODRV byte
PTCH52 = $AA25

;; Runs a U command's routine: JMP (IP), except for the vector SYSIRQ (UK or U;), which it calls with BRK so the
;; interrupt routine's RTI comes back to the RTS.
PTCH53 = $AA2D

PTCH53_JUMP = $AA3C

;; New in -05: the buffer steal's test of the job's result; result 15 (no drive) is accepted like success, so the
;; buffer is taken (STL50), while other errors try another channel (RTCH54). -03 accepted results below 2 only.
;; In: A = the job's result
PTCH54 = $AA3F

PTCH54_STEAL = $AA4A

;; New in -05: the burst GCR format with the LED: sets FTNUM, lights the LED, formats (PTCH42) and turns it off.
;; In: A = the value for FTNUM
;; Out: A = the format's result
PTCH55 = $AA4D

;; New in -05: the fast load's file type test, the type bits of PATTYP compared with 2 (PRG). -03 compared the whole
;; PATTYP byte, flags included.
;; Out: zero = set for a program file
PTCH56 = $AA5B

;; New in -05: reads POTA1 and also reads PA1, which clears VIA 1's port A interrupt flag.
;; Out: A = POTA1
PTCH57 = $AA62

;; New in -05: validate's BAM rebuild: NEWMAP alone in 1541 mode, leaving the double-sided flag as it is, else
;; PTCH32A.
PTCH58 = $AA69

PTCH58_1571_MODE = $AA73

;; New in -05: starts the EOI timer in JACPTR with 2 in its high byte, 256 microseconds at 2 MHz; -03 stored 1, half
;; that.
PTCH59 = $AA76

;; New in -05: the MFM write's verify (CMDELE), skipped when VERTOG is set.
;; Out: carry = clear when VERTOG skips the verify; after CMDELE it does not reflect the result
PTCH60 = $AA7C

PTCH60_NO_VERIFY = $AA84

;; New in -05: the U0>V command, verify on or off: U0>V0 clears VERTOG and U0>V1 sets it (1571 mode only, else
;; UTLBAD); any other byte is taken as a device number (DEVS).
;; In: A = the command's letter
PTCH61 = $AA86

PTCH61_BAD = $AA93

PTCH61_CHECK_SWITCH = $AA96

PTCH61_SET_TOGGLE = $AAA1

;; The U0> command's device number path, the test of -03: compares Y with 4 and goes on at RTCH61.
DEVS = $AAA8

;; New in -05: the GCR write's verify step in JWRIGHT: with VERTOG clear it turns the write job into its verify job
;; (EOR #$30, $90 to $A0) and goes to JSEAK; with VERTOG set it stores 0 (success) and ends the job at JERRR.
;; In: Y = the job's buffer
PTCH62 = $AAAD

PTCH62_VERIFY_OFF = $AAB6

PTCH62_VERIFY = $AAC2

;; New in -05: the end of the query disk format burst command: after the status it sends the sector table (CPMSEK
;; bytes from CMDBUF+11) when SWITCH's bit 5 is set.
PTCH63 = $AAC5

PTCH63_SEND_TABLE = $AAD0

PTCH63_RETURN = $AADD

;; New in -05: runs a sector seek ($B8) for JOBNUM directly through STBCTL.
;; In: A = SEEK
;; Out: A = the result
PTCH64 = $AADE

;; New in -05: runs the burst command's routine (BURST_DOIT) and ends at ENDCMD; -03 jumped to the routine alone.
PTCH65 = $AAE7

;; Jumps through IP, the burst routine's address.
BURST_DOIT = $AAED

;; New in -05: the disk full test in USE20: reports 72 DISK FULL when fewer than 3 blocks are left, then returns.
;; In: A = the drive's NDBL byte
;; Out: A = 1
PTCH66 = $AAF0

PTCH66_RETURN = $AAF9

;; New in -05: HEXDEC's decimal count with interrupts disabled, so the interrupt routine never runs in decimal mode;
;; goes on at HEX5 with the value in BCD.
;; In: X = the binary value
PTCH67 = $AAFC

PTCH67_COUNT = $AB01

PTCH67_DONE = $AB0C

;; New in -05: sends a byte on the fast serial bus with interrupts disabled: writes it to SDR, flips FASTSR's bit 2
;; and waits for ICR's serial port flag.
;; In: A = the byte
PTCH68 = $AB10

PTCH68_WAIT = $AB1D

;; New in -05: rebuilds the side 1 free counts at $DD-$FF from BAM_ONE on a double-sided disk, counting each track's
;; free bits; keeps TEMP and TRACK and restores BMPNT.
PTCH69 = $AB24

PTCH69_NEXT_TRACK = $AB35

PTCH69_NEXT_BYTE = $AB47

PTCH69_NEXT_BIT = $AB49

PTCH69_BIT_DONE = $AB52

PTCH69_RETURN = $AB6F

;; New in -05: sets JOBRTN, then reads track 53 (RTCH70) only when SWAPFG is set, clearing it; otherwise sets DSIDE to
;; $80 and goes on at RTCH70A.
;; In: A = $FF
PTCH70 = $AB72

PTCH70_SKIP_SIDE1 = $AB84

;; New in -05: saves BMPNT and rebuilds the side 1 counts (PTCH69).
PTCH71 = $AB8D

;; New in -05: sets WPSW and SWAPFG to 1, so the side 1 BAM is read again.
;; Out: A = 1
PTCH72 = $AB96

;; New in -05: INITDR's BAM read with SWAPFG set, so track 53 is read too (PTCH23).
PTCH73 = $AB9E

;; New in -05: the I command: sets WPSW and SWAPFG, then INITDR.
PTCH74 = $ABA6

;; New in -05: sets the stepper phase in DSKCNT from TMP, then goes on into PTCH0B.
;; In: A = DSKCNT, TMP = the phase
PTCH0A = $C038

;; New in -05: turns off byte ready's path to the 6502's SO pin (PCR2's bit 1).
PTCH0B = $C03F

;; New in -05: the zone limits the old controller searches, 41, 31, 25, 18, so tracks 36-40 fall in the 17-sector
;; zone; -03 used TRKNUM's 36.
TRACKN = $C048

;; New in -05: each track's density bits for DSKCNT, tracks 1-41: $60, $40, $20 and $00 by zone, with six more $00
;; entries than WORKTBL.
WORKTABLE = $C04C

;; New in -05: the burst seek's job set-up: stores the job code in CMD and track 1 in the job's header.
;; In: A = the job code, X = the job
;; Out: A = the job code
PTCH0C = $C075

;; New in -05: erases the track for the MFM format with byte ready on SO and interrupts disabled: JCLEAR, then KILL,
;; then the PCR2 bits back off. -03 called JCLEAR and KILL without enabling SO.
;; In: X = JCLEAR's count
PTCH0D = $C07F

;; Lights the activity LED of the drive in DRVNUM in LEDPRT and clears the other drive's LED bit, with interrupts off
;; meanwhile. The 1571 has one disk drive, so LED1 is 0 and only LED0 ever lights.
;; In: DRVNUM = the drive, 0 or 1
;; Out: LEDPRT = the drive's LED bit set and the other's cleared, interrupt = clear
SETLDS = $C100

;; Drive 0: lights its LED bit.
LEDS0 = $C110

;; Writes the new LED bits to LEDPRT and enables interrupts.
LEDS1 = $C113

;; Not called by anything: turns on both LED bits. It keeps its bytes.
LEDSON = $C118

;; Stops the error LED's flashing: clears ERWORD and ERLED. The LED itself is left as it is.
;; Out: ERWORD = 0, ERLED = 0
ERROFF = $C123

;; Starts the error LED flashing: sets ERWORD to 80 and ERLED to the LED bit from LEDMSK, and lights that LED in
;; LEDPRT. Interrupts are off meanwhile and enabled on return. X is preserved.
;; Out: ERWORD = 80, ERLED = the LED bit
ERRON = $C12C

;; Runs the command in CMDBUF. It clears WBAM, takes DRVNUM from LSTDRV and sets the error message to 00, OK. A string
;; that arrived as an OPEN on a data channel (bit 7 of ORGSA set, channel not 15) is a file name and goes to OPEN. Any
;; other is a command: its first letter is looked up in CMDTBL, the names of the R, S and N commands (index PCMD and
;; up) are parsed first by TAGCMD, and the handler is reached through CJUMPL and CJUMPH. Each handler ends the command
;; itself. Errors: 31 = SYNTAX ERROR, the letter is not a command's.
PARSXQ = $C146

;; A command: CMDSET prepares the tables and the length, and the first letter goes to CHAR.
PS05 = $C160

;; Looks for the letter in CMDTBL, from the last entry; none matches and the command is a 31 SYNTAX ERROR.
PS10 = $C16A

;; Found: CMDNUM = the command's index. From PCMD on the names are parsed first.
PS20 = $C17A

;; Jumps to the handler's address from CJUMPL and CJUMPH, through TEMP.
PS30 = $C184

;; Ends a command successfully. It clears WBAM, then ends as ENDSAV does. On entry: ENDSAV is where OPEN ends, with
;; WBAM left as it is; SCREND is where the scratch command ends, with its count in TRACK; SCREN1 is where CLOSE ends,
;; with no message. Errors: CMDERR runs instead when ERWORD holds an error.
ENDCMD = $C194

;; OPEN ends here, like ENDCMD but with WBAM left as it is. If ERWORD holds an error, CMDERR ends the command;
;; otherwise the message is 00, OK, with track 0 and sector 0.
ENDSAV = $C199

;; The scratch command ends here: message A (01, FILES SCRATCHED) with TRACK as the count and Y as the sector. The
;; error LED stops flashing.
;; In: A = the message number, Y = the sector (0), TRACK = the count
SCREND = $C1A3

;; CLOSE ends here, with no message: LSTDRV = DRVNUM, the drive's NODRV flag is cleared (through PTCH43), CMDBUF is
;; cleared and both internal channels are freed. The 1571 reaches the clearing and freeing through RTCH43, since the
;; NODRV store moved to a patch.
SCREN1 = $C1AD

;; The rest of SCREN1 after the patch: clears CMDBUF and frees both internal channels.
RTCH43 = $C1B7

;; Zeroes the CMDLEN bytes of CMDBUF. X is preserved.
;; Out: CMDBUF = 0 throughout
CLRCB = $C1BD

;; Each byte of CMDBUF, from the last.
CLRB2 = $C1C1

;; Ends a command with error A: track and sector 0 in the message, then the error channel's handling. On the 1571 this
;; goes through PTCH47, which, when bit 5 of POTA1 is set and bit 7 of FASTSR is set (apparently a fast-bus transfer
;; in progress), clears that bit, runs HANDSK and CLOSE on secondary address 0, and only then sets the message through
;; CMDER2. It does not return.
;; In: A = the error number
;; Errors: the error channel is set to A, through CMDER2.
CMDERR = $C1C8

;; Finds the drive of a string that names at most a drive (I, V, OPEN of "$"). FILTBL is the place before the ':', or
;; 0 when there is none; then SETANY sets DRVNUM.
;; Out: DRVNUM = the drive, IMAGE = $FF when none was given
SIMPRS = $C1D1

;; Jumps to SETANY.
SP10 = $C1E2

;; Scans the string from its start for ':' (through PARSE).
;; Out: Y = the place just past it, or 0 with zero set when there is none; X = the commas before it
PRSCLN = $C1E5

;; Works out the names of a string with ':' and perhaps '=': each name's start in FILTBL, the counts in F1CNT and
;; F2CNT, F2PTR, and IMAGE, the string's shape. IMAGE's bit 7 means a pattern in the first names, bit 6 more than one
;; first name, bit 5 first names given; bits 3, 2 and 1 are the same for the second names, and bit 0 means no second
;; names. A bit that the command's byte of STRUCT forbids is a syntax error. On entry: TC30 is entered with Y past the
;; ':' and X its commas, as PRSCLN leaves them (DSKCPY does this); TC35 is entered with FILTBL set (the directory load
;; does this). Errors: 30 = SYNTAX ERROR, the shape is forbidden for the command; 34 = SYNTAX ERROR, no ':' or a ','
;; before it.
TAGCMD = $C1EE

;; No ':', or a ',' before it: 34 SYNTAX ERROR, no file given.
TC25 = $C1F3

;; With Y past the ':' and X its commas, as PRSCLN leaves them: FILTBL = the place before the ':', where the drive is.
TC30 = $C1F8

;; With FILTBL set: scans on for '='.
TC35 = $C200

;; Sets IMAGE's bit 5 and bit 0, and bit 6 too if there is more than one name. F1CNT and F2CNT are the names' count,
;; so no second names yet. Bit 7 is set if any had a pattern, and PATFLG is cleared.
TC40 = $C20A

;; Y = 0 means no '='. Otherwise the second names' start goes into FILTBL, F2PTR = F1CNT, and the rest of the string
;; is scanned (for a shifted RETURN, which a command line does not hold); F2CNT = the names in all.
TC50 = $C228

;; Bit 2 if there is more than one second name.
TC60 = $C245

;; Bit 1 set and bit 0 cleared (one EOR does both), with bits 3 and 2.
TC70 = $C24C

;; IMAGE against the command's byte of STRUCT: a bit in both is a syntax error. Otherwise returns.
TC75 = $C254

;; 30 SYNTAX ERROR.
TC80 = $C260

PARSE = $C268

;; The next character; the string's end is the not-found case.
PR10 = $C26B

;; '*' or '?': PATFLG counts it.
PR20 = $C280

;; A ',' ends a name: the next one's start goes into FILTBL+1,X.
PR25 = $C283

;; X on; at MXFILS-1 names the scan stops as not found.
PR28 = $C299

;; Not found: Y = 0.
PR30 = $C29E

;; The last name's end, CMDSIZ, goes into FILTBL+1,X, with its pattern mark.
PR35 = $C2A0

;; A = Y, with zero set if it is 0.
PR40 = $C2B1

;; Sets CMDSIZ from the command buffer's count (CBPTR in BUFTAB), without a RETURN at the end (or one before the last
;; character). More than CMDLEN characters is a 32 SYNTAX ERROR, line too long, with CMDNUM = $FF. Then goes on into
;; CMDRST. The 1571 reads the characters through PTCH49, which for a command that starts with "U0" returns 0, so the
;; end of such a command is never taken for a RETURN (a burst command may hold a $0D byte of data).
;; Out: Y = 0, A = 0 at CMDRST
;; Errors: 32 = SYNTAX ERROR, the command is too long.
CMDSET = $C2B3

;; No RETURN: the whole count.
CS07 = $C2CA

;; CMDSIZ = Y, and the length is checked.
CS08 = $C2CB

;; Clears the buffer's count, REC, TYPE, TYPFLG, F1PTR, F2PTR, F1CNT, F2CNT, PATFLG and ERWORD, and the MXFILS entries
;; of each file name table (FILTBL, ENTSEC, ENTIND, FILDRV, PATTYP, FILTRK and FILSEC). The directory load enters here
;; to search by name alone.
CMDRST = $C2DC

;; Each table's entry X-1, from the last.
CS10 = $C2FD

;; Takes only the first name: F1CNT = F2CNT, and F2CNT and F2PTR = 1. Falls into ALLDRS.
ONEDRV = $C312

;; Sets each name's drive, for names 0 to F2CNT-1: SETDRV's drive goes into FILDRV, with bit 7 set if it was not
;; given, and FILTBL is moved past its ':'. LSTDRV is loaded into Y first, but SETDRV overwrites it, so it is not used
;; as the default.
ALLDRS = $C320

;; Each name, F1PTR keeping the index.
AD10 = $C325

;; Finds the drive in a name. A "0:" or "1:" there gives its drive; a name with no ':' gives drive 0 with bit 7 set,
;; defaulted. As in the 1541, Y is set to 0 here, so the LSTDRV default that ALLDRS loads is not used.
;; In: A = the place of a name in CMDBUF
;; Out: Y = the drive, A = the place past the ':' when there is one, else the place as it came in
SETDRV = $C33C

;; Drive 0, not marked as defaulted.
SD20 = $C34C

;; Bit 0 is the drive.
SD22 = $C34D

;; Y = the drive, A = the place.
SD24 = $C34F

;; A ':' after the first character: the character before it, '0' or '1', is the drive.
SD40 = $C352

;; No ':' at the place SETDRV looks: the drive is the default in Y with bit 7 set, to say it was not given.
SD50 = $C361

;; Sets DRVNUM for a command with at most a drive, from the character at FILTBL or else the string's last character,
;; '0' or '1'. With neither, the drive is 0 and IMAGE = $FF. Then lights the drive's LED (SETLDS), which returns to
;; the caller.
;; Out: DRVNUM = the drive
SETANY = $C368

;; Tests the character at Y; the next try is the last character.
SA05 = $C370

;; No drive given: IMAGE = $FF, drive 0.
SA10 = $C383

;; DRVNUM = bit 0, and the LED.
SA20 = $C388

;; Changes DRVNUM to the other drive, 0 or 1. X and Y are preserved.
;; In: DRVNUM = the drive
;; Out: DRVNUM = the other drive
TOGDRV = $C38F

;; Takes the file type off the names. With second names, the last is taken off (F2CNT down one) as a file type: its
;; first letter is looked up in TYPLST and TYPFLG = the type's number. Without second names, or for a letter not
;; there, TYPFLG = 0 (S0:name=P scratches only programs).
;; Out: TYPFLG = the type, or 0
FS1SET = $C398

;; Each type letter but the first (D), from the last.
FS10 = $C3B0

;; TYPFLG = Y.
FS15 = $C3B8

;; Tells whether a character is '0' or '1'.
;; In: A = a character
;; Out: A = 0 or 1 for '0' or '1' with negative clear; any other character comes back with bit 7 set and negative set
TST0V1 = $C3BD

;; Keeps bits 7 and 0.
T0V1 = $C3C7

;; Sets DRVCNT and DRVNUM, the drives to search for the stream's names, from the drives they name (FILDRV, through
;; SCHTBL). Each drive is checked for a new disk (AUTOI) and left out if it has none; when none is left, the error is
;; 74, DRIVE NOT READY. Ends by turning on the LED. Errors: 74 = DRIVE NOT READY, no drive searched has a disk.
OPTSCH = $C3CA

;; Each name, from the last: adds its drive bit to the mask on the stack.
OS10 = $C3D5

;; Drive 1's bit is the one for drive 0 shifted once.
OS15 = $C3E8

;; The mask picks SCHTBL's entry; DRVCNT is its bits 0 and 1.
OS30 = $C3EF

;; DRVNUM = bit 0 of A. With one drive to search, it is checked alone.
OS35 = $C400

;; 74 DRIVE NOT READY.
OS45 = $C41B

;; The first drive has a disk: the other is checked too (DRVNUM put back), and left out of the search if it has none.
OS50 = $C420

;; One drive: error 74 if it has no disk.
OS60 = $C434

;; On to SETLDS, which returns to the caller.
OS70 = $C439

;; Bit 6 clear: the entry's bit 7 is the drive to start on.
OS40 = $C43C

;; For each mask of drives the names ask for: bits 0 and 1 are the drives after the first to search, bit 6 set means
;; start on the first name's drive, else bit 7 is the drive.
SCHTBL = $C440

LOOKUP = $C44F

;; A search from the drive's first directory block (DELIND = 0: entries in use only).
LK05 = $C452

;; The directory is used up: on to the other drive, if DRVCNT says so.
LK10 = $C45C

;; DRVFLG set, the drive toggled and its LED on.
LK15 = $C462

;; The next entry in use; zero set at the directory's end.
LK20 = $C470

;; The entry against the names not yet found.
LK25 = $C475

;; When no name matched (ENTFND negative) the next entry follows; otherwise the same entry again, for the other names.
LK26 = $C47E

;; The end of the directory: if not all are found, the other drive.
LK30 = $C485

;; Finds the next entry that matches any name of the stream, after the one last found, whose sector (DIRSEC) is read
;; again; its details go into the tables. The three find routines share one body. On entry: FFST finds the first
;; matching entry, from the start of the directory (the scratch command enters here); FNDFIL goes on with the search
;; without reading the sector again.
;; Out: ENTFND = the matching name's index, or negative for none
FFRE = $C48B

;; DRVFLG set, the drive toggled and its LED on, then a search from its start.
FF15 = $C492

;; Finds the first matching entry, from the start of the directory.
FFST = $C49D

;; Done if FOUND says so, else the other drive, if DRVCNT has one left.
FF10 = $C4AA

;; Finds the next matching entry, going on with the search without reading the sector again.
FNDFIL = $C4B5

;; The entry against the names; no match, and not all found: the next entry.
FF25 = $C4BA

;; A match: with TYPFLG set, its type must be that one, or the search goes on.
FF30 = $C4C9

;; Returns.
FF40 = $C4D7

;; Compares the entry at DIRBUF with each name of the stream not yet found, on its drive, with '?' and '*' as
;; patterns. On a match ENTFND = the name's index, and the name's tables get the entry's type, track, sector, place
;; and record size. Calls CMPCHK first, and falls into it at its end (CP50).
;; Out: ENTFND = the matching name's index, or $FF for none
COMPAR = $C4D8

;; Every name found: returns.
CP02 = $C4E6

;; The next name not yet found.
CP05 = $C4E7

;; The name's drive must be this one, or a default drive while both are searched.
CP10 = $C4EC

;; From the name's start (FILTBL, LIMIT for its end) and the entry's byte 3.
CP20 = $C4FE

;; A character that differs fails, unless it is '?' and the entry's name has not ended (shifted space).
CP30 = $C50A

;; Both indexes on.
CP32 = $C51B

;; At the pattern's end (LIMIT), or a '*' that matches the rest.
CP33 = $C51D

;; The pattern ended: the entry's name must end there too (16 characters or a shifted space).
CP34 = $C52B

;; A match: ENTFND, PATFLG, ENTIND and ENTSEC for it.
CP40 = $C535

;; PATTYP = the entry's type with its locked bit, bit 5 set for a file not closed, and the name's pattern bit kept;
;; then the drive, the first track and sector, and the record size if REC has none.
CP42 = $C55C

;; Sets FOUND to 0 if some name of the stream is still unfound, else leaves it $FF. Starts from the last name; CC10
;; goes on from the one before F2PTR. COMPAR calls it first and falls into it at its end.
;; Out: FOUND = 0 if a name is unfound, else $FF
CMPCHK = $C589

;; The end of COMPAR's code, falling into CMPCHK.
CP50 = $C589

;; From the name before F2PTR.
CC10 = $C594

;; A pattern always counts as not found; a name with a track is found.
CC15 = $C59A

;; Not found: FOUND = 0.
CC20 = $C5A6

;; Starts a search at the directory's first block (track DIRTRK, sector 1) through the internal read channel, and
;; returns the first entry. That is one in use (zero clear, INDEX and DIRSEC set) or, with DELIND set to ask for them,
;; the first deleted one; zero is set at the directory's end. DELSEC = the first deleted entry's sector. On entry:
;; SRRE reads the sector of the entry last returned again, and goes on from it; SEARCH returns the entry after the
;; last returned, ENTFND set to $FF (no match).
;; Out: zero = clear when an entry is returned, DIRBUF = the entry
SRCHST = $C5AC

;; Zero set (the end) when the last block is used up.
SR10 = $C5C4

;; Eight entries; LSTBUF = the block's link track.
SR15 = $C5CA

;; The entry at the pointer: type 0 is a deleted one, noted in DELSEC the first time, and returned if DELIND asks for
;; deleted entries.
SR20 = $C5D7

;; An entry in use: returned, unless DELIND = 1 asks only for deleted ones.
SR30 = $C5FB

;; Reads the sector of the entry last returned (DIRSEC) again, and goes on from it (INDEX); used by FFRE and the
;; validate code.
SRRE = $C604

;; The entry after the last returned, ENTFND set to $FF (no match).
SEARCH = $C617

;; The block's eighth entry was the last: the next block (NXTBUF).
SR40 = $C629

;; INDEX and DIRSEC = the entry's place; zero clear.
SR50 = $C62F

;; Initializes a drive whose disk has changed (bit 0 of WPSW), unless AUTOFG turns it off. A drive whose seek finds no
;; disk (job results 2, 3 and $0F) is marked in NODRV instead. The 1571 does the store to NODRV in PTCH44 and the read
;; in PTCH50.
;; In: DRVNUM = the drive
;; Out: A = the drive's NODRV flag, zero set when it has a disk
AUTOI = $C63D

;; NODRV = Y (through PTCH44); a drive with a disk is initialized.
AUTO1 = $C65F

;; Back from PTCH44: initializes the drive if the flag is clear.
RTCH44 = $C664

;; A = NODRV for DRVNUM (through PTCH50).
AUTO2 = $C669

;; Copies the name at X in CMDBUF (to ',' or '=', at most 16 characters) into buffer Y at its pointer, then pads it
;; with shifted spaces ($A0) to A characters.
;; In: A = the field's length, X = the name's place, Y = the buffer's number
TRNAME = $C66E

;; Each shifted space.
TN10 = $C681

;; Returns; the name filled the field.
TN20 = $C687

;; Sets DIRBUF to the pointer of buffer Y and copies CMDBUF from X up to LIMIT there, stopping at the buffer's end.
;; In: X = the place in CMDBUF, Y = the buffer's number
;; Out: Y = the characters copied
TRCMBF = $C688

;; Each character.
TR10 = $C697

;; Returns.
TR20 = $C6A5

;; Finds where the name at X ends: LIMIT = the place of the ',' or '=' that ends it, or the string's end, at most 16
;; characters on; STRSIZ = its length. X is preserved.
;; In: X = the name's place in CMDBUF
FNDLMT = $C6A6

;; Each character.
FL05 = $C6AD

;; LIMIT set; X back.
FL10 = $C6C8

;; Builds the directory listing's next line in NAMBUF (GNSUB), keeping SA and LINDX across it.
;; Out: carry = clear after the last line
GETNAM = $C6CE

;; Builds the next line on the internal read channel: the next entry's line or, after the last, the blocks-free line
;; (carry clear). DRVFLG steps a two-drive listing through a drive's free line and the next drive's header.
;; Out: carry = clear after the last line
GNSUB = $C6DE

;; An entry: DRVFLG 0 means its line.
GN05 = $C6F7

;; DRVFLG counts down: at 0, this drive's blocks-free line and carry set; otherwise the next header.
GN050 = $C6FC

;; A drive's header line (NEWDIR), with DRVFLG and the line number's high byte cleared; carry set.
GN051 = $C70E

;; A file's line: the blocks (entry bytes 28 and 29) as its line number in NBTEMP, and X where the name ends, one
;; place less for 10 or more blocks and another for 100 or more, so the names line up.
GN10 = $C71B

;; The low byte of the block count.
GN12 = $C728

;; NAMBUF blanked; the entry's type byte: '<' after a locked file (bit 6), then its three letters from TYPLST, TP1LST
;; and TP2LST.
GN14 = $C73C

;; The type's three letters, backwards.
GN15 = $C74A

;; A '*' before the type of a file never closed (bit 7 clear), a space, then the 16 characters of the name, backwards.
GN20 = $C76B

;; Each character, from the 16th.
GN22 = $C773

;; A '"' before the name, then a search for its end: a shifted space, a '"' or the line's end.
GN30 = $C783

;; The closing '"'.
GN35 = $C793

;; Bit 7 off for the rest, so shifted spaces print as spaces.
GN37 = $C798

;; The next matching entry (FNDFIL); carry set.
GN40 = $C7A7

GN45 = $C7AB

;; Fills the NBSIZ bytes of NAMBUF with spaces.
BLKNB = $C7AC

;; Each byte, from the last.
BLKNB1 = $C7B0

;; Builds the listing's header line from the BAM, read first: the drive as the line number, reverse on ($12), then the
;; disk name in quotes, its ID and its format, shifted spaces shown as spaces. A missing last format character is
;; shown as '1'.
NEWDIR = $C7B7

ND10 = $C7DC

;; Each byte down to the first: a shifted space becomes a space.
ND15 = $C7E5

;; Into NAMBUF+2 on.
ND20 = $C7ED

;; Builds the line BLOCKS FREE. in NAMBUF, with the free count as its line number (NUMFRE).
MSGFRE = $C806

;; Each character, from the last.
MSG1 = $C80B

;; The text BLOCKS FREE., MSGLEN characters.
FREMSG = $C817

;; S: scratches (deletes) files. A type filter (FS1SET), the drives, then each matching entry, unless its file is open
;; or locked (bit 6): the entry is cleared and written, a relative file's side-sector chain freed, then the file's
;; chain, unless the file was never closed. Ends with message 01, FILES SCRATCHED, TRACK the count. Reached through
;; the command table.
SCRTCH = $C823

;; An entry that matches: open or locked is left.
SC15 = $C835

;; The file's own chain from FILTRK and FILSEC, unless PATTYP's bit 5 says it was never closed.
SC17 = $C855

;; R0, the count, up one.
SC20 = $C86B

;; The next match (FFRE).
SC25 = $C86D

;; TRACK = the count; on to SCREND with message 1.
SC30 = $C872

;; Frees a file's blocks from TRACK and SECTOR along their links: each is freed in the BAM and read for the next link,
;; on the internal read channel, with WBAM's bit 6 set while the BAM is in memory. At the last block the BAM is
;; written out and the channel freed.
;; In: TRACK = the file's first track, SECTOR = its first sector
DELFIL = $C87D

;; Each block: the link at its start goes into TRACK and SECTOR; track 0 is the last.
DEL10 = $C894

DEL2 = $C894

;; Frees the next block and reads it.
DEL1 = $C8AD

;; Gives the directory entry at DIRBUF type 0 (deleted), and writes its sector and waits for it.
;; In: DIRBUF = the entry
DELDIR = $C8B6

;; D: there is no second drive to copy to, so it is always a 31 SYNTAX ERROR. A C without ':' comes here too. Reached
;; through the command table. Errors: 31 = SYNTAX ERROR.
DUPLCT = $C8C1

FORMAT = $C8C6

;; Waits until the job's bit 7 clears.
FMT105 = $C8E0

;; Done.
FMT110 = $C8EF

;; C: copies files. The BAM's buffer and the channels are freed (the BAM marked out of memory), the ':' is found
;; (without one, DUPLCT's error), the names are parsed with their drives; one destination name without patterns is
;; needed, else error 30; then COPY. When none of IMAGE's bits 6, 4, 2 and 0 is set (one destination, one source) it
;; also tests whether the destination name starts with '*'. A '*' sets bit 7, which the check at DX0020 (AND
;; #%11011001) rejects anyway, so that test is redundant. Reached through the command table. Errors: 30 = SYNTAX
;; ERROR, the names' shape is wrong; 31 = SYNTAX ERROR, no ':'; 34 = SYNTAX ERROR, a ',' before the ':'.
DSKCPY = $C8F0

;; The names (TC30) and their drives.
DX0000 = $C90C

DX0005 = $C90F

;; 30 SYNTAX ERROR.
DX0010 = $C923

;; IMAGE: no pattern, one destination, second names given; then COPY.
DX0020 = $C928

;; Not reached: what is left of copying a whole disk (the rest is commented out in the listing). It clears REC, DRVCNT
;; and the first two FILTRK entries, sets DRVNUM from the second name's drive and DELSEC nonzero, and moves the second
;; name's place to the first. Kept, since its bytes are in the ROM.
PUPS1 = $C932

COPY = $C952

;; 64 FILE TYPE MISMATCH.
COP01 = $C982

;; Append: the destination's channel is moved from the internal read address to the write one, positioned at its end,
;; then CY10 goes on from the second source.
COP05 = $C987

;; An ordinary copy: CY, then ENDCMD.
COP10 = $C9A1

;; Makes a new file from the sources. The sources must exist and the destination not (CHKIO); the destination is
;; opened on the internal write channel and added to the directory; then each source is copied. On entry: CY10 copies
;; the sources from X (the first) to F2CNT-1.
CY = $C9A7

;; For each source from X to F2CNT-1: it is opened (OPIRFL), a relative one's records are made first (CYEXT), then its
;; bytes are put to the write channel; the write channel is closed after the last.
;; In: X = the first source
CY10 = $C9B9

;; EOIFLG = EOISND, 'not the end'.
CY10A = $C9CE

;; The byte to the write channel.
CY15 = $C9D5

;; The next byte (GIBYTE), until the last-record flag is set.
CY20 = $C9D8

;; The next source, if any; else the copy's channel and file are closed.
CY30 = $C9EA

;; Opens source F2PTR for reading on the internal channel: its drive, its entry (the directory track, ENTSEC, ENTIND),
;; TYPE from PATTYP, then OPREAD. The pointer is set to its first data byte (1 for a relative file, 2 for others).
OPIRFL = $C9FA

;; The pointer to Y.
OPIR10 = $CA31

;; Reads the next byte of the internal read channel into DATA; falls into GCBYTE.
GIBYTE = $CA35

;; The same from the channel SA selects (the append code comes here): DATA = the byte, EOIFLG = 0 if it was the last,
;; and, when it was the last of a file that is not relative, the channel's last-record flag is set.
;; Out: DATA = the byte, EOIFLG = 0 if it was the last
GCBYTE = $CA39

;; Returns.
GIB20 = $CA52

;; A relative source: finds the last side sector of the source and of the copy, then adds records to the copy (ADDR1)
;; until it is as long as the source.
CYEXT = $CA53

RENAME = $CA88

;; FILDRV set; both names looked up.
RN10 = $CA97

;; Checks the sources of a copy or rename. TYPE = the first source's type; each source, F2CNT-1 down to F1CNT, must
;; have been found (FILTRK not 0).
;; Out: X = F1CNT - 1
;; Errors: 62 = FILE NOT FOUND, a source was not found.
CHKIN = $CACC

;; Each source.
CK10 = $CAD6

;; All found.
CK20 = $CAE6

;; Checks the sources (CHKIN), then each destination name, F1CNT-1 down to 0, which must not exist. Errors: 62 = FILE
;; NOT FOUND, a source was not found; 63 = FILE EXISTS, a destination exists.
CHKIO = $CAE7

;; A name found is the error.
CK25 = $CAEA

;; The next name down.
CK30 = $CAF4

;; M-R, M-W and M-E: reads, writes or executes drive memory. The '-' must be character 1, else 31 SYNTAX ERROR; the
;; address comes from characters 3 and 4 into TEMP. M-R reads, M-W writes from character 6 on (character 5 is the
;; count), M-E jumps to the address. M-W returns to the idle loop with the error channel as PARSXQ set it, 00 OK. M-R
;; with a count points the error channel at the memory (CB+2 and +3, LSTCHR+ERRCHN); with one byte it sends DATA and
;; then a RETURN. M-E returns only if the user's code does. Reached through the command table. Errors: 31 = SYNTAX
;; ERROR, no '-' or a letter other than R, W or E.
MEM = $CAF8

;; M-E: jumps to the address in TEMP.
MEMEX = $CB1D

;; M-R: the byte at the address goes into DATA. With a count (character 5) of 0 or 2 or more, the error channel's
;; pointer is set to the address plus one (only the low byte moves, so an address ending $FF wraps in its page) and
;; its last byte to the address plus the count less one (0 gives 256 bytes), so the bytes are read on channel 15
;; straight from memory. A count of 1, or none, takes M30.
MEMRD = $CB20

;; One byte: GE15 resets the error channel's pointer to its buffer less one, and GE20 makes DATA ready to talk.
M30 = $CB45

;; 31 SYNTAX ERROR.
MEMERR = $CB4B

;; The copy loop of M-W.
M10 = $CB50

;; M-W: copies the bytes of the command from character 6 on to the address, as many as character 5 says (a count of 0
;; writes one, the loop being a do-while). Then returns to the idle loop without ENDCMD.
MEMWRT = $CB50

USER = $CB5C

;; Handles U0: jumps to BURST_ROUTINES, which decodes the burst command in the third character, or sets USRJMP to
;; UBLOCK, the ROM's table, and returns. Start-up calls it. Six NOPs follow, left from the 1541's code.
USRINT = $CB63

;; The entry for the character, then ENDCMD.
US10 = $CB6C

;; Jumps through entry ((Y-1) and 15) of the table at USRJMP, by the command's character: U1 or UA the first, U2 the
;; second, up to U9 or UI the ninth, U: or UJ the tenth. The 1571 goes through PTCH53, which executes a BRK instead of
;; the jump when the entry is SYSIRQ.
;; In: Y = the command's second character
USREXC = $CB72

;; OPEN "#": makes a direct-access channel for the block commands. The disk is initialized if needed (SA kept across
;; it); "#" alone takes any free buffer, "#n" buffer n if it is free (fewer than BFCNT, 5), else 70 NO CHANNEL. The
;; OPEN code jumps here; it ends through ENDCMD. Errors: 70 = NO CHANNEL, the buffer is taken or does not exist.
OPNBLK = $CB84

;; 70 NO CHANNEL.
OB05 = $CBA0

;; '#n': n from character 1 (parsed by BP05) into FILSEC; marked used in BUFUSE if it was free, and given the drive's
;; job.
OB10 = $CBA5

;; The buffer's bit in TEMP.
OB15 = $CBB8

;; The channel is set up: LINTAB bit 6 (reads and writes), LSTCHR $FF, ready to talk and listen, the buffer's number
;; as the first byte to read, the pointer at 1, the direct type. Then ENDCMD.
OB30 = $CBF1

BLOCK = $CC1B

;; 31 SYNTAX ERROR (no '-' or an unknown letter).
BLK10 = $CC26

;; 30 SYNTAX ERROR. BLKPAR comes here too, with too many numbers.
BLK30 = $CC2B

;; The '-': no ',' before it, then the letter after.
BLK40 = $CC30

;; Each letter, from the last.
BLK50 = $CC38

;; The handler from BCJMP into TEMP, and jumps there.
BLK60 = $CC42

;; The block commands' letters: A, F, R, W, E, P.
BCTAB = $CC5D

;; Their handlers, in BCTAB's order: BLKALC, BLKFRE, BLKRD, BLKWT, BLKEXC, BLKPTR.
BCJMP = $CC63

;; Parses the numbers after ':', or from character 3 without one, separated by spaces, commas or cursor-rights ($1D),
;; each into the parameter list (ASCHEX); F1CNT counts them. A fifth number is 30 SYNTAX ERROR. On entry: BP05 starts
;; from character Y (OPNBLK comes here for "#n"). Errors: 30 = SYNTAX ERROR, too many numbers.
BLKPAR = $CC6F

;; From character Y (OPNBLK comes here for "#n").
BP05 = $CC7C

;; Past a separator; at the string's end, returns.
BP10 = $CC8B

;; A number, then the next.
BP20 = $CC92

;; Reads the decimal number at Y (its last three digits count; any of $30-$3F is a digit, by its low four bits) into
;; FILSEC,X (low) and FILTRK,X (high) at X = F1CNT; F2PTR = the place after it.
;; In: Y = the number's place in CMDBUF
ASCHEX = $CCA1

;; Each digit, the earlier ones moved up through TEMP, TEMP+1 and TEMP+2.
AH10 = $CCAB

;; F2PTR = Y; the digits times their place values are summed.
AH20 = $CCCA

;; Each place, units first, then tens and hundreds.
AH30 = $CCD0

;; Adds the place value once per unit of the digit, carrying into TEMP+3.
AH35 = $CCD7

;; Into the parameter list at F1CNT.
AH40 = $CCE4

;; 1, 10, 100: the decimal places.
DECTAB = $CCF2

;; B-F drive track sector: checks the block (BLKTST), frees it in the BAM, then ENDCMD. Five bytes after it, LDA #1
;; and STA WBAM, are reached by nothing.
BLKFRE = $CCF5

;; B-A drive track sector: a free block is allocated; a used one is 65 NO BLOCK with the next free block after it in
;; the message, or track and sector 0 when none is left. Errors: 65 = NO BLOCK, the block is in use.
BLKALC = $CD03

;; Looks for the next free sector on the track.
BA10 = $CD06

;; None free above it on this track: the sector off the stack.
BA15 = $CD19

;; Sector 0 of each later track, up to MAXTRK, for a free one.
BA20 = $CD1A

;; 65 NO BLOCK, with the free block's track and sector (CMDER2 keeps them).
BA30 = $CD2C

;; 65 NO BLOCK, track and sector 0.
BA40 = $CD31

;; Checks the channel and the block (BKOTST), and reads it into the channel's buffer (DRTRD).
BLKRD2 = $CD36

;; Returns the channel's byte at its pointer, without moving it; Y = LINDX.
;; Out: A = the byte
GETSIM = $CD3C

;; Fetches the block (BLKRD2), then puts the block's first byte into LSTCHR, the last byte to read, and makes the
;; channel ready.
BLKRD3 = $CD42

;; B-R channel drive track sector: reads the block, from byte 1 to the count in byte 0. Then ENDCMD.
BLKRD = $CD56

;; U1 (the first entry of UBLOCK): the parameters (USER does not parse them), the block, and all 256 bytes to read
;; from byte 0, LSTCHR $FF. Then ENDCMD.
UBLKRD = $CD5F

;; B-W channel drive track sector: byte 0 = the channel's pointer less one (the bytes written, at least 1), the block
;; written, the channel's next byte made ready (through PTCH15). Then ENDCMD.
BLKWT = $CD73

;; The count into byte 0.
BW10 = $CD81

;; Writes the block, then the next byte is made ready.
BW20 = $CD8C

;; U2 (the second entry of UBLOCK): the parameters, then the buffer written as it is. Then ENDCMD.
UBLKWT = $CD97

;; B-E channel drive track sector: the block is read into the channel's buffer and called at its first byte; then
;; ENDCMD.
BLKEXC = $CDA3

;; Sets the call address, offset 0 of the channel's buffer.
BE05 = $CDAB

;; JMP (TEMP), which the JSR before it makes a call.
BE10 = $CDBA

;; B-P channel position: sets the channel's buffer pointer to the position and makes its byte ready to read. Then
;; ENDCMD.
BLKPTR = $CDBD

;; Takes the next parameter (F1PTR, moved on) as a channel: 2 to 13 with an open channel, else 70 NO CHANNEL. SA and
;; JOBNUM, its buffer, are set. Errors: 70 = NO CHANNEL.
BUFTST = $CDD2

;; 70 NO CHANNEL.
BT15 = $CDE0

;; SA set and the channel found.
BT20 = $CDE5

;; Finds the block command's channel (BUFTST); falls into BLKTST.
BKOTST = $CDF2

;; Reads the block's place from the parameters at F1PTR: DRVNUM, TRACK and SECTOR; the track and sector are checked
;; (TSCHK), then the LED is lit. Errors: 66 = ILLEGAL TRACK OR SECTOR, through TSCHK.
BLKTST = $CDF5

;; Checks the track and sector, then SETLDS, which returns.
BT05 = $CE08

;; Works out where the current channel's record lies in its relative file: its block, and the side sector and entry
;; that list that block. The record's byte offset (MULPLY) is divided by 254, the data bytes in a block; the remainder
;; plus 2 for the link is the place in the block (RELPTR). The quotient, the block's number, is divided by 120, the
;; blocks one side sector lists: the quotient is the side sector number (SSNUM) and the remainder, doubled and added
;; to 16, the entry in it (SSIND).
;; In: LINDX = the channel, RECL = the record number low byte, RECH = its high byte, RS = the record sizes, RECPTR =
;; the byte in the record
;; Out: RELPTR = the place in the block, SSNUM = the side sector, SSIND = the entry in it
FNDREL = $CE0E

;; Multiplies out where the current channel's record starts: (record - 1) x record size + RECPTR, the byte's offset in
;; the file's data. Records 0 and 1 are both the first, offset 0. A shift-and-add multiplication: each bit of the
;; record size, low first, adds the record number, doubled once for each bit passed, to RESULT.
;; In: LINDX = the channel, RECL = the record number low byte, RECH = its high byte, RS = the record sizes, RECPTR =
;; the byte in the record
;; Out: RESULT = the offset, three bytes
;; Uses: A, X, ACCUM, TEMP
MULPLY = $CE2C

;; Takes 1 from the record number.
MUL25 = $CE41

;; Puts the record size into TEMP, the multiplier.
MUL50 = $CE4C

;; Each bit of the size, low first: a 1 adds the shifted record number to RESULT.
MUL100 = $CE50

;; Doubles the record number for the next bit.
MUL200 = $CE57

;; The byte in the record has been added: done.
MUL400 = $CE6D

;; Divides RESULT by 254, the data bytes in a block: the quotient goes into RESULT, the remainder into ACCUM+1. It
;; loads the divisor and skips DIV120's own load of 120 with a BIT, so DIV120 must follow it.
;; In: RESULT = the dividend, three bytes
;; Out: RESULT = the quotient, ACCUM+1 = the remainder
;; Uses: A, X, ACCUM, TEMP
DIV254 = $CE6E

;; Divides RESULT by 120, the blocks a side sector lists, or by the 254 that DIV254 has already stored: the quotient
;; goes into RESULT, the remainder into ACCUM+1. Each pass moves the dividend's whole 256s (for 120, its 128s) into
;; the quotient and adds back what they were short of the divisor, until under 256 is left; the divisor is then taken
;; off once more if it fits.
;; In: RESULT = the dividend, three bytes
;; Out: RESULT = the quotient, ACCUM+1 = the remainder
;; Uses: A, X, ACCUM, TEMP
DIV120 = $CE71

;; Swaps RESULT with ACCUM+1 to +3: the dividend goes into the accumulator.
DIV100 = $CE77

;; Each step: the accumulator divided by 256.
DIV150 = $CE87

;; A byte at a time, leaving the low byte in ACCUM.
DIV200 = $CE89

;; Adds the step's quotient to RESULT and makes it the leftover: times 2 for 254, times 8 for 120.
DIV300 = $CEA3

;; Adds the low byte back in.
DIV400 = $CEB0

;; Another step while what is left is 256 or more.
DIV500 = $CEBF

;; Under 256 but not under the divisor: one more in RESULT, the divisor off the remainder.
DIV600 = $CED6

;; Done.
DIV700 = $CED8

;; Clears RESULT's three bytes.
;; Out: A = 0, RESULT = 0
;; Keeps: X, Y
ZERRES = $CED9

;; Multiplies ACCUM+1 to +3 by 4, by doubling twice.
;; Out: carry = the bit shifted out of the top byte
ACCX4 = $CEE2

;; Multiplies ACCUM+1 to +3 by 2: clears carry, then rotates them left through it.
;; Out: carry = the bit shifted out of the top byte
ACCX2 = $CEE5

;; Rotates ACCUM+1 to +3 left through carry, as a 24-bit shift.
;; In: carry = the bit that enters the low byte
;; Out: carry = the bit shifted out of the top byte
ACC200 = $CEE6

;; Adds ACCUM+1 to +3 to RESULT, a byte at a time, as a 24-bit sum.
;; Out: carry = set when the sum overflows three bytes, X = 0
;; Uses: A
ADDRES = $CEED

;; Each byte of the sum, X counting up from $FD.
ADD100 = $CEF0

;; Starts the list of channels in order of use afresh: channels 0 to 3, then the BAM's channel last, five entries in
;; LRUTBL, which STLBUF reads.
;; Out: X = CMDCHN
;; Uses: A
;; Keeps: Y
LRUINT = $CEFA

LRUILP = $CEFC

;; Makes the current channel the most recently used, by moving it to the end of LRUTBL and shifting the others down. A
;; channel the list does not hold resets it (LRUINT), which ends the routine.
;; In: LINDX = the channel
;; Uses: A, X, Y
LRUUPD = $CF09

LRULP1 = $CF0D

LRUEXT = $CF1D

;; Makes the current channel's other buffer the active one, and waits for that buffer's job. A channel with one buffer
;; first gets a second, error 70 if none is free. The block the active buffer links to is then read into the second
;; buffer, so that it is ready, unless the buffer was last written (a file being written only swaps) or the file's
;; last block has no link. Relative files use this throughout.
;; In: LINDX = the channel
;; Out: A = the job's result code
;; Errors: error 70, NOCHNL, when no buffer is free for the second one.
;; Keeps: TRACK, SECTOR
DBLBUF = $CF1E

;; Relative, or reading: swaps the buffers and reads the linked block into the new active buffer.
DBL05 = $CF57

;; Puts the saved track and sector back.
DBL08 = $CF5D

;; No link: TRACK and SECTOR back, and the swap alone.
DBL10 = $CF66

;; Swaps the two buffers.
DBL15 = $CF6C

;; Waits for the active buffer's job.
DBL20 = $CF6F

;; Error 70, NO CHANNEL (DBSET comes here too).
DBL30 = $CF76

;; Marks the current channel as used and gives it an inactive buffer if it has none: DBLBUF without the swap. Relative
;; files use it when blocks are added.
;; In: LINDX = the channel
;; Errors: error 70, NOCHNL, when no buffer is free.
DBSET = $CF7B

DBS10 = $CF8B

;; Swaps which of the current channel's two buffers is the active one, by flipping the inactive flag, bit 7, of both
;; buffer numbers.
;; In: LINDX = the channel
;; Out: X = the channel
;; Uses: A
TGLBUF = $CF8C

;; Takes a byte for the internal write channel, secondary address 18 (IWSA), and turns the drive's LED on. A relative
;; file's overflow flag is cleared first, which the copy command relies on.
;; In: DATA = the byte
;; Uses: A, X, Y, SA, LINDX
PIBYTE = $CF9B

;; Goes on to the command or file path of PUT, by secondary address.
PBYTE = $CFAF

PUT = $CFB7

;; A file's byte, by type (PIBYTE enters here).
L40 = $CFBF

;; Relative: WRTREL, the relative file's byte writer.
L41 = $CFC9

;; Direct: stores the byte and makes the next one ready (RNGET2).
L46 = $CFCE

;; Into the command buffer, unless it is full (PIBYTE enters here).
L42 = $CFD8

;; EOIFLG is not yet 0: more bytes are to come.
L50 = $CFE8

;; The last byte: CMDWAT is raised, a command is to run.
L45 = $CFED

;; Stores a byte in the active buffer at its pointer, and moves the pointer on.
;; In: A = the byte
;; Out: zero = set when the pointer wrapped to 0, the buffer being full, X = twice the buffer's number
;; Errors: error 61, FILNOP, when the channel has no active buffer.
PUTBYT = $CFF1

;; Stores the byte on the stack into buffer A (PUTSS, the side sector's writer, enters here).
PUTB1 = $CFFD

;; The I command, in the command table: parses the drive number and initializes that drive, which ends the command.
;; -05 goes through PTCH74, which sets WPSW and SWAPFG first; -03 calls INITDR directly.
INTDRV = $D005

ID20 = $D00B

;; Gives the BAM its buffer if it has none, and seeks to the directory track, which reads the disk's ID into HEADER.
;; In 1571 mode the seek goes through PTCH24, which also probes the second side to decide MAXTRK. The no-buffer path
;; loads error 70 (NOCHNL) and enters the error routine at CMDER3 in -03 and at CMDER2 in -05, which adds the message.
;; Out: A = the job's result code
ITRIAL = $D00E

;; The buffer, marked inactive, becomes the BAM's.
IT20 = $D024

;; The buffer becomes the job, with the header 18/0, and the seek is run.
IT30 = $D02C

;; Initializes the current drive: forgets its BAM images, closes its channels, seeks the directory track and keeps the
;; disk's ID, reads the BAM, notes its DOS version, and clears the drive's changed and not-ready flags. On a 1571 disk
;; in 1571 mode the read of the BAM also finds out whether the disk is double sided (PTCH23 in -03, PTCH73 in -05).
;; In: DRVNUM = the drive
;; Errors: any a job's error gives.
INITDR = $D042

;; Counts the blocks the BAM shows free, leaving out the directory track's, into NDBL and NDBH for the drive; in 1571
;; mode on a double-sided disk PTCH40 adds the second side's count. The BAM-building routines jump here after they
;; build a BAM. RTCH51 is the same address, where PTCH51 returns.
;; In: DRVNUM = the drive
NFCALC = $D075

;; Same address as NFCALC: where PTCH51, which clears the drive's WPSW and NODRV flags, returns to.
RTCH51 = $D075

;; Each track's count.
NUMF1 = $D07D

;; Four bytes on; track 18's entry ($48) skipped.
NUMF2 = $D083

;; Reads the block at TRACK and SECTOR into the active buffer, waits for it, and leaves its link in TRACK and SECTOR.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: TRACK = the link's track, 0 for the file's last block, SECTOR = the link's sector
STRRD = $D09B

;; Reads a file's block as STRRD does and, when the file goes on, starts the read of its next block into a second
;; buffer. Relative files use it.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: TRACK = the first block's link track, SECTOR = its link sector
STRDBL = $D0AF

;; The second buffer, and the read started in it.
STR1 = $D0B7

;; Starts a read job on the active buffer. Its header, the track and sector, is the caller's to set already. The
;; buffer's pointer is zeroed.
;; Out: X = the buffer
RDBUF = $D0C3

;; Starts a write job on the active buffer. Its header is the caller's to set already. The buffer's pointer is zeroed
;; and, for a channel of a type below relative, the channel's block count goes up.
;; Out: X = the buffer
WRTBUF = $D0C7

;; Starts the job in A on the active buffer and zeroes its pointer; for types below relative the channel's block count
;; (NBKL, NBKH) goes up.
;; In: A = the job command
;; Out: X = the buffer
STRTIT = $D0C9

;; Restores X to the buffer and returns.
WRTC1 = $D0E8

;; Finds the channel a secondary address reads: its number goes into LINDX. Secondary address 15 reads the error
;; channel; addresses above 18 are taken modulo 16.
;; In: SA = the secondary address
;; Out: X = the channel, or the address's index in LINTAB when it has none, carry = set when the address has no read
;; channel, clear (with LINDX = the channel) when it has
;; Uses: A
FNDRCH = $D0EB

;; Secondary address 15 reads the error channel (secondary address 16).
FNDC20 = $D0F3

;; The secondary address's entry in LINTAB: bit 7 is clear for a read channel.
FNDC25 = $D0F9

FNDC30 = $D106

;; Finds the channel a secondary address writes: bit 7 of its entry in LINTAB marks a write channel, and bit 6 a
;; relative file's, which is written too. Addresses above 18 are taken modulo 16.
;; In: SA = the secondary address
;; Out: X = the channel, or the address's index in LINTAB when it has none, carry = set when the address has no write
;; channel, clear (with LINDX = the channel) when it has
;; Uses: A, Y
FNDWCH = $D107

FNDW13 = $D10F

;; The channel is found: LINDX = it, carry clear.
FNDW10 = $D119

FNDW15 = $D121

FNDW20 = $D123

;; Gets the current channel's file type, and compares it with the relative type.
;; In: LINDX = the channel
;; Out: A = the file type, X = the channel, zero = set for relative, carry = set for relative or above
TYPFIL = $D125

;; Gets the indexes the byte routines use: the active buffer's place in the pointer table, and the channel. The
;; relative files' routines use it too.
;; In: LINDX = the channel
;; Out: X = twice the active buffer's number, Y = the channel
;; Uses: A
GETPRE = $D12F

;; Takes the next byte of the active buffer, and moves its pointer on. In a file's last block, whose last byte's place
;; is known (LSTCHR), the pointer goes to 0 after that byte, so the zero flag marks it as the buffer's end does.
;; In: LINDX = the channel
;; Out: A = the byte, zero = set when the pointer reached 0: the buffer's last byte, or the file's, X = twice the
;; buffer's number, Y = the channel
GETBYT = $D137

;; Moves the pointer on and returns the byte.
GETB2 = $D14D

;; No last byte known: the zero flag is set when the pointer wraps.
GETB1 = $D151

;; Reads a sequential file's next byte. At a buffer's end the next block becomes the active one and the block after it
;; is started reading; with the file's last byte the channel is marked as ready to send it with EOI.
;; In: LINDX = the channel
;; Out: A = the byte
;; Errors: any a read job's error gives.
RDBYT = $D156

RD0 = $D15D

RD01 = $D164

;; The other buffer: its link, and a read of the block after into this one.
RD1 = $D16A

;; Returns.
RD3 = $D191

;; Link track 0: LSTCHR gets the last byte's place.
RD4 = $D192

;; Writes a byte into a file. When the buffer fills, it goes out: a next block is allocated, linked and started
;; writing.
;; In: A = the byte
;; Errors: error 72, DSKFUL, when no block is free.
WRTBYT = $D19D

;; Allocates the next block, links the full buffer to it, starts its write, and swaps to the other buffer with its
;; pointer at 2 (APPEND enters here).
WRT0 = $D1A3

;; Same as INCPTR (the same address).
INCPNT = $D1C6

;; Moves the active buffer's pointer on by A, and DIRBUF with it.
;; In: A = the amount
;; Out: A = the new pointer, X = twice the buffer's number
INCPTR = $D1C6

;; Sets the current drive to the one the active buffer's last job was for.
;; Out: DRVNUM = the drive, X = the buffer
;; Uses: A
SETDRN = $D1D3

;; Allocates a write channel: GETRCH with carry set.
;; In: A = the number of buffers wanted, 0 to 2
;; Errors: error 70, NOCHNL.
GETWCH = $D1DF

;; Frees the secondary address's old channel and gives it a new one, with the buffers asked for. LINTAB records it,
;; with bit 7 set for a write channel, and the channel's buffer slots are emptied.
;; In: A = the number of buffers wanted, 0 to 2, SA = the secondary address, carry = set for a write channel
;; Out: LINDX = the channel
;; Errors: error 70, NOCHNL, when no channel or buffer is free; the buffers taken are released.
GETRCH = $D1E2

;; Carry set for a write channel (GETWCH enters here).
GETR2 = $D1E3

GETR52 = $D1F3

;; The secondary address's entry in LINTAB = the channel.
GETR55 = $D1F5

GETBF = $D1F8

GETR3 = $D206

;; Releases the buffers and gives error 70, NO CHANNEL (OPNRCH and OPNWCH come here without a side-sector buffer).
GBERR = $D20F

;; The first buffer is the channel's BUF0; the second, if wanted, comes next into BUF1.
GETR5 = $D217

;; Returns.
GETR4 = $D226

;; Frees a secondary address's channel, except for 15's, which is never freed: its entry is cleared, its status set
;; not ready, its buffers released and its place marked free in LINUSE.
;; In: SA = the secondary address
;; Uses: A, X, Y, LINDX
FRECHN = $D227

;; Releases the channel, whether it was a read or a write channel (FRERD and FREWRT are the same address).
FRECO = $D22E

FRERD = $D22E

FREWRT = $D22E

RELINX = $D249

REL15 = $D24D

REL10 = $D253

;; Returns.
FRE25 = $D259

;; Frees the current channel's buffers, its two data buffers and its side sector's, and empties their slots.
;; In: LINDX = the channel
;; Uses: A, X, Y
RELBUF = $D25A

;; The second buffer.
REL1 = $D26B

;; The side sector's buffer.
REL2 = $D27C

;; Returns.
REL3 = $D28D

;; Takes a free buffer, looking in the second byte of BUFUSE first, then the first, and stealing an inactive one
;; (STLBUF) when none is free. Once the buffer's last job is done its JOBS and LSTJOB entries are given DRVNUM, and
;; its pointer is set to 2.
;; In: DRVNUM = the drive
;; Out: A = the buffer's number, X = the same, negative (A = $FF) when there is none
;; Keeps: Y
GETBUF = $D28E

;; Waits for the buffer's job, then sets it up.
GBF1 = $D2A3

;; Restores Y; A = X.
GBF2 = $D2B6

;; Finds the first free buffer in a byte of BUFUSE and marks it used.
;; In: Y = 0 for buffers 0 to 7, 1 for buffers 8 to 15
;; Out: X = the buffer's number, negative when the byte has none free
;; Uses: A, Y
FNDBUF = $D2BA

FB1 = $D2BC

;; Marks the bit found.
FB2 = $D2C8

FB3 = $D2D8

;; Returns (FREIAC ends here when there is nothing to free).
FRI20 = $D2D9

;; Frees the current channel's inactive buffer, if it has one, which empties its slot. Relative files use it.
;; In: LINDX = the channel
;; Uses: A, X, Y
FREIAC = $D2DA

FRI10 = $D2E9

;; Marks a buffer free in BUFUSE, by rotating its 16 bits once round and clearing the buffer's on the way.
;; In: A = the buffer's number
;; Uses: A, X, Y
FREBUF = $D2F3

FREB1 = $D2F9

FREB2 = $D303

;; Frees the channels of secondary addresses 14 down to 1. The NEW command uses it.
;; Uses: A, X, Y, SA, LINDX
CLRCHN = $D307

CLRC1 = $D30B

;; Frees every channel, of secondary addresses 14 down to 0, whose active buffer's last job was for the current drive.
;; In: DRVNUM = the drive
;; Uses: A, X, Y, SA, LINDX
CLDCHN = $D313

CLSD = $D317

CLD2 = $D334

;; Takes an inactive buffer from a channel, trying the least recently used channels first (LRUTBL). Only a buffer
;; whose job finished without an error is taken; its slot is emptied. In -05 the check of the job's code goes through
;; PTCH54, which also accepts code 15 (no drive) as finished.
;; Out: A = the buffer's number, negative (A = $FF) when there is none
;; Keeps: T0
STLBUF = $D339

;; Each channel's first buffer.
STL05 = $D33E

;; Its second buffer.
STL10 = $D348

;; The next in LRUTBL.
STL20 = $D355

;; An inactive buffer: T0 = its slot.
STL30 = $D35E

;; Waits for its job; one with an error is passed over (-03), or, in -05, passed to PTCH54.
STL40 = $D363

;; Where PTCH54 returns for a job that did not finish well: the search goes on.
RTCH54 = $D36B

;; The buffer's slot is cleared.
STL50 = $D373

;; T0 back; A = the buffer.
STL60 = $D37A

;; Finds the first free channel in LINUSE and marks it used.
;; Out: A = the channel
;; Errors: error 70, NOCHNL, when all are used.
FNDLNX = $D37F

FND10 = $D383

FND30 = $D391

;; Takes the next byte of a secondary address's read channel, with the drive's LED on. The copy command uses it.
;; In: SA = the secondary address
;; Out: A = the byte
GBYTE = $D39B

GET = $D3AA

GET00 = $D3B4

;; The last byte went with EOI: the channel is marked not ready.
GET0 = $D3CE

;; Not after EOI: secondary address 0, a load, is the listing or the file; others by type.
GET1 = $D3D3

GET2 = $D3D7

;; A direct channel's next byte; after the last the pointer wraps. Only the direct type (7) gets here: a user channel
;; (type 3) takes SEQGET.
RNDGET = $D3DE

;; The pointer on, then the byte (the block commands enter here).
RNGET1 = $D3EC

;; The byte at the pointer goes into CHNDAT, and the channel is marked ready, with EOI at LSTCHR (PUT and the block
;; commands enter here).
RNGET2 = $D3EE

RNGET4 = $D3F0

;; Returns.
RNGET3 = $D3FF

;; A sequential file's byte, through RDBYT.
SEQGET = $D400

;; The byte in A goes into CHNDAT.
GET3 = $D403

;; With the directory listing active, the listing's next byte.
GET6 = $D409

;; The error channel: after the message's last byte comes a RETURN with EOI, and the error is reset to 00, OK.
GETERC = $D414

;; The message's next byte.
GE10 = $D433

;; The message's last byte went: the pointer goes back before ERRBUF, so a RETURN comes next (the memory-read command
;; enters here).
GE15 = $D43A

;; The channel is marked ready to talk (the memory-read command enters here).
GE20 = $D443

;; Stores CHNRDY and CHNDAT for the error channel.
GE30 = $D445

;; Moves to the file's next block when the active buffer links to one, through RDBYT.
;; Out: zero = set when there is no next block (only that case is meaningful)
NXTBUF = $D44D

NXTB1 = $D45F

;; Reads TRACK and SECTOR into the buffer of JOBNUM, and waits for it.
;; In: JOBNUM = the job, TRACK = the block's track, SECTOR = its sector
DRTRD = $D460

;; Writes the buffer of JOBNUM to TRACK and SECTOR, and waits for it.
;; In: JOBNUM = the job, TRACK = the block's track, SECTOR = its sector
DRTWRT = $D464

;; Runs the job in A for DRVNUM, its header set, and waits (DRTRD and DRTWRT enter here).
;; In: A = the job command
DRT = $D466

;; Opens the internal read channel, secondary address 17 (IRSA), on TRACK and SECTOR as a file, and sets its pointer
;; to 2.
;; In: TRACK = the first block's track, SECTOR = its sector
OPNIRD = $D475

;; Opens it as a file of the type in A (the utility loader enters here).
;; In: A = the file type
OPNTYP = $D477

;; Opens the internal write channel, secondary address 18 (IWSA).
OPNIWR = $D486

;; Adds a block to the directory: allocates the next block, three sectors on from the last on track 18, links the
;; current one to it and writes it, then clears the buffer for the new block, whose link is 0 and $FF. Errors: error
;; 72, DSKFUL, when no block is free.
NXDRBK = $D48D

;; Zeros to the buffer's end.
NXDB1 = $D4BB

;; Sets the active buffer's pointer, and DIRBUF with it.
;; In: A = the pointer
;; Out: A = the pointer, X = twice the buffer's number
SETPNT = $D4C8

;; Frees the internal read and write channels, secondary addresses 17 and 18.
;; Uses: A, X, Y, SA, LINDX
FREICH = $D4DA

;; Sets DIRBUF to the active buffer's pointer.
;; Out: A = its low byte, X = twice the buffer's number
GETPNT = $D4E8

;; Same address as SETDIR.
GP1 = $D4EB

;; Loads the pointer of the buffer in A, not the active buffer's: DIRBUF gets its position and its page (GP1 is the
;; same address).
;; In: A = the buffer
SETDIR = $D4EB

;; Reads a byte of the active buffer, without moving its pointer.
;; In: A = the byte's place in the buffer
;; Out: A = the byte, X = the buffer, Y = 0
DRDBYT = $D4F6

;; Starts job X's command in CMD on the drive of that job's last job: sets the command's drive bit and falls into
;; SETJOB.
;; In: X = the job, CMD = the command
SETLJB = $D506

;; Starts a job: checks its header against the disk and queues its command. The header's track must be from 1 to below
;; MAXTRK (36 or 71, one past the last track, set by the disk in the 1571's drive), and, for a write, its sector below
;; the track's count and its disk must also be of this DOS's version, or none is read yet. CMD holds the header's
;; sector while it is checked.
;; In: A = the command, with its drive bit, X = the job
;; Out: JOBNUM = the job
;; Errors: error 66, BADTS, for a bad header; error 73, CBMV2, for a write to a disk of another version.
SETJOB = $D50E

;; A = drive 1's DSKVER.
SJB2 = $D535

;; A version of 0 (none read yet) passes; any other must be VERNUM.
SJB3 = $D538

;; A write's sector must be below the track's sector count.
SJB4 = $D53F

;; Reports error 66, ILLEGAL TRACK OR SECTOR, for the job's header, which goes into TRACK and SECTOR for the message.
;; It does not return. Errors: error 66, BADTS.
TSERR = $D54A

;; Reports 66 with TRACK and SECTOR as they are; TSCHK branches here.
TSER1 = $D54D

;; Sets TRACK and SECTOR to the header of JOBNUM's job, a track and a sector byte per job.
;; In: JOBNUM = the job
;; Out: TRACK, SECTOR = its header
;; Uses: A, X
HED2TS = $D552

;; Checks TRACK, from 1 to below MAXTRK, and SECTOR, below the track's sector count, and returns if they are good.
;; In: TRACK = the block's track, SECTOR = its sector
;; Errors: error 66, BADTS.
TSCHK = $D55F

;; Reports error 73 (the disk's DOS version is not this one's) for the job's header. NEW jumps here too. Errors: error
;; 73, CBMV2.
VNERR = $D572

;; The tail of SETJOB, reached with the command on the stack: puts the command in CMD and for job JOBNUM in the job
;; queue and in its last-job entry, which starts the job.
;; In: JOBNUM = the job, the stack = the command
SJB1 = $D57A

;; Reads the job's sector and waits, by running DOJOB with the read command.
;; In: JOBNUM = the job, TRACK = the block's track, SECTOR = its sector
DOREAD = $D586

;; Writes the job's sector and waits: DOJOB with the write command.
;; In: JOBNUM = the job, TRACK = the block's track, SECTOR = its sector
DOWRIT = $D58A

;; Runs the job command in A, for the current drive and JOBNUM's job, and waits for it. It falls into WATJOB.
;; In: A = the command, without its drive bit, DRVNUM = the drive, JOBNUM = the job
;; Out: A = the job's result code
;; Errors: the job's error. Only the codes that are not retried (8, 11, 15) and the bump path return it instead when
;; bit 7 of JOBRTN asks.
DOJOB = $D58C

;; Runs command A, which already has its drive bit, for job X.
;; In: A = the command, X = the job
DOIT = $D590

;; Runs CMD again for job X, after a caller has set a new header.
;; In: X = the job, CMD = the command
DOIT2 = $D593

;; Waits for job X to finish, recovering from its errors, and then clears JOBRTN.
;; In: X = the job
;; Out: A = the job's result code
;; Errors: the job's error, as for DOJOB.
WATJOB = $D599

;; Tests job X once, recovering from its error if it has one.
;; In: X = the job
;; Out: carry = set while the job is still running, clear when it is done, A = the job's result code
;; Errors: the job's error, as for DOJOB.
TSTJOB = $D5A6

;; Write protect (8), ID mismatch (11) and no drive (15) are not retried: returned if JOBRTN asks, else reported.
TJ10 = $D5BA

OK = $D5C2

;; Carry set: still running.
NOTYET = $D5C4

;; Error recovery: selects the job's drive and its LED mask, and retries the job REVCNT times.
RECOV = $D5C6

;; Keeps the job's type, and turns a write into a sector seek (SECSEK) for the rest of the recovery, so nothing is
;; written while the head is off.
REC01 = $D5E3

;; Unless REVCNT bit 6 turns them off, retries with the head offset by each entry of OFFSET in turn.
REC0 = $D5F4

;; Moves the head by the next offset (through PTCH12, which also keeps the offset in ADRSED), subtracts it from TOFF
;; (the negated total, for PTCH13 to undo), and retries; a 0 ends the table.
REC1 = $D600

;; Moves the head back by the total offset (PTCH13).
REC3 = $D625

;; REVCNT bit 7 clear: tries a bump.
REC5 = $D631

QUIT = $D635

;; Reports the job's code as a DOS error through ERROR, which does not return.
QUIT2 = $D63F

;; Returns the error if JOBRTN asks; else queues a bump on the drive.
REC7 = $D644

;; Waits for the bump, then retries the job through DOREC (up to REVCNT bits 0-5 times).
REC8 = $D651

;; The job, or its sector seek, worked: a write is put back and retried for real.
REC9 = $D65C

;; Restores DRVNUM and Y; A = the job's code, carry clear.
REC95 = $D66D

;; Moves the head by half-tracks, one MOVHED at a time: inward for a positive count, outward for a negative one.
;; In: A = the half-tracks, signed
;; Out: A = 0
HEDOFF = $D676

;; One half-track inward (Y = 1).
HOF1 = $D67C

;; One half-track outward (Y = $FF).
HOF2 = $D688

HOF3 = $D692

;; Asks the controller for one half-track step, by putting it in the drive's PHASE entry for the end of the pass to
;; act on, and waits until the controller has taken it.
;; In: Y = 1 to step in, $FF to step out
;; Keeps: A
MOVHED = $D693

MH10 = $D69A

;; Requeues the job's last command up to REVCNT bits 0 to 5 times, flashing the drive's LED on each try, until it
;; works, and leaves the LED on.
;; In: X = the job
;; Out: A = the job's result code
;; Uses: Y
DOREC = $D6A6

;; Toggles the LED and requeues the job.
DOREC1 = $D6AB

DOREC2 = $D6B9

;; Turns the LED back on and returns the code.
DOREC3 = $D6C4

;; Sets the active buffer's job header to TRACK and SECTOR.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: X = twice the current drive
SETHDR = $D6D0

;; The same for buffer A. Leaves X = DRVNUM x 2.
;; In: A = the buffer
SETH = $D6D3

;; Writes the directory entry for the file being opened, in the first deleted slot or, when there is none, in a new
;; block: its type, first track and sector, name, side sector and record size. The file name table and the channel
;; then hold its place in the directory.
;; In: TRACK = the file's first block's track, SECTOR = its sector, TYPE = its type, SA = its secondary address, LINDX
;; = its channel
;; Out: ENTSEC, ENTIND = the entry's place, DSEC, DIND = the channel's copy of it
;; Keeps: LINDX, SA
ADDFIL = $D6E4

;; The last search's sector is the drive's: its first deleted slot, read in if need be.
AF08 = $D715

;; No deleted slot noted: the search goes on for one.
AF10 = $D726

;; None: a new block, its first slot.
AF15 = $D730

;; The entry at DELIND.
AF20 = $D73D

;; The type.
AF25 = $D74D

;; The 11 bytes after the name (DIRBUF+16 to +26, the entry's bytes 19 to 29 counted from its type) cleared.
AF30 = $D76F

;; The sector written; the variables back.
AF50 = $D790

OPEN = $D7B4

OP02 = $D7CF

;; Stores the file type in A, and ends the command.
;; In: A = the file type, with the drive
ENDRD = $D7EB

;; "$": the directory.
OP021 = $D7F3

;; Not secondary address 0: the directory as a sequential file.
OP04 = $D7FF

;; "#": a direct channel (the block command's).
OP041 = $D815

;; No program loaded yet: drive 0 initialized, and its first program.
OP0415 = $D81C

;; The name, after a colon if there is one.
OP042 = $D82B

;; More than a drive before it is error 30, SYNTAX ERROR.
OP049 = $D834

OP05 = $D837

;; Back to the drive number, if any.
OP10 = $D83C

;; The name is parsed into the file name tables and looked up; then the type and mode, if given.
OP20 = $D840

;; Secondary address back; secondary address 0 or 1, a load or save, is read or write mode, program type.
OP40 = $D876

;; The type given, else the file's, else sequential.
OP45 = $D891

;; Write mode, or read.
OP50 = $D8A7

;; A relative file: its record size follows; one that is not there is opened for writing.
OP60 = $D8B1

;; A pattern or an existing file needs @; a file not closed has its entry deleted first.
OP75 = $D8C6

OP77 = $D8CD

;; A closed entry: there, it needs @; not there, it is written.
OP80 = $D8D9

;; There: error 63, FILE EXISTS, unless @; for a pattern, error 33.
OP81 = $D8E1

;; Error 33, BADFN (a pattern).
OP815 = $D8F0

OP82 = $D8F5

;; Reading: error 62, FILE NOT FOUND, if not there.
OP90 = $D940

OP95 = $D945

;; Unless modifying, a file not closed is error 60, WRITE FILE OPEN.
OP100 = $D94A

;; Its type must be the one asked.
OP110 = $D95C

;; Error 64, FILE TYPE MISMATCH.
OP115 = $D965

;; Append (not relative): the entry marked not closed, and written.
OP120 = $D96A

;; Opens the file for reading; append then goes on to APPEND.
OP125 = $D990

;; Opens a read channel on the file the search found: the side sector and record size from its directory entry, and
;; the entry's place for the channel. A record size given that differs from the entry's is an error.
;; In: DIRBUF = the entry, F2PTR = the name's place in the file name tables, REC = the size asked, 0 for none
;; Errors: error 50, NOREC, when the record size differs.
OPREAD = $D9A0

;; The channel on its first block.
OP130 = $D9C3

;; Opens a write channel on the drive of the name, and adds its directory entry; it falls into the end of OPEN.
OPWRIT = $D9E3

;; A load or save keeps the file's start (PRGTRK, PRGSEC, PRGDRV) for "*"; the command ends (OPEN enters here).
OPFIN = $D9EF

;; On to the command's end, ENDSAV.
OPF1 = $DA06

;; Reads one parameter of the name, after its first, as a mode letter (R, W, A, M) or a file type letter, and sets
;; MODE or TYPE if it is one.
;; In: X = the parameter's place in the file name tables
;; Uses: A, Y
CKTM = $DA09

CKM1 = $DA11

;; Then the types.
CKM2 = $DA1C

CKT1 = $DA1E

;; Returns.
CKT2 = $DA29

APPEND = $DA2A

;; The pointer; CHNRDY ready to listen, LINTAB marked for writing.
AP30 = $DA42

;; Opens the directory for a load, secondary address 0: parses the pattern ("$", "$0" or "$:name") and starts the
;; listing, leaving its first byte ready.
;; In: CMDBUF = the command, CMDSIZ = its length
LOADIR = $DA55

LD01 = $DA62

;; No name: the pattern "*".
LD02 = $DA6D

;; A name, after a colon or not.
LD03 = $DA86

;; The name is parsed into the file name tables, for both drives.
LD05 = $DA90

;; The drives, the header, the first match, the listing.
LD10 = $DA9E

LD20 = $DAA7

CLOSE = $DAC0

;; The internal channels.
CLS05 = $DAD1

;; Not secondary address 0: secondary address 15 closes every channel; others their own, secondary address 1 the
;; internal ones too.
CLS10 = $DAD4

;; The last command's error.
CLS15 = $DAE9

;; Secondary address 15: addresses 14 down to 0, each closed.
CLSALL = $DAEC

;; The next one.
CLS20 = $DAF0

;; The last command's error.
CLS25 = $DAFF

;; Closes a secondary address's channel by its type: a direct channel writes the BAM, a relative file goes through its
;; own steps, and a write channel writes its last block and closes its directory entry. The channel is then freed.
;; In: SA = the secondary address
CLSCHN = $DB02

;; The channel, by type.
CLSC28 = $DB0C

;; The BAM is written out, through MAPOUT.
CLSC30 = $DB26

;; The channel is then freed.
CLSC31 = $DB29

;; A relative file: its record written, its last side sector found, the block count worked out; a changed file closes
;; its entry.
CLSREL = $DB2C

;; The channel is then freed.
CLSR1 = $DB5F

;; Writes a sequential file's last block: a file with nothing in it gets a RETURN. When the last buffer is empty it
;; counts the block out of NBKL and NBKH and rewrites the previous block's link as 0 and $FF, but does not give the
;; block back: the one WRTBYT allocated stays marked used in the BAM (the same slip as in the 1541's code). The link
;; is set to 0, with the last byte's place, and the block is written and waited for.
;; In: LINDX = the channel
CLSWRT = $DB62

;; The buffer's pointer.
CLSW10 = $DB76

;; One block fewer.
CLSW15 = $DB88

;; The last byte's place = pointer - 1.
CLSW20 = $DB8C

;; Closes a written file's directory entry: sets its closed bit and block count. A replace (the entry's replace bit)
;; swaps the new chain in and deletes the old one.
;; In: LINDX = the channel, SA = the secondary address
;; Errors: error 67, $67, when a replaced file has no new chain.
CLSDIR = $DBA5

;; The new chain's start into the entry, bytes 26 and 27 cleared, and the old chain deleted.
CLSD4 = $DC06

;; Closed bit set.
CLSD5 = $DC21

;; The block count, the sector written, SA and LINDX back.
CLSD6 = $DC29

;; Opens a read channel with one buffer on TRACK and SECTOR, of file type TYPE; the first block is read and its first
;; byte made ready. A relative file also gets read-write mode, its record size, its side sector read and its first
;; record.
;; In: TRACK = the first block's track, SECTOR = its sector, TYPE = the type, REC = the record size for a relative
;; file, SA = the secondary address
;; Errors: error 70, NOCHNL, when no channel or buffer is free.
OPNRCH = $DC46

;; In the last block LSTCHR = the link's sector, the last byte's place.
OR10 = $DC65

;; SS = the buffer; side sector read.
OR20 = $DC81

;; The next record is 2, the first record is set up, and TRACK and SECTOR are put back (OPNWCH enters here for a new
;; relative file).
OROW = $DC98

;; The first byte into CHNDAT, ready to talk.
OR30 = $DCA9

;; Sets both of the current channel's buffers' pointers to 2, makes its second buffer inactive and clears its block
;; count and last byte's place (through PTCH41, which does the clearing).
;; In: LINDX = the channel
;; Uses: A, X, Y
INITP = $DCB6

INITP_NO_FIRST_BUFFER = $DCC3

INITP_NO_SECOND_BUFFER = $DCD2

;; Opens a write channel with one buffer on the first free block, ready to listen. A relative file also gets its first
;; side sector, and its first block of empty records, written.
;; In: TYPE = the type, REC = the record size for a relative file, SA = the secondary address, DRVNUM = the drive
;; Errors: error 70, NOCHNL, when no channel or buffer is free; error 72, DSKFUL.
OPNWCH = $DCDA

;; Read-write, its record size, a side-sector buffer.
OW10 = $DCFD

;; The side sector: its block, its header (link, last byte, number, record size, its own place), the first data block;
;; written; then empty records.
OW20 = $DD16

;; Puts a byte into the side sector's buffer at its pointer, through PUTB1. The code of the open routines holds it,
;; though the side sector routines are its users.
;; In: A = the byte
;; Out: zero = set when the pointer wrapped to 0
PUTSS = $DD8D

;; Sets or clears the flag bits in A in the channel's file type: carry set sets them, carry clear clears them. Nothing
;; calls it; it falls into SETFLG when carry is set.
;; In: A = the bits, carry = set to set them, clear to clear them
SCFLG = $DD95

;; Sets bits A in the current channel's file type, which holds the relative files' flags.
;; In: A = the bits
;; Uses: A, X
SETFLG = $DD97

;; Clears bits A in the current channel's file type, which holds the relative files' flags.
;; In: A = the bits
;; Uses: A, X
CLRFLG = $DD9D

;; Stores A in the file type (SETFLG ends here).
CLRF10 = $DDA3

;; Tests bits A of the current channel's file type.
;; In: A = the bits
;; Out: A = the file type ANDed with them, zero = set when they are clear, X = the channel
TSTFLG = $DDA6

;; Tests whether the active buffer's last job was a write.
;; Out: zero = set for a write
;; Uses: A, X
TSTWRT = $DDAB

;; Looks for a channel, of secondary address 0 up, that has the directory entry found open: the same drive, and the
;; same directory place.
;; In: ENTFND = the entry's place in the file name tables
;; Out: carry = clear when a channel has it, with Y = the channel, set when none has it
TSTCHN = $DDB7

;; Each secondary address.
TSTC20 = $DDB9

;; Not it: the next.
TSTC30 = $DDC2

TSTRTS = $DDC9

;; The channel's drive, entry sector and entry index against the entry's.
TSTC40 = $DDCA

;; Writes the active buffer back to its block if it is dirty, and waits for the write to finish. A clean buffer is
;; left alone.
SCRUB = $DDF1

;; The return of SCRUB.
SCR1 = $DDFC

;; Puts TRACK and SECTOR into the active buffer as its link, its first two bytes, and marks the buffer dirty (SDIRTY).
;; In: TRACK = the link's track, SECTOR = the link's sector
;; Out: DIRBUF = the buffer's start, Y = 1
SETLNK = $DDFD

;; Reads the active buffer's link into TRACK and SECTOR. The buffer's own pointer is not moved.
;; Out: TRACK = the link's track, SECTOR = the link's sector, DIRBUF = the buffer's start, Y = 1
GETLNK = $DE0C

;; Makes the active buffer the last block of its file: the link's track is 0 and its sector byte is the channel's
;; next-record place NR less 1, which is the offset of the last byte in use.
;; Out: DIRBUF = the buffer's start, Y = 1
NULLNK = $DE19

;; Points DIRBUF at the start of the active buffer.
;; Out: DIRBUF = the buffer's start, A = 0, Y = 0, X = twice the buffer's number
SET00 = $DE2B

;; Finds the read channel for the secondary address in SA (FNDRCH), ignores whether one was found, and falls into
;; GETHDR.
;; In: SA = the secondary address
CURBLK = $DE3B

;; Reads the block the active buffer holds from its job header into TRACK and SECTOR.
;; Out: TRACK = the block's track, SECTOR = its sector, JOBNUM = the buffer's number
GETHDR = $DE3E

;; Starts a write of the active buffer to the block at TRACK and SECTOR, through SJ10. The caller waits for the job
;; (WATJOB).
;; In: TRACK = the track, SECTOR = the sector
WRTAB = $DE50

;; Starts a read of the block at TRACK and SECTOR into the active buffer, through SJ10. The caller waits for the job
;; (WATJOB).
;; In: TRACK = the track, SECTOR = the sector
RDAB = $DE57

;; Starts a write of the active buffer to the block its header names, and clears the buffer's dirty bit. It does not
;; test the bit first (SCRUB does); the caller waits (WATJOB).
WRTOUT = $DE5E

;; Starts a read of the active buffer from the block its header names. Nothing in this ROM calls it, as with the 1541
;; DOS it comes from.
RDIN = $DE65

;; Starts a write of the channel's side-sector buffer to the block its header names. It sets the command and branches
;; into RDS5. The caller waits (WATJOB).
WRTSS = $DE6C

;; Starts a read of the channel's side-sector buffer from the block its header names. It falls into RDS5.
RDSS = $DE73

;; Takes the command in A, takes the channel's side-sector buffer into X, and starts the job on it (SJ30). A channel
;; with no side-sector buffer has $FF there, which is negative, so the routine falls on into SJ10 and uses the active
;; buffer instead.
;; In: A = READ or WRITE
RDS5 = $DE75

;; The tail the block starters share. It sets the active buffer's job header from TRACK and SECTOR (SETHDR) and notes
;; the drive in its LSTJOB entry.
;; In: CMD = the job, TRACK, SECTOR = the block, DRVNUM = the drive
SJ10 = $DE7F

;; Clears the active buffer's dirty bit (CDIRTY) and takes the buffer's number into X, then starts the job.
SJ20 = $DE8B

;; Starts the job in CMD on buffer X with the drive of its last job (SETLJB).
;; In: X = the buffer, CMD = the job
SJ30 = $DE92

;; Reads the active buffer's link into TRACK and SECTOR through its pointer, which is left at 2, past the link.
;; Out: TRACK, SECTOR = the link
RDLNK = $DE95

;; Copies A bytes, counting down, from the start of buffer Y to the start of buffer X. A count of 1 to 129 copies that
;; many bytes; 0 and 130 to 255 copy one, as the loop ends on a test of the negative flag. Its one caller copies 16
;; bytes.
;; In: A = the count, Y = the source buffer's number, X = the destination buffer's number
B0TOB0 = $DEA5

B02 = $DEB9

;; Fills buffer A with zeros.
;; In: A = the buffer's number
;; Out: A = 0, Y = 0
CLRBUF = $DEC1

CB10 = $DECC

;; Points DIRBUF at the start of the channel's side-sector buffer and reads the side sector's own number from its byte
;; 2.
;; Out: A = the side sector's number, DIRBUF = the buffer's start, X = the buffer's number, Y = 2
SSSET = $DED2

;; Points DIRBUF at byte A of the channel's side-sector buffer.
;; In: A = the offset
;; Out: DIRBUF = the buffer's start plus A, X = the buffer's number
SSDIR = $DEDC

;; Points DIRBUF and the side-sector buffer's own pointer (BUFTAB) at byte A of the buffer.
;; In: A = the offset
;; Out: A = the offset, X = twice the buffer's number
SETSSP = $DEE9

;; Puts side sector SSNUM into the side-sector buffer, reading it if it exists and is not there, and points at its
;; entry SSIND. Past the file's end it points at the file's last entry instead (SSEND).
;; In: SSNUM, SSIND = the side sector and the entry wanted
;; Out: overflow = clear when the entry exists and is pointed at, set when it is past the file's end
;; Errors: 67 ILLEGAL TRACK OR SECTOR, when the side sectors' links do not make sense (BREAK).
SSPOS = $DEF8

;; Past the end: points at the last entry (SSEND) and returns with overflow set.
SSP10 = $DF0B

;; In the file: points at entry SSIND and returns with overflow clear.
SSP20 = $DF12

;; Reads a side sector into buffer A and waits. Its track and sector are at (DIRBUF),Y, and the drive comes from the
;; file type of channel X.
;; In: A = the buffer's number, X = the channel, DIRBUF, Y = where the track and sector are
;; Out: JOBNUM = the buffer
IBRD = $DF1B

;; Would write a side sector the same way. Nothing in this ROM calls it, and it falls into IBOP.
IBWT = $DF21

;; Builds the command from the channel's drive and the job in A, puts the track and sector into the buffer's header,
;; and runs the job and waits (DOIT2).
IBOP = $DF25

;; Gets the side-sector buffer's pointer, with DIRBUF there.
;; Out: A = the pointer's low byte
GSSPNT = $DF45

;; The body of the block-count loop: adds NSSP (120, the entries of a whole side sector) to the count in T1 and T2. It
;; falls into SSCALC, which counts X down through it.
;; In: X = the number of side sectors
SCAL1 = $DF4C

;; Adds 120 per side sector to the count in T1 and T2, X times, then half of T3 (the entries) and T4 (the side
;; sectors' own blocks): a file's block count. Falls into ADDT12.
;; In: X = the number of side sectors, T1, T2 = the count so far, T3 = the entries' bytes (2 per entry), T4 = the side
;; sectors' blocks
;; Out: T1, T2 = the count
SSCALC = $DF51

;; Adds A to the two-byte count in T1 and T2.
;; In: A = the amount
;; Out: T1, T2 = the count plus A
ADDT12 = $DF5C

;; No carry out of the low byte: returns.
ADDRTS = $DF65

;; Tests whether entry SSIND of side sector SSNUM is in the buffer and used.
;; In: SSNUM, SSIND = the entry
;; Out: negative = set when the entry is past the file's end, overflow = set when the side sector exists but is not in
;; the buffer
;; The exits are: negative and overflow clear, the entry is in the buffer and used; negative clear and overflow set,
;; the side sector exists but is not in the buffer; negative set, past the end, with overflow clear if the side sector
;; is in the buffer and set if it has no link.
SSTEST = $DF66

;; The side sector is in the buffer but the entry is empty: past the end.
ST10 = $DF77

;; Another side sector is wanted: looks for its link in the buffer's table of side sectors (byte 4 on).
ST20 = $DF7B

;; The number is 6 or more, or has no link: past the end.
ST30 = $DF8B

;; The side sector exists but is not in the buffer.
ST40 = $DF8F

;; Gets the active buffer of the current channel: BUF0's byte if its top bit is clear, else BUF1's, with the dirty bit
;; (bit 6) taken off.
;; In: LINDX = the channel
;; Out: A = the buffer's number, X = LINDX
GETACT = $DF93

;; Takes the dirty bit off.
GA1 = $DF9B

;; As GETACT, and also notes where the buffer's byte is kept (LBUSED), for writing it back, and its flags: negative
;; and overflow come from the byte's bits 7 and 6, and overflow is the dirty bit.
;; In: LINDX = the channel
;; Out: A = the buffer's number with the dirty bit off, LBUSED = the byte's index, T1 = the byte, overflow = the dirty
;; bit
GAFLGS = $DF9E

GA2 = $DFA0

;; The buffer number, with the flags taken from the byte's top bits.
GA3 = $DFB0

;; Gets the inactive buffer of the current channel, the byte with bit 7 set.
;; Out: A = the byte, zero = set if it has none ($FF), X = LINDX
GETINA = $DFB7

;; Compares with $FF, the byte for none.
GI10 = $DFBF

;; Puts buffer A, with bit 7 set, into the slot the active buffer is not in.
;; In: A = the buffer's number
PUTINA = $DFC2

;; The first slot is the active one: puts the buffer into the second.
PI1 = $DFCD

;; Moves the channel to its next record. The record number goes up, and if the record starts in the next block the
;; buffers move on (NRBUF). The record's first byte goes into DATA, NR is put past the record, and its last byte is
;; found (SETLST). At the file's end it sets the last-record flag and gives a carriage return. On entry at the label:
;; NXOUT = with A the next record's place and carry set if it is in the next block (POSITN enters here).
;; In: LINDX = the channel
;; Out: DATA = the record's first byte, or CR at the file's end
NXTREC = $DFD0

;; NR of 0 means there is no next record. Otherwise, if the pointer is at or past NR, the next record starts in the
;; next block, and NRBUF gets that block first.
NXTR15 = $DFE4

;; Puts the pointer at the record's start, its first byte into DATA, and reckons the place after it (ADDNR).
NXTR20 = $DFF6

;; With A the next record's place and carry set if it is in the next block: in the last block (track link 0) that
;; place is the file's end; otherwise it is stored in NR.
NXOUT = $E009

;; Sets the last-record flag, then falls into NXTR40.
NXTR45 = $E018

;; Sets the channel's last character to its pointer and DATA to a carriage return.
NXTR40 = $E01D

;; The last record ends at the last block's end: its end is found and the next record's place is 0.
NXTR50 = $E02A

;; Not the end: A comes back, then NXTR35.
NXTR30 = $E034

;; Puts A into NR and goes on to SETLST. Called with a subroutine call inside the routine, and fallen into.
NXTR35 = $E035

;; Goes on to the next block of a relative file. It writes the active buffer if it is dirty, swaps to the other
;; buffer, which the read-ahead filled, and reads the block there now if the last job on it was a write. Then it
;; starts reading the block after into the buffer it left; that read-ahead happens only on the clean path.
NRBUF = $E03C

;; The buffer is clean: swaps without writing.
NRBU50 = $E05D

;; Starts reading the following block into the inactive buffer, unless this is the last.
NRBU70 = $E06B

;; Done.
NRBU20 = $E07B

;; Puts DATA into the active buffer at its pointer and marks the buffer dirty. At the record's end (NR) it sets the
;; overflow flag, and at the block's end it goes on to NRBUF.
;; In: DATA = the byte
RELPUT = $E07C

RELP06 = $E094

;; The next place (past the link if the block ended): is it the record's end?
RELP05 = $E096

;; It is: sets the overflow flag.
RELP07 = $E09E

;; Moves the pointer on, to NRBUF if it wraps.
RELP10 = $E0A3

;; Done.
RELP20 = $E0AA

;; Takes a byte sent to a relative channel. It puts the byte in the record, adding blocks first past the file's end.
;; At EOI it fills the record's rest with zeros, moves to the next record, and reports 51 RECORD OVERFLOW if it was
;; too long. A byte past the record's end without EOI is dropped.
;; In: DATA = the byte, EOIFLG = 0 at EOI
;; Errors: 51 RECORD OVERFLOW at EOI after a record that was too long, and the errors of ADDREL (52, 50, 67, 72, 71).
WRTREL = $E0AB

;; Puts DATA (RELPUT). Jumped to after the file was extended.
WR10 = $E0B2

WR20 = $E0B7

;; EOI after an overflow: the overflow error goes into ERWORD.
WR30 = $E0BC

;; Fills the record's rest (CLREC), moves to the next record (RD40), and reports the error in ERWORD, or OK.
WR40 = $E0C8

;; No error: OKERR.
WR45 = $E0D6

;; The last-record or overflow flag is set: past the last record, extends the file; otherwise drops the byte.
WR50 = $E0D9

WR51 = $E0E1

;; Past the last record: ADDREL, keeping DATA, then clears LRF and goes on to WR10.
WR60 = $E0E2

;; Puts zeros in the rest of the record, until the overflow flag says it is full.
CLREC = $E0F3

CLR10 = $E104

;; Sets the channel's changed-file flag (DYFILE) and the active buffer's dirty bit.
SDIRTY = $E105

;; Clears the active buffer's dirty bit.
CDIRTY = $E115

;; Readies a relative channel's next byte in CHNDAT, with EOI on the record's last. At a record's end it readies the
;; next record's first byte; past the file's end it reports 50 RECORD NOT PRESENT. On entry at the label: RD15 = the
;; byte at the active buffer's pointer, readied (POSITN enters here); RD05 = past the end. Errors: 50 RECORD NOT
;; PRESENT, after a carriage return with EOI is readied.
RDREL = $E120

;; The record is in the file: if the pointer is already at the record's last byte, goes to the next record (RD40);
;; otherwise steps the pointer on, to NRBUF if it wraps.
RD10 = $E127

RD15 = $E138

;; Loads the byte at the pointer.
RD20 = $E13B

;; Stores it into CHNDAT and marks the channel ready, or ready with EOI if it is the record's last (LSTCHR).
RD25 = $E13D

;; The record's last byte: EOI.
RD30 = $E14D

;; Moves to the next record (NXTREC) and readies its first byte.
RD40 = $E153

;; Past the end: a carriage return with EOI is readied, and 50 RECORD NOT PRESENT is reported. It does not return.
RD05 = $E15E

;; Sets the channel's last character, LSTCHR, to the place of the record's last nonzero byte, looking in the next
;; buffer first if the record runs into it. An all-zero record ends at its first byte.
SETLST = $E16E

;; Takes the record size into R2: the number of bytes to look at. R1, the record's last place (NR less 1, or $FF if
;; the record ends the block), is set before.
SETL01 = $E17E

;; Nothing in the next buffer: looks back from the block's end.
SETL05 = $E19D

;; Looks in the active buffer.
SETL10 = $E1A4

;; Stores the place in LSTCHR.
SETL40 = $E1AC

;; Looks back from byte R1 of the active buffer, down to byte 2 and for at most R2 bytes, for one that is not zero.
;; In: R1 = the place to start, R2 = how many bytes to look at
;; Out: carry = set if found, with A = its place
FNDLST = $E1B2

;; Each byte.
FNDL10 = $E1B7

;; Not found: carry clear.
FNDL30 = $E1C4

;; Found: carry set, A = its place.
FNDL20 = $E1C8

;; Finds the file's last side sector from the link table and puts it in the buffer, with SSNUM its number, and SSIND
;; and the pointer at its last entry: the last data block. Errors: 67 ILLEGAL TRACK OR SECTOR (BREAK), when the side
;; sectors' links are not in order.
SSEND = $E1CB

;; Steps back a link.
SE10 = $E1D8

;; Tests the link; the first one in use names the last side sector, which is read if it is not the one in the buffer.
SE20 = $E1DC

;; Its own link must be 0 (else BREAK); its byte 1, the last used, less 1, is the last entry.
SE30 = $E1EF

;; Ends the command with error 67 ILLEGAL TRACK OR SECTOR: the side sectors do not make sense. It does not return.
BREAK = $E202

RECORD = $E207

;; The channel is found (else 70 NO CHANNEL) and its flags are cleared. It must be a relative file, or 64 FILE TYPE
;; MISMATCH.
R20 = $E219

;; A relative file: the drive, record number and ready state are set, then the offset.
R30 = $E228

R35 = $E253

;; Sets the offset in the record, RECPTR: the command's offset less 1 (0 if it gave none or 1) when that is inside the
;; record, else 0 after 51 RECORD OVERFLOW is noted in ERWORD. Then finds the record and its side sector (FNDREL,
;; SSPOS). The listing labelled this address twice, R35 and R40; it is one address.
R40 = $E253

;; In the file: goes to POSITN.
R50 = $E265

;; Ends the command (ENDCMD), which reports the error in ERWORD if there is one.
R60 = $E272

;; With the side sector placed, puts the record's block in the active buffer (POSBUF), the pointer at RELPTR, NR past
;; the record, and the record's first wanted byte readied (RD15). Also reached after ADDREL has extended the file.
;; In: DIRBUF = the side-sector entry for the record's block, RELPTR = the place of the wanted byte in its block,
;; RECPTR = the offset wanted in the record
;; Errors: 67 ILLEGAL TRACK OR SECTOR (BREAK), if the record size is under RECPTR. The code after the jump to RD15 is
;; dead: it would end the command with 51 RECORD OVERFLOW.
POSITN = $E275

;; The record's end: RELPTR plus the record size less RECPTR, plus 2 if it runs into the next block.
P2 = $E289

;; Goes to NXOUT, then readies the byte at RD15.
P30 = $E291

;; Makes the active buffer hold the data block the side-sector pointer names, and the other buffer the block after. If
;; the block is already there nothing is read. If the wanted block is the buffer's next, it swaps buffers and frees
;; the old one, reading nothing after. Otherwise it reads.
;; In: DIRBUF = the side-sector entry (the block's track and sector)
POSBUF = $E29C

;; Not in the buffer: writes it if dirty (SCRUB) and takes its link. If that is 0 (the last block) it goes to P80;
;; else, if the block wanted is that link, it swaps and frees the old buffer (FREIAC), reading nothing.
P10 = $E2AA

;; Not the next: frees the inactive buffer (FREIAC)...
P75 = $E2BF

;; ...and reads the block wanted, and the one after into the other buffer (STRDBL).
P80 = $E2C2

;; Tests whether the active buffer holds the block named at (R3): its header's block (GETHDR), then BHERE2.
;; In: R3 = the address of the track and sector wanted
;; Out: zero = set if it does
BHERE = $E2D0

;; Tests whether TRACK and SECTOR are the block named at (R3).
;; In: TRACK, SECTOR, R3 = the address of the track and sector to compare with
;; Out: zero = set if they are the same
BHERE2 = $E2D3

;; The track matches: compares the sector.
BH10 = $E2DC

;; Makes the active buffer a block of empty records: zeros after the link, with $FF at each record's start, from NR
;; (where the last record ended in the block before). It leaves NR at the last record's place, or 0 if it ends the
;; block.
NULBUF = $E2E2

;; Each byte from 2 to the block's end.
NB10 = $E2E9

;; Each record in the block: $FF at its start (the listing's comment says a carriage return).
NB20 = $E2F1

;; Done.
NB30 = $E303

;; Reckons the next record's place: NR plus the record size; an NR of 0 gives 2.
;; In: LINDX = the channel
;; Out: A = the place, carry = set if that is in the next block, X = LINDX
;; In the next block the place is moved past the link; exactly the block's end gives 2 with zero set.
ADDNR = $E304

;; In the next block: 2 more, for its link.
AN05 = $E318

;; Done.
AN10 = $E31B

;; Extends the file to the record wanted. It counts the blocks and side sectors needed against the free blocks, then
;; adds blocks of empty records, with new side sectors as they fill, writes the BAM, and ends at the record (POSITN).
;; On entry at the label: ADDR1 = with the end found (the C command's relative copy enters here). Errors: 52 FILE TOO
;; LARGE, 50 RECORD NOT PRESENT, 67 ILLEGAL TRACK OR SECTOR (a bad side sector), and 72 DISK FULL and 71 DIR ERROR
;; from allocating a block (NXTTS).
ADDREL = $E31C

;; With the end found: counts the free blocks (NUMFRE) and what is needed.
ADDR1 = $E33B

;; The side-sector pointer past the file's last entry.
AR10 = $E355

;; 52 FILE TOO LARGE: more than 6 side sectors, or not enough free blocks. It does not return.
AR20 = $E363

;; The entries needed...
AR25 = $E368

;; ...and the side sectors, into SSCALC's count; R2 is set if it is one block.
AR30 = $E372

;; Compares with the free blocks (NBTEMP).
AR35 = $E38F

;; Room: NR from the last block's sector link, and a new block linked to it.
AR40 = $E39D

;; Each new block but the last: in the other buffer, linked to one more new block, filled with empty records.
AR45 = $E3B6

;; The last new block: empty records, link ended (NULLNK).
AR50 = $E3C8

;; Writes the block and puts its track and sector into the side sector, starting a new side sector (NEWSS) if that one
;; is full.
AR55 = $E3D4

;; The entry is put (PUTSS); goes on while blocks remain.
AR60 = $E3F9

;; Ends the side sector (link 0, its last byte), writes it and the BAM, and finds the record again.
AR65 = $E418

;; Still not in the file: 50 RECORD NOT PRESENT. It does not return.
AR70 = $E444

;; Starts a side sector in a new block. It copies the link table into it, adds itself to the table, writes it, makes
;; it the side-sector buffer, links the old one to it, and adds it to every earlier side sector's table.
NEWSS = $E44E

;; Swaps the new side sector in as the channel's side-sector buffer, puts the old one in the active buffer and sets
;; its link to the new block (TRACK, SECTOR). Reached only by falling through.
NS20 = $E4AC

;; The side sector before is read into the active buffer...
NS40 = $E4D1

;; ...the new side sector's track and sector are put in its table and written; goes on while earlier ones remain.
NS50 = $E4DE

;; The error messages as "nn, text,tt,ss" is built from them: each entry has its BCD number or numbers, then its text,
;; whose first and last bytes have bit 7 set, with tokens (bytes below $20) for words that messages share. The entries
;; for the words themselves come last (tokens 3 to $B: FILE, OPEN, MISMATCH, NOT, FOUND, DISK, ERROR, WRITE, RECORD).
;; ERMOVE searches the table from its start for a number. A message may have several numbers (20 to 24 and 27 are all
;; READ ERROR). Message 73 is CBM DOS V3.0 1571.
ERRTAB = $E4FC

ERROR = $E60A

;; The 1541's ERROR, which the patch continues at. The job's track and sector, from HDRS, go in the message. The error
;; code, the low nybble of the code in A, becomes the DOS's number: codes 2 to 11 are 20 to 29, code 0 (the code $10)
;; is 24, and code $0F is 74, drive not ready. While VALIDATE runs, CMDNUM is set to $FF instead, the message is set,
;; the drive reinitialized and the command ended at CMDER3.
RTCH46 = $E60D

;; Code 0, which is $10 with its high nybble dropped: error 24.
ERR1 = $E625

;; The code plus $20, less 2: 20 to 29 in BCD.
ERR2 = $E627

;; Validating? Then the message is set, the drive initialised and the command ended at CMDER3, skipping CMDER2.
ERR3 = $E62D

;; Not validating: the number back, and on into CMDER2.
ERR4 = $E644

;; Sets the message for an error, with the current track and sector, and ends the command with CMDER3: it never
;; returns.
;; In: A = the error's number, in BCD
;; Errors: the number in A.
CMDER2 = $E645

;; Ends a failed command and goes idle: it never returns. It clears the command buffer and the deferred BAM write,
;; starts the error LED flashing, frees the internal channels, and resets the stack pointer to TOPWRT. For a data
;; channel it then frees the channel, unless it is a relative or direct one, of the listener or talker the bus had.
;; The calls at TLKERR and LSNERR are followed by three NOPs, as in the 1541's -05 DOS; the earlier 1541 builds had a
;; call to the bus error routine there, which released the bus and went idle without returning.
CMDER3 = $E648

;; Talking: the read channel (FNDRCH).
TLKERR = $E680

;; Listening: the write channel (FNDWCH).
LSNERR = $E688

;; Frees the channel in LINDX unless its file is a relative or direct one, whose type TYPFIL gives as RELTYP or above.
TLERR = $E68E

;; On to the idle loop, which never returns.
ERR10 = $E698

;; Makes a number below 100 BCD by counting up in decimal mode, then puts its digits like BCDDEC. In -03 the counting
;; runs with the interrupt flag as the caller left it; -05 goes through PTCH67, which saves the flags, disables
;; interrupts for the count and restores them, so an interrupt cannot run in decimal mode.
;; In: A = a number from 0 to 99, Y = the offset into the message being built, at (CB+2)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2, decimal = clear
HEXDEC = $E69B

;; One count up, for each unit of the number.
HEX0 = $E69F

;; The count is done: binary mode again. Falls into BCDDEC.
HEX5 = $E6AA

;; Puts a BCD number's two digits, as characters, at the message's end.
;; In: A = the BCD number, Y = the offset into the message being built, at (CB+2)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2
BCDDEC = $E6AB

;; Puts a digit's character at the message's end. X is preserved.
;; In: A = the digit, in the low nybble, Y = the offset into the message being built, at (CB+2)
;; Out: A = the character, Y = advanced by 1
BCD2 = $E6B4

;; Stops the error LED's flashing and sets the message 00, OK,00,00, as ERRMSG does.
OKERR = $E6BC

;; Sets the message for an error with no block: its track and sector are 0.
;; In: A = the error's number, in BCD
ERRTS0 = $E6C1

;; Builds the error message "nn,TEXT,tt,ss" in ERRBUF, with the current track and sector, and makes the error channel
;; ready to talk it. The message's first byte goes to the channel's byte, its last byte's offset to the channel's last
;; byte, and the channel's status is set to RDYTLK. The channel's read position, (CB+2), is left at the message's
;; second byte.
;; In: A = the error's number, in BCD
;; Out: CHNDAT+ERRCHN = the message's first byte, LSTCHR+ERRCHN = the offset of the message's end, CHNRDY+ERRCHN =
;; RDYTLK
ERRMSG = $E6C7

;; The track, then the sector, each after a comma, and the channel's end and status.
ERMSG2 = $E6E3

;; Finds an error's entry in ERRTAB and copies its text to the message being built, with its tokens expanded: it calls
;; itself for each. It copies nothing when no entry has the number. R0 is preserved.
;; In: A = a BCD error number or a word token, Y = the offset into the message, at (CB+2)
;; Out: X = 0, Y = advanced past the text
ERMOVE = $E706

;; Does the byte at the pointer match the number?
E10 = $E718

;; No: past the entry's text, to its last byte.
E20 = $E722

;; Is the pointer past ETEND, which is the address of ERROR? Only then it is the table's end: a byte at it is still
;; compared, so one byte past the table may be compared as well, harmless while no message has that number.
E30 = $E727

;; The next byte, with the number back.
E40 = $E735

;; Not in the table.
E45 = $E739

;; The entry: past its other numbers, to its text's first byte, which has bit 7 set.
E50 = $E73D

;; Each byte of the text, to the last, which has bit 7 set.
E55 = $E742

;; R0 back.
E90 = $E74D

;; Puts a byte of a message's text at the message's end: a character as it is, a token as a space and then its word.
;; In: A = the byte without bit 7, Y = the offset into the message, at (CB+2)
;; Out: Y = advanced
E60 = $E754

;; A character: put as it is.
E70 = $E763

;; Moves the table pointer on one byte, then reads it as EA10 does.
;; In: X = 0, R0 = the pointer
;; Out: A = the byte without bit 7, carry = bit 7, which a text's first and last byte have set
EADV1 = $E767

;; Reads the table's byte at the pointer without moving it.
;; In: X = 0, R0 = the pointer
;; Out: A = the byte without bit 7, carry = bit 7
EA10 = $E76D

;; Reads the byte at the table pointer as EA10 does, then moves the pointer on one byte.
;; In: X = 0, R0 = the pointer
;; Out: A = the byte without bit 7, carry = bit 7
EADV2 = $E775

EA20 = $E77E

;; The boot loader's exit; nothing reaches it now.
BOOT2 = $E77F

BOOT = $E780

BOOT3 = $E780

;; Loads a utility from the disk and runs it, as the & command: it never returns. The 1571 enters through PTCH18,
;; which with bit 5 of POTA1 set takes only the first name (ONEDRV with FILTBL = 1) and otherwise scans for a shifted
;; RETURN as the 1541 did, then continues at RTCH18. The command's first name is looked up, and opened as a user file
;; (type 3). Then each record, a load address, a count, that many bytes and a checksum byte, is stored, and the first
;; record's address is jumped to, with the file count in F2CNT as the command left it for the utility. Errors: 39 =
;; the name is not found, 50 = a record's checksum is wrong, 51 = the file ends within a record.
UTLODR = $E7A3

BOOT4 = $E7A8

;; Where PTCH18 comes back: F2CNT is kept on the stack and set to 1, and the directory is searched.
RTCH18 = $E7A8

;; F2CNT back; the file's first block, from its entry, and opened as a user file.
UTLD00 = $E7C5

;; The checksum, in R1, cleared; the record's address into R2 and R3, kept on the stack for the first record (R0 flags
;; it).
UTLD10 = $E7D8

;; The byte count into R4.
UTLD20 = $E7FA

;; Each byte to the address, and into the checksum.
UTLD30 = $E802

;; R4 down; after the last byte, the checksum byte is compared with the sum, and a mismatch is 50.
UTLD35 = $E817

;; Not the file's end: the next record; at the end, a jump to the first record's address.
UTLD50 = $E82C

;; Gets the next byte of the file (GIBYTE). A record's bytes never include the file's last byte, which is read as its
;; checksum with GIBYTE alone: reaching it here (EOIFLG 0) is error 51, with the block's track and sector.
;; Out: A = the byte
;; Errors: 51 = the record overran the file.
GTABYT = $E839

;; The byte.
GTABYE = $E848

;; Adds a byte to the checksum, with the carry added back in.
;; In: A = the byte
;; Out: A = R1 = the new sum
ADDSUM = $E84B

;; The IRQ's ATN case, called by the interrupt routine: reads PA1, which clears VIA 1's CA1 flag, and sets ATNPND for
;; the idle loop to serve.
;; Keeps: X, Y
ATNIRQ = $E853

;; Serves ATN in 1541 mode: the computer is sending commands. It abandons what the drive was doing, restarts the stack
;; at TOPWRT, answers by pulling DATA, and takes the command bytes with ACPTR: UNLSN and UNTLK, the drive's own talk
;; and listen addresses, and a secondary address, which for a CLOSE ($Ex) closes the channel at once. When ATN ends it
;; goes to LISTEN, to TALK, or with nothing addressed to ILERR. It never returns. In 1571 mode (bit 5 of POTA1 set)
;; TSTATN goes to JATNSRV, the burst-aware copy of this routine, instead.
ATNSRV = $E85B

;; Waits for the computer to release CLK, which says that it is sending, or for ATN to end.
ATNS15 = $E87B

;; Takes the next command byte under ATN with ACPTR.
ATN30 = $E884

ATN35 = $E891

ATN40 = $E89B

ATN45 = $E8A9

ATN50 = $E8B7

ATN95 = $E8D2

;; ATN has ended: leaves ATN mode, releases ATNA so the hardware gets DATA back, then goes to LISTEN if the drive was
;; addressed to listen, or releases DATA, pulls CLK and calls TALK if it was addressed to talk. In 1571 mode TSTATN
;; reaches the same point of JATNSRV through PTCH45 instead.
ATNS20 = $E8D7

ATN100 = $E8ED

ATN110 = $E8FA

ATN120 = $E8FD

;; Waits for ATN to end, taking no more command bytes, then goes on at ATNS20.
ATN122 = $E902

TALK = $E909

;; Starts each byte of the talker: checks that the channel is ready to send (bit 7 of CHNRDY), else returns.
TALK1 = $E90F

NOTLK = $E915

TLK05 = $E916

TALK2 = $E925

TLK02 = $E937

TLK03 = $E941

NOEOI = $E94B

;; Sends each bit, low bit first. DATA must be released here, or the bus is in error and the routine goes to FRMERR.
;; The bit is shifted down out of CHNDAT through carry and put on DATA, which is released for a 1. Then CLK is
;; released to say the bit is valid; unless DRVTRK+1 is nonzero a short delay (SLOWD, about 40 microseconds) follows,
;; and CLK is pulled again with DATA released by CLKDAT.
ISR01 = $E95C

ISR02 = $E963

ISRHI = $E973

ISRCLK = $E976

ISR03 = $E980

ISR04 = $E987

FRMERX = $E999

;; Releases DATA: clears its output bit in PB, so the line floats high.
;; Out: A = the value written to PB
;; Keeps: X, Y
DATHI = $E99C

;; Pulls DATA low: sets its output bit in PB.
;; Out: A = the value written to PB
;; Keeps: X, Y
DATLOW = $E9A5

;; Pulls CLK low: sets its output bit in PB.
;; Out: A = the value written to PB
;; Keeps: X, Y
CLKLOW = $E9AE

;; Releases CLK: clears its output bit in PB, so the line floats high.
;; Out: A = the value written to PB
;; Keeps: X, Y
CLKHI = $E9B7

;; Reads the bus lines steadily: reads PB until two reads in a row agree. A line's input bit is set while it is
;; pulled: DATIN, CLKIN, and ATN in bit 7.
;; Out: A = the PB value
;; Keeps: X, Y
DEBNC = $E9C0

;; Receives a byte from the talker: for each of eight bits it waits for CLK released, which says that DATA holds the
;; bit, and shifts it in, low bit first. A talker that holds CLK back for more than about 256 microseconds before the
;; first bit marks the byte as the last (EOI): the drive acknowledges by pulsing DATA and clears EOIFLG. Its waits
;; call TSTATN, so an ATN change leaves the routine for good, except the wait for each bit's CLK and PATCH6's wait for
;; DATA. After setting the bit count, ACP00A waits for CLK released and goes to PATCH6, which waits for DATA to read
;; released so every listener is ready, starts VIA 1 timer 1 (T1HC1 = 1) and returns to ACP00.
;; Out: A = the byte, EOIFLG = 0 when the byte came with EOI
;; Keeps: Y
ACPTR = $E9C9

;; Waits for the talker to release CLK, then releases DATA and goes to PATCH6.
ACP00A = $E9CD

;; Waits for CLK to be pulled, which starts the first bit, unless timer 1 runs out first (IFR1 bit 6): the talker took
;; too long and this is an EOI. PATCH6 comes back here.
ACP00 = $E9DF

;; An EOI: acknowledges it by pulling DATA for a short count, releases it, waits for the talker to pull CLK and clears
;; EOIFLG.
ACP00B = $E9F2

ACP02 = $E9F7

ACP02A = $E9FD

;; Receives each bit: waits for CLK released and reads the DATA bit from PB bit 0 into carry in the same read,
;; shifting it into DATA from the top, so that after eight bits the first is the lowest. Then waits for CLK pulled
;; again; after the eighth bit it pulls DATA to accept the byte and returns it.
ACP01 = $EA0B

ACP03 = $EA0B

ACP03A = $EA1A

LISTEN = $EA2E

;; No write channel ready: goes on only if the secondary address is an OPEN ($Fx), otherwise ILERR.
LSN15 = $EA39

;; Receives a byte, hands it to PUT with interrupts on and starts again with the next one.
LSN30 = $EA44

;; How the drive gives up on the bus: clears PB, releasing DATA, CLK and ATNA, and goes to the idle loop (XIDLE). The
;; computer sees the lines released and takes it as a device error. The stack is not restarted; the next ATN does
;; that.
FRMERR = $EA4E

;; Same address as FRMERR: the bus error exit, taken from ATN110 and LSN15.
ILERR = $EA4E

;; Same address as FRMERR; nothing refers to this name.
ITERR = $EA4E

;; Not reached: a jump to ATNSRV that nothing uses.
ATNLOW = $EA56

;; Checks ATN for every wait in the bus code and acts on a change at once. In ATN mode (ATNMOD set), taking the
;; commands, it returns while ATN is pulled and ends the commands when it is released; otherwise it returns while ATN
;; is released and, once it is pulled, goes to the ATN server, which drops the caller. Both exits are chosen by the
;; 1571's patches: PTCH30 picks ATNSRV (1541 mode) or JATNSRV (1571 mode, bit 5 of POTA1 set); PTCH45 picks ATNS20 or
;; the matching tail of JATNSRV. In -05 PTCH30 also reads PA1, which clears the ATN interrupt flag.
;; Keeps: X, Y
TSTATN = $EA59

TSTRTN = $EA62

;; Not in ATN mode: returns if ATN is released, else jumps to PTCH30.
TSTA50 = $EA63

;; ATN has ended while in ATN mode: jumps to PTCH45.
TATN20 = $EA6B

;; The self-test's failure blinker: blinks the activity LED for ever, and never returns. The number of blinks says
;; what failed: one for zero page, two for the ROM checksum, three for the RAM. This entry is zero page's, with X = 0;
;; the others come in at PERR with the failed test's number in TEMP. The count is kept in the stack pointer, since the
;; RAM may be bad. After the blinks the LED stays dark for three more delays, and the series starts again. On entry at
;; the label: PERR = the failed test's number, from TEMP, becomes the count of blinks less one; REA7D = where the code
;; in the patch area (PEA7A) returns, with the LEDs on.
PEZRO = $EA6E

;; The other tests' entry: the count is the test's number in TEMP, and goes into the stack pointer.
PERR = $EA71

;; Starts the blinks again, with the whole count taken back from the stack pointer into X.
PE20 = $EA74

;; One blink: lights the activity LED (LED0; LED1 is 0 and adds nothing) through PEA7A, which also makes VIA 2's port
;; B drive it.
PE30 = $EA75

;; Where PEA7A returns, the LED on: waits with it on, in a delay loop where Y counts the outer passes down to 0 and A
;; the inner ones up to 256. Then the LED goes off.
REA7D = $EA7D

;; The delay with the LED on: each outer pass starts the inner count from Y at first and from 0 after.
PD10 = $EA7E

;; The inner count up to 256.
PD20 = $EA7F

;; The same delay with the LED off. It also counts the blinks down in X: another blink while X stays 0 or more, then
;; three more waits (X down to $FC) before it starts over.
PE40 = $EA8E

;; The outer pass of the off delay.
PD11 = $EA8F

;; The inner count of the off delay.
PD21 = $EA90

;; The reset vector's target, which the UJ command also reaches: sets the processor up, tests the drive, sets its
;; tables up and falls into the idle loop. It never returns. The tests are zero page (each byte takes its own address,
;; counts up 256 times back to it, and clears), the 32K ROM (a checksum) and the RAM from $0100 to $07FF (an
;; address-sensitive pattern, then its inverse). A failure blinks the activity LED (PEZRO). With interrupts off and
;; binary mode set it first sets up the VIA 1 port directions and bus lines in a patch (PATCH5, PTCH22), which returns
;; at DKIT10.
DSKINT = $EAA0

;; The self-test, after the ports' set-up. The INX has no effect, since X is loaded again at once.
DKIT10 = $EAA7

;; Fills zero page, each byte with its own address.
PU10 = $EAAC

;; Each byte: does it still hold its address? If not, zero page failed and the LED blinks once.
PU20 = $EAB2

;; Increments the byte 256 times, which must bring it back to the address, then zeroes it, which must read back 0.
PU30 = $EAB7

;; Tests the ROM: counts TEMP up for the failure blinks, then sums the ROM's bytes from $8002 up to $FFFF (Y starts at
;; 2 only on the first page, skipping the signature bytes), each carry added into the next byte. The final carry is
;; added in, and the total must be 0; the checksum byte at $C000 is chosen to make it so. In -03 the loop starts with
;; the page after $80: the pages summed are $81 to $FF (from $8102) and then page 0, which is zero page, where -05
;; sums $80 to $FF. The -03 bytes balance only with zero page included (all 0 but TEMP), so that is deliberate.
RM10 = $EAC9

;; Each page, upwards.
RT10 = $EAD7

;; Each byte of the page (from 2 on the first page only).
RT20 = $EAD9

;; After the ROM test: the RAM test's first page, 1. The ROM test falls into it through NOPs.
CR20 = $EAEA

;; Sets the page and counts TEMP up once more for the RAM's failure blinks.
CR30 = $EAEC

;; The RAM test: pages 1 to 7, with their count in X.
RAMTST = $EAF0

;; Fills pages 1 to 7, each byte with its low address plus its page: a pattern in which no two bytes of a page share a
;; value.
RA10 = $EAF2

;; Checks each page, downwards...
RA30 = $EB02

;; ...each byte from the top: it must hold the pattern; then it gets the pattern's inverse, which must read back; then
;; it is left 0. Any difference blinks three times.
RA40 = $EB04

;; A ROM or RAM failure: on to PERR with the test's number in TEMP.
PERR2 = $EB1F

;; The tests passed, and the NMI vector points here (VNMI is set below), so a reinitialization comes with no
;; self-test. It goes through PTCH31 which sets the stack pointer to TOPWRT and returns at RTCH31.
DIAGOK = $EB22

;; Sets up everything the DOS keeps in RAM, in this order: the LED off, and ATN's interrupt on VIA 1's CA1 (PCR1 = 3,
;; IFR1 and IER1 = $82); the drive's talk and listen addresses from the device jumpers on port B bits 5 and 6 (talk
;; $48 plus the jumpers' number, and listen the talk address EOR $60); the buffers' pointers; the channels and
;; secondary addresses; the buffers' use; the disk changed flags; the user and LRU tables; the controller and its
;; mechanism (PTCH10); the NMI vector; the sector interleave (6) and the retries (5); message 73, the DOS version; the
;; bus lines; and then the burst-mode serial port (PTCH29). It does not return: it falls into the idle loop. -03 sets
;; WPSW to 1 itself. -05 does it in the patch PTCH72, which also sets SWAPFG to 1.
RTCH31 = $EB25

;; Sets up the buffer pointer table: BUFTAB gets the low byte 0 and the page from BUFIND for each of the BFCNT data
;; buffers, then the command buffer and error buffer.
INTTAB = $EB4B

;; Each data buffer's pointer, its page from BUFIND.
INTT1 = $EB4F

;; Marks every secondary address as having no channel, $FF in LINTAB.
DSKIN1 = $EB76

;; Frees each channel's buffers: $FF in BUF0, BUF1 and SS for the six channels. Then the command and error channels
;; take their buffers, the BAM's channel has none, secondary address 15 is the command channel (for writing, bit 7),
;; the internal address 16 is the error channel, the command channel is ready to listen and the error channel ready to
;; talk. BUFUSE is set so that only the five data buffers are free.
DSKIN2 = $EB7E

;; Puts message 73, the DOS version, in the error channel, clears port B, sets VIA 1's port B direction to $1A, and
;; runs PTCH29, which clears the mode bit of VIA 1's port A, sets up the CIA's timer and serial port and tests ATN,
;; then returns into the idle loop.
SETERR = $EBD5

IDLE = $EBE7

;; Each pass starts here: has ATN set ATNPND? Then the computer wants the bus.
IDL1 = $EBFF

;; Where the patch returns after running the command, then falls into IDL1.
RTCH19 = $EBFF

;; Counts, for each drive, its open files and its running jobs: drive 0's in TEMP, drive 1's in TEMP+1. The secondary
;; addresses go first, 14 down to 0, counted in TEMP+3.
IDL01 = $EC07

;; Each LINTAB entry that is not $FF is a file open: its channel's active buffer's last job (LSTJOB) says which drive
;; it is on.
IDL2 = $EC12

;; The next secondary address; then the jobs.
IDL3 = $EC2B

;; Each job in the queue (JOBS) with its top bit set is still running: its drive bit says which drive it is for.
IDL4 = $EC31

;; The next job. Then the LEDs, with interrupts off since an interrupt changes LEDPRT: the new value is built on the
;; stack from the current one less the drive's LED, and DRVNUM is kept in R0. Drive 0 is busy if TEMP is nonzero; if
;; its disk changed flag WPSW is also set, its channels are closed first (CLDCHN).
IDL5 = $EC3B

;; The busy drive's LED on.
IDL6 = $EC58

;; Drive 1, the same with its own counter and flag; its LED bit LED1 is 0 in this source, so it lights nothing.
IDL7 = $EC5C

;; The busy drive's LED bit on (a bit that is 0).
IDL8 = $EC69

;; Puts DRVNUM back and takes the LEDs from the stack. While ERWORD is nonzero the error LED is flashing, and the
;; LEDs' current state is used instead, so the flash is not lost. A count of $80 skips the timer test and counts at
;; once.
IDL9 = $EC6D

;; Times one unit of the flash: VIA 1's timer 1 high byte, started at $A0, falls below $80 in some milliseconds. While
;; it is above, nothing counts; once it has fallen it is started again and one unit counts.
IDL10 = $EC81

;; One unit counted off ERWORD. When it reaches 0 the error LED's bit (ERLED) is toggled, and the count starts again
;; from 16 units.
IDL11 = $EC8B

;; Sets the LEDs in LEDPRT and starts the next pass.
IDL12 = $EC98

;; Lists the directory as a BASIC program for LOAD "$", through a read channel with one buffer. The program's first
;; two bytes are its load address, $0401. Then each line is a link word (1 and 1, a placeholder, since BASIC links the
;; lines again after the load), the line number, the line's 27 bytes of text from NAMBUF and a 0, 32 bytes with the
;; line number's two bytes, so a buffer holds eight lines. The first line is the disk's header, with the drive as its
;; number, which the caller has built; the others come from GETNAM, until the BLOCKS FREE line, then the three zero
;; bytes that end the program.
;; In: NBTEMP = the header line's number, NAMBUF = its text, with the first matching entry already found
;; Out: A = DATA, the channel's first buffer full, or holding all of the listing, with its pointer at 0 and the
;; channel ready to talk
;; Errors: 70 NO CHANNEL, when no channel or buffer is free. On entry at the label: DIR1 = fills the active buffer
;; with the next lines from the next entry (GETDIR enters here for each buffer after the first).
STDIR = $EC9E

;; Puts the lines of the next entries into the active buffer, until it is full or the entries end. PUTBYT gives zero
;; when it fills the buffer, so a line's last byte, the 0, ends the loop at the end of the eighth line.
DIR1 = $ECEA

;; Makes the filled buffer ready to read: its pointer goes back to 0, the listing is marked active (DIRLST) and the
;; channel is ready to talk (RDYTLK), and A is DATA. The buffer is full or has the end of the listing in it.
DIR10 = $ED0D

;; Puts in the last line, "BLOCKS FREE" with the drive's free blocks as its number, then the program's end, three
;; zeros: the line's own and the zero link that no next line follows. The channel's last byte is the one before the
;; buffer's pointer, so reading stops there, with EOI. Ends in DIR10.
DIR3 = $ED23

;; Puts the 27 bytes of the listing line's text, from NAMBUF, into the active buffer.
;; Out: Y = 27
MOVBUF = $ED59

;; Puts each byte.
MOVB1 = $ED5B

;; Gives the listing's next byte, from the active buffer, and when that was the buffer's last, makes the buffer ready
;; for the lines after it. At the end of the last buffer the channel's status becomes EOIOUT, so the byte goes out
;; with EOI; before it, DIR1 refills the buffer, whose pointer has wrapped to 0.
;; Out: A = the byte
GETDIR = $ED67

;; The byte was the buffer's last: if the listing ends in this buffer (LSTCHR is nonzero) the channel's status says
;; the byte is the last, otherwise the next lines are put in.
GETD3 = $ED6D

;; Puts the next lines in the buffer (DIR1) and gives the byte again.
GD1 = $ED7E

;; Another name for VERDIR, at the same address.
VALDAT = $ED84

;; The V command: the BAM is rebuilt from the directory. It marks every block free, then used for the directory's own
;; blocks and for each closed file's, and for a relative file's side sectors too. An entry of a file that was never
;; closed is deleted, so its blocks stay free. Then the BAM is written. The command ends by jumping to ENDCMD. The
;; new, empty BAM comes from a patch, which on a double-sided disk in 1571 mode also builds the second side's map. In
;; -03 that patch (PTCH32) also clears byte 3 of the BAM sector for a single-sided disk; in -05 it is PTCH58, which
;; does so only in 1571 mode (through PTCH32A). Errors: 66 ILLEGAL TRACK OR SECTOR for a file's first block, or its
;; first side sector, that is not on the disk.
VERDIR = $ED84

;; Marks the directory's own chain, which starts with the BAM sector, 18/0, then writes the BAM (SCRBAM) and ends the
;; command.
VD10 = $ED9C

;; Marks a closed file's blocks. A relative file's side sectors come first, found by the entry's own pointer to them
;; (bytes 19 and 20); the file's first block's track and sector are kept on the stack meanwhile.
VD15 = $EDB3

;; Marks the file's chain of data blocks.
VD17 = $EDCB

;; Goes on to the next entry in use, and finishes (VD10) when there are none.
VD20 = $EDD4

;; Marks a closed file, whose type byte has bit 7 set; deletes the entry of any other.
VD25 = $EDD9

;; Marks as used in the BAM each block of the chain that starts at TRACK and SECTOR, following the links, which it
;; reads through the internal read channel. The first block is checked to be on the disk. A block's link ends the
;; chain with a track of 0. Ends by jumping to FRECHN, which frees the channel again.
;; In: TRACK = the first block's track, SECTOR = its sector
;; Out: TRACK = 0, SECTOR = the last link's second byte
;; Errors: 66 ILLEGAL TRACK OR SECTOR, when the first block is not on the disk.
VMKBAM = $EDE5

;; Reads the link of the block the channel is at: its first two bytes, the next block's track and sector.
MRK2 = $EDEE

;; Marks the block the link names and follows the link to it.
MRK1 = $EE04

NEW = $EE0D

;; Takes the drive's number from the command (error 33 if the drive was not given), lights its LED (through PTCH11,
;; which also stores the drive in NODRV), and looks for the ID after the name's comma: with one, the ID goes to DSKID
;; for the drive, the channels are freed, the format runs and the BAM's buffer is cleared (PTCH27, which also sets
;; MAXTRK from the mode).
N101 = $EE19

;; Where the format patch returns: on to N110.
RTCH27 = $EE43

;; No ID: only the directory is cleared, by initializing the drive, and the disk's format must be the DOS's, else
;; error 73.
N108 = $EE46

;; Writes a new BAM and an empty first directory block. The BAM has every block free (PTCH32, which also marks a
;; double-sided disk and builds the second side's map in 1571 mode), the name in the disk label (27 bytes), then the
;; ID, the DOS version and the format letter after it, and the format letter again in the BAM sector's third byte. The
;; BAM sector and the directory's first block are marked used, the BAM is written, and the BAM's buffer is cleared and
;; written to 18/1 as the empty directory block, linked to nothing. The BAM is then read back.
N110 = $EE56

;; Builds a new BAM in the BAM's buffer, with every block of every track free, the link to the directory's first block
;; and no images of its entries. Each track's entry is its count of free sectors, from MAXSEC, and three bytes of bits
;; with one bit set for each of those sectors. Ends by jumping to NFCALC, which counts the free blocks for the drive.
;; In: BMPNT = the BAM's buffer, as SETBPT gives it
;; Errors: those of NFCALC.
NEWMAP = $EEB7

;; Another name for NEWMAP, at the same address.
NEWMPV = $EEB7

;; Starts a track's entry, with Y at it: its three bytes of bits cleared, and its count of free sectors stored, from
;; the track, which is Y divided by four.
NM10 = $EEC7

;; Sets one bit for each of the track's sectors, in the three bytes T0 to T2, low bit first.
NM20 = $EED9

;; Stores the three bytes of bits after the count, with X from 0 to 2, and goes on to the next track, until the
;; entries end ($90, 35 tracks of four bytes).
NM30 = $EEE3

;; Writes the BAM of the drive that the active buffer's last job used, as SCRBAM does.
MAPOUT = $EEF4

;; Takes the drive number from bit 0 of A into DRVNUM, then falls into SCRBAM.
;; In: A = the drive in bit 0
MO10 = $EEFB

;; Writes the drive's BAM when it has changed: the track images go back into the BAM's buffer, each track's count is
;; checked against its bits, and the buffer is written. Does nothing when it has not. On the 1571, for a double-sided
;; disk in 1571 mode, a patch (PTCH39) also checks the second side's tracks (CHK_BLK) and the second map is written
;; with the BAM (WRT_BAM). Ends by jumping to WRT_BAM.
;; In: DRVNUM = the drive
;; Errors: 71 DIR ERROR, when a track's count differs from its bits; 70 NO CHANNEL, when the BAM has no buffer.
SCRBAM = $EEFF

;; Clears the drive's flag, finds the BAM's buffer, and puts both of the drive's images back into it.
SB10 = $EF07

;; Checks the count of each track, from 1: its entry is four bytes at the track times four in the buffer.
SB20 = $EF24

;; Points BMPNT to the start of the drive's BAM buffer, reading the BAM into one if it has none.
;; Out: BMPNT = the buffer, JOBNUM = its number
;; Errors: 70 NO CHANNEL, when the BAM has no buffer and none is free.
SETBPT = $EF3A

;; Copies the drive's count of free blocks into NBTEMP, for the directory listing and the messages.
;; Out: NBTEMP = the count, low byte then high
NUMFRE = $EF4D

;; Does what FIXBAM does, then frees the block as FRETS does. Nothing calls it.
;; In: TRACK = the block's track, SECTOR = its sector
WFREE = $EF5C

;; Marks a block free in the BAM, through the patch PTCH33: its bit is set, its track's count goes up and, off the
;; directory track, so does the drive's count of free blocks. A block that is free already is left alone. On the
;; second side (track 36 and up, in 1571 mode) the patch does the same in the second map, with its counts in the BAM
;; sector from byte $DD, and does not touch the count of track 53. A block on the directory track is a slip, as in the
;; 1541's DOS: it branches to USE10 instead, which takes one from the free blocks, where it should leave the count.
;; That count down does not borrow, and it falls into USE20, so with fewer than three blocks left, freeing a block on
;; the directory track can set error 72 DISK FULL.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: carry = set when the block was free already and nothing was done (after a change the carry should not be used)
;; Errors: those of SETBAM.
FRETS = $EF5F

;; The 1541-side half of FRETS, which the patch jumps back to after FREUSE has found the bit.
FRETS2 = $EF62

;; Adds one to the drive's count of free blocks.
FRE20 = $EF7F

;; Returns.
FRE10 = $EF87

;; Returns.
FRERTS = $EF87

;; Sets the drive's flag that its BAM has changed.
;; Out: X = DRVNUM
DTYBAM = $EF88

;; Does what FIXBAM does, then marks the block used as USEDTS does.
;; In: TRACK = the block's track, SECTOR = its sector
WUSED = $EF90

;; Marks a block used in the BAM, through the patch PTCH34: its bit is cleared, its track's count goes down and, off
;; the directory track, so does the drive's count of free blocks. A block that is used already is left alone. With
;; fewer than three blocks left, whichever block it was, it sets error 72 DISK FULL, which the error channel reports
;; while the command goes on. On the second side (track 36 and up in 1571 mode) the patch marks the second map and
;; does not count track 53. In -03 the check is a compare and a branch in place. In -05 it is the patch PTCH66, which
;; gives the same error and returns with A = 1 in the cases that it reaches.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: zero = set when the block was used already and nothing was done (after a change the flag should not be used)
;; Errors: those of SETBAM; error 72 is set as a message, not ended with.
USEDTS = $EF93

;; Where the patch returns for the first side: ends if the block was used already (BEQ to USERTS), else clears its
;; bit.
RTCH34 = $EF96

;; Takes one from the drive's count of free blocks, with a borrow into the high byte.
USE30 = $EFB2

;; Takes one from the drive's count of free blocks, the low byte only: FRETS enters here for the directory track, and
;; does not borrow.
USE10 = $EFBA

;; Checks that three or more blocks are free, or sets error 72 DISK FULL.
USE20 = $EFBD

;; Returns.
USERTS = $EFCE

;; Finds where a sector's bit is in the BAM: the track's image is made current (SETBAM), and its byte and bit found.
;; The image's first byte is the track's count, and the bits follow, so the sector's byte is its sector divided by 8,
;; plus 1.
;; In: TRACK = the track, SECTOR = the sector
;; Out: BMPNT = the track's image, Y = the offset in it of the byte with the sector's bit, X = the bit's number, A =
;; the byte masked to that bit: zero set when the sector is used
;; Errors: those of SETBAM. On entry at the label: FREUS3 = takes the image as it is, with BMPNT and TEMP set (GETSEC
;; enters here for each sector of a track).
FREUSE = $EFCF

;; Takes A as the offset of the track's count into TEMP, and falls into FREUS3.
FREUS2 = $EFD3

;; Finds the bit of the sector in SECTOR, in the image that BMPNT is at, whose count is at TEMP.
FREUS3 = $EFD5

;; The eight single-bit masks, 1 to 128, by the bit's number. The BAM's routines test and flip a sector's bit with
;; them.
BMASK = $EFE9

;; Writes the BAM now, if a write is pending and writes are not held back, clearing WBAM for it. WBAM's bit 7 says a
;; write is waiting and bit 6 holds it back; a byte of 0, or with only the lower bits, is not a write. When it writes,
;; it ends by jumping to WRT_BAM.
;; Out: WBAM = 0 when it wrote
FIXBAM = $EFF1

;; Returns.
FBAM10 = $F004

;; Clears the BAM's buffer, all 256 bytes, for the N command, through the patch PTCH25 which first points at the
;; buffer (SETBPT) and in 1571 mode clears the second side's map (105 bytes at OVRBUF+$46).
;; Out: BMPNT = the buffer, A = 0, Y = 0
;; Errors: 70 NO CHANNEL, when the BAM has no buffer and none is free.
CLRBAM = $F005

;; Where the patch returns: clears the buffer.
RTCH25 = $F008

;; Clears each byte.
CLB1 = $F00B

;; Makes the image of the track's entry current and points BMPNT to it. The drive keeps two images of its BAM's track
;; entries, outside the BAM buffer, four bytes each, and UBAM notes the one used last; when neither has the track,
;; SWAP brings it in. A drive with no disk (NODRV set) goes to the error exit with error 74 in A: in -03 through
;; CMDER3, which sets no message, in -05 through CMDER2, which sets one.
;; In: TRACK = the track, DRVNUM = the drive
;; Out: BMPNT = the track's image, Y = 0, UBAM = the image's number
;; Errors: 70 NO CHANNEL, when the BAM has no buffer and none is free; 74 DRIVE NOT READY (in -05).
SETBAM = $F011

;; Where the patch returns after testing NODRV for the drive: a drive with no disk is an error.
RTCH52 = $F01B

;; Finds the BAM's channel index and the drive's two images, T0 and T1 kept for them, and looks for the track among
;; them.
SBM10 = $F022

;; Notes the image used as the drive's last and points BMPNT to it, the images being four bytes each, and puts T0 and
;; T1 back.
SBM30 = $F03E

SWAP = $F05B

;; Moves each of the four bytes into the image, clearing it in the buffer.
SWAP3 = $F07F

;; The write is left for later: WBAM's bit 7 is set.
SWAP4 = $F09F

;; Puts an image back into the BAM's buffer, at its track's place, and empties the image and its track. An image with
;; no track, which is empty, is left alone.
;; In: A = the image's number, 0 to 3, JOBNUM = the BAM's buffer
PUTBAM = $F0A5

;; Moves each of the four bytes into the buffer, clearing it in the image.
SWAP1 = $F0BE

;; Returns.
SWAP2 = $F0D0

;; Forgets the drive's two images: their tracks are cleared, so nothing is put back for them.
;; In: DRVNUM = the drive
CLNBAM = $F0D1

;; Reads the BAM into a buffer, when it has none. The buffer is one that may be taken for another use, being marked
;; inactive. The sector read is the directory track's first; a patch (PTCH23) finishes the read.
;; In: X = the BAM's channel index
;; Out: JOBNUM = the BAM's buffer
;; Errors: 70 NO CHANNEL, when no buffer is free.
REDBAM = $F0DF

;; The buffer is the BAM's, marked inactive, and the BAM is read into it.
RBM10 = $F0F2

;; The BAM has its buffer already: its number is the entry's low bits.
RBM20 = $F10A

;; Gives the BAM's place in BUF0 and BUF1 for the drive. The BAM's buffer is the seventh entry of one table or the
;; other: BLINDX for drive 1 and, for drive 0, the second table's, MXCHNS + 1 on.
;; In: DRVNUM = the drive
;; Out: A = the index, X = DRVNUM
BAM2A = $F10F

;; Returns.
B2X10 = $F118

;; Gives the BAM's channel index in X, as BAM2A gives it in A.
;; Out: A = X = the index
BAM2X = $F119

;; Allocates the free block after the active buffer's block, for a file that grows: the next sector in the same track,
;; the interleave (SECINC) on from the block's, or else the next track outward from the block's that has one. The
;; search is on the block's track first, then tracks outward from it on the side of the directory it is, to track 1 or
;; the last track, then the other side from the directory's neighbour outward. The block is marked used. The BAM's
;; writes are deferred (WBAM's bit 0), so the caller writes it. Relative files use it.
;; Out: TRACK = the block's track, SECTOR = its sector
;; Errors: 72 DISK FULL, when no track has a free block; 71 DIR ERROR, when the BAM counts a free block that the bits
;; do not show; and those of SETBAM. On entry at the label: NXTDS = looks from TRACK and SECTOR as they stand, with
;; TEMP the passes to make (3 for a file).
NXTTS = $F11E

;; Looks at the track for a free block (through PTCH36, which also handles tracks 36 and up in 1571 mode, where track
;; 53 counts as having none), going to others: the track is the directory's, none free is DISK FULL; a track below it
;; goes down to track 1, then up from the directory's neighbour; a track above goes up to the last, then down from the
;; neighbour; each change of side costs a pass.
NXT1 = $F12D

;; Same address as NXT1.
NXTDS = $F12D

;; Where the patch returns for the first side's tracks.
RTCH36 = $F130

;; Where the patch returns with the track's count in A: nonzero means a free block.
RTCH36A = $F138

;; Ends the command with error 72 DISK FULL.
NXTERR = $F15A

;; A track below the directory's: the next one down, and past track 1 the directory's neighbour above, from sector 0,
;; and a pass used; with none left, DISK FULL.
NXT2 = $F15F

;; The track has a free block. The next sector is the interleave on from the block's, past the track's last sector
;; wrapping to the start of the track. The track's count of sectors goes in LSTSEC, and in CMD, which the listing also
;; sets here and nothing reads.
FNDNXT = $F173

;; Looks for a free sector from there on.
FNDN0 = $F195

;; Marks the sector used (WUSED), which ends the routine.
FNDN1 = $F19A

;; No free sector from there to the track's end: looks again from sector 0, and none there either, when the count said
;; there was one, is a directory error, 71.
FNDN2 = $F19D

;; Allocates the first block of a new file: the free block of the track nearest the directory's, from sector 0. The
;; tracks are tried in turn below the directory first and then above it, 17, 19, 16, 20 and on, those that do not
;; exist skipped. The block is marked used. The BAM's writes are deferred (WBAM's bit 0), so the caller writes it.
;; Out: TRACK = the block's track, SECTOR = its sector
;; Errors: 67 ILLEGAL TRACK OR SECTOR, when the tracks above the directory's run out; 71 DIR ERROR, when the BAM
;; counts a free block that the bits do not show; and those of SETBAM.
INTTS = $F1A9

;; The track below the directory's by the distance, if there is one, and when its count is not 0 the search is done
;; (through PTCH37 for the second side).
ITS1 = $F1B8

;; Where the patch returns for the first side.
RTCH37 = $F1C7

;; Where the patch returns for the second side, with the count in A.
RTCH37A = $F1C9

;; The track above the directory's by the distance, which then grows by one; past the last track, error 67.
ITS2 = $F1CB

;; With free blocks there, the search is done; without, the next distance, below first (through PTCH38 for the second
;; side).
ITS3 = $F1DF

;; Where the patch returns for the first side.
RTCH38 = $F1E2

;; Where the patch returns for the second side, with the count in A.
RTCH38A = $F1E4

;; Gives R0 back, and takes the track's first free sector, which is marked used.
FNDSEC = $F1E6

;; Ends the command with error 71 DIR ERROR: the BAM counted a free block that the track's bits do not show.
DERR = $F1F5

;; Reached when a search for a free sector of a track that has one finds none.
FND2 = $F1F5

;; Finds the first free sector of the track from a sector on, after checking that the track's count agrees with its
;; bits. Through the patch PTCH35, which on the second side searches the second map.
;; In: TRACK = the track, SECTOR = the first sector to look at
;; Out: SECTOR = the free sector, zero = clear; or, with none, A = 0 and zero = set
;; Errors: 71 DIR ERROR, when the track's count differs from its bits; and those of SETBAM.
GETSEC = $F1FA

;; Where the patch returns for the first side.
RTCH35 = $F1FD

;; Looks at each sector below the track's last, from SECTOR, until a bit says free.
GS10 = $F20D

;; No sector is free: A is 0, which sets zero.
GS20 = $F21D

;; Returns.
GS30 = $F21F

;; Checks that the number of bits set in the track's entry is its count.
;; In: BMPNT = the track's entry, or its image
;; Out: Y = 0
;; Errors: 71 DIR ERROR, when the count differs.
AVCK = $F220

;; Counts the bits of each byte, from the last.
AC10 = $F22B

;; Counts a bit of the byte, from bit 7.
AC20 = $F22D

;; On to the next bit, and then the next byte, down to the count.
AC30 = $F236

;; Ends the command with error 71 DIR ERROR.
AC40 = $F246

;; Gives the number of sectors on a track, from its zone: 21 on tracks 1 to 17, 19 on 18 to 24, 18 on 25 to 30 and 17
;; on 31 to 35. In 1571 mode, a patch (PTCH26) first takes a track from 36 up back to 1 to 35 by subtracting 35, so
;; the second side uses the same zones.
;; In: A = the track
;; Out: A = the sectors on the track, X = the zone's number
MAXSEC = $F24B

;; Goes through the zones from the one of tracks 1 to 17 outward, comparing with TRKNUM from its last byte (18, 25,
;; 31, 36), each the first track past its zone, until the track is below one.
MAX1 = $F24E

;; Does nothing and returns. B-E (BLKEXC), M-W and M-E (MEM) and the utility loader (BOOT4) call it before they run
;; code in the drive. Its name in the listing, KILLP, is "kill protection".
KILLP = $F258

;; Sets up the 1541-mode GCR controller at start-up and runs its first pass. VIA 2's port B gets its directions with
;; the motor and LED off, CA2 goes high so that byte-ready sets the V flag, CB2 high (reading), and timer 1 runs free
;; as the job timer, the only VIA 2 interrupt. Then no drive is active, no format is under way, the block IDs are set
;; (HBID $08, DBID $07), the stepper is at rest (INACT), MINSTP is 200 and AS and AF are 4. It has no RTS: it falls
;; into LCC, so start-up runs one pass. The 1571 adds a patch jump at the start (PTCH48, which clears DRVST) and is
;; called from the reset path (PTCH10) and from the table at $BF00. -03 loaded $20 into the timer's high byte, -05
;; loads TIM ($3A).
CNTINT = $F259

;; Return point of the PTCH48 patch inside CNTINT: carries on with the port control setup, with A holding PCR2.
RTCH48 = $F266

;; One pass of the 1541-mode controller, called from the IRQ handler (IRQ, used while IRQJMP points to it, the
;; power-on state and 1541 mode) on VIA 2's timer 1 interrupt, and from a table entry at $BF06. It is bypassed in 1571
;; mode, where JIRQ calls JLCC and the J... routines do the same work. It saves the stack pointer for ERRR, clears the
;; timer's interrupt and lets byte-ready set V. The first pending job from job 5 down decides: a jump job runs its
;; buffer; a job for drive 1, which does not exist, fails with $0F; with the motor off it is turned on; while it spins
;; up or the head steps, nothing. Otherwise the first job for the drive on the head's track (or any while the track is
;; unknown) is served by its type (a bump, an execute job, or SEAK and its handlers), and with none there the head is
;; sent toward the track of the lowest-numbered job. Every path ends in END or in a buffer's code.
;; In: JOBS = the job queue, HDRS = the jobs' track and sector
;; Out: JOBS = the result codes of the jobs served
LCC = $F2B0

TOP = $F2BE

CONT10 = $F2C0

CONT30 = $F2CD

CONT35 = $F2D8

CONT40 = $F2E9

CONT50 = $F2F0

CONT20 = $F2F3

;; Entered when the motor is ready and the head is still: looks at every job's track to find one on the head's track
;; (GOTU) and, failing that, steps toward the track of the last one scanned, the lowest-numbered job. A job on another
;; drive is skipped.
QUE = $F2F9

QUE10 = $F301

QUE05 = $F306

FIN = $F31D

QUE20 = $F320

;; A job is on the head's track: finds the track's zone to set SECTR (sectors on the track) and the density bits in
;; DSKCNT, then dispatches the job: BMP for a bump, EX for an execute job, otherwise SEAK. The zone table is NZONES in
;; -03 (a track of 36 or more is not stopped by the table: X wraps to $FF and the compare with NZONES+$FF, 255 bytes
;; after the table, stops it, so SECTR comes from NUMSEC+$FE) and TRACKN in -05 (41, 31, 25, 18, so that tracks 36 to
;; 40 use the 17-sector zone).
;; Out: SECTR = sectors on the track, TRACC = the track
GOTU = $F33C

GOTU10 = $F342

EXE = $F367

;; Runs the buffer of an execute job: jumps to the start of the job's buffer page. EX2 does the same for job A, used
;; for jump jobs.
EX = $F36E

EX2 = $F370

EX3 = $F379

;; Serves a bump: sets the stepper phase to 0, asks for 92 half-track steps outward, sets DRVTRK to 1 and finishes the
;; job with A = 1.
BMP = $F37C

;; Loads job JOBN: when it is pending, its type into JOB, its header pointer into HDRPNT and its buffer page into
;; BUFPNT+1. Job n's header is at HDRS + 2n and its buffer at BUFS + $100 x n. The jump table at $BF00 has an entry
;; for it; JSETJB is the 1571-mode copy.
;; In: JOBN = the job, 0 to 5
;; Out: A = its queue byte, negative = pending, Y = 0, BUFPNT = 0 in its low byte
;; SETJB1 does the same for job Y.
SETJB = $F393

SETJB1 = $F395

SETJ10 = $F3AB

;; Serves a job on the head's track that reads the disk: reads headers until one checks, notes the track in DRVTRK,
;; finishes a seek job (job type $30, which also takes the disk ID from the header), and checks the disk's ID for the
;; others, which go on to WSECT. A write comes back here after it is written, turned into a verify, so the sector is
;; checked when it comes round again. It never returns.
;; In: JOB = the job's type, CDRIVE = its drive, DSKID = the disk's ID
;; Errors: the job ends with 2 when 90 syncs bring no header, 3 when no sync comes in time, 9 for a header whose
;; checksum is wrong and 11 for another disk's ID. DONE finishes the job with 1, success, as VRFY and SECTSK do; BADID
;; finishes with 11 and CSERR with 9.
SEAK = $F3B1

SEEK10 = $F3BB

SEEK15 = $F3C8

SEEK30 = $F3DC

SEEK20 = $F407

ESEEK = $F410

DONE = $F418

BADID = $F41B

CSERR = $F41E

;; Of the jobs for the drive on this track, picks the one whose sector comes soonest after the header just read (two
;; past it), and serves it through REED and the handlers it chains to. A read is taken when it is under RDMAX sectors
;; away; any other type only inside a window: 9 to 11 away in -03, WRTMIN to WRTMAX - 1 (4 to 7) in -05, which leaves
;; time to encode the buffer. With none in its window, the pass ends and a later pass tries again. It never returns.
;; In: HEADER = the header just read, TRACC = the track, SECTR = its sectors
WSECT = $F423

L460 = $F432

L480 = $F43A

L465 = $F461

DOITT = $F473

TSTRDJ = $F47E

L470 = $F483

L490 = $F48D

;; Decodes the header read into STAB (the first 8 GCR bytes) into HEADER: the ID, the track, the sector and the
;; checksum.
;; In: STAB = the header's GCR
;; Out: HEADER = the decoded header
CNVBIN = $F497

;; Serves a job if it is a read, else passes it on to WRIGHT: reads the sector's data block into the buffer, decodes
;; it and checks it. The block's GCR goes to the buffer and to the overflow buffer OVRBUF from byte 186; GCRBIN makes
;; the 256 bytes of it. It never returns.
;; In: A = JOB, the job's type; BUFPNT = its buffer
;; Errors: the job ends with 4 when the block ID is not a data block's, 5 when the checksum is wrong, and with SRCH's
;; and SYNC's errors, 2 and 3.
REED = $F4CA

READ01 = $F4D1

READ11 = $F4D4

READ20 = $F4E1

READ28 = $F4FB

READ40 = $F505

;; Finds the job's header and then the sync of its data block, ready for the block's first byte.
;; Out: Y = 0, overflow = clear
DSTRT = $F50A

;; Finds the job's header: builds the header it should be (the disk's ID, the job's track and sector and the
;; checksum), encodes it with CONHDR, and compares the 8 GCR bytes after each sync with it. Gives up after 90 syncs.
;; In: HDRPNT = the job's header, DRIVE = its drive, DSKID = the disks' IDs
;; Out: HEADER = the header, STAB = the header in GCR, Y = 8
;; Errors: the job ends with 2 when no header matches, and 3 when no sync comes in time. ERR ends the job with the
;; code in A, through ERRR.
SRCH = $F510

SRCH20 = $F538

SRCH25 = $F53D

SRCH30 = $F54E

ERR = $F553

SYNC = $F556

SYNC10 = $F55D

;; Serves a job if it is a write, else passes it on to VRFY: takes the buffer's checksum, fails if the disk is
;; write-protected, encodes the buffer with BINGCR, finds the header, writes the data block (SYNC bytes, the overflow
;; buffer's 69 GCR bytes, then the buffer's), switches back to reading, decodes the buffer back with WTOBIN and turns
;; the job from a write into a verify, going back to SEAK. It never returns.
;; In: A = JOB, the job's type; BUFPNT = its buffer
;; Errors: the job ends with 8 on a protected disk, and with SRCH's and SYNC's errors.
WRIGHT = $F56E

WRT05 = $F575

WRT10 = $F586

WRT20 = $F58E

WRTSNC = $F5AB

WRT30 = $F5B3

WRT40 = $F5BF

;; Computes the checksum of the buffer at BUFPNT: the exclusive OR of its 256 bytes. Shared with the 1571-mode
;; routines, and in the jump table at $BF00.
;; In: BUFPNT = the buffer
;; Out: A = the checksum, Y = 0
CHKBLK = $F5E9

CHKB10 = $F5EC

;; Decodes a buffer left as a write image by BINGCR back to its 256 bytes in place: the overflow buffer's 69 GCR bytes
;; and the buffer's, then moves and copies so that the bytes are in order. The checksum and padding are dropped and
;; nothing is checked.
;; In: BUFPNT+1 = the buffer's page
;; Out: BID = the block ID, GCRFLG = 0, BUFPNT = the buffer
WTOBIN = $F5F2

WTOB14 = $F624

WTOB50 = $F643

WTOB53 = $F64F

WTOB52 = $F66E

WTOB55 = $F678

WTOB57 = $F685

;; Serves a job if it is a verify, else passes it on to SECTSK: compares the sector's data block with the buffer
;; encoded, the overflow buffer's 69 GCR bytes and the first 253 of the buffer's. A write becomes a verify, so this is
;; how a write is checked. It never returns.
;; In: A = JOB, the job's type; BUFPNT = its buffer
;; Errors: the job ends with 7 at a difference, and with SRCH's and SYNC's errors.
VRFY = $F691

VRF10 = $F698

VRF15 = $F6A5

VRF30 = $F6B3

VRF20 = $F6C5

;; Serves the job type left, a sector seek: finds the job's header and finishes with 1. It never returns.
SECTSK = $F6CA

;; Encodes the 4 bytes in BTAB as 5 GCR bytes at BUFPNT from index GCRPNT, each nibble as its code from BGTAB. When
;; the index passes the page's end after the fourth byte, the fifth goes to SAVPNT's page. Used by BINGCR, CONHDR and
;; FBTOG, so by the 1571-mode routines too.
;; In: BTAB = the 4 bytes, BUFPNT = the buffer, GCRPNT = the index of the first GCR byte, SAVPNT+1 = the page to go on
;; in
;; Out: GCRPNT = the index after the group
PUT4BG = $F6D0

BING35 = $F76F

;; The 16 five-bit GCR codes, by the nibble they stand for. No more than two 0 bits come together and no more than
;; eight 1 bits, so no code reads as a sync.
BGTAB = $F77F

;; Encodes the buffer at BUFPNT as a data block's write image: the block ID (DBID), the 256 bytes, CHKSUM and two
;; padding 0s, as 325 GCR bytes, 69 in the overflow buffer OVRBUF from byte 187 and 256 in the buffer. It works in
;; place, and sets GCRFLG so that ERRR decodes the buffer again. Also called by the 1571-mode write routines.
;; In: BUFPNT+1 = the buffer's page, CHKSUM = the checksum
;; Out: GCRFLG = nonzero, BUFPNT = the buffer
BINGCR = $F78F

BING07 = $F7BA

BING20 = $F7D9

;; Decodes 5 GCR bytes in the buffer at BUFPNT from GCRPNT into the 4 bytes in BTAB, by splitting the 40 bits into
;; eight 5-bit codes in GTAB and looking them up in GCRHI and GCRLO. A code that is not GCR gives $FF, ORed in, and is
;; not reported. When the index passes the page's end (after the first byte or the fourth) it goes on in NXTBF from
;; NXTPNT. In the jump table at $BF00; JGET4GB is the 1571-mode copy.
;; In: BUFPNT = the buffer, GCRPNT = the index of the first GCR byte, NXTBF and NXTPNT = where to go on
;; Out: BTAB = the 4 bytes, GCRPNT = the index after the group
GET4GB = $F7E6

XX05 = $F802

XX06 = $F85A

;; For each 5-bit code, the nibble it stands for in a byte's high half; $FF for the 16 codes that are not GCR.
GCRHI = $F8A0

;; For each 5-bit code, the nibble it stands for in a byte's low half; $FF for the codes that are not GCR.
GCRLO = $F8C0

;; Decodes a data block's read image into the buffer: the buffer's 256 GCR bytes and the overflow buffer's from byte
;; 186, back to the block ID, the 256 bytes and the checksum. It works in place and stops at the checksum. Nothing
;; checks the codes; REED checks the block ID and checksum. In the jump table at $BF00; JGCRBIN is the 1571-mode copy.
;; In: BUFPNT+1 = the buffer's page
;; Out: BID = the block ID, CHKSUM = the checksum read, BUFPNT+1 = the buffer's page
GCRBIN = $F8E0

GCRB10 = $F90C

GCRB20 = $F92B

;; Encodes HEADER as a header's GCR in STAB, for SRCH to compare: the block ID (HBID), the checksum, the sector, the
;; track, the ID's two bytes and two 0s, 8 bytes as 10. Also called by the 1571-mode routines.
;; In: HEADER = the ID, track, sector and checksum
;; Out: STAB = the header in GCR
CONHDR = $F934

;; Ends job JOBN with the code in A, then scans the queue again; it never returns. The code replaces the job's queue
;; byte: 1 for success, 2 to 11 and $0F for errors. A buffer left in GCR (GCRFLG) is decoded back first. Then TRNOFF
;; starts the motor's timeout and the stack goes back to SAVSP, which drops whatever the job's handler had pushed,
;; before TOP. The 1571-mode twin is JERRR.
;; In: A = the result code, JOBN = the job, BUFPNT = its buffer
ERRR = $F969

ERRR10 = $F975

;; Turns the motor on: DRVST = on and spinning up, the motor bit set in DSKCNT, and ACLTIM = 50 interrupts before jobs
;; are served. Also used by JTOP and by the MFM code (STMTR).
;; Keeps: X, Y
TURNON = $F97E

;; Starts the motor's timeout: sets DRVST's timing-out bit and, through the patch PTCH20, ACLTIM = 255 and ACLTIM2 =
;; 6, so that the motor stops after 6 rounds of 255 interrupts unless a job comes first. The ROM's word at $FFE8
;; points here. Also used by JERRR and the MFM code. The two NOPs after the patch jump are left from the 1541's code.
;; Out: X = CDRIVE
TRNOFF = $F98F

END = $F99C

END002 = $F9B1

;; Return point of the PTCH21 patch in END: the 1541's code, which looks at PHASE, the step the DOS asked for.
RTCH21 = $F9B1

END003 = $F9C1

END40 = $F9CB

END33X = $F9D6

END10 = $F9D9

END20 = $F9E4

END30 = $F9FA

END30X = $FA02

;; The stepper's state at rest, which starts a move. A move shorter than MINSTP (200, so every move the ROM makes)
;; takes a step each pass (SHORT); a longer one would be accelerated (SSACL).
INACT = $FA05

INAC10 = $FA0E

INAC20 = $FA1C

;; One half-track step toward STEPS' sign: the phase up, inward, for a positive count (STPIN); a negative count goes
;; through STPOUT.
DOSTEP = $FA2E

STPOUT = $FA32

;; Takes an outward step: puts the phase in X into DSKCNT (STP). The patch PATCH9 jumps here.
PPPPPP = $FA38

;; A step each pass until STEPS is 0, then the settle: 5 passes (ACLSTP) before the stepper is free.
SHORT = $FA3B

;; Counts the settle down, then clears DRVST's stepping bit and goes back to INACT.
SETLE = $FA4E

;; One step inward: counts STEPS down and moves the phase up.
STPIN = $FA63

;; Puts X's low two bits in DSKCNT's stepper phase bits and ends the pass.
;; In: X = the new phase
STP = $FA69

;; Accelerating: shortens the wait for the next interrupt by AF x 256 cycles and steps, AS times; then SSRUN. Never
;; reached with the ROM's MINSTP.
SSACL = $FA7B

SSA10 = $FA94

;; Steps once a pass, RSTEPS times; then SSDEC.
SSRUN = $FA97

;; Decelerating: lengthens the wait by AF x 256 cycles and steps, AS times; then the settle.
SSDEC = $FAA5

;; Turns byte-ready off (CA2 low) and returns from the pass.
END33 = $FABE

CODE = $FAC7

;; The 1541-mode format, run as an execute job on buffer 3 (FORMAT in the command code puts a JMP to it at BUFS +
;; $300). The 1571 reaches it only in 1541 mode: the patch PTCH28 sends FORMAT to JFORMT otherwise. It runs a track a
;; time, on each pass where the job's track is the head's track. The first time (FTNUM negative) it bumps to track 1,
;; allows 10 errors (CNT) and starts the measuring at 4000 bytes (NUM). After that it sends the head to FTNUM, then
;; fails with 8 on a write-protected disk, erases and measures the track by writing equal lengths of sync and $55
;; timed with VIA 1's timer 1 (adjusting NUM until they match), then counts the track's length into TRAL. It falls
;; into DS08.
;; In: JOBN = 3, HDRPNT = the job's header, DRIVE = the drive
;; Errors: through FMTERR, 8 on a protected disk, TOLONG when a segment does not end, TOMANY when the count overflows.
FORMT = $FAC7

L213 = $FAF5

L214 = $FB00

;; Erases the track with sync, then writes the two measuring halves ($FF bytes and $55 bytes, NUM bytes each) and
;; times them against each other to adjust NUM, repeating until they differ by under 4.
TOPP = $FB0C

FWAIT = $FB39

FWAIT2 = $FB3E

F000 = $FB43

F001 = $FB46

F005 = $FB5C

F006 = $FB64

F007 = $FB67

F009 = $FB7D

F013 = $FB97

F014 = $FB9E

COUNT = $FBB6

CNT10 = $FBBB

CNT20 = $FBCE

;; Writes the track measured: sizes the gap after each sector (about the track's length less the sectors, each counted
;; as 256 + $66 bytes plus syncs and header, shared out, at least GAP2), builds every sector's header in buffer 0
;; (BUFF0), 8 bytes each, and one data block in buffer 2 (BUFF2), both encoded, the headers' GCR gathered at buffer
;; 0's start, 10 bytes each. The track is written as $55 for more than a turn, then straight on, each sector: a sync,
;; the header, the header's gap, a sync, the data block and the gap. It falls into the verify at COMP.
;; In: TRAL = the track's length, SECTR = its sectors, FTNUM = the track, DSKID = the ID
;; Errors: through FMTERR, TOBIG when the sectors do not fit, TOSMAL when the gap is under GAP2.
DS08 = $FBE0

DS10 = $FBEA

DS14 = $FBF1

DS15 = $FC03

DS17 = $FC15

DS20 = $FC19

DS22 = $FC21

DS30 = $FC24

DS32 = $FC30

MAK10 = $FC3F

CRTDAT = $FC88

WRTSYN = $FCB1

WRTS10 = $FCB8

WRTS20 = $FCC2

WRTS30 = $FCD1

DBSYNC = $FCE0

WRTS40 = $FCEB

WRTS50 = $FCF9

WGP2 = $FD09

;; Reads the track just written and compares every sector with what was written (header 10 GCR bytes, data block
;; through the overflow bytes and the first 252 bytes of BUFF2), then sends the head to the next track for the next
;; pass or ends the format after track 35 (FMTEND, finishing the job with 1). 200 tries (TRYS), one for each sync that
;; does not match, also cover the wait for sector 0; at a mismatch it starts again from sector 0. Errors: through
;; FMTERR, NOTFND after 200 mismatches.
COMP = $FD2C

CMPR10 = $FD39

CMPR15 = $FD40

CMPR20 = $FD58

TSTDAT = $FD62

TST05 = $FD67

TST10 = $FD77

FMTEND = $FD96

;; Switches the head to writing and writes $FF sync for 10240 bytes, more than a turn of the disk, leaving it writing.
;; Out: DATA2 = $FF, still being written
SYNCLR = $FDA3

SYC10 = $FDB9

;; Writes NUM more bytes of what the head is writing (256 more when its low byte is 0).
;; In: NUM = the count, DATA2 = the byte
WRTNUM = $FDC3

WRTN10 = $FDC9

;; A format error, code A: while errors are left in CNT (10 for the whole format) ends the pass and the next pass
;; tries the track again; at the last, ends the format and finishes the job with A. It never returns.
;; In: A = the code
FMTERR = $FDD3

FMTE10 = $FDDB

;; Moves buffer 0's bytes 0 to Y up 69 bytes, from the top down, to make room for the overflow buffer's.
;; In: Y = the last byte to move
;; Keeps: X
MOVUP = $FDE5

;; Copies the overflow buffer's 69 GCR bytes, from its byte 187, to the start of the buffer at BUFPNT.
;; In: BUFPNT = the buffer
;; Keeps: X
MOVOVR = $FDF5

MOVO10 = $FDF7

KILL = $FE00

CLEAR = $FE0E

CLER10 = $FE26

;; Encodes the format's headers, all 256 bytes of the buffer at BUFPNT with no block ID, as 320 GCR bytes: 69 in the
;; overflow buffer from byte 187 and the rest in the buffer from its start. Also called by the 1571-mode format.
;; In: BUFPNT+1 = the buffer's page
;; Out: BUFPNT = the buffer
FBTOG = $FE30

FBG10 = $FE44

FBG15 = $FE64

;; The ROM's IRQ vector at $FFFE points here. In the 1541 this was the interrupt handler; in the 1571 its first
;; instruction is a JMP through IRQJMP, which holds IRQ (1541 mode) or JIRQ (1571 mode), and the rest (it tests ATN on
;; VIA 1 and calls ATNIRQ, tests VIA 2's timer 1 and calls LCC, then restores the registers and returns) is left over
;; and never runs. The first 3 bytes replaced the 1541's pushes of A and X, which IRQ and JIRQ do now.
SYSIRQ = $FE67

SYSIRQ_AFTER_ATN = $FE76

SYSIRQ_AFTER_TIMER = $FE7F

;; 18: the directory's and the side 0 BAM's track.
DIRTRK = $FE85

;; 4: the BAM's bytes for each side 0 track.
BAMSIZ = $FE86

;; 4: where the BAM's track entries start in its sector; nothing reads it.
MAPOFF = $FE87

;; $90: the disk name's offset in the BAM sector.
DSKNAM = $FE88

;; The DOS commands' letters, VIDMBUP&CRSN; a command's number is its index here.
CMDTBL = $FE89

;; Each command's routine, low bytes, in CMDTBL's order. The vector table at $BF00 points programs at it.
CJUMPL = $FE95

;; The same routines' high bytes. The five bytes after it are the syntax images of copy, rename, scratch, new and
;; LOAD, the bits each forbids, which the parser reaches through STRUCT.
CJUMPH = $FEA1

STRUCT = $FEA5

;; OPEN's modes: R, W, A, M.
MODLST = $FEB2

;; The file types OPEN takes: D, S, P, U, L.
TPLST = $FEB6

;; The types' names' first letters, DSPUR (DEL, SEQ, PRG, USR, REL).
TYPLST = $FEBB

;; Their second letters, EERSE.
TP1LST = $FEC0

;; Their third letters, LQGRL.
TP2LST = $FEC5

;; Each drive's LED bit: LED0, LED1.
LEDMSK = $FECA

;; 0: BIT with it clears negative and overflow and sets zero.
ER00 = $FECC

;; $3F: BIT with it clears negative and overflow.
ER0 = $FECD

;; $7F: BIT with it sets overflow and clears negative.
ER1 = $FECE

;; $BF: BIT with it sets negative and clears overflow.
ER2 = $FECF

;; $FF: BIT with it sets negative and overflow.
ER3 = $FED0

;; Each zone's sectors per track, 17, 18, 19 and 21, which the old (1541) controller and the free-block search use.
NUMSEC = $FED1

;; FM4040, "A": the format NEW writes and a disk's BAM must have.
VERNUM = $FED5

;; 4 zones; PTCH26 returns it for the zone search. In -03 the old controller also used it as the base of its zone
;; search, reading TRKNUM through it.
NZONES = $FED6

;; Each zone's first track past it, 36, 31, 25, 18, searched down by MAXSEC to find a track's zone.
TRKNUM = $FED7

OFFSET = $FEDB

;; Each buffer's page, $03-$07, by its number (the sixth byte repeats $07).
BUFIND = $FEE0

;; $FF in both revisions; the listing leaves it to be defined. The checksum byte of this ROM is at $C000.
ECHKSM = $FEE6

NMI = $FEE7

;; The power-on blink's patch: lights the LEDs and sets VIA 2's port B direction so the LED is an output, then goes
;; back to REA7D.
;; In: A = LEDPRT with the LED bits set
PEA7A = $FEEA

;; Waits about 40 microseconds at 1 MHz, for a slow (VIC-20 speed) host: the 1541-mode talk routine calls it for each
;; bit when DRVTRK+1 is 0. Also in the jump table at $BF00.
;; Out: A = X
SLOWD = $FEF3

SLOWE = $FEF6

;; Pulls the clock line (CLKLOW), then releases data (DATHI), which returns.
CLKDAT = $FEFB

;; The NMI vector's target, which the UI command reaches through the user table: UI- sets DRVTRK+1 non-zero (no extra
;; delay, the 64's speed), UI+ sets it to 0 (the VIC-20's), and UI alone goes to NMI.
NNMI = $FF01

NNMI10 = $FF0D

;; The reset's VIA 1 set-up: stores X in port A's direction register, then sets the ports through PTCH22 and PTCH22R.
;; In: X = port A's directions ($66)
PATCH5 = $FF10

;; Sets VIA 1's port B direction to $1A and goes back to DKIT10.
PTCH22R = $FF18

;; Fixes EOI's timing: waits until the data line reads released, every listener ready, before starting VIA 1's timer
;; 1, then goes back to ACP00.
PATCH6 = $FF20

;; NEW's format step: sets FTNUM to $FF, MAXTRK to 36 in 1541 mode or 71 in 1571 mode, then formats through PTCH28.
PATCH7 = $FF2F

PATCH7_DOUBLE_SIDED = $FF3D

;; The stepper's outward step (STPOUT): samples the track 0 sensor (POTA1's bit 0) in pairs: a pair that disagrees
;; steps on at once, and when 100 pairs in a row agree and the last reads 0 (the head on track 0, by the book's port
;; table) with the stepper phase at 0 and no micro-stepping (ADRSED), it clears STEPS and ends at END33. Otherwise it
;; counts the step and steps on at PPPPPP.
PATCH9 = $FF45

PATCH9_SAMPLE_SENSOR = $FF49

PATCH9_FIRST_READ_LOW = $FF5C

PATCH9_READS_AGREE = $FF5E

PATCH9_KEEP_STEPPING = $FF77

;; Sets up the old (1541) controller, at reset and for U0>M0: CNTINT, the CP/M interleave CPMIT to 5, IRQJMP to IRQ,
;; MAXTRK to 36, then side 0 (SET_SIDE with carry clear).
PTCH10 = $FF82

;; NEW's drive set-up: stores A in NODRV and sets the LEDs (SETLDS).
;; In: A = DRVNUM's bit 0
PTCH11 = $FF9C

;; The error recovery's head offset: sets ADRSED (micro-stepping) to the offset and moves the head (HEDOFF).
;; In: A = the offset
PTCH12 = $FFA1

;; Moves the head back after the recovery (HEDOFF) and clears ADRSED.
;; In: A = the offset to undo
PTCH13 = $FFA6

;; The end of B-W: Y = LINDX, then RNDGET to fetch the channel's next byte.
PTCH15 = $FFAE

;; The U commands' vectors: U1 (UBLKRD), U2 (UBLKWT), U3-U8 into buffer 2 at $0500-$050F, then the processor's NMI,
;; RESET and IRQ vectors, which U9, U: and U; reach. Before it are the vectors to FORMAT and TRNOFF.
UBLOCK = $FFEA

