; COMMODORE 1581 DOS: THE EQUATES

; The constants, the zero page and storage the DOS uses, and the I/O registers.

;; CHNRDY's value for a channel with nothing more to send.
NOTRDY = $00
; V's (validate's) index in the command table.
VAL = $00
; Bit 0, $01.
BIT0 = $01
;; PB's bit 0: the serial bus's data line, read.
DATIN = $01
;; CHNRDY's bit 0: the channel accepts bytes.
RDYLST = $01
;; File type 1, SEQ.
SEQTYP = $01
;; PA's bit 0: the side select, which is set for the DOS's side 1.
SIDE_SEL = $01
;; OPEN's mode 1, write.
WTMODE = $01
;; OPEN's mode 2, append.
APMODE = $02
; Bit 1, $02.
BIT1 = $02
;; PB's bit 1: set to pull the data line.
DATOUT = $02
; The job queue, a byte per job: a command, with bit 7 set, which the controller replaces with a result code. Jobs 0
; to 6 belong to the data buffers, 7 and 8 to the BAM's two sectors.
JOBS = $02
;; File type 2, PRG.
PRGTYP = $02
;; The size code of the DOS's own disks: sectors of 512 bytes.
SYSIZ = $02
;; Where the zero page's variables start.
ZPVAR = $02
;; PA's bit 1: 0 when the drive is ready.
_DRV_RDY = $02
;; OPEN's mode 3, modify.
MDMODE = $03
;; The directory's first sector on track 40.
SYSDIRSEC = $03
;; File type 3, USR.
USRTYP = $03
; Bit 2, $04.
BIT2 = $04
;; PB's bit 2: the clock line, read.
CLKIN = $04
;; PA's bit 2: 0 to run the spindle motor.
MTR_ON = $04
;; The four letters of MODLST.
NMODES = $04
;; File type 4, REL.
RELTYP = $04
;; The command channel's number, 5.
CMDCHN = $05
;; The length of the file name tables, 5.
MXFILS = $05
;; File type 5, a partition.
PARTYP = $05
;; The error channel's number, 6.
ERRCHN = $06
;; The side sectors in a group, 6: the most a relative file has without a super side sector.
NSSL = $06
;; The six letters of the file type tables.
NTYPES = $06
;; The seven data buffers.
BFCNT = $07
;; The file type of a direct access channel, 7.
DIRTYP = $07
;; The seven channels.
MXCHNS = $07
;; The type bits in a directory entry's type byte.
TYPMSK = $07
; Bit 3, $08.
BIT3 = $08
;; PB's bit 3: set to pull the clock line.
CLKOUT = $08
;; PA's bit 3: the low bit of the device number switches.
DEV_SEL1 = $08
; CHNRDY's bit 3: set while the byte to send is not the last.
EOI = $08
;; The same bit as EOI, under the name used when sending.
EOISND = $08
;; The job queue's highest job.
NUMJOB = $08
;; The first command the parser tags with names, 9.
PCMD = $09
;; The number of block command letters.
NBCMDS = $0A
;; The jobs' headers, two bytes a job: track, sector.
HDRS = $0B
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
;; PB's bit 4: ATN's acknowledge.
ATNA = $10
;; Where the first track's entry starts in a BAM sector, 16.
BINDX = $10
; Bit 4, $10.
BIT4 = $10
;; PA's bit 4: the high bit of the device number switches.
DEV_SEL2 = $10
;; The internal secondary address of the error channel, 16.
ERRSA = $10
;; The offset of a side sector's block pointers, 16.
SSIOFF = $10
;; The internal read channel's secondary address, 17.
IRSA = $11
;; The command buffer's pointer's offset in BUFTAB, 18.
CBPTR = $12
;; The internal write channel's secondary address, 18.
IWSA = $12
;; The length of the & command that CBMBOOT runs.
LENF = $12
;; The highest secondary address in LINTAB, 18.
MAXSA = $12
;; The length of the NEW command that a burst format of a DOS disk runs.
FLENF = $14
;; The column where the file type ends in the directory line of a file under 10 blocks, 24.
DIRLEN = $18
;; The directory line's text blanked before each entry, 27.
NBSIZ = $1B
;; The disk's ID, two bytes.
DSKID = $1D
; The last header read: the track, the side, the sector, the size code and the CRC.
HEADER = $1F
;; LINUSE at reset: channels 0-4 free.
LXINT = $1F
; Bit 5, $20.
BIT5 = $20
;; The page after the track cache.
CACHE_HIGH = $20
;; PB's bit 5: set to send on the fast bus.
FSDIR = $20
;; FILTYP's flag for a record written past its size.
OVRFLO = $20
;; PA's bit 5: the power LED, which blinks for an error. LEDPRINT has it at the same place.
PWR_LED = $20
;; The BIT zero page opcode, $24, which skips the next byte.
SKIP1 = $24
;; Bit 0 is set after a reset and when the disk is taken out, so that the next one is initialized.
WPSW = $25
;; The motor's state: bit 7 getting up to speed, 6 a step to take, 5 running, 4 about to stop. 0 when it is off.
DRVST = $26
;; The track where the head is, as the disk counts it.
DRVTRK = $27
; The job code being set up.
CMD = $28
;; The directory's track, 40.
SYSTRACK = $28
;; The longest command, 41 characters.
CMDLEN = $29
;; The command's length.
CMDSIZ = $29
;; The motor's delays in ticks, two bytes: the first also counts it up to speed.
ACLTIM = $2A
;; Where PRECMP changes the write precompensation, 43.
PRECMPTRK = $2B
;; The bytes of the vectors in RAM.
LENV = $2C
;; The stack pointer at the controller's start.
SAVSP = $2C
;; The BIT absolute opcode, $2C, which skips the next two bytes.
SKIP2 = $2C
;; Non-zero to stop a changed disk being initialized automatically.
AUTOFG = $2D
;; The interleave the free-block search uses for a file's next block.
SECINC = $2E
;; The set bits that AVCK counts in a track's BAM entry.
FTNUM = $2F
;; Error 30, SYNTAX ERROR.
BADSYN = $30
;; How often a failed job is tried again (bits 0-5), with bit 7 set to leave out the head restore and the second round
;; of tries.
REVCNT = $30
;; Error 31, SYNTAX ERROR: no such command.
BADCMD = $31
;; A pointer into the BAM: a track's entry.
BMPNT = $31
;; Error 32, SYNTAX ERROR: the command is too long.
LONGLN = $32
;; Error 33, SYNTAX ERROR: a pattern where one name is needed.
BADFN = $33
;; A pointer to the U commands' vectors, UBLOCK.
USRJMP = $33
;; Error 34, SYNTAX ERROR: no file name.
NOFILE = $34
;; Non-zero when the BAM has changed and isn't written yet.
WBAM = $35
;; Two bytes, the first a work byte for the controller's changes to PA. CACHEBUF tests the second, which nothing sets.
CTMP = $36
;; Bits 5, 4 and 3.
BIT543 = $38
;; Seven bytes: the controller's and the burst commands' work.
TMP = $38
;; Error 39, FILE NOT FOUND: the & command's file.
NOCFIL = $39
;; DDPB's value: which of PB's lines are outputs.
INIT_DD_PB = $3A
;; A job number, kept.
TMPJBN = $3F
;; The bus's UNLISTEN command, $3F.
UNLSN = $3F
;; PA's bit 6: the activity LED. LEDPRINT has it at the same place.
ACT_LED = $40
; Bit 6, $40.
BIT6 = $40
;; FILTYP's flag for a relative file whose records changed.
DYFILE = $40
;; The first temporary byte, the same as TEMP.
T0 = $40
; Six temporary bytes.
TEMP = $40
;; PB's bit 6: 0 for a write-protected disk.
WPIN = $40
;; The second temporary byte.
T1 = $41
;; The third temporary byte.
T2 = $42
;; The fourth temporary byte.
T3 = $43
;; The fifth temporary byte.
T4 = $44
; Three pointers, for the burst and U commands' routines, the buffers and the track cache.
IP = $46
;; The first track of the last program loaded.
PRGTRK = $4C
; The track of the block being worked on.
TRACK = $4D
; The sector of the block being worked on.
SECTOR = $4E
;; Where the DOS sets the stack pointer.
TOS = $4F
;; The channel being worked on.
LINDX = $50
;; Error 50, RECORD NOT PRESENT.
NOREC = $50
;; 0 when the last byte was the last.
EOIFLG = $51
;; Error 51, OVERFLOW IN RECORD.
RECOVF = $51
;; Error 52, FILE TOO LARGE.
BIGFIL = $52
; The secondary address being worked on.
SA = $52
;; The secondary address byte as received.
ORGSA = $53
; The byte being received, sent or moved.
DATA = $54
; The first of six work bytes.
R0 = $55
; The second work byte.
R1 = $56
; The third work byte.
R2 = $57
; The fourth work byte.
R3 = $58
; The fifth work byte.
R4 = $59
; The sixth work byte.
R5 = $5A
; Four bytes: a relative record's position in the file.
RESULT = $5B
; Five bytes for multiplying and dividing.
ACCUM = $5F
;; The bus's UNTALK command, $5F.
UNTLK = $5F
;; Error 60, WRITE FILE OPEN.
FILOPN = $60
;; Error 61, FILE NOT OPEN.
FILNOP = $61
;; Error 62, FILE NOT FOUND.
FLNTFD = $62
;; Error 63, FILE EXISTS.
FLEXST = $63
;; A pointer into a buffer: a directory entry, a side sector.
DIRBUF = $64
;; Error 64, FILE TYPE MISMATCH.
MISTYP = $64
;; DDPA's value: which of PA's lines are outputs.
INIT_DD_PA = $65
;; Error 65, NO BLOCK.
NOBLK = $65
;; Error 66, ILLEGAL TRACK OR SECTOR.
BADTS = $66
; The bits left to send or receive.
CONT = $66
;; The file name being set up.
F1PTR = $67
;; Error 67, ILLEGAL TRACK OR SECTOR, reached by the DOS itself.
SYSTS = $67
;; The position within the record.
RECPTR = $68
;; The side sector that lists the record's block.
SSNUM = $69
;; The block pointer's index in that side sector.
SSIND = $6A
;; The place of the wanted byte of the record in its block (FNDREL).
RELPTR = $6B
;; The job that is set up or waited for.
JOBNUM = $6C
;; The buffers in use, a bit each.
BUFUSE = $6D
;; The drive's not-ready flag, 0 when it is ready.
NODRV = $6E
;; The disk's format letter from the header sector.
DSKVER = $6F
;; The free channels, a bit each.
LINUSE = $70
;; Error 70, NO CHANNEL.
NOCHNL = $70
;; Error 71, DIR ERROR.
DIRERR = $71
;; The directory sector being searched.
DIRSEC = $71
;; The first free entry's sector.
DELSEC = $72
;; Error 72, DISK FULL.
DSKFUL = $72
;; Error 73, the DOS version message.
CBMV2 = $73
;; The first free entry's offset.
DELIND = $73
;; The active buffer's slot.
LBUSED = $74
;; Error 74, DRIVE NOT READY.
NODRIV = $74
;; The DOS's sectors on a track, 40.
NUMSEC = $75
;; Error 76, the controller's: its set-up failed.
CNTRER = $76
;; The serial bus's flags: bit 7 talking, 6 listening, 5 a byte has come in on the fast bus, 4 the slow bus's shorter
;; delays (UI+ and UI- were meant to choose, but nothing sets it), 3 fast bytes are let in, 2 the state of CLK for the
;; burst handshake, 1 ATN's bytes are being taken, 0 ATN has come.
FSFLAG = $76
;; Error 77, a partition that can't be used.
ILLPAR = $77
;; The drive's LISTEN command, $20 plus the device number.
LSNADR = $77
;; The 120 block pointers in a side sector.
NSSP = $78
;; The drive's TALK command, $40 plus the device number.
TLKADR = $78
;; What the controller's timing work shows on the LEDs: bit 6 the activity LED, 5 the power LED's blinking.
LEDPRINT = $79
;; OPEN's secondary address, kept.
TEMPSA = $7A
;; Set when a command is waiting.
CMDWAT = $7B
; The burst command's switch byte, its third: bit 0 is the drive, 4 the side, and 5-7 belong to each command.
SWITCH = $7C
;; The last result code from the WD177x's status.
CONTROLLER_STAT = $7D
;; Two bytes, a buffer's address.
BUFPNT = $7E
; Bit 7, $80.
BIT7 = $80
;; PA's bit 7: 0 when the disk has been taken out, until the head steps with a disk in.
DISK_CHANGE = $80
;; The burst commands' status byte: the result code of the last one in the low bits, with the size code above it.
DKMODE = $80
;; CHNRDY: the channel's last byte, to send with EOI.
EOIOUT = $80
;; FILTYP's flag for the last record, or the file's end.
LRF = $80
;; The controller's command to read a sector, through the track cache.
READ_DV = $80
;; CHNRDY for a two-way channel at its last byte.
RNDEOI = $81
;; Bit 7 set for DUMPTRK to return an error instead of reporting it.
XJOBRTN = $81
;; The controller's command to set itself up.
RESET_DV = $82
;; Y, kept while a byte is moved.
YREG = $82
;; The job the controller works on. Bit 7 is set for none.
NEXTJOB = $83
;; The routine number of that job's command.
CINDEX = $84
; Two bytes, the steps its command needs, from CTL_CMD_INFO, shifted out a bit at a time.
INFO = $85
;; Bit 7 set when the track cache has changed and isn't written yet.
DIRTY = $87
;; The track where the controller wants the head.
CMDTRK = $88
;; CHNRDY for a channel with more to send.
RDYTLK = $88
;; The bits of a status byte to send that are kept.
DKANDMASK = $89
;; CHNRDY for a two-way channel with more to send.
RNDRDY = $89
;; The bits set in a status byte to send. Bit 7 also says that the disk isn't in the DOS's own format.
DKORAMASK = $8A
;; The track cache's address.
CACHE = $8B
;; The controller's command to go to a track.
SEEK_DV = $8C
;; Switches: bit 7 for a verify after each write, 6 for a check of each header's CRC by CRCHEADER, 5 clear for the
;; super side sectors of large relative files.
IOBYTE = $8D
;; The disk's first track, 0.
PSTARTRK = $8E
;; What the DOS sets the stack pointer to, $8F.
DTOS = $8F
;; The disk's last track, 79.
PMAXTRK = $8F
;; The DOS's first track, 1, or a partition's.
STARTRK = $90
;; The controller's command to write a sector, through the track cache.
WRTSD_DV = $90
;; The disk's sector size: 0 for 128 bytes, 1 for 256, 2 for 512, 3 for 1024.
PSECTORSIZ = $91
;; The disk's sectors on one side of a track.
PNUMSEC = $92
;; The number of the last of them.
PENDSEC = $93
;; The number of the first.
PSTARTSEC = $94
;; The track in the cache. Bit 7 is set for none.
CACHETRK = $95
;; The side of the job being worked on.
TCACHESIDE = $96
;; The side in the cache.
CACHESIDE = $97
;; Milliseconds for the head to settle, 18.
SETVAL = $98
;; NEXTJOB doubled, for HDRS.
HDRJOB = $99
;; A format's gap after each sector.
GAP3 = $9A
;; What a format fills its sectors with; $F5 for the track cache's bytes.
FILLBYTE = $9B
;; The controller's command to select a side.
SIDE_DV = $9C
;; The serial bus's delay, which the controller's timing work counts down.
SIEEETIM = $9C
;; What it starts from.
SIEEESET = $9D
;; Ticks until the power LED changes again.
BLINK = $9E
;; Each job's page in the track cache. Bit 7 is set once the job's track and sector have been translated.
CACHEOFF = $9F
;; The controller's command to write a changed track cache.
TRKWRT_DV = $A2
;; Each secondary address's channel.
LINTAB = $A8
;; The controller's command to go to a track given as the disk counts it.
PSEEK_DV = $A8
;; The controller's command to read a sector into the track cache only.
TREAD_DV = $AA
;; The controller's command to read any header.
SEEKHD_DV = $B0
;; The same as TREAD_DV, for a track and sector given as the disk counts them.
TPREAD_DV = $B2
;; The controller's command to mark the track cache changed for such a track and sector.
TPWRT_DV = $B4
;; The controller's command to look for the write protection.
DETWP_DV = $B6
;; Bits 7, 5, 4 and 3.
BIT7543 = $B8
;; Each buffer's pointer: nine data and BAM buffers, the command, the error message.
BUFTAB = $BB
;; The controller's command to go to track 0.
RESTORE_DV = $C0
;; IOBYTE after a reset.
SYSIOB = $C0
; The command buffer's entry in BUFTAB.
CB = $CD
;; Each channel's buffer number.
BUF0 = $D1
;; PB's first value.
INIT_PRT_PB = $D5
;; Each channel's second buffer number.
BUF1 = $D8
;; The channels, least recently used first.
LRUTBL = $DF
;; Each name's directory sector.
ENTSEC = $E5
;; Each name's entry offset in it.
ENTIND = $EA
;; Each name's drive, bit 7 for a default.
FILDRV = $EF
;; The controller's command to format the disk.
FORMATDK_DV = $F0
;; Each name's pattern flag, then its entry's type byte.
PATTYP = $F4
;; Each channel's file type and drive.
FILTYP = $F9
;; PA's first value.
INIT_PRT_PA = $FE
; All eight bits.
ALL = $FF
;; The group of six side sectors that holds the record, by its place in the super side sector.
GRPNUM = $0100
;; Bit 5, from IOBYTE: clear for relative files with super side sectors. Bit 4: a channel has moved on to another
;; block.
RELSW = $0101
;; A relative channel's group.
SSSGRP = $0102
;; Its super side sector's sector.
SSSSEC = $0109
;; Its super side sector's track.
SSSTRK = $0110
;; The vectors that the jump table goes through, copied from VECTS.
SVECTS = $0190
;; The idle loop's vector.
VIDLE = $0190
;; The interrupt handler's.
VIRQ = $0192
;; The NMI's.
VNMI = $0194
;; The V command's.
VVERDIR = $0196
;; The I command's.
VINTDRV = $0198
;; The partition command's.
VPART = $019A
;; The M commands'.
VMEM = $019C
;; The B commands'.
VBLOCK = $019E
;; The U commands'.
VUSER = $01A0
;; The P command's.
VRECORD = $01A2
;; The & command's.
VUTLODR = $01A4
;; The C command's.
VDSKCPY = $01A6
;; The R command's.
VRENAME = $01A8
;; The S command's.
VSCRTCH = $01AA
;; The N command's.
VNEW = $01AC
;; The vector for reporting a failed job.
VERROR = $01AE
;; The vector for taking the bytes sent with ATN.
VATNSRV = $01B0
;; The talker's.
VTALK = $01B2
;; The listener's.
VLISTEN = $01B4
;; The disk controller's.
VLCC = $01B6
;; The track and sector translation's.
VTRANS_TS = $01B8
;; The vector for reporting an error.
VCMDER2 = $01BA
;; The jobs' tracks and sectors as the disk counts them.
HDRS2 = $01BC
;; The side for each job that gives the disk's own track and sector.
SIDS = $01CE
;; Timer B's period, high byte.
CTLTIMH = $01D7
;; Its low byte.
CTLTIML = $01D8
;; How many ticks the motor gets to come up to speed.
MOTORACC = $01D9
;; The WD177x's commands, set up by RESET_CTL. This one goes to track 0.
WDRESTORE = $01DA
;; Seek.
WDSEEK = $01DB
;; Step.
WDSTEP = $01DC
;; Step in.
WDSTEPIN = $01DD
;; Step out.
WDSTEPOUT = $01DE
;; Read a sector.
WDREADSECTOR = $01DF
;; Write a sector.
WDWRITESECTOR = $01E0
;; Read a header.
WDREADADDRESS = $01E1
;; Read a track.
WDREADTRACK = $01E2
;; Write a track.
WDWRITETRACK = $01E3
;; Stop.
WDFORCEIRQ = $01E4
;; The directory's first sector.
DIRST = $01E5
;; Four bytes, two vectors kept by the burst commands' set-up.
SAVECTS = $01E6
;; The result code of a burst command's last job.
BURST_STAT = $01EA
;; The disk format's letter, D.
VERNUM = $01EB
;; The DOS's version character, 3.
DOSVER = $01EC
;; A partition's sector count, high byte.
HI = $01ED
;; Its low byte.
LO = $01EE
;; The lowest sector number on a track.
MINSEK = $01EF
;; The highest sector number on a track.
MAXSEK = $01F0
;; Each job's buffer, the high byte of its address.
BUFIND = $01F1
;; 8 for a write-protected disk, or else 0.
WPSTAT = $01FA
;; The automatic start of a program: bit 7 after a reset, 6 with the I command.
DEJAVU = $01FB
;; A jump to HANDSK, or to a program's own handshake.
JHANDSK = $01FC
;; The command channel's text.
CMDBUF = $0200
;; The command's index in CMDTBL.
CMDNUM = $022A
;; The directory's track.
DIRTRK = $022B
;; One past the last track, 81.
MAXTRK = $022C
; The type of the file being opened.
TYPE = $022D
;; The names before the equals sign.
F1CNT = $022E
;; The names in all.
F2CNT = $022F
;; The first name after the equals sign.
F2PTR = $0230
;; The entries left in the sector.
FILCNT = $0231
; The current entry's offset.
INDEX = $0232
;; The type a search must match.
TYPFLG = $0233
;; Each channel's ready state.
CHNRDY = $0234
;; Each channel's next byte.
CHNDAT = $023B
;; Each channel's last byte's position.
LSTCHR = $0242
;; A file channel's block count, low byte.
NBKL = $0249
;; A relative channel's record number, low byte.
RECL = $0249
;; A file channel's block count, high byte.
NBKH = $0250
;; A relative channel's record number, high byte.
RECH = $0250
; A relative channel's next record offset.
NR = $0257
; A relative channel's record size.
RS = $025E
; A relative channel's side sector buffer.
SS = $0265
;; The length of the name being moved.
STRSIZ = $026C
;; The directory search's last match.
ENTFND = $026D
;; Set while the directory is read as a file.
DIRLST = $026E
; The record size being opened.
REC = $026F
;; The first side sector's track.
TRKSS = $0270
;; Its sector.
SECSS = $0271
;; The last job of each buffer.
LSTJOB = $0272
;; Each channel's directory sector.
DSEC = $027D
;; Each channel's directory entry offset.
DIND = $0284
;; The last program's first sector.
PRGSEC = $028B
;; The write channel.
WLINDX = $028C
;; Two bytes, a block count.
NBTEMP = $028D
; The character the parser looks for.
CHAR = $028F
; The end of a name in the command buffer.
LIMIT = $0290
;; Each name's start in the command buffer.
FILTBL = $0291
;; Each name's file's first track.
FILTRK = $0297
;; Each name's file's first sector.
FILSEC = $029C
;; Counts the wildcards in a name.
PATFLG = $02A1
; The command's parsed shape.
IMAGE = $02A2
;; The drives still to search.
DRVCNT = $02A3
;; Set in the older drives while a search goes on to the other drive; 0 here.
DRVFLG = $02A4
; Set once every name is found.
FOUND = $02A5
;; 0 at the directory's last block.
LSTBUF = $02A6
; OPEN's mode.
MODE = $02A7
;; Bit 7 set to return a job's error instead of reporting it, 6 for a job whose track and sector aren't checked.
JOBRTN = $02A8
;; The free blocks, low byte.
NDBL = $02A9
;; The free blocks, high byte.
NDBH = $02AA
;; The held error: non-zero when a command's error is still to be reported.
ERWORD = $02AB
;; The directory line being built.
NAMBUF = $02AC
;; The error message buffer.
ERRBUF = $02D0
;; Buffer 0.
BUFF0 = $0300
;; The BAM of tracks 1 to 40, job 7's buffer.
BAM1 = $0A00
;; The BAM of tracks 41 to 80, job 8's buffer.
BAM2 = $0B00
;; The track cache: 20 pages for one side of a track.
BUFFCACHE = $0C00
;; The 8520's port A: the drive's lines, the LEDs and the device number switches.
PA = $4000
; The 8520's port B: the serial bus, and the write protection.
PB = $4001
;; Port A's direction register.
DDPA = $4002
;; Port B's direction register.
DDPB = $4003
;; The 8520's timer A, low byte: the fast serial bus's clock.
TIMA_L = $4004
;; The 8520's timer A, high byte.
TIMA_H = $4005
;; The 8520's timer B, low byte: the controller's ticks.
TIMB_L = $4006
;; The 8520's timer B, high byte.
TIMB_H = $4007
;; The low byte of the 8520's time-of-day clock, a plain counter, whose input goes through jumper J1.
TODLSB = $4008
;; The 8520's serial data register.
SDR = $400C
;; The 8520's interrupt control register.
ICR = $400D
;; The 8520's control register A.
CRA = $400E
;; The 8520's control register B.
CRB = $400F
;; The WD177x's command register, written.
WDCMD = $6000
;; The WD177x's status register, read.
WDSTAT = $6000
;; The WD177x's track register.
WDTRK = $6001
;; The WD177x's sector register.
WDSEC = $6002
;; The WD177x's data register.
WDDAT = $6003
;; The end of the error message table.
ETEND = $A7AE
; The syntax images' base: the first image's (copy's, command 8) address less 8, so a command's number indexes the
; images after CJUMPH.
STRUCT = $DB94
