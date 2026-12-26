; COMMODORE 1571 DOS 3.0: THE EQUATES

; The constants, the zero page and storage the DOS uses, and the I/O registers.

; The job queue, a byte per buffer: the job code (drive in bit 0), which the controller replaces with a result below
; $80 when done.
JOBS = $00
;; Drive 1's LED bit in DSKCNT: 0, as there is no drive 1.
LED1 = $00
;; CHNRDY's value for a channel with nothing more to send.
NOTRDY = $00
; V's (validate's) index in the command table.
VAL = $00
;; PB's bit 0: the serial bus's data line, read.
DATIN = $01
;; The drive's bit in a job code, bit 0.
DRVMSK = $01
;; GCR decoding: the fourth code's high bit.
MASK4 = $01
;; CHNRDY's bit 0: the channel accepts bytes.
RDYLST = $01
;; File type 1, SEQ.
SEQTYP = $01
;; OPEN's mode 1, write.
WTMODE = $01
;; OPEN's mode 2, append.
APMODE = $02
;; PB's bit 1: set to pull the data line.
DATOUT = $02
;; The DOS version byte, 2, that NEW writes in the BAM.
DOSVER = $02
;; File type 2, PRG.
PRGTYP = $02
;; Format error 2: a sync or gap did not end in time.
TOLONG = $02
;; GCR decoding: the seventh code's high two bits.
MASK7 = $03
;; OPEN's mode 3, modify.
MDMODE = $03
;; Format error 3: the track's byte count overflowed.
TOMANY = $03
;; File type 3, USR.
USRTYP = $03
;; PB's bit 2: the clock line, read.
CLKIN = $04
;; The command channel's number, 4.
CMDCHN = $04
;; The smallest gap after a data block that the format accepts, 4.
GAP2 = $04
;; The four letters of MODLST.
NMODES = $04
;; File type 4, REL.
RELTYP = $04
;; Format error 4: the track cannot hold its sectors.
TOBIG = $04
;; The old controller takes a write only if its sector is at least 4 ahead (-05; -03 used 9).
WRTMIN = $04
;; The five data buffers.
BFCNT = $05
;; The error channel's number, 5.
ERRCHN = $05
;; The length of the file name tables, 5.
MXFILS = $05
;; The five letters of the file type tables.
NTYPES = $05
;; The $FF bytes written for a sync, 5.
NUMSYN = $05
;; Format error 5: the gap between sectors is under GAP2.
TOSMAL = $05
;; The BAM's channel, 6, in BUF0 and BUF1.
BLINDX = $06
;; The jobs' headers, two bytes a buffer: track, sector.
HDRS = $06
;; The six channels.
MXCHNS = $06
;; The six block command letters.
NBCMDS = $06
;; Format error 6: reading the formatted track back failed.
NOTFND = $06
;; The most side sectors a relative file has, 6.
NSSL = $06
;; The job queue's six entries.
NUMJOB = $06
;; The old controller takes a read if its sector is less than 6 ahead.
RDMAX = $06
;; The file type of a direct access channel, 7.
DIRTYP = $07
;; GCR decoding: the second code's high three bits.
MASK2 = $07
;; The type bits in a directory entry's type byte.
TYPMSK = $07
;; PB's bit 3: set to pull the clock line.
CLKOUT = $08
; CHNRDY's bit 3: set while the byte to send is not the last.
EOI = $08
;; The same bit as EOI, under the name used when sending.
EOISND = $08
;; The activity LED's bit in DSKCNT, PB3.
LED0 = $08
;; The old controller takes a write only if its sector is less than 8 ahead (-05; -03 used 12).
WRTMAX = $08
;; The length of GAPTBL, the format's speed table.
GP2CMD = $09
;; The first command the parser tags with names, 9.
PCMD = $09
;; The command buffer's pointer's offset in BUFTAB, 10.
CBPTR = $0A
;; The gap after a header plus 2, in GCR bytes, 11.
GAP1 = $0B
;; The index of LOAD's syntax image after STRUCT, 12.
LDCMD = $0C
;; The length of BLOCKS FREE, 12.
MSGLEN = $0C
;; The twelve letters of CMDTBL.
NCMDS = $0C
; 13, the carriage return that ends a command.
CR = $0D
;; Secondary address 15, the command and error channel.
CMDSA = $0F
;; LINUSE at reset: channels 0-3 free.
LXINT = $0F
;; GCR decoding: the fifth code's high four bits.
MASK5 = $0F
;; PB's bit 4: ATN's acknowledge.
ATNA = $10
; Bit 4, $10.
BIT4 = $10
;; The internal secondary address of the error channel, 16.
ERRSA = $10
;; The offset of a side sector's block pointers, 16.
SSIOFF = $10
;; The internal read channel's secondary address, 17.
IRSA = $11
;; Each drive's disk ID, two bytes.
DSKID = $12
;; The internal write channel's secondary address, 18.
IWSA = $12
;; The highest secondary address in LINTAB, 18.
MAXSA = $12
; The last header read, binary: ID (two bytes), track, sector, checksum.
HEADER = $16
;; The directory line's column after the block count, 24.
DIRLEN = $18
;; The GCR format: the offset of the next header to write in the header buffer. Shares its byte with INFO.
FMHDPT = $1B
; PRCMD's command flags from CMDINF, shifted out a bit at a time. Shares its byte with FMHDPT.
INFO = $1B
;; The directory line's text blanked before each entry, 27.
NBSIZ = $1B
;; Each drive's disk-changed flag, set when the write-protect sense changes.
WPSW = $1C
;; The write-protect sense at the last interrupt.
LWPT = $1E
;; GCR decoding: the eighth code.
MASK8 = $1F
; Bit 5, $20.
BIT5 = $20
;; The drive's state: bit 7 accelerating, 6 stepping, 5 motor running, 4 running out.
DRVST = $20
;; FILTYP's flag for a record written past its size.
OVRFLO = $20
;; The head's track; the next byte is the serial speed flag, 0 for the slow (VIC-20) timing.
DRVTRK = $22
;; The last MFM ID field read: track, side, sector, size.
MFMHDR = $24
;; The BIT zero page opcode, $24, which skips the next byte.
SKIP1 = $24
; A header in GCR, as read or built.
STAB = $24
;; The longest command, 41 characters.
CMDLEN = $29
;; The BIT absolute opcode, $2C, which skips the next two bytes.
SKIP2 = $2C
;; The buffer being encoded to GCR, kept while BUFPNT moves.
SAVPNT = $2E
;; Error 30, SYNTAX ERROR.
BADSYN = $30
;; The job's buffer pointer.
BUFPNT = $30
;; Error 31, SYNTAX ERROR: no such command.
BADCMD = $31
;; The job's header pointer in HDRS.
HDRPNT = $32
;; Error 32, SYNTAX ERROR: the command is too long.
LONGLN = $32
;; Error 33, SYNTAX ERROR: a pattern where one name is needed.
BADFN = $33
;; The next GCR byte's index in the buffer being converted.
GCRPNT = $34
;; Error 34, SYNTAX ERROR: no file name.
NOFILE = $34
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
;; Error 39, FILE NOT FOUND: the & command's file.
NOCFIL = $39
;; A data block's checksum.
CHKSUM = $3A
;; VIA 2's timer high byte for the old controller's interrupt, 58 (-03 used $20).
TIM = $3A
; The burst command's switch byte (its third byte): bit 0 the drive, 4 the side, 5-7 the command's own switches; bit 3
; is set for a write-protected disk. Shares its byte with TSTTRK.
SWITCH = $3B
;; The GCR format: bit 7 set until the motor's speed has been measured. Shares its byte with SWITCH.
TSTTRK = $3B
;; The MFM interleave, 5 after reset, set by the burst interleave command.
CPMIT = $3C
; The drive of the job being served.
DRIVE = $3D
;; The drive whose motor is on, $FF for none.
CDRIVE = $3E
;; GCR decoding: the third code.
MASK3 = $3E
;; The job queue entry being served.
JOBN = $3F
;; The bus's UNLISTEN command, $3F.
UNLSN = $3F
;; The bump job without its top bit, $40.
BUMPC = $40
;; FILTYP's flag for a relative file whose records changed.
DYFILE = $40
;; VIA 2's timer high byte for the 1571 controller's interrupt, 64.
TIM2 = $40
;; The track of the job being served.
TRACC = $40
;; "A", the 4040 and 1541 format letter.
FM4040 = $41
;; The job to seek for next.
NXTJOB = $41
;; Its distance from the head in tracks.
NXTRK = $42
;; The sectors on the job's track; for MFM, the sector being worked on.
SECTR = $43
;; The MFM sector size's high byte, its pages. Shares its byte with WORK.
MFMSIZ_HI = $44
; A work byte: the density bits, the job code compared.
WORK = $44
; The job code without its top bit and drive.
JOB = $45
;; The GCR bytes of a data block beyond 256, kept at the top of the stack page, 69.
TOPRD = $45
;; The same 69, for writing; also the reset's stack pointer.
TOPWRT = $45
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
;; Error 50, RECORD NOT PRESENT.
NOREC = $50
;; The track being formatted, $FF for none.
FTNUM = $51
;; Error 51, OVERFLOW IN RECORD.
RECOVF = $51
;; Error 52, FILE TOO LARGE.
BIGFIL = $52
;; Four binary bytes for GCR conversion.
BTAB = $52
;; Eight bytes for GCR conversion.
GTAB = $56
; The stepper's acceleration steps. Shares its byte with DKMODE.
AS = $5E
;; The MFM state: bit 7 set once an MFM command has run, the low bits an error code (the book says the last CP/M
;; error). Shares its byte with AS.
DKMODE = $5E
; The stepper's acceleration factor. Shares its byte with CTL_CMD.
AF = $5F
;; The job code the MFM routines and the fast load give the controller. Shares its byte with AF.
CTL_CMD = $5F
;; The bus's UNTALK command, $5F.
UNTLK = $5F
;; The steps left in the stepper's phase. Shares its byte with MINSEK.
ACLSTP = $60
;; The execute job without its top bit, $60.
EXECD = $60
;; Error 60, WRITE FILE OPEN.
FILOPN = $60
;; The lowest sector number on the MFM track.
MINSEK = $60
;; Error 61, FILE NOT OPEN.
FILNOP = $61
;; The highest sector number on the MFM track. Shares its byte with RSTEPS.
MAXSEK = $61
;; The stepper's run steps at full speed.
RSTEPS = $61
;; Error 62, FILE NOT FOUND.
FLNTFD = $62
;; The stepper's next routine, two bytes.
NXTST = $62
;; Error 63, FILE EXISTS.
FLEXST = $63
;; The MFM head's current track. Shares its byte with MINSTP.
CUR_TRK = $64
;; The fewest steps the stepper accelerates for.
MINSTP = $64
;; Error 64, FILE TYPE MISMATCH.
MISTYP = $64
;; Error 65, NO BLOCK.
NOBLK = $65
;; The NMI's vector, which UI jumps through.
VNMI = $65
;; Error 66, ILLEGAL TRACK OR SECTOR.
BADTS = $66
;; The track a burst or MFM command asks for.
CMD_TRK = $67
;; Error 67, ILLEGAL TRACK OR SECTOR, reached by the DOS itself.
SYSTS = $67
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
; Six temporary bytes.
TEMP = $6F
;; Error 70, NO CHANNEL.
NOCHNL = $70
;; The second temporary byte.
T1 = $70
;; Error 71, DIR ERROR.
DIRERR = $71
;; The third temporary byte.
T2 = $71
;; Error 72, DISK FULL.
DSKFUL = $72
;; The fourth temporary byte.
T3 = $72
;; Error 73, the DOS version message.
CBMV2 = $73
;; The fifth temporary byte.
T4 = $73
;; Error 74, DRIVE NOT READY.
NODRIV = $74
; A general pointer; the burst and U commands' routine address.
IP = $75
;; The drive's LISTEN command, $20 plus the device number.
LSNADR = $77
;; The 120 block pointers in a side sector.
NSSP = $78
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
;; GCR decoding: the sixth code.
MASK6 = $7C
;; Set while serving ATN.
ATNMOD = $7D
;; The first track of the last program loaded.
PRGTRK = $7E
;; The drive the DOS is working on.
DRVNUM = $7F
;; CHNRDY: the channel's last byte, to send with EOI.
EOIOUT = $80
;; FILTYP's flag for the last record, or the file's end.
LRF = $80
;; GCR decoding: the fifth code's low bit.
MASK5X = $80
; Job code $80, read a block.
READ = $80
; The track of the block being worked on.
TRACK = $80
;; CHNRDY for a two-way channel at its last byte.
RNDEOI = $81
; The sector of the block being worked on.
SECTOR = $81
;; The channel being worked on.
LINDX = $82
; The secondary address being worked on.
SA = $83
;; The secondary address byte as received.
ORGSA = $84
; The byte being received, sent or moved.
DATA = $85
; The first of five work bytes.
R0 = $86
; The second work byte.
R1 = $87
;; Job code $88, read a block on the track already reached.
FREAD = $88
; The third work byte.
R2 = $88
;; CHNRDY for a channel with more to send.
RDYTLK = $88
; The fourth work byte.
R3 = $89
;; CHNRDY for a two-way channel with more to send.
RNDRDY = $89
; The fifth work byte.
R4 = $8A
; Four bytes: a relative record's position in the file.
RESULT = $8B
; Five bytes for multiplying and dividing.
ACCUM = $8F
; Job code $90, write a block.
WRITE = $90
;; A pointer into a buffer: a directory entry, a side sector.
DIRBUF = $94
;; The first MFM sector read, to tell when the track has gone round.
CMD_SEC = $96
;; The MFM sectors per track.
CPMSEK = $97
; The bits left to send or receive.
CONT = $98
;; Each buffer's pointer, seven of them: data buffers, command, error.
BUFTAB = $99
; The command buffer's entry in BUFTAB.
CB = $A3
;; Each channel's buffer number.
BUF0 = $A7
;; Each channel's second buffer number.
BUF1 = $AE
; Job code $B0, find the track.
SEEK = $B0
;; A file channel's block count, low byte.
NBKL = $B5
;; A relative channel's record number, low byte.
RECL = $B5
;; Job code $B8, find a sector's header.
SECSEK = $B8
;; A file channel's block count, high byte.
NBKH = $BB
;; A relative channel's record number, high byte.
RECH = $BB
; Job code $C0, bump the head to track 0.
BUMP = $C0
;; GCR decoding: the second code's low two bits.
MASK2X = $C0
; A relative channel's next record offset.
NR = $C1
; A relative channel's record size.
RS = $C7
; A relative channel's side sector buffer.
SS = $CD
;; Job code $D0, run the buffer's code.
JUMPC = $D0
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
; Job code $E0, run the buffer's code on its track.
EXEC = $E0
;; GCR decoding: the seventh code's low three bits.
MASK7X = $E0
;; Each name's drive, bit 7 for a default.
FILDRV = $E2
;; Each name's pattern flag, then its entry's type byte.
PATTYP = $E7
;; Each channel's file type and drive.
FILTYP = $EC
;; Job code $F0, format.
FRMT = $F0
;; GCR decoding: the fourth code's low four bits.
MASK4X = $F0
;; Each channel's ready state.
CHNRDY = $F2
;; 0 when the last byte was the last.
EOIFLG = $F8
;; GCR decoding: the first code.
MASK1 = $F8
;; The buffer whose job is set up or waited for.
JOBNUM = $F9
;; The channels, least recently used first.
LRUTBL = $FA
;; The format speed test's counts, 255.
MSCNT = $FF
;; Each drive's not-ready flag; its second byte is $0100, so code indexes it absolutely.
NODRV = $FF
;; The stack page; its top holds a block's GCR beyond 256.
OVRBUF = $0100
;; Each drive's format letter from the BAM.
DSKVER = $0101
;; The side 1 BAM map, 105 bytes in the stack page, three bytes for each track 36-70.
BAM_ONE = $0146
;; $80 when the side 1 BAM was read, 0 if it failed.
DSIDE = $01AF
;; The result of the last WD1770 command; below 2 for success.
MFMCMD = $01B0
; The side for POTA1: 0 for side 0, $84 for side 1 (bit 2 the select line, bit 7 a flag).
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
; The type of the file being opened.
TYPE = $024A
;; The length of the name being moved.
STRSIZ = $024B
;; OPEN's secondary address, kept.
TEMPSA = $024C
; The job code being set up.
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
; The record size being opened.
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
; The character the parser looks for.
CHAR = $0275
; The end of a name in the command buffer.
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
; The command's parsed shape.
IMAGE = $028B
;; The drives still to search.
DRVCNT = $028C
;; Set while the search goes on to the other drive.
DRVFLG = $028D
;; The last drive used without error.
LSTDRV = $028E
; Set once every name is found.
FOUND = $028F
;; The directory sector being searched.
DIRSEC = $0290
;; The first free entry's sector.
DELSEC = $0291
;; The first free entry's offset.
DELIND = $0292
;; 0 at the directory's last block.
LSTBUF = $0293
; The current entry's offset.
INDEX = $0294
;; The entries left in the sector.
FILCNT = $0295
;; The type a search must match.
TYPFLG = $0296
; OPEN's mode.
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
; The BAM images, eight bytes here (two images, against four in the 1541).
BAM = $02A1
;; The interrupt's vector: IRQ (the old controller) or JIRQ (the 1571's).
IRQJMP = $02A9
;; The interrupts left before the motor stops after a disk change.
MTRCNT = $02AB
;; One past the last track: 36 single-sided, 71 double-sided.
MAXTRK = $02AC
;; BMPNT, kept by SAV_PNT.
SAVBM = $02AD
; Bit 7 set by U0>M0, which holds the drive in 1541 mode: the interrupt then ignores a fast byte from the host instead
; of switching to 2 MHz.
LOCK = $02AF
; The fast load's buffer number times 2, its job header's offset in HDRS.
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
; Each drive's half-track step request.
PHASE = $02FE
;; Buffer 0.
BUFF0 = $0300
;; The data buffers, from $0300.
BUFS = $0300
;; Buffer 2.
BUFF2 = $0500
; The format's errors left.
CNT = $0620
; The format's sync and gap byte counts.
NUM = $0621
;; The format's header read tries left.
TRYS = $0623
;; The format's track length.
TRAL = $0624
;; The format's sector gap.
DTRCK = $0626
;; The format's leftover bytes.
REMDR = $0627
; The format's sector.
SECT = $0628
; VIA 1's port B: the serial bus and the device number jumpers.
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
;; The end of the error message table.
ETEND = $E60A
; The syntax images' base: the first image's (copy's, command 8) address less 8, so a command's number indexes the
; images after CJUMPH.
STRUCT = $FEA5
