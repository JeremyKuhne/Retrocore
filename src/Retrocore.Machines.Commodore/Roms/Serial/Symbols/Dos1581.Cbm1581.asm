; rom: $8000-$FFFF sha256=8f689277f36be357f5f105e6e606c35c42e73c581cdeec14b58f31850dfbcfcb
; data: $8000-$8003
; data: $817D-$817D
; data: $8196-$8196
; data: $867C-$8687
; data: $8B20-$8B22
; data: $8C61-$8C7E
; data: $8D08-$8D08
; data: $8D0B-$8D0B
; data: $8F92-$8F92
; data: $A580-$A580
; data: $A602-$A7AD
; data: $A926-$A937
; data: $ACB6-$ACBA
; data: $ACCF-$ACD3
; data: $AEF4-$AEF4
; data: $B315-$B315
; data: $B4AB-$B4AB
; data: $B5EA-$B5F1
; data: $B7A1-$B7A1
; data: $B7A4-$B7A4
; data: $B7A7-$B7A7
; data: $B93B-$B93B
; data: $B9F5-$B9F5
; data: $BA3D-$BA3D
; data: $BAF9-$BAF9
; data: $BBF8-$BBF8
; data: $BCE6-$BCE6
; data: $BD06-$BD09
; data: $BD4A-$BD5D
; data: $BDE6-$BDE6
; data: $BDF8-$BDFB
; data: $BE6C-$BE6C
; data: $BF3B-$BF3B
; data: $BF3E-$BF3E
; data: $BF7F-$BF82
; data: $C048-$C048
; data: $C163-$C2E6
; data: $C38A-$C38A
; data: $C3D0-$C3D0
; data: $C543-$C543
; data: $C577-$C577
; data: $C5B3-$C5FF
; data: $C6DD-$C6FF
; data: $C765-$C7FF
; data: $C865-$C8FF
; data: $C9F6-$C9FF
; data: $CB62-$CB62
; data: $CB7F-$CB7F
; data: $CB87-$CB87
; data: $CBDE-$CBDE
; data: $CC02-$CCFF
; data: $CD30-$CD30
; data: $CD52-$CD52
; data: $CD5A-$CD62
; data: $CD75-$CD75
; data: $CDC9-$CDC9
; data: $CDE1-$CDE1
; data: $CEAA-$CEAA
; data: $CF03-$CF03
; data: $CF4D-$CF4D
; data: $D00D-$D03D
; data: $D549-$D557
; data: $DB36-$DBC6
; data: $DC01-$FEFF
; data: $FF42-$FF53
; data: $FF6F-$FFAC
; data: $FFC8-$FFFF
;; The names of the 1581's DOS, 318045-02, $8000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; The bus's UNLISTEN command, $3F.
UNLSN = 63

;; The bus's UNTALK command, $5F.
UNTLK = 95

;; Where the zero page's variables start.
ZPVAR = $02

;; The jobs' headers, two bytes a job: track, sector.
HDRS = $0B

;; The disk's ID, two bytes.
DSKID = $1D

HEADER = $1F

;; Bit 0 is set after a reset and when the disk is taken out, so that the next one is initialized.
WPSW = $25

;; The motor's state: bit 7 getting up to speed, 6 a step to take, 5 running, 4 about to stop. 0 when it is off.
DRVST = $26

;; The track where the head is, as the disk counts it.
DRVTRK = $27

CMD = $28

;; The command's length.
CMDSIZ = $29

;; The motor's delays in ticks, two bytes: the first also counts it up to speed.
ACLTIM = $2A

;; The stack pointer at the controller's start.
SAVSP = $2C

;; Non-zero to stop a changed disk being initialized automatically.
AUTOFG = $2D

;; The interleave the free-block search uses for a file's next block.
SECINC = $2E

;; The set bits that AVCK counts in a track's BAM entry.
FTNUM = $2F

;; How often a failed job is tried again (bits 0-5), with bit 7 set to leave out the head restore and the second round
;; of tries.
REVCNT = $30

;; A pointer into the BAM: a track's entry.
BMPNT = $31

;; A pointer to the U commands' vectors, UBLOCK.
USRJMP = $33

;; Non-zero when the BAM has changed and isn't written yet.
WBAM = $35

;; Two bytes, the first a work byte for the controller's changes to PA. CACHEBUF tests the second, which nothing sets.
CTMP = $36

;; Seven bytes: the controller's and the burst commands' work.
TMP = $38

;; A job number, kept.
TMPJBN = $3F

;; The first temporary byte, the same as TEMP.
T0 = $40

TEMP = $40

;; The second temporary byte.
T1 = $41

;; The third temporary byte.
T2 = $42

;; The fourth temporary byte.
T3 = $43

;; The fifth temporary byte.
T4 = $44

IP = $46

;; The first track of the last program loaded.
PRGTRK = $4C

TRACK = $4D

SECTOR = $4E

;; Where the DOS sets the stack pointer.
TOS = $4F

;; The channel being worked on.
LINDX = $50

;; 0 when the last byte was the last.
EOIFLG = $51

SA = $52

;; The secondary address byte as received.
ORGSA = $53

DATA = $54

R0 = $55

R1 = $56

R2 = $57

R3 = $58

R4 = $59

R5 = $5A

RESULT = $5B

ACCUM = $5F

;; A pointer into a buffer: a directory entry, a side sector.
DIRBUF = $64

CONT = $66

;; The file name being set up.
F1PTR = $67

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

;; The directory sector being searched.
DIRSEC = $71

;; The first free entry's sector.
DELSEC = $72

;; The first free entry's offset.
DELIND = $73

;; The active buffer's slot.
LBUSED = $74

;; The DOS's sectors on a track, 40.
NUMSEC = $75

;; The serial bus's flags: bit 7 talking, 6 listening, 5 a byte has come in on the fast bus, 4 the slow bus's shorter
;; delays (UI+ and UI- were meant to choose, but nothing sets it), 3 fast bytes are let in, 2 the state of CLK for the
;; burst handshake, 1 ATN's bytes are being taken, 0 ATN has come.
FSFLAG = $76

;; The drive's LISTEN command, $20 plus the device number.
LSNADR = $77

;; The drive's TALK command, $40 plus the device number.
TLKADR = $78

;; What the controller's timing work shows on the LEDs: bit 6 the activity LED, 5 the power LED's blinking.
LEDPRINT = $79

;; OPEN's secondary address, kept.
TEMPSA = $7A

;; Set when a command is waiting.
CMDWAT = $7B

SWITCH = $7C

;; The last result code from the WD177x's status.
CONTROLLER_STAT = $7D

;; Two bytes, a buffer's address.
BUFPNT = $7E

;; The burst commands' status byte: the result code of the last one in the low bits, with the size code above it.
DKMODE = $80

;; Bit 7 set for DUMPTRK to return an error instead of reporting it.
XJOBRTN = $81

;; Y, kept while a byte is moved.
YREG = $82

;; The job the controller works on. Bit 7 is set for none.
NEXTJOB = $83

;; The routine number of that job's command.
CINDEX = $84

INFO = $85

;; Bit 7 set when the track cache has changed and isn't written yet.
DIRTY = $87

;; The track where the controller wants the head.
CMDTRK = $88

;; The bits of a status byte to send that are kept.
DKANDMASK = $89

;; The bits set in a status byte to send. Bit 7 also says that the disk isn't in the DOS's own format.
DKORAMASK = $8A

;; The track cache's address.
CACHE = $8B

;; Switches: bit 7 for a verify after each write, 6 for a check of each header's CRC by CRCHEADER, 5 clear for the
;; super side sectors of large relative files.
IOBYTE = $8D

;; The disk's first track, 0.
PSTARTRK = $8E

;; The disk's last track, 79.
PMAXTRK = $8F

;; The DOS's first track, 1, or a partition's.
STARTRK = $90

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

;; The serial bus's delay, which the controller's timing work counts down.
SIEEETIM = $9C

;; What it starts from.
SIEEESET = $9D

;; Ticks until the power LED changes again.
BLINK = $9E

;; Each buffer's pointer: nine data and BAM buffers, the command, the error message.
BUFTAB = $BB

CB = $CD

;; Each name's directory sector.
ENTSEC = $E5

;; Each name's entry offset in it.
ENTIND = $EA

;; Each name's drive, bit 7 for a default.
FILDRV = $EF

;; Each name's pattern flag, then its entry's type byte.
PATTYP = $F4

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

TYPE = $022D

;; The names before the equals sign.
F1CNT = $022E

;; The names in all.
F2CNT = $022F

;; The first name after the equals sign.
F2PTR = $0230

;; The entries left in the sector.
FILCNT = $0231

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

NR = $0257

RS = $025E

SS = $0265

;; The length of the name being moved.
STRSIZ = $026C

;; The directory search's last match.
ENTFND = $026D

;; Set while the directory is read as a file.
DIRLST = $026E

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

CHAR = $028F

LIMIT = $0290

;; Each name's start in the command buffer.
FILTBL = $0291

;; Each name's file's first track.
FILTRK = $0297

;; Each name's file's first sector.
FILSEC = $029C

;; Counts the wildcards in a name.
PATFLG = $02A1

IMAGE = $02A2

;; The drives still to search.
DRVCNT = $02A3

;; Set in the older drives while a search goes on to the other drive; 0 here.
DRVFLG = $02A4

FOUND = $02A5

;; 0 at the directory's last block.
LSTBUF = $02A6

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

;; The BAM of tracks 1 to 40, job 7's buffer.
BAM1 = $0A00

;; The BAM of tracks 41 to 80, job 8's buffer.
BAM2 = $0B00

;; The 8520's port A: the drive's lines, the LEDs and the device number switches.
PA = $4000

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

;; The ROM's signature, low byte: the CRC that SIGNATURE computes over everything after these two bytes. 318045-02
;; still has the value of 318045-01, which no longer matches, so U0>T fails there.
SIGNATURE_LO = $8000

;; The ROM's signature, high byte.
SIGNATURE_HI = $8001

;; A byte that makes the start-up checksum of the ROM (RM10) come out right.
CCHKSM = $8002

;; A version byte, 1. Nothing in the ROM reads it.
DVERSION = $8003

;; Runs the command in CMDBUF. It clears WBAM and sets the error message to 00, OK. A string that arrived as an OPEN
;; on a data channel (bit 7 of ORGSA set, channel not 15) is a file name and goes to OPEN. Any other is a command: its
;; first letter is looked up in CMDTBL, the names of the R, S and N commands (index PCMD and up) are parsed first by
;; TAGCMD, and the handler is reached through CJUMPL and CJUMPH, which point at the jumps at $FF00. Errors: 31 =
;; SYNTAX ERROR, the letter is not a command's.
PARSXQ = $8004

;; A command: CMDSET prepares the tables and the length, and the first letter goes to CHAR.
PS05 = $8018

;; Looks for the letter in CMDTBL, from the last entry.
PS10 = $8022

;; 31 SYNTAX ERROR, for a letter that is no command. Drive number 1 and an impossible directory line come here too.
BCERR = $802D

;; Found: CMDNUM = the command's index. From PCMD on the names are parsed first.
PS20 = $8032

;; Jumps to the handler's address from CJUMPL and CJUMPH, through TEMP.
PS30 = $803C

;; Ends a command successfully. It clears WBAM, then ends as ENDSAV does. On entry: ENDSAV is where most OPENs of a
;; file end, with WBAM left as it is; SCREND is where the scratch command ends, with its count in TRACK; SCREN1 is
;; where CLOSE ends when an error is held, so that its message stays. Errors: CMDERR runs instead when ERWORD holds an
;; error.
ENDCMD = $804C

;; B-A, B-F and most OPENs of a file end here, like ENDCMD but with WBAM left as it is. If ERWORD holds an error,
;; CMDERR ends the command; otherwise the message is 00, OK, with track 0 and sector 0.
ENDSAV = $8050

ENDSAV_OK = $8058

;; The scratch command ends here: message 1 (FILES SCRATCHED) with TRACK as the count and Y as the sector.
;; In: A = the message number, Y = the sector (0), TRACK = the count
SCREND = $805D

;; The partition command ends here, with TRACK and SECTOR set: sets the message A and stops the error LED.
;; In: A = the message number, Y = 0
PARTEND = $805F

;; CLOSE ends here when an error is held (ERWORD), so that its message stays: NODRV is cleared, CMDBUF is cleared and
;; both internal channels are freed.
SCREN1 = $8067

;; Zeroes the CMDLEN bytes of CMDBUF. X is preserved.
;; Out: CMDBUF = 0 throughout
CLRCB = $8071

;; Each byte of CMDBUF, from the last.
CLRB2 = $8075

;; Ends a command with error A: track and sector 0 in the message, then CMDER2, which sets the error channel and does
;; not return.
;; In: A = the error number
CMDERR = $807C

;; Finds the drive of a string that names at most a drive (I, V, OPEN of "$"). FILTBL is the place before the ':', or
;; 0 when there is none; then SETANY looks for the drive number.
;; Out: IMAGE = $FF when none was given
SIMPRS = $8085

;; Jumps to SETANY.
SP10 = $8096

;; Scans the string from its start for ':' (through PARSE).
;; Out: Y = the place just past it, or 0 with zero set when there is none; X = the commas before it
PRSCLN = $8099

;; Works out the names of a string with ':' and perhaps '=': each name's start in FILTBL, the counts in F1CNT and
;; F2CNT, F2PTR, and IMAGE, the string's shape. IMAGE's bit 7 means a pattern in the first names, bit 6 more than one
;; first name, bit 5 first names given; bits 3, 2 and 1 are the same for the second names, and bit 0 means no second
;; names. A bit that the command's byte of STRUCT forbids is a syntax error. On entry: TC30 is entered with Y past the
;; ':' and X its commas, as PRSCLN leaves them (DSKCPY does this); TC35 is entered with FILTBL set (the directory load
;; does this). Errors: 30 = SYNTAX ERROR, the shape is forbidden for the command; 34 = SYNTAX ERROR, no ':' or a ','
;; before it.
TAGCMD = $80A2

;; No ':', or a ',' before it: 34 SYNTAX ERROR, no file given.
TC25 = $80A7

;; With Y past the ':' and X its commas, as PRSCLN leaves them: FILTBL = the place before the ':', where the drive is.
TC30 = $80AC

;; With FILTBL set: scans on for '='.
TC35 = $80B4

;; Sets IMAGE's bit 5 and bit 0, and bit 6 too if there is more than one name. F1CNT and F2CNT are the names' count,
;; so no second names yet. Bit 7 is set if any had a pattern, and PATFLG is cleared.
TC40 = $80BE

;; Y = 0 means no '='. Otherwise the second names' start goes into FILTBL, F2PTR = F1CNT, and the rest of the string
;; is scanned (for a shifted RETURN, which a command line does not hold); F2CNT = the names in all.
TC50 = $80DC

;; Bit 2 if there is more than one second name.
TC60 = $80F9

;; Bit 1 set and bit 0 cleared (one EOR does both), with bits 3 and 2.
TC70 = $8100

;; IMAGE against the command's byte of STRUCT: a bit in both is a syntax error. Otherwise returns.
TC75 = $8108

;; 30 SYNTAX ERROR.
TC80 = $8114

PARSE = $811C

;; The next character; the string's end is the not-found case.
PR10 = $811F

;; '*' or '?': PATFLG counts it.
PR20 = $8133

;; A ',' ends a name: the next one's start goes into FILTBL+1,X.
PR25 = $8136

;; X on; at MXFILS-1 names the scan stops as not found.
PR28 = $814C

;; Not found: Y = 0.
PR30 = $8151

;; The last name's end, CMDSIZ, goes into FILTBL+1,X, with its pattern mark.
PR35 = $8153

;; A = Y, with zero set if it is 0.
PR40 = $8163

;; Sets CMDSIZ from the command buffer's count (CBPTR in BUFTAB), without a RETURN at the end (or one before the last
;; character). A command that starts with "U0" is a burst command, whose data may hold a $0D byte, so its end is never
;; taken for a RETURN. More than CMDLEN characters is a 32 SYNTAX ERROR, line too long, with CMDNUM = $FF. Then goes
;; on into CMDRST.
CMDSET = $8165

CMDSET_LAST_CHAR = $817A

CMDSET_LAST_BURST = $817E

CMDSET_PREVIOUS_CHAR = $8193

CMDSET_PREVIOUS_BURST = $8197

;; No RETURN: the whole count.
CS07 = $819E

;; CMDSIZ = Y, and the length is checked.
CS08 = $819F

;; Clears the buffer's count, REC, TYPE, TYPFLG, F1PTR, F2PTR, F1CNT, F2CNT, PATFLG and ERWORD, and the MXFILS entries
;; of each file name table (FILTBL, ENTSEC, ENTIND, FILDRV, PATTYP, FILTRK and FILSEC). The directory load enters here
;; to search by name alone.
CMDRST = $81AF

;; Each table's entry X-1, from the last.
CS10 = $81D0

;; Stops the error LED's flashing: clears ERWORD and LEDPRINT's PWR_LED bit.
;; Out: ERWORD = 0
ERROFF = $81E5

;; Starts the error LED flashing, by setting ERWORD to 80, and falls into SETLDS.
;; Out: ERWORD = 80
ERRON = $81F1

;; Lights the activity LED: sets its bit in LEDPRINT.
SETLDS = $81F6

;; Takes only the first name: F1CNT = F2CNT, and F2CNT and F2PTR = 1. Falls into ALLDRS.
ONEDRV = $81FD

;; Sets each name's drive, for names 0 to F2CNT-1: SETDRV's drive goes into FILDRV, with bit 7 set if it was not
;; given, and FILTBL is moved past its ':'.
ALLDRS = $820B

;; Each name, F1PTR keeping the index.
AD10 = $820D

;; Finds the drive in a name. A "0:" there is drive 0; a name with no ':' gives drive 0 with bit 7 set, defaulted.
;; "1:" is an error, as there is no drive 1.
;; In: A = the place of a name in CMDBUF
;; Out: Y = the drive, A = the place past the ':' when there is one, else the place as it came in
SETDRV = $8224

;; Drive 0, not marked as defaulted: also for a character that is no drive number.
SD20 = $8234

;; Bit 0 is the drive: '0' gives 0.
SD22 = $8235

;; Y = the drive, A = the place.
SD24 = $8237

;; A ':' after the first character: '0' before it is the drive, '1' is 31 SYNTAX ERROR.
SD40 = $823A

;; No ':' at the place SETDRV looks: the drive is the default in Y with bit 7 set, to say it was not given.
SD50 = $824A

;; Looks for a drive number in a command with at most a drive: the character at FILTBL or else the string's last
;; character, '0' or '1'. With neither, IMAGE = $FF. The number itself is not kept, as there is one drive. Then lights
;; the LED (SETLDS), which returns to the caller.
SETANY = $8251

;; Tests the character at Y; the next try is the last character.
SA05 = $8259

;; No drive given: IMAGE = $FF.
SA10 = $826A

;; On to SETLDS.
SA20 = $826D

;; Takes the file type off the names. With second names, the last is taken off (F2CNT down one) as a file type: its
;; first letter is looked up in TYPLST and TYPFLG = the type's number. Without second names, or for a letter not
;; there, TYPFLG = 0 (S0:name=P scratches only programs).
;; Out: TYPFLG = the type, or 0
FS1SET = $8270

;; Each type letter but the first (D), from the last.
FS10 = $8288

;; TYPFLG = Y.
FS15 = $8290

;; Tells whether a character is '0' or '1'.
;; In: A = a character
;; Out: A = 0 or 1 for '0' or '1' with negative clear; any other character comes back with bit 7 set and negative set
TST0V1 = $8295

;; Keeps bits 7 and 0.
T0V1 = $829F

;; Gets the drive ready to be searched for the stream's names: DRVCNT and DRVFLG are 0, one drive, and a new disk is
;; initialized (AUTOI). Ends by turning on the LED. Errors: 74 = DRIVE NOT READY, there is no usable disk.
OPTSCH = $82A2

;; On to SETLDS, which returns to the caller.
OS70 = $82B6

LOOKUP = $82B9

;; A search from the drive's first directory block (DELIND = 0: entries in use only).
LK05 = $82BC

;; The directory is used up. DRVCNT is 0, so there is no other drive to go on to.
LK10 = $82C5

;; The next entry in use; zero set at the directory's end.
LK20 = $82CB

;; The entry against the names not yet found.
LK25 = $82D0

;; When no name matched (ENTFND negative) the next entry follows; otherwise the same entry again, for the other names.
LK26 = $82D9

;; The end of the directory: if not all are found, on to LK10, which ends the search, as there is no other drive.
LK30 = $82E0

;; Finds the next entry that matches any name of the stream, after the one last found, whose sector (DIRSEC) is read
;; again; its details go into the tables. The three find routines share one body. On entry: FFST finds the first
;; matching entry, from the start of the directory (the scratch command enters here); FNDFIL goes on with the search
;; without reading the sector again.
;; Out: ENTFND = the matching name's index, or negative for none
FFRE = $82E6

;; Finds the first matching entry, from the start of the directory.
FFST = $82ED

;; Done if FOUND says so; otherwise the search ends, as DRVCNT is 0.
FF10 = $82F9

;; Finds the next matching entry, going on with the search without reading the sector again.
FNDFIL = $8304

;; The entry against the names; no match, and not all found: the next entry.
FF25 = $8309

;; A match: with TYPFLG set, its type must be that one, or the search goes on.
FF30 = $8318

;; Returns.
FF40 = $8326

;; Compares the entry at DIRBUF with each name of the stream not yet found, on its drive, with '?' and '*' as
;; patterns. On a match ENTFND = the name's index, and the name's tables get the entry's type, track, sector, place
;; and record size. Calls CMPCHK first, and falls into it at its end.
;; Out: ENTFND = the matching name's index, or $FF for none
COMPAR = $8327

;; Every name found, or no name left to compare with this entry: returns.
CP02 = $8335

;; The next name not yet found.
CP05 = $8336

;; The name's drive must be this one. The rest of the test, for a default drive while two are searched, never matters
;; here.
CP10 = $833B

;; From the name's start (FILTBL, LIMIT for its end) and the entry's byte 3.
CP20 = $834D

;; A character that differs fails, unless it is '?' and the entry's name has not ended (shifted space).
CP30 = $8359

;; Both indexes on.
CP32 = $836A

;; At the pattern's end (LIMIT), or a '*', which CP99 deals with.
CP33 = $836C

;; The pattern ended: the entry's name must end there too (16 characters or a shifted space).
CP34 = $837B

;; A match: ENTFND, PATFLG, ENTIND and ENTSEC for it.
CP40 = $8385

;; PATTYP = the entry's type with its locked bit, bit 5 set for a file not closed, and the name's pattern bit kept;
;; then the drive, the first track and sector, and the record size if REC has none.
CP42 = $83AC

;; Sets FOUND to 0 if some name of the stream is still unfound, else leaves it $FF. Starts from the last name; CC10
;; goes on from the one before F2PTR. COMPAR calls it first and falls into it at its end.
;; Out: FOUND = 0 if a name is unfound, else $FF
CMPCHK = $83D7

;; From the name before F2PTR.
CC10 = $83E2

;; A pattern always counts as not found; a name with a track is found.
CC15 = $83E8

;; Not found: FOUND = 0.
CC20 = $83F4

;; A '*' in the pattern. As the last character it matches the rest of the name. Otherwise the characters after it must
;; match the end of the entry's name, which the older drives ignore: both are compared backwards, '?' matching any
;; character, until the '*' is reached.
;; In: X = the '*' in CMDBUF
CP99 = $83FA

CP99_NAME_END = $8406

CP99_COMPARE = $840D

CP99_NEXT = $8418

CP99_MATCH = $841E

CP99_NO_MATCH = $8421

;; Starts a search at the directory's first block (track DIRTRK, sector DIRST) through the internal read channel, and
;; returns the first entry. That is one in use (zero clear, INDEX and DIRSEC set) or, with DELIND set to ask for them,
;; the first deleted one; zero is set at the directory's end. DELSEC = the first deleted entry's sector. On entry:
;; SRRE reads the sector of the entry last returned again, and goes on from it; SEARCH returns the entry after the
;; last returned.
;; Out: zero = clear when an entry is returned, DIRBUF = the entry
SRCHST = $8424

;; Zero set (the end) when the last block is used up.
SR10 = $843C

;; Eight entries; LSTBUF = the block's link track.
SR15 = $8442

;; The entry at the pointer: type 0 is a deleted one, noted in DELSEC the first time, and returned if DELIND asks for
;; deleted entries.
SR20 = $844F

;; An entry in use: returned, unless DELIND = 1 asks only for deleted ones.
SR30 = $846F

;; Reads the sector of the entry last returned (DIRSEC) again, and goes on from it (INDEX); used by FFRE and the
;; validate code.
SRRE = $8477

;; The entry after the last returned, ENTFND set to $FF (no match).
SEARCH = $8489

;; The block's eighth entry was the last: the next block (NXTBUF).
SR40 = $849B

;; INDEX and DIRSEC = the entry's place; zero clear.
SR50 = $84A1

;; Gets a changed disk (bit 0 of WPSW) ready, unless AUTOFG turns that off: the default track and sector sizes are set
;; (PSETDEF, SETDEF) and a header is read (ITRIAL). A try that finds no disk (job results 2, 3 and $0F) sets NODRV
;; instead of initializing.
;; Out: A = NODRV, zero set when there is a usable disk
AUTOI = $84AE

;; NODRV = Y; a drive with a disk is initialized. JOBRTN's bit 7 lets a job's error return here instead of ending the
;; command.
AUTO1 = $84D6

;; A = NODRV, set to $FF first if bit 7 of DKORAMASK says that the disk is not in the DOS's own format.
AUTO2 = $84E3

AUTO2_RETURN = $84EB

;; Copies the name at X in CMDBUF (to ',' or '=', at most 16 characters) into buffer Y at its pointer, then pads it
;; with shifted spaces ($A0) to A characters.
;; In: A = the field's length, X = the name's place, Y = the buffer's number
TRNAME = $84EE

;; Each shifted space.
TN10 = $8501

;; Returns; the field is full.
TN20 = $8507

;; Sets DIRBUF to the pointer of buffer Y and copies CMDBUF from X up to LIMIT there, 256 characters at most.
;; In: X = the place in CMDBUF, Y = the buffer's number
;; Out: Y = the characters copied, 0 for 256
TRCMBF = $8508

;; Each character.
TR10 = $8517

;; Returns.
TR20 = $8525

;; Finds where the name at X ends: LIMIT = the place of the ',' or '=' that ends it, or the string's end, at most 16
;; characters on; STRSIZ = its length. X is preserved.
;; In: X = the name's place in CMDBUF
FNDLMT = $8526

;; Each character.
FL05 = $852D

;; LIMIT set; X back.
FL10 = $8547

;; Builds the directory listing's next line in NAMBUF (GNSUB), keeping SA and LINDX across it.
;; Out: carry = clear after the last line
GETNAM = $854D

;; Builds the next line on the internal read channel: the next entry's line or, after the last, the blocks-free line
;; (carry clear).
;; Out: carry = clear after the last line
GNSUB = $855D

;; An entry: DRVFLG 0 means its line.
GN05 = $8571

;; DRVFLG counts down to the header line. A second drive's lines would follow here on a two-drive unit; on the 1581 it
;; is 31 SYNTAX ERROR.
GN050 = $8576

;; A drive's header line (NEWDIR), with DRVFLG and the line number's high byte cleared; carry set.
GN051 = $857E

;; A file's line: the blocks (entry bytes 28 and 29) as its line number in NBTEMP, and X where the file type ends, one
;; place less for 10 or more blocks and another for 100 or more, so that the columns line up.
GN10 = $858B

;; The low byte of the block count.
GN12 = $8598

;; NAMBUF blanked; the entry's type byte: '<' after a locked file (bit 6), then its three letters from TYPLST, TP1LST
;; and TP2LST.
GN14 = $85AC

;; The type's three letters, backwards.
GN15 = $85BA

;; A '*' before the type of a file never closed (bit 7 clear), a space, then the 16 characters of the name, backwards.
GN20 = $85DB

;; Each character, from the 16th.
GN22 = $85E3

;; A '"' before the name, then a search for its end: a shifted space, a '"' or the line's end.
GN30 = $85F3

;; The closing '"'.
GN35 = $8603

;; Bit 7 off for the rest, so shifted spaces print as spaces.
GN37 = $8608

;; The next matching entry (FNDFIL); carry set.
GN40 = $8617

;; Fills the NBSIZ bytes of NAMBUF with spaces.
BLKNB = $861C

;; Each byte, from the last.
BLKNB1 = $8620

;; Builds the listing's header line from the disk's name in track DIRTRK, sector 0 (RDDIR): 0 as the line number,
;; reverse on ($12), then the name in quotes, the ID and the format, with shifted spaces shown as spaces.
NEWDIR = $8627

;; Each byte down to the first: a shifted space becomes a space.
ND15 = $864A

;; Into NAMBUF+2 on.
ND20 = $8652

;; Builds the line BLOCKS FREE. in NAMBUF, with the free count as its line number (NUMFRE).
MSGFRE = $866B

;; Each character, from the last.
MSG1 = $8670

;; The text BLOCKS FREE., MSGLEN characters.
FREMSG = $867C

;; S: scratches (deletes) files. A type filter (FS1SET), then each matching entry, unless its file is open or locked
;; (bit 6): the entry is cleared and written, a relative file's side-sector chain freed, then the file's chain, unless
;; the file was never closed. A partition's blocks are freed one by one, as nothing links them. Ends with message 01,
;; FILES SCRATCHED, TRACK the count.
SCRTCH = $8688

;; An entry that matches: one that is open or locked is left. For a partition (type PARTYP) its first block comes from
;; the entry and its length from bytes 28 and 29 into LO and HI; each block is checked and freed until CALCPAR has
;; counted them down, then SCRTCH_PATCH ends it.
SC15 = $869A

SC15_FREE_BLOCK = $86CD

;; A file: byte 19, its first side sector's track, is not 0 for a relative one, whose side sectors are freed first.
SC16 = $86DB

;; The file's own chain from FILTRK and FILSEC, unless PATTYP's bit 5 says it was never closed.
SC17 = $86EB

;; R0, the count, up one.
SC20 = $8701

;; The next match (FFRE).
SC25 = $8703

;; TRACK = the count; on to SCREND with message 1.
SC30 = $8708

;; Frees a file's blocks from TRACK and SECTOR along their links: each is freed in the BAM and read for the next link,
;; on the internal read channel. At the last block the BAM is written out and the channel freed.
;; In: TRACK = the file's first track, SECTOR = its first sector
DELFIL = $8713

;; Reads the block's link; track 0 ends the file.
DEL1 = $8719

;; Frees the next block and reads it.
DEL2 = $8732

;; Gives the directory entry at DIRBUF type 0 (deleted), and writes its sector and waits for it.
;; In: DIRBUF = the entry
DELDIR = $873B

;; Formats the disk, or the current partition's tracks, with the controller's own job. The head is restored first, and
;; FILLBYTE is 0 while the job runs, so the data blocks are filled with zeros. A result of 2 or more goes to the error
;; handler.
FORMAT = $8746

FORMAT_RETURN = $876D

;; C: copies files. The BAM in memory is dropped (the first byte of BAM1 is cleared, so it is read again) and the
;; channels are freed, the ':' is found (without one, 31 SYNTAX ERROR), and the names are parsed; one destination name
;; without patterns is needed, else error 30; then COPY.
;; Errors: 30 = SYNTAX ERROR, the names' shape is wrong; 31 = SYNTAX ERROR, no ':'; 34 = SYNTAX ERROR, a ',' before
;; the ':'.
DSKCPY = $876E

;; The names. When none of IMAGE's bits 6, 4, 2 and 0 is set (one destination, one source) the destination may not
;; start with '*'.
DSK10 = $877F

;; 30 SYNTAX ERROR.
DSK20 = $8796

;; Only bits 5, 2 and 1 of IMAGE may be set.
DSK30 = $879B

;; Looks the names up. With two or more sources, the first of which is the destination itself (same entry sector and
;; index), the rest are appended to it; a relative file or a program cannot be (64 FILE TYPE MISMATCH). Otherwise CY
;; makes a new file. Then ENDCMD. Errors: 62 = FILE NOT FOUND, a source is missing (through CHKIN); 63 = FILE EXISTS,
;; a destination exists (through CHKIO); 64 = FILE TYPE MISMATCH, the destination to append to is a relative file or a
;; program.
COPY = $87A2

;; 64 FILE TYPE MISMATCH.
COP01 = $87D2

;; Append: the destination's channel is moved from the internal read address to the write one, positioned at its end,
;; then CY10 goes on from the second source.
COP05 = $87D7

;; An ordinary copy: CY, then ENDCMD.
COP10 = $87EE

;; Makes a new file from the sources. The sources must exist and the destination not (CHKIO); the destination is
;; opened on the internal write channel and added to the directory; then each source is copied. On entry: CY10 copies
;; the sources from X (the first) to F2CNT-1.
CY = $87F4

;; For each source from X to F2CNT-1: it is opened (OPIRFL), a relative one's records are made first (CYEXT), then its
;; bytes are put to the write channel; the write channel is closed after the last.
;; In: X = the first source
CY10 = $8800

;; EOIFLG = EOISND, 'not the end'.
CY10A = $8815

;; The byte to the write channel.
CY15 = $881C

;; The next byte (GIBYTE), until the last-record flag is set.
CY20 = $881F

;; The next source, if any; else the copy's channel and file are closed.
CY30 = $8831

;; Opens source F2PTR for reading on the internal channel: its entry (the directory track, ENTSEC, ENTIND), TYPE from
;; PATTYP, then OPREAD. The pointer is set to 2, the first data byte, or for a relative file to 1, as RDREL moves it
;; on before it reads.
OPIRFL = $8841

;; The pointer to Y.
OPIR10 = $8872

;; Reads the next byte of the internal read channel into DATA; falls into GCBYTE.
GIBYTE = $8876

;; The same from the channel SA selects (the append code comes here): DATA = the byte, EOIFLG = 0 if it was the last,
;; and, when it was the last of a file that is not relative, the channel's last-record flag is set.
;; Out: DATA = the byte, EOIFLG = 0 if it was the last
GCBYTE = $887A

;; Returns.
GIB20 = $8894

;; A relative source: finds the last side sector of the source and of the copy, then adds records to the copy (ADDR1)
;; until it is as long as the source. A file with a super side sector has a group number too, kept with the rest.
CYEXT = $8895

;; The place in the last side sector, then the copy's own end.
CYEXT1 = $88A1

;; On to ADDR1, which adds the records.
CYEXT2 = $88C2

;; R: renames a file. Both names are looked up; the old name must exist and the new not (CHKIO). The old entry's
;; sector is read, the new name written over the old (16 characters, padded), and the sector written back. Errors: 62
;; = FILE NOT FOUND, the old name does not exist; 63 = FILE EXISTS, the new name does.
RENAME = $88C5

;; FILDRV set; both names looked up.
RN10 = $88D4

;; Checks the sources of a copy or rename. TYPE = the first source's type; each source, F2CNT-1 down to F1CNT, must
;; have been found (FILTRK not 0).
;; Out: X = F1CNT - 1
;; Errors: 62 = FILE NOT FOUND, a source was not found.
CHKIN = $8903

;; Each source.
CK10 = $890D

;; All found.
CK20 = $891D

;; Checks the sources (CHKIN), then each destination name, F1CNT-1 down to 0, which must not exist. Errors: 62 = FILE
;; NOT FOUND, a source was not found; 63 = FILE EXISTS, a destination exists.
CHKIO = $891E

;; A name found is the error.
CK25 = $8921

;; The next name down.
CK30 = $892B

;; M-R, M-W and M-E: reads, writes or executes drive memory. The '-' must be character 1, else 31 SYNTAX ERROR; the
;; address comes from characters 3 and 4 into TEMP. M-R reads, M-W writes from character 6 on (character 5 is the
;; count), M-E jumps to the address. M-W returns to the idle loop with the error channel as PARSXQ set it, 00 OK. M-R
;; with a count points the error channel at the memory (CB+2 and +3, LSTCHR+ERRCHN); with one byte it sends DATA and
;; then a RETURN. M-E returns only if the user's code does. Reached through the command table. Errors: 31 = SYNTAX
;; ERROR, no '-' or a letter other than R, W or E.
MEM = $892F

;; M-R: the byte at the address goes into DATA. With a count (character 5) of 0 or 2 or more, the error channel's
;; pointer is set to the address plus one (only the low byte moves, so an address ending $FF wraps in its page) and
;; its last byte to the address plus the count less one (0 gives 256 bytes), so the bytes are read on channel 15
;; straight from memory. A count of 1, or none, takes M30.
MEMRD = $8954

;; One byte: GE15 resets the error channel's pointer to its buffer less one, and GE20 makes DATA ready to talk.
M30 = $8978

;; 31 SYNTAX ERROR.
CMER = $897E

;; M-W: copies the bytes of the command from character 6 on to the address, as many as character 5 says (a count of 0
;; writes one, the loop being a do-while). Then returns to the idle loop without ENDCMD.
MEMWRT = $8983

;; U: U0 is a burst command. Its third character goes into SWITCH and its low five bits pick the routine from CMDTBB,
;; which runs with interrupts off and FSFLAG's clock bit cleared. A command of two characters only goes to USRINT,
;; which returns without ENDCMD. Any other letter runs its entry in the user jump table (USREXC). These end with
;; ENDCMD.
USER = $898F

;; Jumps through IP, the burst routine's address.
BURST_DOIT = $89C0

;; U0 alone, and start-up: sets USRJMP to UBLOCK, the ROM's own user jump table.
USRINT = $89C3

;; A bare RTS: the handler for the burst command slots that have no function.
UNUSED = $89CB

;; The entry for the character, then ENDCMD.
US10 = $89CC

;; Jumps through entry ((Y-1) and 15) of the table at USRJMP, by the command's character: U1 or UA the first, U2 the
;; second, up to U9 or UI the ninth, U: or UJ the tenth.
;; In: Y = the command's second character
USREXC = $89D2

;; OPEN "#": makes a direct-access channel for the block commands. A changed disk is initialized first (SA kept across
;; it); "#" alone takes any free buffer, "#n" buffer n, 0 to 7, if it is free, else 70 NO CHANNEL. The OPEN code jumps
;; here; it ends through ENDCMD. Errors: 70 = NO CHANNEL, the buffer is taken or does not exist.
OPNBLK = $89E4

;; 70 NO CHANNEL.
OB05 = $89FA

;; "#n": n from character 1 (parsed by BP05) into FILSEC; it is marked used in BUFUSE if it was free.
OB10 = $89FF

;; The buffer's bit in TEMP.
OB15 = $8A10

;; The channel is set up: LINTAB bit 6 (reads and writes), LSTCHR $FF, ready to talk and listen, the buffer's number
;; as the first byte to read, the pointer at 1, the direct type. Then ENDCMD.
OB30 = $8A35

BLOCK = $8A5D

;; 31 SYNTAX ERROR (no '-' or an unknown letter).
BLK10 = $8A68

;; 30 SYNTAX ERROR. BLKPAR comes here too, with too many numbers.
BLK30 = $8A6D

;; The '-': no ',' before it, then the letter after.
BLK40 = $8A72

;; Each letter, from the last.
BLK50 = $8A7A

;; The handler from BCJMP into TEMP, and jumps there.
BLK60 = $8A84

;; Parses the numbers after ':', or from character 3 without one, separated by spaces, commas or cursor-rights ($1D),
;; each into the parameter list (ASCHEX); F1CNT counts them. A fifth number is 30 SYNTAX ERROR. On entry: BP05 starts
;; from character Y (OPNBLK comes here for "#n"). Errors: 30 = SYNTAX ERROR, too many numbers.
BLKPAR = $8A9F

;; From character Y (OPNBLK comes here for "#n").
BP05 = $8AAC

;; Past a separator; at the string's end, returns.
BP10 = $8ABB

;; A number, then the next.
BP20 = $8AC1

;; Reads the decimal number at Y (its last three digits count; any of $30-$3F is a digit, by its low four bits) into
;; FILSEC,X (low) and FILTRK,X (high) at X = F1CNT; F2PTR = the place after it.
;; In: Y = the number's place in CMDBUF
ASCHEX = $8AD0

;; Each digit, the earlier ones moved up through TEMP, TEMP+1 and TEMP+2.
AH10 = $8ADA

;; F2PTR = Y; the digits times their place values are summed.
AH20 = $8AF8

;; Each place, units first, then tens and hundreds.
AH30 = $8AFE

;; Adds the place value once per unit of the digit, carrying into TEMP+3.
AH35 = $8B05

;; Into the parameter list at F1CNT.
AH40 = $8B12

;; 1, 10, 100: the decimal places.
DECTAB = $8B20

;; B-F drive track sector: checks the block (BLKTST) and frees it in the BAM. Then ENDSAV.
BLKFRE = $8B23

;; B-A drive track sector: a free block is allocated; a used one is 65 NO BLOCK with the next free block after it in
;; the message, or track and sector 0 when none is left. Errors: 65 = NO BLOCK, the block is in use.
BLKALC = $8B2F

;; None free above it on this track: the sector off the stack.
BA15 = $8B48

;; Sector 0 of each later track, up to MAXTRK, for a free one.
BA20 = $8B49

;; 65 NO BLOCK, with the free block's track and sector (CMDER2 keeps them).
BA30 = $8B5B

;; 65 NO BLOCK, track and sector 0.
BA40 = $8B60

;; Checks the channel and the block (BKOTST), and reads it into the channel's buffer (DRTRD).
BLKRD2 = $8B65

;; Returns the channel's byte at its pointer, without moving it; Y = LINDX.
;; Out: A = the byte
GETSIM = $8B6B

;; Fetches the block (BLKRD2) and falls into BLKRD4.
BLKRD3 = $8B71

;; Puts the block's first byte into LSTCHR, the last byte to read, and makes the channel ready.
;; Out: Y = the channel
BLKRD4 = $8B74

;; B-R channel drive track sector: reads the block, from byte 1 to the count in byte 0. Then ENDCMD.
BLKRD = $8B85

;; B-shifted-R channel drive track sector: U1, but the track and sector are not checked.
XUBLKRD = $8B8E

;; U1 (the first entry of UBLOCK): the parameters (USER does not parse them) and the block.
UBLKRD = $8B9A

;; All 256 bytes can be read, from byte 0: LSTCHR = $FF. Then ENDCMD.
UBLKRD1 = $8BA0

;; B-W channel drive track sector: byte 0 = the channel's pointer less one (the bytes written, at least 1), the block
;; written, the channel's next byte made ready. Then ENDCMD.
BLKWT = $8BAE

;; The count into byte 0.
BW10 = $8BBC

;; B-shifted-W channel drive track sector: U2, but the track and sector are not checked.
XUBLKWT = $8BD1

;; U2 (the second entry of UBLOCK): the parameters, then the buffer written as it is.
UBLKWT = $8BD7

;; Writes the block, then ENDCMD.
UBLKWT1 = $8BDD

;; B-E channel drive track sector: the block is read into the channel's buffer and called at its first byte; then
;; ENDCMD.
BLKEXC = $8BE3

;; JMP (TEMP), which the JSR before it makes a call.
BE10 = $8BF7

;; B-P channel position: sets the channel's buffer pointer to the position and makes its byte ready to read.
BLKPTR = $8BFA

;; Makes the byte at the pointer ready, then ENDCMD.
BLKP4 = $8C09

;; Takes the next parameter (F1PTR, moved on) as a channel: 2 to 14 with an open channel, else 70 NO CHANNEL. SA and
;; JOBNUM, its buffer, are set. Errors: 70 = NO CHANNEL.
BUFTST = $8C0F

;; 70 NO CHANNEL.
BT15 = $8C1D

;; SA set and the channel found.
BT20 = $8C22

;; Finds the block command's channel (BUFTST); falls into BLKTST.
BKOTST = $8C2F

;; Reads the block's place from the parameters at F1PTR, past the drive number: TRACK and SECTOR, checked by TSCHK.
;; Then the LED is lit. Errors: 66 = ILLEGAL TRACK OR SECTOR, through TSCHK.
BLKTST = $8C32

;; The same for the unchecked commands: the channel, TRACK and SECTOR, and JOBRTN's bit 6, which makes the next job
;; skip the check of its track and sector.
XBKOTST = $8C44

;; Marks buffers as used in BUFUSE. JALLOCBUF is its entry for programs in the drive.
;; In: A = the buffers' bits
ALLOCBUF = $8C5C

;; The block commands' letters: A, F, R, W, E, P, then shifted R, shifted W, '?' and '*'.
BCTAB = $8C61

;; Their handlers, in BCTAB's order.
BCJMP = $8C6B

;; B-?: shows message 79, who wrote the software and designed the hardware.
BLKME = $8C7F

;; B-*: shows message 7A, a dedication.
BLKWIF = $8C84

;; Works out where the current channel's record lies in its relative file: its block, and the side sector and entry
;; that list that block. The record's byte offset (MULPLY) is divided by 254, the data bytes in a block; the remainder
;; plus 2 for the link is the place in the block (RELPTR). The quotient, the block's number, is divided by 120, the
;; blocks one side sector lists: the quotient is the side sector number (SSNUM) and the remainder, doubled and added
;; to 16, the entry in it (SSIND). In a file with a super side sector (FNDRE1) that number is split again.
;; In: LINDX = the channel, RECL = the record number low byte, RECH = its high byte, RS = the record sizes, RECPTR =
;; the byte in the record
;; Out: RELPTR = the place in the block, SSNUM = the side sector, SSIND = the entry in it, GRPNUM = the group, with a
;; super side sector
FNDREL = $8C89

;; With a super side sector: six side sectors make a group, so the side sector's number divided by 6 is the group
;; (GRPNUM), and the remainder the side sector in it.
FNDRE1 = $8CAC

;; Multiplies out where the current channel's record starts: (record - 1) x record size + RECPTR, the byte's offset in
;; the file's data. Records 0 and 1 are both the first, offset 0. A shift-and-add multiplication: each bit of the
;; record size, low first, adds the record number, doubled once for each bit passed, to RESULT.
;; In: LINDX = the channel, RECL = the record number low byte, RECH = its high byte, RS = the record sizes, RECPTR =
;; the byte in the record
;; Out: RESULT = the offset, three bytes
;; Uses: A, X, ACCUM, TEMP
MULPLY = $8CC1

;; Takes 1 from the record number.
MUL25 = $8CD8

;; Puts the record size into TEMP, the multiplier.
MUL50 = $8CE3

;; Each bit of the size, low first: a 1 adds the shifted record number to RESULT.
MUL100 = $8CE8

;; Doubles the record number for the next bit.
MUL200 = $8CEF

;; The byte in the record has been added: done.
MUL400 = $8D05

;; Divides RESULT by 254, the data bytes in a block: the quotient goes into RESULT, the remainder into ACCUM+1. It
;; loads the divisor and skips the other loads with BIT instructions, so DIV120 must follow it.
;; In: RESULT = the dividend, three bytes
;; Out: RESULT = the quotient, ACCUM+1 = the remainder
DIV254 = $8D06

;; Divides RESULT by 120, the blocks a side sector lists. It skips DIV006's load of 6 the same way.
;; In: RESULT = the dividend, three bytes
;; Out: RESULT = the quotient, ACCUM+1 = the remainder
DIV120 = $8D09

;; Divides RESULT by 6, the side sectors in a group, or by the divisor that DIV254 or DIV120 has loaded. It is a long
;; division of 24 steps, where the older drives took out whole 256s (128s for 120) and added back what each was over
;; the divisor.
;; In: RESULT = the dividend, three bytes
;; Out: RESULT = the quotient, ACCUM+1 = the remainder
DIV006 = $8D0C

;; Each bit of the dividend, high first, moves into the remainder; if the divisor fits, it is taken off and the
;; quotient's new bit is 1.
DIVID1 = $8D18

DIVID2 = $8D34

;; Clears RESULT's three bytes.
;; Out: A = 0, RESULT = 0
;; Keeps: X, Y
ZERRES = $8D38

;; Multiplies ACCUM+1 to +3 by 4, by doubling twice.
;; Out: carry = the bit shifted out of the top byte
ACCX4 = $8D41

;; Multiplies ACCUM+1 to +3 by 2: clears carry, then rotates them left through it.
;; Out: carry = the bit shifted out of the top byte
ACCX2 = $8D44

;; Rotates ACCUM+1 to +3 left through carry, as a 24-bit shift.
;; In: carry = the bit that enters the low byte
;; Out: carry = the bit shifted out of the top byte
ACC200 = $8D45

;; Adds ACCUM+1 to +3 to RESULT, a byte at a time, as a 24-bit sum.
;; Out: carry = set when the sum overflows three bytes, X = 0
;; Uses: A
ADDRES = $8D4C

;; Each byte of the sum, X counting up from $FD.
ADD100 = $8D4F

;; Starts the list of channels in order of use afresh: channels 0 to 5, six entries in LRUTBL, which STLBUF reads.
;; Out: X = CMDCHN
;; Keeps: Y
LRUINT = $8D59

LRUILP = $8D5B

;; Makes the current channel the most recently used, by moving it to the end of LRUTBL and shifting the others down. A
;; channel the list does not hold resets it (LRUINT), which ends the routine.
;; In: LINDX = the channel
;; Uses: A, X, Y
LRUUPD = $8D68

LRULP1 = $8D6C

LRUEXT = $8D7C

;; Makes the current channel's other buffer the active one, and waits for that buffer's job. A channel with one buffer
;; first gets a second, error 70 if none is free. The block the active buffer links to is then read into the second
;; buffer, so that it is ready, unless the file's last block has no link; a file being written that isn't relative
;; only swaps. Relative files use this throughout.
;; In: LINDX = the channel
;; Out: A = the job's result code
;; Keeps: TRACK, SECTOR
DBLBUF = $8D7D

;; With two buffers: bit 7 of BUF0 and BUF1, set on the inactive one, changes over.
DBLGET = $8D88

;; Waits for the job of the buffer now active.
DBLJMP = $8D9E

;; With one buffer: a second one is asked for. Errors: 70 = NO CHANNEL, no buffer is free.
DBL00 = $8DA4

DBLDRV = $8DAA

;; The new buffer is the inactive one, in whichever of BUF0 and BUF1 was empty.
DBL01 = $8DB7

DBLPUT = $8DC3

;; SECTOR and TRACK from the active buffer's link; they are put back at the end.
DBLPT1 = $8DC5

DBLDRD = $8DD5

;; A track of 0 means there is no next block.
DBLDR1 = $8DED

;; Relative, or reading: swaps the buffers and reads the linked block into the new active buffer.
DBL05 = $8E0D

;; Puts the saved track and sector back.
DBL08 = $8E1E

;; No link: TRACK and SECTOR back, and the swap alone.
DBL10 = $8E27

;; Swaps the two buffers.
DBL15 = $8E2D

;; Waits for the active buffer's job.
DBL20 = $8E30

;; Error 70, NO CHANNEL (DBSET comes here too).
DBL30 = $8E37

;; Marks the current channel as used and gives it an inactive buffer if it has none: DBLBUF without the swap. Relative
;; files use it when blocks are added.
;; In: LINDX = the channel
;; Errors: error 70, NOCHNL, when no buffer is free.
DBSET = $8E3C

DBS10 = $8E4C

;; Swaps which of the current channel's two buffers is the active one, by flipping the inactive flag, bit 7, of both
;; buffer numbers.
;; In: LINDX = the channel
;; Out: X = the channel
;; Uses: A
TGLBUF = $8E4D

;; Takes a byte for the internal write channel, secondary address 18 (IWSA), and turns the drive's LED on. A relative
;; file's overflow flag is cleared first, which the copy command relies on.
;; In: DATA = the byte
;; Uses: A, X, Y, SA, LINDX
PIBYTE = $8E5C

;; Goes on to the command or file path of PUT, by secondary address.
PBYTE = $8E70

PUT = $8E78

;; A file's byte, by type (PIBYTE enters here).
L40 = $8E80

;; Relative: WRTREL, the relative file's byte writer.
L41 = $8E8A

;; Direct: stores the byte and makes the next one ready (RNGET2).
L46 = $8E8F

;; Into the command buffer, unless it is full (PIBYTE enters here).
L42 = $8E99

;; EOIFLG is not yet 0: more bytes are to come.
L50 = $8EA9

;; The last byte: CMDWAT is raised, a command is to run.
L45 = $8EAE

;; Stores a byte in the active buffer at its pointer, and moves the pointer on.
;; In: A = the byte
;; Out: zero = set when the pointer wrapped to 0, the buffer being full, X = twice the buffer's number
;; Errors: error 61, FILNOP, when the channel has no active buffer.
PUTBYT = $8EB1

;; Stores the byte on the stack into buffer A (PUTSS, the side sector's writer, enters here).
PUTB1 = $8EBD

;; I: initializes the disk, as INITDR does, with the default track and sector sizes set first. If INITDR found the
;; disk's auto-boot flag set (bit 6 of DEJAVU), the disk's own program is then loaded and run (CBMBOOT); otherwise
;; ENDCMD.
INTDRV = $8EC5

INTDRV_NO_BOOT = $8ED9

;; Tries the disk: has the controller read any header that passes, on the track where the head is (SEEKHD_DV), in a
;; free buffer that is given back at once (FB2 flips its bit). The job's header is set to track DIRTRK, sector 0, for
;; the read that INITDR does next. It also asks whether the disk is write protected, into WPSTAT.
;; Out: A = the job's result code, JOBNUM = the buffer
ITRIAL = $8EDC

;; Initializes the disk: closes the channels, finds the directory track, reads its sector 0 for the directory's first
;; sector and the DOS version, then the BAM for the ID and the disk's flags. Until all of that has worked, bit 7 of
;; DKORAMASK says that the disk is not one of the DOS's. A disk that does not have 512-byte sectors, or whose BAM has
;; not the right version byte and its complement, is left that way (NMF21). The BAM's byte 6 is IOBYTE: bit 7 verifies
;; writes, bit 6 checks CRCs, and bit 5 clear allows super side sectors, which goes into RELSW. The BAM's byte 7 is
;; the auto-boot flag, kept in bit 6 of DEJAVU.
INITDR = $8F03

INITDR_NOT_DOS = $8F21

INITDR_READ_BAM = $8F24

;; Counts the blocks the BAM shows free from STARTRK up to MAXTRK, leaving out the directory track's, into NDBL and
;; NDBH.
;; Out: X = 0
;; Keeps: TRACK
NFCALC = $8F85

;; The next track. Its count is the first byte of its entry in the BAM (BAMTRK).
NMF10 = $8F93

;; TRACK as it was.
NMF20 = $8FB3

;; Not a disk of the DOS: the directory's first sector and IOBYTE get their usual values, and the rest is cleared.
NMF21 = $8FB9

;; Reads the block at TRACK and SECTOR into the active buffer, waits for it, and leaves its link in TRACK and SECTOR.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: TRACK = the link's track, 0 for the file's last block, SECTOR = the link's sector
STRRD = $8FD6

;; Reads a file's block as STRRD does and, when the file goes on, starts the read of its next block into a second
;; buffer. Relative files use it.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: TRACK = the first block's link track, SECTOR = its link sector
STRDBL = $8FEA

;; The second buffer, and the read started in it.
STR1 = $8FF2

;; Starts a read job on the active buffer. Its header, the track and sector, is the caller's to set already. The
;; buffer's pointer is zeroed.
;; Out: X = the buffer
RDBUF = $8FFE

;; Starts a write job on the active buffer. Its header is the caller's to set already. The buffer's pointer is zeroed
;; and, for a channel of a type below relative, the channel's block count goes up. The block goes into the track
;; cache; the controller writes the track to the disk later.
;; Out: X = the buffer
WRTBUF = $9002

;; Starts the job in A on the active buffer and zeroes its pointer; for types below relative the channel's block count
;; (NBKL, NBKH) goes up.
;; In: A = the job command
;; Out: X = the buffer
STRTIT = $9004

;; Restores X to the buffer and returns.
WRTC1 = $9024

;; Finds the channel a secondary address reads: its number goes into LINDX. Secondary address 15 reads the error
;; channel; addresses above 18 are taken modulo 16.
;; In: SA = the secondary address
;; Out: X = the channel, or the address's index in LINTAB when it has none, carry = set when the address has no read
;; channel, clear (with LINDX = the channel) when it has
;; Uses: A
FNDRCH = $9027

;; Secondary address 15 reads the error channel (secondary address 16).
FNDC20 = $902F

;; The secondary address's entry in LINTAB: bit 7 is clear for a read channel.
FNDC25 = $9035

FNDC30 = $9041

;; Finds the channel a secondary address writes: bit 7 of its entry in LINTAB marks a write channel, and bit 6 a
;; relative file's, which is written too. Addresses above 18 are taken modulo 16.
;; In: SA = the secondary address
;; Out: X = the channel, or the address's index in LINTAB when it has none, carry = set when the address has no write
;; channel, clear (with LINDX = the channel) when it has
;; Uses: A, Y
FNDWCH = $9042

FNDW13 = $904A

;; The channel is found: LINDX = it, carry clear.
FNDW10 = $9053

FNDW15 = $905B

FNDW20 = $905D

;; Gets the current channel's file type, and compares it with the relative type.
;; In: LINDX = the channel
;; Out: A = the file type, X = the channel, zero = set for relative, carry = set for relative or above
TYPFIL = $905F

;; Gets the indexes the byte routines use: the active buffer's place in the pointer table, and the channel. The
;; relative files' routines use it too.
;; In: LINDX = the channel
;; Out: X = twice the active buffer's number, Y = the channel
;; Uses: A
GETPRE = $9069

;; Takes the next byte of the active buffer, and moves its pointer on. In a file's last block, whose last byte's place
;; is known (LSTCHR), the pointer goes to 0 after that byte, so the zero flag marks it as the buffer's end does.
;; In: LINDX = the channel
;; Out: A = the byte, zero = set when the pointer reached 0: the buffer's last byte, or the file's, X = twice the
;; buffer's number, Y = the channel
GETBYT = $9071

GETBYT_BUFFER = $9079

;; Moves the pointer on and returns the byte.
GETB2 = $9092

;; No last byte known: the zero flag is set when the pointer wraps.
GETB1 = $9096

;; Reads a sequential file's next byte. At a buffer's end the next block becomes the active one and the block after it
;; is started reading; with the file's last byte the channel is marked as ready to send it with EOI.
;; In: LINDX = the channel
;; Out: A = the byte
;; Errors: any a read job's error gives.
RDBYT = $909B

RD0 = $90A2

;; CHNRDY = A, and the byte returned.
RD01 = $90A9

;; The other buffer becomes the active one.
RD1 = $90AF

;; Its link: track 0 marks the file's last block. Otherwise the block after it is read into the buffer that was just
;; emptied, and the first byte's turn comes next.
RDYPNT = $90BE

RDYDRV = $90E5

;; The header of that buffer's job = TRACK and SECTOR, and the read starts.
RDYDR1 = $90F0

;; Returns.
RD3 = $9106

;; Link track 0: LSTCHR gets the last byte's place.
RD4 = $9107

;; Writes a byte into a file. When the buffer fills, it goes out: a next block is allocated, linked and started
;; writing.
;; In: A = the byte
;; Errors: error 72, DSKFUL, when no block is free.
WRTBYT = $9112

;; Allocates the next block, links the full buffer to it, starts its write, and swaps to the other buffer with its
;; pointer at 2 (APPEND enters here).
WRT0 = $9118

;; Moves the active buffer's pointer on by A, and DIRBUF with it.
;; In: A = the amount
;; Out: A = the new pointer, X = twice the buffer's number
INCPTR = $9138

;; Turns the boot at reset on or off, by bit 7 of DEJAVU. JDEJAVU is its entry for programs in the drive.
;; In: carry = set for on
;; Out: A = the new DEJAVU
VUJADE = $9145

;; Allocates a write channel: GETRCH with carry set.
;; In: A = the number of buffers wanted, 0 to 2
;; Errors: error 70, NOCHNL.
GETWCH = $9157

;; Frees the secondary address's old channel and gives it a new one, with the buffers asked for. LINTAB records it,
;; with bit 7 set for a write channel, and the channel's buffer slots are emptied.
;; In: A = the number of buffers wanted, 0 to 2, SA = the secondary address, carry = set for a write channel
;; Out: LINDX = the channel
;; Errors: error 70, NOCHNL, when no channel or buffer is free; the buffers taken are released.
GETRCH = $915A

;; Carry set for a write channel (GETWCH enters here).
GETR2 = $915B

;; The secondary address's entry in LINTAB = the channel.
GETR55 = $916D

;; Releases the buffers and gives error 70, NO CHANNEL (OPNRCH and OPNWCH come here without a side-sector buffer).
GBERR = $9186

;; The first buffer is the channel's BUF0; the second, if wanted, comes next into BUF1.
GETR5 = $918E

;; Returns.
GETR4 = $919D

;; Frees a secondary address's channel, except for 15's, which is never freed.
;; In: SA = the secondary address
FRECHN = $919E

;; Frees it whatever the address: its entry in LINTAB is cleared, its status set not ready, its buffers released and
;; its place marked free in LINUSE.
FREEIT = $91A5

REL15 = $91C3

REL10 = $91C9

;; Returns.
FRE25 = $91CD

;; Frees the current channel's buffers, its two data buffers and its side sector's, and empties their slots.
;; In: LINDX = the channel
;; Uses: A, X, Y
RELBUF = $91CE

;; The second buffer.
REL1 = $91DF

;; The side sector's buffer.
REL2 = $91F0

;; Returns.
REL3 = $9203

;; Takes a free buffer (FNDBUF), or steals an inactive one (STLBUF) when none is free. Once the buffer's last job is
;; done its JOBS and LSTJOB entries are cleared, and its pointer is set to 2.
;; Out: A = the buffer's number, X = the same, negative (A = $FF) when there is none
;; Keeps: Y
GETBUF = $9204

;; Waits for the buffer's job, then sets it up.
GBF1 = $9211

;; Restores Y; A = X.
GBF2 = $9224

;; Finds the first free buffer in BUFUSE, from buffer 7 down, and marks it used.
;; Out: X = the buffer's number, negative when none is free, A = the same when one is
FNDBUF = $9228

;; Each buffer's bit.
FB1 = $922A

;; Flips the buffer's bit: marks the free one found as used. ITRIAL comes here to give a buffer back.
;; In: X = the buffer
;; Out: A = X
FB2 = $9235

;; Frees the current channel's inactive buffer, if it has one. When that is BUF1, the code empties BUF0's slot, the
;; active buffer's, instead: a slip, as the 1571 moves X on first. Nothing calls it here.
;; In: LINDX = the channel
;; Uses: A, X, Y
FREIAC = $923E

FRI10 = $9248

;; Marks a buffer free in BUFUSE, by rotating its eight bits once round, and carry with them, and clearing the
;; buffer's on the way.
;; In: A = the buffer's number
FREBUF = $9252

FREB1 = $9258

;; Each bit, and carry last.
FREB2 = $925E

;; Returns; FREIAC ends here when there is nothing to free.
FREB3 = $9261

;; Frees the channels of secondary addresses 14 down to 1. The NEW command uses it.
;; Uses: A, X, Y, SA, LINDX
CLRCHN = $9262

CLRC1 = $9266

;; Frees every channel, of secondary addresses 14 down to 0, whose active buffer's last job has bit 0 clear. The older
;; drives keep the drive number there; all of the 1581's jobs are even numbers, so every channel is freed.
CLDCHN = $926E

;; The next one's active buffer.
CLSD = $9272

CLD2 = $928C

;; Takes an inactive buffer from a channel, trying the least recently used channels first (LRUTBL). Only a buffer
;; whose job finished without an error, or with code 15 (the older drives' no disk, which this controller doesn't
;; give; its own is 3), is taken; its slot is emptied.
;; Out: A = the buffer's number, negative (A = $FF) when there is none
;; Keeps: T0
STLBUF = $9291

;; Each channel's first buffer.
STL05 = $9296

;; Meant for its second buffer, but the step is one too long, as BUF1 is MXCHNS places after BUF0: this is the second
;; buffer of the next channel up.
STL10 = $92A0

;; The next in LRUTBL.
STL20 = $92AD

;; An inactive buffer: T0 = its slot.
STL30 = $92B6

;; Waits for its job; one with an error is passed over.
STL40 = $92BB

;; The buffer's slot is cleared.
STL50 = $92CF

;; T0 back; A = the buffer.
STL60 = $92D6

;; Finds the first free channel in LINUSE and marks it used.
;; Out: A = the channel
;; Errors: error 70, NOCHNL, when all are used.
FNDLNX = $92DB

FND10 = $92DF

FND30 = $92EC

;; Takes the next byte of a secondary address's read channel, with the drive's LED on. The copy command uses it.
;; In: SA = the secondary address
;; Out: A = the byte
GBYTE = $92F4

GET = $9303

GET00 = $930D

;; The last byte went with EOI: the channel is marked not ready.
GET0 = $9329

;; Not after EOI: secondary address 0, a load, is the listing or the file; others by type.
GET1 = $932F

;; A direct channel's next byte; after the last the pointer wraps. The direct type (7) gets here, and a partition
;; opened as a file (type 5); a user channel (type 3) takes SEQGET.
RNDGET = $933A

;; The pointer on, then the byte (the block commands enter here).
RNGET1 = $9348

;; The byte at the pointer goes into CHNDAT. At LSTCHR the channel is marked ready with EOI; before it CHNRDY is left
;; as it is (PUT and the block commands enter here).
RNGET2 = $934A

;; Returns.
RNGET3 = $935B

;; A sequential file's byte, through RDBYT.
SEQGET = $935C

;; The byte in A goes into CHNDAT.
GET3 = $935F

;; With the directory listing active, the listing's next byte.
GET6 = $9365

;; The error channel: after the message's last byte comes a RETURN with EOI, and the error is reset to 00, OK.
GETERC = $9370

;; The message's next byte.
GE10 = $938F

;; The message's last byte went: the pointer goes back before ERRBUF, so a RETURN comes next (the memory-read command
;; enters here).
GE15 = $9396

;; The channel is marked ready to talk (the memory-read command enters here).
GE20 = $939F

;; Stores CHNRDY and CHNDAT for the error channel.
GE30 = $93A1

;; Moves to the file's next block when the active buffer links to one, through RDBYT.
;; Out: zero = set when there is no next block (only that case is meaningful)
NXTBUF = $93AA

NXTB1 = $93BC

;; Reads TRACK and SECTOR into the buffer of JOBNUM, and waits for it.
;; In: JOBNUM = the job, TRACK = the block's track, SECTOR = its sector
DRTRD = $93BD

;; Writes the buffer of JOBNUM to TRACK and SECTOR, and waits for it.
;; In: JOBNUM = the job, TRACK = the block's track, SECTOR = its sector
DRTWRT = $93C1

;; Runs the job in A with its header set, and waits (DRTRD and DRTWRT enter here).
;; In: A = the job command
DRT = $93C3

;; Opens the internal read channel, secondary address 17 (IRSA), on TRACK and SECTOR as a file, and sets its pointer
;; to 2.
;; In: TRACK = the first block's track, SECTOR = its sector
OPNIRD = $93CF

;; Opens it as a file of the type in A (the utility loader enters here).
;; In: A = the file type
OPNTYP = $93D1

;; Opens the internal write channel, secondary address 18 (IWSA).
OPNIWR = $93E0

;; Adds a block to the directory: allocates the next free sector of the directory track (SECINC is 1 meanwhile), links
;; the current one to it and writes it, then clears the buffer for the new block, whose link is 0 and $FF. Errors: 72
;; = DISK FULL, no sector is free.
NXDRBK = $93E7

;; Zeros to the buffer's end.
NXDB1 = $9415

;; Sets the active buffer's pointer, and DIRBUF with it.
;; In: A = the pointer
;; Out: A = the pointer, X = twice the buffer's number
SETPNT = $9422

;; Frees the internal read and write channels, secondary addresses 17 and 18.
;; Uses: A, X, Y, SA, LINDX
FREICH = $9434

;; Sets DIRBUF to the active buffer's pointer.
;; Out: A = its low byte, X = twice the buffer's number
GETPNT = $9442

;; The same for buffer A.
;; In: A = the buffer
GP1 = $9445

;; Reads a byte of the active buffer, without moving its pointer.
;; In: A = the byte's place in the buffer
;; Out: A = the byte, X = the buffer, Y = 0
DRDBYT = $9450

;; Sets the default track and sector sizes after a disk change, and clears the change flag. Without a change it does
;; nothing. JINTDSK is its entry for programs in the drive.
INTDSK = $9460

INTDSK_RETURN = $9470

;; Starts job X with the command in CMD: loads it and falls into SETJOB.
;; In: X = the job, CMD = the command
SETLJB = $9471

;; Starts a job, after a check of its header unless bit 6 of JOBRTN says not to. The track must be from 1 to below
;; MAXTRK. For a write the sector must be at most NUMSEC less 1 and the disk of this DOS's version. CMD holds the
;; header's sector while it is checked.
;; In: A = the command, X = the job
;; Out: JOBNUM = the job
SETJOB = $9473

;; Reports error 66, ILLEGAL TRACK OR SECTOR, for the job's header, which goes into TRACK and SECTOR for the message.
;; It does not return. Errors: error 66, BADTS.
TSERR = $94A0

;; Reports 66 with TRACK and SECTOR as they are; TSCHK branches here.
TSER1 = $94A3

;; Sets TRACK and SECTOR to the header of JOBNUM's job, a track and a sector byte per job.
;; In: JOBNUM = the job
;; Out: TRACK, SECTOR = its header
;; Uses: A, X
HED2TS = $94A8

;; Checks TRACK, from STARTRK to below MAXTRK, and SECTOR, below NUMSEC, and returns if they are good, inside the disk
;; or the current partition.
;; In: TRACK = the block's track, SECTOR = its sector
TSCHK = $94B5

;; Reports error 73 (the disk's DOS version is not this one's) for the job's header. NEW jumps here too. Errors: error
;; 73, CBMV2.
VNERR = $94CB

;; The tail of SETJOB, reached with the command on the stack: puts it in CMD and in the job's last-job entry, and has
;; the controller run it.
;; In: JOBNUM = the job, the stack = the command
SJB1 = $94D3

;; Reads the job's sector and waits, by running DOJOB with the read command.
;; In: JOBNUM = the job
DOREAD = $94DE

;; Writes the job's sector and waits: DOJOB with the write command.
;; In: JOBNUM = the job
DOWRIT = $94E2

;; Runs the job command in A for JOBNUM's job and waits for it, through WATJOB.
;; In: A = the command, JOBNUM = the job
;; Out: A = the job's result code
DOJOB = $94E4

;; Runs command A for job X.
;; In: A = the command, X = the job
DOIT = $94E6

;; Runs CMD again for job X, after a caller has set a new header.
;; In: X = the job, CMD = the command
DOIT2 = $94E8

;; Waits for job X to finish, recovering from its errors, and then clears JOBRTN.
;; In: X = the job
;; Out: A = the job's result code
WATJOB = $94ED

;; Tests job X's result. Below 2 it has worked. Codes 3 (no disk, or the drive isn't ready) and 8 (write protected)
;; are not tried again, nor are 11 and 15, the older drives' ID mismatch and no disk, which this controller doesn't
;; give; the others go to RECOV.
;; In: X = the job
;; Out: carry = clear, A = the job's result code
TSTJOB = $94F8

;; An error that is not retried: returned if bit 7 of XJOBRTN or JOBRTN asks for that, else reported.
TJ10 = $950F

OK = $9518

;; Error recovery: tries the job again (DOREC). If that fails, bit 7 of REVCNT says whether the head is not to be
;; restored for more tries.
RECOV = $951A

;; Recovery failed. The test for a write is left from the older drives: here the byte on the stack is the first tries'
;; result code or, straight from RECOV, the Y kept there.
QUIT = $9527

;; Reports the job's code as a DOS error through ERROR, which does not return.
QUIT2 = $952F

;; Returns the error if XJOBRTN or JOBRTN asks; else has the head restored, and tries the job again.
REC7 = $9539

;; The job worked. The byte on the stack is the first tries' result code, not the write command the test looks for, so
;; this goes on to REC95.
REC9 = $954F

;; The first tries' result.
REC92 = $955A

;; Y back; A = the job's code, carry clear.
REC95 = $955E

;; Runs the job's last command again until it works, as often as bits 0 to 5 of REVCNT say, with the error LED's bit
;; set in LEDPRINT meanwhile.
;; In: X = the job
;; Out: A = the job's result code
DOREC = $9564

;; Sets the bit and runs the job.
DOREC1 = $9569

;; Clears the bit and returns the code.
DOREC3 = $957C

;; Sets the active buffer's job header to TRACK and SECTOR.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: X = 0
SETHDR = $9585

;; The same for buffer A.
;; In: A = the buffer
;; Out: X = 0
SETH = $9588

;; Runs the controller on whatever jobs are waiting, and gets job X's result.
;; In: X = the job
;; Out: A = the job's result code
TEST_CONTROLLER = $9598

;; Puts command A in the queue for job X, has the controller run it, and waits for the result. JSTROBE_CONTROLLER is
;; its entry for programs in the drive.
;; In: A = the command, X = the job
;; Out: A = the job's result code
STROBE_CONTROLLER = $959D

;; The BRK takes the DOS into the interrupt handler, which runs the controller (LCC); the NOP is the byte a BRK skips.
;; Bit 7 of the job's entry is clear when it is done.
BRK_CONTROLLER = $95A1

BRK_CONTROLLER_WAIT = $95A3

;; Writes the directory entry for the file being opened, in the first deleted slot or, when there is none, in a new
;; block: its type, first track and sector, name, side sector and record size. The file name table and the channel
;; then hold its place in the directory.
;; In: TRACK = the file's first block's track, SECTOR = its sector, TYPE = its type, SA = its secondary address, LINDX
;; = its channel
;; Out: ENTSEC, ENTIND = the entry's place, DSEC, DIND = the channel's copy of it
;; Keeps: LINDX, SA
ADDFIL = $95AB

;; The last search's sector is the drive's: its first deleted slot, read in if need be.
AF08 = $95D7

;; The directory track is full: 72 DISK FULL.
AF09 = $95E7

;; No deleted slot noted: the search goes on for one.
AF10 = $95EC

;; None: a new block, its first slot. A sector below SYSDIRSEC, where the disk's name and the BAM are, means that the
;; directory track had no other free.
AF15 = $95F5

;; The entry at DELIND.
AF20 = $9604

;; The type.
AF25 = $9613

;; The 11 bytes after the name (DIRBUF+16 to +26, the entry's bytes 19 to 29 counted from its type) cleared.
AF30 = $9635

;; The sector written; the variables back.
AF50 = $9656

OPEN = $9678

;; Stores the file type in A, and ends the command.
;; In: A = twice the file type, Y = the channel
ENDRD = $96A8

;; "$": the directory.
OP021 = $96B0

;; Not secondary address 0: the directory as a sequential file.
OP04 = $96BB

;; "#": a direct channel (the block command's).
OP041 = $96CF

;; No program loaded yet: the disk is initialized, and its first program taken.
OP0415 = $96D6

;; The name, after a colon if there is one.
OP042 = $96DE

;; More than a drive before it is error 30, SYNTAX ERROR.
OP049 = $96E7

;; Back to the drive number, if any.
OP10 = $96EF

;; The name is parsed into the file name tables and looked up; then the type and mode, if given.
OP20 = $96F3

;; Secondary address back; secondary address 0 or 1, a load or save, is read or write mode, program type.
OP40 = $9729

;; The type given, else the file's, else sequential.
OP45 = $973E

;; Write mode, or read.
OP50 = $9754

;; A relative file: its record size follows; one that is not there is opened for writing.
OP60 = $975E

;; A pattern or an existing file needs @; a file not closed has its entry deleted first.
OP75 = $9773

;; A closed entry: there, it needs @; not there, it is written.
OP80 = $9786

;; There: error 63, FILE EXISTS, unless @; for a pattern, error 33.
OP81 = $978E

;; Error 33, BADFN (a pattern).
OP815 = $979D

;; A replace: the new file's chain is opened first, and the old entry keeps its file, marked with bit 5 and with the
;; new chain's start in bytes 26 and 27, until CLSDIR swaps them.
OP82 = $97A2

;; Reading: error 62, FILE NOT FOUND, if not there.
OP90 = $97ED

;; Unless modifying, a file not closed is error 60, WRITE FILE OPEN.
OP100 = $97F7

;; Its type must be the one asked.
OP110 = $9809

;; Error 64, FILE TYPE MISMATCH.
OP115 = $9812

;; Append (not relative): the entry marked not closed, and written.
OP120 = $9817

;; Opens the file for reading; append then goes on to APPEND.
OP125 = $983D

;; Opens a read channel on the file the search found: the side sector and record size from its directory entry, and
;; the entry's place for the channel. A record size given that differs from the entry's is an error.
;; In: DIRBUF = the entry, F2PTR = the name's place in the file name tables, REC = the size asked, 0 for none
;; Errors: error 50, NOREC, when the record size differs.
OPREAD = $984D

;; The channel on its first block.
OP130 = $9870

;; Opens a write channel, and adds the file's directory entry; it falls into the end of OPEN.
OPWRIT = $9890

;; A load or save keeps the file's start (PRGTRK, PRGSEC) for "*"; the command ends (OPEN enters here).
OPFIN = $9896

;; On to the command's end, ENDSAV.
OPF1 = $98A8

;; Reads one parameter of the name, after its first, as a mode letter (R, W, A, M) or a file type letter, and sets
;; MODE or TYPE if it is one.
;; In: X = the parameter's place in the file name tables
;; Uses: A, Y
CKTM = $98AB

CKM1 = $98B3

;; Then the types.
CKM2 = $98BE

CKT1 = $98C0

;; Returns.
CKT2 = $98CB

APPEND = $98CC

;; The pointer; CHNRDY ready to listen, LINTAB marked for writing.
AP30 = $98E4

;; Opens the directory for a load, secondary address 0: parses the pattern ("$", "$0" or "$:name") and starts the
;; listing, leaving its first byte ready.
;; In: CMDBUF = the command, CMDSIZ = its length
LOADIR = $98F7

;; No name: the pattern "*".
LD02 = $990E

;; A name, after a colon or not.
LD03 = $9927

;; The name is parsed into the file name tables.
LD05 = $9931

;; The disk, the header, the first match, the listing.
LD10 = $993F

CLOSE = $995C

;; The internal channels.
CLS05 = $9968

;; Not secondary address 0: secondary address 15 closes every channel; others their own, secondary address 1 the
;; internal ones too.
CLS10 = $996B

;; The last command's error.
CLS15 = $9983

;; Secondary address 15: addresses 14 down to 0, each closed.
CLSALL = $9986

;; The next one.
CLS20 = $998A

;; The last command's error.
CLS25 = $999C

;; Closes a secondary address's channel by its type: a direct channel writes the BAM, a relative file goes through its
;; own steps, and a write channel writes its last block and closes its directory entry. The channel is then freed.
;; In: SA = the secondary address
CLSCHN = $999F

;; The channel, by type.
CLSC28 = $99A8

;; The BAM is written out, through MAPOUT.
CLSC30 = $99C2

;; The channel is then freed.
CLSC31 = $99C5

;; A relative file: its record written, its last side sector found, and the block count worked out from it by SSCALC,
;; or by CLSBIG with a super side sector.
CLSREL = $99C8

;; A changed file closes its directory entry.
CLSRE1 = $99F8

;; The channel is then freed.
CLSR1 = $9A02

;; The block count of a file with a super side sector: SSSCAL's, and 2 more.
CLSBIG = $9A05

;; Writes a sequential file's last block: a file with nothing in it gets a RETURN. When the last buffer is empty it
;; counts the block out of NBKL and NBKH and rewrites the previous block's link as 0 and $FF, but does not give the
;; block back: the one WRTBYT allocated stays marked used in the BAM (the same slip as in the 1541's code). The link
;; is set to 0, with the last byte's place, and the block is written and waited for.
;; In: LINDX = the channel
CLSWRT = $9A2A

;; The buffer's pointer.
CLSW10 = $9A40

;; One block fewer.
CLSW15 = $9A54

;; The last byte's place = pointer - 1.
CLSW20 = $9A59

;; Closes a written file's directory entry: sets its closed bit and block count. A replace (the entry's replace bit)
;; swaps the new chain in and deletes the old one.
;; In: LINDX = the channel, SA = the secondary address
CLSDIR = $9A72

;; The new chain's start into the entry, bytes 26 and 27 cleared, and the old chain deleted.
CLSD4 = $9ACD

;; Closed bit set.
CLSD5 = $9AE8

;; The block count, the sector written, SA and LINDX back.
CLSD6 = $9AF0

;; Opens a read channel with one buffer on TRACK and SECTOR, of file type TYPE; the first block is read and its first
;; byte made ready. If it is also the last block, LSTCHR = its link's sector, the last byte's place. A relative file
;; also gets read-write mode, its record size, its side sector read and its first record.
;; In: TRACK = the first block's track, SECTOR = its sector, TYPE = the type, REC = the record size for a relative
;; file, SA = the secondary address
OPNRCH = $9B0D

;; A relative file: read-write mode (bit 6 in LINTAB), the record size, and a buffer for the side sector. Other types
;; go on to OR30.
OR10 = $9B2A

;; SS = the buffer; the side sector is read into it.
OR20 = $9B47

;; With a super side sector the entry's TRKSS and SECSS are that block's: noted in SSSTRK and SSSSEC, with SSSGRP =
;; $FF, nothing read yet.
OR21 = $9B69

;; The next record is 2, the first record is set up, and TRACK and SECTOR are put back (OPNWCH enters here for a new
;; relative file).
OROW = $9B7B

;; The first byte into CHNDAT, ready to talk.
OR30 = $9B8D

;; Sets both of the current channel's buffers' pointers to 2, makes its second buffer inactive and clears its block
;; count and last byte's place.
;; In: LINDX = the channel
INITP = $9B9B

;; The second buffer.
INITP0 = $9BA8

;; The counts.
INITP1 = $9BB7

;; Opens a write channel with one buffer on the first free block, ready to listen. A relative file also gets its first
;; side sector, and its first block of empty records, written.
;; In: TYPE = the type, REC = the record size for a relative file, SA = the secondary address
OPNWCH = $9BC3

;; The same on the block in TRACK and SECTOR.
OPNWCH1 = $9BC6

;; Read-write, its record size, a side-sector buffer.
OW10 = $9BE5

;; The side sector: its block, its header (link, last byte, number, record size, its own place), the first data block;
;; written; then the super side sector if there is one.
OW20 = $9BFF

;; The first data block, full of empty records, is written, and the BAM.
OW21 = $9C60

;; Makes a new relative file's super side sector and writes it: the link is the first side sector's block, byte 2 is
;; $FE, and the first group's entry is that block again. TRKSS and SECSS become the super side sector's place, for the
;; directory entry.
OWBREL = $9C82

;; Puts a byte into the side sector's buffer at its pointer, through PUTB1. The branch after the jump is reached by
;; nothing.
;; In: A = the byte
;; Out: zero = set when the pointer wrapped to 0
PUTSS = $9CCA

;; Sets bits A in the current channel's file type, which holds the relative files' flags.
;; In: A = the bits
;; Uses: A, X
SETFLG = $9CD5

;; Clears bits A in the current channel's file type, which holds the relative files' flags.
;; In: A = the bits
;; Uses: A, X
CLRFLG = $9CDB

;; Stores A in the file type (SETFLG ends here).
CLRF10 = $9CE1

;; Tests bits A of the current channel's file type.
;; In: A = the bits
;; Out: A = the file type ANDed with them, zero = set when they are clear, X = the channel
TSTFLG = $9CE4

;; Tests whether the active buffer's last job was a write.
;; Out: zero = set for a write
;; Uses: A, X
TSTWRT = $9CE9

;; Looks for a channel, of secondary address 0 up, that has the directory entry found open: the same drive, and the
;; same directory place.
;; In: ENTFND = the entry's place in the file name tables
;; Out: carry = clear when a channel has it, with Y = the channel, set when none has it
TSTCHN = $9CF5

;; Each secondary address.
TSTC20 = $9CF7

;; Not it: the next.
TSTC30 = $9CFF

;; The channel's drive, entry sector and entry index against the entry's.
TSTC40 = $9D07

;; Writes the active buffer back to its block if it is dirty, and waits for the write to finish. A clean buffer is
;; left alone.
SCRUB = $9D2E

;; The return of SCRUB.
SCR1 = $9D39

;; Puts TRACK and SECTOR into the active buffer as its link, its first two bytes, and marks the buffer dirty (SDIRTY).
;; In: TRACK = the link's track, SECTOR = the link's sector
;; Out: DIRBUF = the buffer's start, Y = 1
SETLNK = $9D3A

;; Reads the active buffer's link into TRACK and SECTOR. The buffer's own pointer is not moved.
;; Out: TRACK = the link's track, SECTOR = the link's sector, DIRBUF = the buffer's start, Y = 1
GETLNK = $9D49

;; Makes the active buffer the last block of its file: the link's track is 0 and its sector byte is the channel's
;; next-record place NR less 1, which is the offset of the last byte in use.
;; Out: DIRBUF = the buffer's start, Y = 1
NULLNK = $9D56

;; Points DIRBUF at the start of the active buffer.
;; Out: DIRBUF = the buffer's start, A = 0, Y = 0, X = twice the buffer's number
SET00 = $9D69

;; Finds the read channel for the secondary address in SA (FNDRCH), ignores whether one was found, and falls into
;; GETHDR.
;; In: SA = the secondary address
CURBLK = $9D79

;; Reads the block the active buffer holds from its job header into TRACK and SECTOR.
;; Out: TRACK = the block's track, SECTOR = its sector, JOBNUM = the buffer's number
GETHDR = $9D7C

;; Starts a write of the active buffer to the block at TRACK and SECTOR, through SJ10. The caller waits for the job
;; (WATJOB).
;; In: TRACK = the track, SECTOR = the sector
WRTAB = $9D8E

;; Starts a read of the block at TRACK and SECTOR into the active buffer, through SJ10. The caller waits for the job
;; (WATJOB).
;; In: TRACK = the track, SECTOR = the sector
RDAB = $9D94

;; Starts a write of the active buffer to the block its header names, and clears the buffer's dirty bit. It does not
;; test the bit first (SCRUB does); the caller waits (WATJOB). The three instructions after it, the same for a read,
;; are reached by nothing.
WRTOUT = $9D9A

;; Starts a write of the channel's side-sector buffer to the block its header names. It sets the command and branches
;; into RDS5. The caller waits (WATJOB).
WRTSS = $9DA6

;; Starts a read of the channel's side-sector buffer from the block its header names. It falls into RDS5.
RDSS = $9DAC

;; Takes the command in A, takes the channel's side-sector buffer into X, and starts the job on it (SJ30). A channel
;; with no side-sector buffer has $FF there, which is negative, so the routine falls on into SJ10 and uses the active
;; buffer instead.
;; In: A = READ or WRITE
RDS5 = $9DAE

;; The tail the block starters share. It sets the active buffer's job header from TRACK and SECTOR (SETHDR) and clears
;; its LSTJOB entry.
;; In: CMD = the job, TRACK, SECTOR = the block
SJ10 = $9DB8

;; Clears the active buffer's dirty bit (CDIRTY) and takes the buffer's number into X, then starts the job.
SJ20 = $9DC4

;; Starts the job in CMD on buffer X (SETLJB).
;; In: X = the buffer, CMD = the job
SJ30 = $9DCB

;; Reads the active buffer's link into TRACK and SECTOR through its pointer, which is left at 2, past the link.
;; Out: TRACK, SECTOR = the link
RDLNK = $9DCE

;; Copies A bytes, counting down, from the start of buffer Y to the start of buffer X. A count of 1 to 129 copies that
;; many bytes; 0 and 130 to 255 copy one, as the loop ends on a test of the negative flag. Its one caller copies 16
;; bytes.
;; In: A = the count, Y = the source buffer's number, X = the destination buffer's number
B0TOB0 = $9DDE

B02 = $9DF2

;; Fills buffer A with zeros.
;; In: A = the buffer's number
;; Out: A = 0, Y = 0
CLRBUF = $9DFA

CB10 = $9E05

;; Points DIRBUF at the start of the channel's side-sector buffer and reads the side sector's own number from its byte
;; 2.
;; Out: A = the side sector's number, DIRBUF = the buffer's start, X = the buffer's number, Y = 2
SSSET = $9E0B

;; Points DIRBUF at byte A of the channel's side-sector buffer.
;; In: A = the offset
;; Out: DIRBUF = the buffer's start plus A, X = the buffer's number
SSDIR = $9E15

;; Points DIRBUF and the side-sector buffer's own pointer (BUFTAB) at byte A of the buffer.
;; In: A = the offset
;; Out: A = the offset, X = twice the buffer's number
SETSSP = $9E23

;; Puts side sector SSNUM into the side-sector buffer, reading it if it exists and is not there, and points at its
;; entry SSIND. Past the file's end it points at the file's last entry instead (SSEND).
;; In: SSNUM, SSIND = the side sector and the entry wanted
;; Out: overflow = clear when the entry exists and is pointed at, set when it is past the file's end
;; Errors: 67 ILLEGAL TRACK OR SECTOR, when the side sectors' links do not make sense (BREAK).
SSPOS = $9E32

;; Past the end: points at the last entry (SSEND) and returns with overflow set.
SSP10 = $9E46

;; In the file: points at entry SSIND and returns with overflow clear.
SSP20 = $9E4D

;; Reads a side sector into buffer A and waits. Its track and sector are at (DIRBUF),Y. The write version after the
;; branch is reached by nothing.
;; In: A = the buffer's number, DIRBUF, Y = where the track and sector are
;; Out: JOBNUM = the buffer
IBRD = $9E56

;; Puts the track and sector into the buffer's header, and runs the job in A and waits (DOIT2).
IBOP = $9E60

;; Gets the side-sector buffer's pointer, with DIRBUF there.
;; Out: A = the pointer's low byte
GSSPNT = $9E75

;; The body of the block-count loop: adds NSSP (120, the entries of a whole side sector) to the count in T1 and T2. It
;; falls into SSCALC, which counts X down through it.
;; In: X = the number of side sectors
SCAL1 = $9E7D

;; Adds 120 per side sector to the count in T1 and T2, X times, then half of T3 (the entries) and T4 (the side
;; sectors' own blocks): a file's block count. Falls into ADDT12.
;; In: X = the number of side sectors, T1, T2 = the count so far, T3 = the entries' bytes (2 per entry), T4 = the side
;; sectors' blocks
;; Out: T1, T2 = the count
SSCALC = $9E82

;; Adds A to the two-byte count in T1 and T2.
;; In: A = the amount
;; Out: T1, T2 = the count plus A
ADDT12 = $9E8D

;; No carry out of the low byte: returns.
ADDRTS = $9E96

;; The block count of a file with a super side sector, or of the part of one that ADDREL adds, in RESULT: 726 for each
;; whole group (six side sectors and their 720 data blocks), 121 for each whole side sector, and the last one's
;; entries.
;; In: R3 = the groups, T4 = the side sectors, T3 = the entries' bytes (2 per entry)
;; Out: RESULT = the count
SSSCAL = $9E97

;; Each group.
SSSCA1 = $9E9F

;; Each side sector.
SSSCA2 = $9EAC

SSSCA3 = $9EAE

;; Half of T3, the entries.
SSSCA4 = $9EBB

;; Clears ACCUM+1 to ACCUM+3.
;; Out: X = 0
ZERACC = $9EC3

;; Adds a number to RESULT. ACCUM+3 must be 0.
;; In: A = the number's low byte, X = its high byte
ADDLIT = $9ECC

;; Tests whether entry SSIND of side sector SSNUM is in the buffer and used. With a super side sector, the first side
;; sector of group GRPNUM is read in first. The exits are: negative and overflow clear, the entry is in the buffer and
;; used; negative clear and overflow set, the side sector exists but is not in the buffer; negative set, past the end.
;; In: SSNUM, SSIND = the entry
;; Out: negative = set when the entry is past the file's end, overflow = set when the side sector is not in the
;; buffer: with negative clear it exists, and with negative set it doesn't
SSTEST = $9ED3

;; The side sector in the buffer against SSNUM, then the entry's track.
ST50 = $9EE4

;; The side sector is in the buffer but the entry is empty: past the end.
ST10 = $9EF5

;; Another side sector is wanted: looks for its link in the buffer's table of side sectors (byte 4 on).
ST20 = $9EF9

;; The number is 6 or more, or has no link: past the end.
ST30 = $9F09

;; The side sector exists but is not in the buffer.
ST40 = $9F0D

;; Gets the active buffer of the current channel: BUF0's byte if its top bit is clear, else BUF1's, with the dirty bit
;; (bit 6) taken off.
;; In: LINDX = the channel
;; Out: A = the buffer's number, X = LINDX
GETACT = $9F11

;; Takes the dirty bit off.
GA1 = $9F19

;; As GETACT, and also notes where the buffer's byte is kept (LBUSED), for writing it back, and its flags: negative
;; and overflow come from the byte's bits 7 and 6, and overflow is the dirty bit.
;; In: LINDX = the channel
;; Out: A = the buffer's number with the dirty bit off, LBUSED = the byte's index, T1 = the byte, overflow = the dirty
;; bit
GAFLGS = $9F1C

;; The buffer number, with the flags taken from the byte's top bits.
GA3 = $9F2C

;; Gets the inactive buffer of the current channel, the byte with bit 7 set.
;; Out: A = the byte, zero = set if it has none ($FF), X = LINDX
GETINA = $9F33

;; Compares with $FF, the byte for none.
GI10 = $9F3B

;; Puts buffer A, with bit 7 set, into the slot the active buffer is not in.
;; In: A = the buffer's number
PUTINA = $9F3E

;; The first slot is the active one: puts the buffer into the second.
PI1 = $9F49

;; Moves the channel to its next record. The record number goes up, and if the record starts in the next block the
;; buffers move on (NRBUF). The record's first byte goes into DATA, NR is put past the record, and its last byte is
;; found (SETLST). At the file's end it sets the last-record flag and gives a carriage return. On entry at the label:
;; NXOUT = with A the next record's place and carry set if it is in the next block (POSITN enters here).
;; In: LINDX = the channel
;; Out: DATA = the record's first byte, or CR at the file's end
NXTREC = $9F4C

;; NR of 0 means there is no next record. Otherwise, if the pointer is at or past NR, the next record starts in the
;; next block, and NRBUF gets that block first.
NXTR15 = $9F62

;; Puts the pointer at the record's start, its first byte into DATA, and reckons the place after it (ADDNR).
NXTR20 = $9F76

;; With A the next record's place and carry set if it is in the next block: in the last block (track link 0) that
;; place is the file's end; otherwise it is stored in NR.
NXOUT = $9F8A

;; Sets the last-record flag, then falls into NXTR40.
NXTR45 = $9F99

;; Sets the channel's last character to its pointer and DATA to a carriage return.
NXTR40 = $9F9E

;; The last record ends at the last block's end: its end is found and the next record's place is 0.
NXTR50 = $9FAB

;; Not the end: A comes back, then NXTR35.
NXTR30 = $9FB6

;; Puts A into NR and goes on to SETLST. Called with a subroutine call inside the routine, and fallen into.
NXTR35 = $9FB7

;; Goes on to the next block of a relative file. It writes the active buffer if it is dirty, swaps to the other
;; buffer, which the read-ahead filled, and reads the block there now if the last job on it was a write. Then it
;; starts reading the block after into the buffer it left; that read-ahead happens only on the clean path.
NRBUF = $9FBF

;; The buffer is clean: swaps without writing.
NRBU50 = $9FDD

;; Starts reading the following block into the inactive buffer, unless this is the last.
NRBU70 = $9FEB

;; Done.
NRBU20 = $9FFB

;; Puts DATA into the active buffer at its pointer and marks the buffer dirty. At the record's end (NR) it sets the
;; overflow flag, and at the block's end it goes on to NRBUF.
;; In: DATA = the byte
RELPUT = $9FFC

;; The next place (past the link if the block ended): is it the record's end?
RELP05 = $A016

;; It is: sets the overflow flag.
RELP07 = $A01E

;; Moves the pointer on. If it wraps, bit 4 of RELSW notes that the channel has moved to another block, which BH10
;; reads, and NRBUF gets the block.
RELP10 = $A023

;; Done.
RELP20 = $A032

;; Takes a byte sent to a relative channel. It puts the byte in the record, adding blocks first past the file's end.
;; At EOI it fills the record's rest with zeros, moves to the next record, and reports 51 OVERFLOW IN RECORD if it was
;; too long. A byte past the record's end without EOI is dropped.
;; In: DATA = the byte, EOIFLG = 0 at EOI
;; Errors: 51 OVERFLOW IN RECORD at EOI after a record that was too long, and the errors of ADDREL (52, 50, 67, 72,
;; 71).
WRTREL = $A033

;; Puts DATA (RELPUT). Jumped to after the file was extended.
WR10 = $A03A

;; EOI after an overflow: the overflow error goes into ERWORD.
WR30 = $A044

;; Fills the record's rest (CLREC), moves to the next record (RD40), and reports the error in ERWORD, or OK.
WR40 = $A050

;; No error: OKERR.
WR45 = $A05E

;; The last-record or overflow flag is set: past the last record, extends the file; otherwise drops the byte.
WR50 = $A061

;; Past the last record: ADDREL, keeping DATA, then clears LRF and goes on to WR10.
WR60 = $A06A

;; Puts zeros in the rest of the record, until the overflow flag says it is full.
CLREC = $A07B

CLR10 = $A08C

;; Sets the channel's changed-file flag (DYFILE) and the active buffer's dirty bit.
SDIRTY = $A08D

;; Clears the active buffer's dirty bit.
CDIRTY = $A09C

;; Readies a relative channel's next byte in CHNDAT, with EOI on the record's last. At a record's end it readies the
;; next record's first byte; past the file's end it reports 50 RECORD NOT PRESENT. On entry at the label: RD15 = the
;; byte at the active buffer's pointer, readied (POSITN enters here); RD05 = past the end. Errors: 50 RECORD NOT
;; PRESENT, after a carriage return with EOI is readied.
RDREL = $A0A6

RD15 = $A0C6

;; Loads the byte at the pointer.
RD20 = $A0C9

;; Stores it into CHNDAT and marks the channel ready, or ready with EOI if it is the record's last (LSTCHR).
RD25 = $A0CB

;; The record's last byte: EOI.
RD30 = $A0DB

;; Moves to the next record (NXTREC) and readies its first byte.
RD40 = $A0E1

;; Past the end: a carriage return with EOI is readied, and 50 RECORD NOT PRESENT is reported. It does not return.
RD05 = $A0EC

;; Sets the channel's last character, LSTCHR, to the place of the record's last nonzero byte, looking in the next
;; buffer first if the record runs into it. An all-zero record ends at its first byte.
SETLST = $A0FD

;; Takes the record size into R2: the number of bytes to look at. R1, the record's last place (NR less 1, or $FF if
;; the record ends the block), is set before.
SETL01 = $A10E

;; Nothing in the next buffer: looks back from the block's end.
SETL05 = $A12E

;; Looks in the active buffer.
SETL10 = $A135

;; Stores the place in LSTCHR.
SETL40 = $A13D

;; Looks back from byte R1 of the active buffer, down to byte 2 and for at most R2 bytes, for one that is not zero.
;; In: R1 = the place to start, R2 = how many bytes to look at
;; Out: carry = set if found, with A = its place
FNDLST = $A143

;; Each byte.
FNDL10 = $A148

;; Not found: carry clear.
FNDL30 = $A155

;; Found: carry set, A = its place.
FNDL20 = $A159

;; Finds the file's last side sector from the link table and puts it in the buffer, with SSNUM its number, and SSIND
;; and the pointer at its last entry: the last data block. With a super side sector the last group is found first
;; (RDLG). Errors: 67 ILLEGAL TRACK OR SECTOR (BREAK), when the side sectors' links are not in order.
SSEND = $A15C

;; From the table's sixth entry back.
SSEND1 = $A164

;; Steps back a link.
SE10 = $A171

;; Tests the link; the first one in use names the last side sector, which is read if it is not the one in the buffer.
SE20 = $A175

;; Its own link must be 0 (else BREAK); its byte 1, the last used, less 1, is the last entry.
SE30 = $A189

;; Ends the command with error 67 ILLEGAL TRACK OR SECTOR: the side sectors do not make sense. It does not return.
BREAK = $A19C

RECORD = $A1A1

;; The channel is found (else 70 NO CHANNEL) and its flags are cleared. It must be a relative file, or 64 FILE TYPE
;; MISMATCH.
R20 = $A1B3

;; A relative file: the record number and ready state are set, then the offset.
R30 = $A1C2

;; Sets the offset in the record, RECPTR: the command's offset less 1 (0 if it gave none or 1) when that is inside the
;; record, else 0 after 51 OVERFLOW IN RECORD is noted in ERWORD. Then finds the record and its side sector (FNDREL,
;; SSPOS).
R40 = $A1EB

;; In the file: goes to POSITN.
R50 = $A1FD

;; Ends the command (ENDCMD), which reports the error in ERWORD if there is one.
R60 = $A20A

;; With the side sector placed, puts the record's block in the active buffer (POSBUF), the pointer at RELPTR, NR past
;; the record, and the record's first wanted byte readied (RD15). Also reached after ADDREL has extended the file.
;; In: DIRBUF = the side-sector entry for the record's block, RELPTR = the place of the wanted byte in its block,
;; RECPTR = the offset wanted in the record Errors: 67 ILLEGAL TRACK OR SECTOR (BREAK), if the record size is under
;; RECPTR. The code after the jump to RD15 is dead: it would end the command with 51 OVERFLOW IN RECORD.
POSITN = $A20D

;; The record's end: RELPTR plus the record size less RECPTR, plus 2 if it runs into the next block.
P2 = $A222

;; Goes to NXOUT, then readies the byte at RD15.
P30 = $A22A

;; Makes the active buffer hold the data block the side-sector pointer names, and the other buffer the block after. If
;; the block is already there nothing is read. If the other buffer holds the wanted block, it swaps to it, and the
;; block after that, if there is one, is read into the buffer it left. Otherwise it reads both.
;; In: DIRBUF = the side-sector entry (the block's track and sector)
POSBUF = $A235

;; The block is there.
P20 = $A264

;; ...and reads the block wanted, and the one after into the other buffer (STRDBL).
P80 = $A265

;; Tests whether the active buffer holds the block named at (R3).
;; In: R3 = the address of the track and sector wanted
;; Out: zero = set if it does
BHERE = $A273

;; The track matches: compares the sector. If bit 4 of RELSW is set, the channel has moved on to a new block since the
;; bit was last cleared: the bit is cleared and the answer is no, so the block is read again.
BH10 = $A27F

BH10_RETURN = $A297

;; Makes the active buffer a block of empty records: zeros after the link, with $FF at each record's start, from NR
;; (where the last record ended in the block before). It leaves NR at the last record's place, or 0 if it ends the
;; block.
NULBUF = $A298

;; Each byte from 2 to the block's end.
NB10 = $A29F

;; Each record in the block: $FF at its start.
NB20 = $A2A7

;; Done.
NB30 = $A2BB

;; Reckons the next record's place: NR plus the record size; an NR of 0 gives 2.
;; In: LINDX = the channel
;; Out: A = the place, carry = set if that is in the next block, X = LINDX
;; In the next block the place is moved past the link; exactly the block's end gives 2 with zero set.
ADDNR = $A2BC

;; In the next block: 2 more, for its link.
AN05 = $A2D2

;; Done.
AN10 = $A2D5

;; Extends the file to the record wanted. It counts the blocks and side sectors needed against the free blocks, then
;; adds blocks of empty records, with new side sectors as they fill, writes the BAM, and ends at the record (POSITN).
;; On entry at the label: ADDR1 = with the end found (the C command's relative copy enters here). Errors: 52 FILE TOO
;; LARGE, 50 RECORD NOT PRESENT, 67 ILLEGAL TRACK OR SECTOR (a bad side sector), and 72 DISK FULL and 71 DIR ERROR
;; from allocating a block (NXTTS).
ADDREL = $A2D6

;; With the end found: counts the free blocks (NUMFRE) and what is needed.
ADDR1 = $A2DC

;; The side-sector pointer past the file's last entry. A seventh side sector needs a super side sector, where it is
;; the first of the next group.
AR10 = $A2F7

;; 52 FILE TOO LARGE: more than 6 side sectors without a super side sector, or not enough free blocks. It does not
;; return.
AR20 = $A311

;; The entries needed...
AR25 = $A316

;; ...and the side sectors, into SSCALC's count; R2 is set if it is one block.
AR30 = $A320

;; The count with a super side sector: the side sectors past the end are taken modulo 6, borrowing a group.
ADDBIG = $A344

;; The groups between, and SSSCAL's count of them all. A count of 0 returns.
ADDBI1 = $A351

ADDBI2 = $A367

;; One block: R2 set, so that AR40 goes straight to the last.
AR34 = $A36A

;; Compares with the free blocks (NBTEMP). The low byte compared is T1's, which only the count without a super side
;; sector sets.
AR35 = $A36C

;; Room: NR from the last block's sector link, and a new block linked to it.
AR40 = $A37A

;; Each new block but the last: in the other buffer, linked to one more new block, filled with empty records.
AR45 = $A394

;; The last new block: empty records, link ended (NULLNK).
AR50 = $A3A6

;; Writes the block and puts its track and sector into the side sector, starting a new side sector (NEWSS) if that one
;; is full.
AR55 = $A3B2

;; The entry is put (PUTSS); goes on while blocks remain.
AR60 = $A3D7

;; More blocks if this is not yet the side sector and entry wanted.
AR61 = $A3F3

;; Ends the side sector (link 0, its last byte), writes it and the BAM, and finds the record again.
AR65 = $A402

;; Still not in the file: 50 RECORD NOT PRESENT. It does not return.
AR70 = $A42E

;; Finds the file's last block: SSEND, and the block in the active buffer. Its place is kept in R0 (the side sector),
;; R1 (the entry) and, with a super side sector, R3 and R5 (the group). R2 and RECPTR are cleared.
;; Out: A = 0
ADRELS = $A438

;; Without a super side sector there is no group.
ADREL1 = $A44A

;; Starts a side sector in a new block. It copies the link table into it, adds itself to the table, writes it, makes
;; it the side-sector buffer, links the old one to it, and adds it to every earlier side sector's table.
NEWSS = $A459

;; The old side sector's first 16 bytes are copied, with the number one higher and the new block in the table at the
;; number's place. R3 = that place, R4 = the one before it.
NEWSS1 = $A479

;; Its own track and sector are put in the table and into R1 and R2; the link is 0 and the last byte used 17, the end
;; of the first block's entry. It is written.
NEWSS2 = $A49E

;; Swaps the new side sector in as the channel's side-sector buffer, puts the old one in the active buffer and sets
;; its link to the new block (TRACK, SECTOR). For the first side sector of a new group (R0 = $FF) the old one is
;; written, the new one's track and sector go into the super side sector at the next group's place, and the group is
;; read back in.
NS20 = $A4C0

;; The side sector before is read into the active buffer...
NS40 = $A51C

;; ...the new side sector's track and sector are put in its table and written; goes on while earlier ones remain.
NS50 = $A529

;; With a super side sector: the sixth side sector of a group ends it.
NEWSS3 = $A547

;; A new group: its first side sector has number 0 and a table of its own. R0 = $FF notes it.
NEWSS4 = $A550

;; Never reached: Y is 4 at the test before it.
NEWSS5 = $A56B

;; Tells whether relative files have a super side sector, which lists up to 126 groups of six side sectors. Bit 5 of
;; RELSW comes from the disk's BAM (INITDR).
;; Out: zero = set when they have
HUGEREL = $A56E

;; Reads the channel's super side sector into its side-sector buffer, unless it is there ($FE in SSSGRP).
RDSSS = $A574

;; The read, even if it is there.
RDSSSA = $A57E

;; Writes the channel's side-sector buffer to its super side sector and waits. $FE in SSSGRP then says that the buffer
;; holds it; while the job runs it is $FF, unknown.
WRTSSS = $A581

;; Reads the last group's first side sector: GRPNUM counts down from 90 until the super side sector lists the group.
;; Out: GRPNUM = the last group
RDLG = $A5A9

;; The next group down.
RDLG1 = $A5B4

;; Reads the first side sector of a group into the channel's side-sector buffer, unless SSSGRP says that one of the
;; group's is there.
;; In: A = the group
;; Out: zero = set when the group exists, clear when there is no such group, with A = $FF
RDSS1 = $A5C0

;; The super side sector first.
RDSS1A = $A5C8

;; With the super side sector in the buffer and the group on the stack: DIRBUF at the list of groups, from byte 3.
RDSS1D = $A5CC

;; The group's entry; track 0 is no group.
;; In: A = the group
RDSS1C = $A5D2

;; Reads the side sector, and notes the group in SSSGRP.
RDSS1B = $A5DC

;; The error messages as "nn, text,tt,ss" is built from them: each entry has its BCD number or numbers, then its text,
;; whose first and last bytes have bit 7 set, with tokens (bytes below $20) for words that messages share. The entries
;; for the words themselves come last (tokens 3 to $B: FILE, OPEN, MISMATCH, NOT, FOUND, DISK, ERROR, WRITE, RECORD).
;; ERMOVE searches the table from its start for a number. A message may have several numbers (20 to 24 and 27 are all
;; READ ERROR). 02 and 77 are the partition command's; 79 and 7A are the texts that B-? and B-* show.
ERRTAB = $A602

;; Reports a job's result as a DOS error; VERROR points here. The job's header goes into TRACK and SECTOR for the
;; message. Codes 3, 14 and 15 are 74 DRIVE NOT READY; 2 and 4 to 11 are 20 and 22 to 29.
;; In: A = the job's result code, X = the job
JERROR = $A7AE

JERROR_NOT_READY = $A7CD

;; Code 0, which is $10 with its high nybble dropped: error 24.
ERR1 = $A7D1

;; The code plus $20, less 2: 20 to 29 in BCD.
ERR2 = $A7D3

;; Validating? Then the message is set, the drive initialised and the command ended at CMDER3, skipping CMDER2.
ERR3 = $A7D9

;; Not validating: the number back, and on into CMDER2.
ERR4 = $A7F0

;; Sets the message for error A, with TRACK and SECTOR, and falls into CMDER3; VCMDER2 points here.
;; In: A = the error number, in BCD
JCMDER2 = $A7F1

;; Ends a failed command and goes idle: it never returns. It clears the command buffer and WBAM, starts the error LED
;; flashing, frees the internal channels, and resets the stack pointer to TOS. For a data channel it then frees the
;; channel, unless it is a relative or direct one, of the listener or talker the bus had.
CMDER3 = $A7F4

;; Talking: the read channel (FNDRCH).
TLKERR = $A828

;; Listening: the write channel (FNDWCH).
LSNERR = $A82E

;; Frees the channel in LINDX unless its file is a relative or direct one, whose type TYPFIL gives as RELTYP or above.
TLERR = $A831

;; On to the idle loop, which never returns.
ERR10 = $A83B

;; Makes a number below 100 BCD by counting up in decimal mode, with interrupts off, then puts its digits like BCDDEC.
;; In: A = a number from 0 to 99, Y = the offset into the message being built, at (CB+2)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2
HEXDEC = $A83E

;; One count up, for each unit of the number.
HEX0 = $A844

;; The count is done: binary mode again, and the caller's flags. Falls into BCDDEC.
HEX5 = $A84F

;; Puts a BCD number's two digits, as characters, at the message's end.
;; In: A = the BCD number, Y = the offset into the message being built, at (CB+2)
;; Out: A = the low digit's character, X = the BCD, Y = advanced by 2
BCDDEC = $A851

;; Puts a digit's character at the message's end. X is preserved.
;; In: A = the digit, in the low nybble, Y = the offset into the message being built, at (CB+2)
;; Out: A = the character, Y = advanced by 1
BCD2 = $A85A

;; Stops the error LED's flashing and sets the message 00, OK,00,00, as ERRMSG does.
OKERR = $A862

;; Sets the message for an error with no block: its track and sector are 0.
;; In: A = the error's number, in BCD
ERRTS0 = $A867

;; Builds the error message "nn,TEXT,tt,ss" in ERRBUF, with the current track and sector, and makes the error channel
;; ready to talk it. The message's first byte goes to the channel's byte, the low byte of its last byte's address to
;; the channel's last byte, and the channel's status is set to RDYTLK. The channel's read position, (CB+2), is left at
;; the message's second byte.
;; In: A = the error's number, in BCD
;; Out: CHNDAT+ERRCHN = the message's first byte, LSTCHR+ERRCHN = the low byte of the address of its last,
;; CHNRDY+ERRCHN = RDYTLK
ERRMSG = $A86D

;; Finds an error's entry in ERRTAB and copies its text to the message being built, with its tokens expanded: it calls
;; itself for each. It copies nothing when no entry has the number. R0 is preserved.
;; In: A = a BCD error number or a word token, Y = the offset into the message, at (CB+2)
;; Out: X = 0, Y = advanced past the text
ERMOVE = $A8AD

;; Does the byte at the pointer match the number?
E10 = $A8BF

;; No: past the entry's text, to its last byte.
E20 = $A8C9

;; Is the pointer past ETEND, the address after the table? Only then is the search over.
E30 = $A8CE

;; The next byte, with the number back.
E40 = $A8DC

;; Not in the table.
E45 = $A8E0

;; The entry: past its other numbers, to its text's first byte, which has bit 7 set.
E50 = $A8E4

;; Each byte of the text, to the last, which has bit 7 set.
E55 = $A8E9

;; R0 back.
E90 = $A8F4

;; Puts a byte of a message's text at the message's end: a character as it is, a token as a space and then its word.
;; In: A = the byte without bit 7, Y = the offset into the message, at (CB+2)
;; Out: Y = advanced
E60 = $A8FB

;; A character: put as it is.
E70 = $A90A

;; Moves the table pointer on one byte, then reads it as EA10 does.
;; In: X = 0, R0 = the pointer
;; Out: A = the byte without bit 7, carry = bit 7, which a text's first and last byte have set
EADV1 = $A90E

;; Reads the table's byte at the pointer without moving it.
;; In: X = 0, R0 = the pointer
;; Out: A = the byte without bit 7, carry = bit 7
EA10 = $A914

;; Reads the byte at the table pointer as EA10 does, then moves the pointer on one byte.
;; In: X = 0, R0 = the pointer
;; Out: A = the byte without bit 7, carry = bit 7
EADV2 = $A91C

EA20 = $A925

;; The command that loads the auto-boot file, whose name is COPYRIGHT CBM 86.
CBMFIL = $A926

;; Loads and runs the disk's auto-boot file, as the & command does. BOOTVECTOR first makes any error end at
;; CBMBOOTRTN, so a disk without the file starts as usual. JCBMBOOT is its entry for programs in the drive.
CBMBOOT = $A938

CBMBOOT_COPY_NAME = $A941

;; The boot failed, or a booted program is done: the stack and the error vectors go back to normal, and the drive goes
;; idle with message 73. JCBMBOOTRTN is its entry for programs in the drive.
CBMBOOTRTN = $A94C

;; Loads a utility from the disk and runs it, as the & command: it never returns. The command's first name is looked
;; up, and opened as a user file (type 3). Then each record, a load address, a count, that many bytes and a checksum
;; byte, is stored, and the first record's address is jumped to, with the file count in F2CNT, 1, for the
;; utility. Errors: 39 = the disk is not the DOS's or the name is not found, 50 = a record's checksum is
;; wrong, 51 = the file ends within a record.
UTLODR = $A956

UTLODR_NOT_FOUND = $A97C

;; F2CNT back; the file's first block, from its entry, and opened as a user file.
UTLD00 = $A981

;; The checksum, in R1, cleared; the record's address into R2 and R3, kept on the stack for the first record (R0 flags
;; it).
UTLD10 = $A994

;; The byte count into R4.
UTLD20 = $A9B6

;; Each byte to the address, and into the checksum.
UTLD30 = $A9BE

;; R4 down; after the last byte, the checksum byte is compared with the sum, and a mismatch is 50.
UTLD35 = $A9D3

;; Not the file's end: the next record; at the end, a jump to the first record's address.
UTLD50 = $A9E8

;; Gets the next byte of the file (GIBYTE). A record's bytes never include the file's last byte, which is read as its
;; checksum with GIBYTE alone: reaching it here (EOIFLG 0) is error 51, with the block's track and sector.
;; Out: A = the byte
;; Errors: 51 = the record overran the file.
GTABYT = $A9F5

;; The byte.
GTABYE = $AA04

;; Adds a byte to the checksum, with the carry added back in.
;; In: A = the byte
;; Out: A = R1 = the new sum
ADDSUM = $AA07

;; Saves the error vectors, and points VCMDER2 and VERROR at CBMBOOTRTN.
BOOTVECTOR = $AA0F

;; U0>S: sets the DOS's sector interleave for files, SECINC, from the command's fifth byte (CMDBUF+4).
CMDSEC = $AA27

;; U0>R: sets REVCNT, how often a failed job is tried again, from the command's fifth byte (CMDBUF+4).
CMDRET = $AA2D

;; U0>I: sets how long the bus must be quiet before a changed track cache is written to the disk, SIEEESET.
IEEES = $AA33

SIGN = $AA39

;; The U0> utility commands, by the fourth character: I (IEEES), B (BUSS), S (CMDSEC), R (CMDRET), T (SIGN), M (MEMB)
;; and V (VERIF). Otherwise it is a new device number, 4 to 30, which sets TLKADR to $40 plus it and LSNADR to $20
;; plus it. A command shorter than four characters, or a number out of range, gives 31 SYNTAX ERROR.
CHGUTL = $AA3C

;; Gives 31 SYNTAX ERROR (BADCMD through CMDERR) for a bad U0> utility command.
UTLBAD = $AA83

;; U0>B0 and U0>B1: the slow serial bus only, or the fast one too, in bit 3 of FSFLAG.
BUSS = $AA88

;; U0>V0 and U0>V1: bit 7 of IOBYTE, whether what is written is read back.
VERIF = $AA9A

;; U0>MR and U0>MW: reads or writes the drive's memory in whole pages over the fast bus, from page CMDBUF+5, CMDBUF+6
;; pages. Writing, the clock line changes for each byte wanted, and ATN is served while it waits.
MEMB = $AAA8

MEMB_SEND = $AAC6

MEMB_ASK_BYTE = $AAD7

MEMB_WAIT_BYTE = $AAE4

MEMB_DONE = $AAFD

MEMB_BAD = $AB00

MEMB_ATN = $AB03

;; Turns the command's fifth character, '0' or '1', into bit 7. Anything else is 31 SYNTAX ERROR.
;; Out: A = 0 or $80
BITIT = $AB09

BITIT_TO_BIT7 = $AB17

;; U0>T, and JSIGNATURE: the ROM's self-test. Every byte from $8002 to $FFFF goes through a 16-bit CRC (the
;; polynomial's bits are 12, 5 and 0, the start value $FFFF), which must match SIGNATURE_LO and SIGNATURE_HI. The zero
;; page it uses is kept on the stack. On a mismatch the LEDs blink four times, over and over (PERR), and it never
;; returns. 318045-01 passes; 318045-02 changed eight bytes but not the signature, so the test fails there.
SIGNATURE = $AB1D

SIGNATURE_NEXT_WORD = $AB4A

SIGNATURE_NEXT_BIT = $AB57

SIGNATURE_TEST_CRC = $AB70

SIGNATURE_SHIFT_CRC = $AB80

SIGNATURE_WRONG = $ABC8

;; Serves ATN: the computer is sending commands. VATNSRV points here. It abandons what the drive was doing, starts the
;; stack again at TOS, answers by pulling DATA, and takes the command bytes with ACPTR: UNLSN and UNTLK, the drive's
;; own talk and listen addresses, and a secondary address, which for a CLOSE ($Ex) closes the channel at once. When
;; ATN ends it goes to LISTEN, to TALK, or with nothing addressed to ILERR. It never returns. FSFLAG keeps the state:
;; bit 1 while ATN is served, bit 7 for talk, bit 6 for listen, bit 5 when the computer uses the fast bus.
ATNSRV = $ABCF

ATNSRV_WAIT_CLOCK = $ABF8

;; Each command byte: UNLSN ends listening.
A3 = $AC01

;; UNTLK ends talking.
A4 = $AC11

A6 = $AC1B

;; This drive's talk address.
A5 = $AC1E

;; This drive's listen address.
A7 = $AC2C

;; A secondary address; the low four bits go into SA, and a CLOSE is done now.
A10 = $AC3A

A8 = $AC55

;; ATN has ended: sets ATNA again, so that the gate answers the next ATN, and goes on as listener, talker, or to
;; ILERR. A listener whose computer uses the fast bus first sends a byte on it, to say that the drive can too (DRQ).
A2 = $AC5A

A14 = $AC75

;; The talker: the drive takes over the clock line and sends.
A12 = $AC7B

;; Neither.
A13 = $AC8E

;; A byte under ATN that is none of the drive's addresses nor a secondary address: releases every bus line and waits
;; for ATN to end.
A11 = $AC91

;; Waits for ATN to be released, then goes to A2.
A9 = $AC96

;; Tells the computer that this is a fast drive, by sending a 0 on the fast bus once the clock line is released.
DRQ = $AC9D

;; Waits until the serial port has sent the byte, then goes on into SPINP. The NOPs are the listing's.
FS_WAIT = $ACAF

FS_WAIT_SENT = $ACB1

;; Turns the fast serial bus around to input: the 8520's serial port to input (CRA bit 6 clear) and the bus driver
;; (FSDIR), through SPIN_PATCH. Interrupts are masked inside and the caller's flags are restored.
SPINP = $ACBB

;; Turns the fast serial bus around to output: the bus driver (FSDIR) and the 8520's serial port (CRA bit 6 set),
;; through SPOUT_PATCH. Interrupts are masked inside and the caller's flags are restored.
SPOUT = $ACD4

;; Releases DATA: clears its output bit in PB, so the line floats high.
;; Out: A = the value written to PB
;; Keeps: X, Y
DATHI = $ACE8

;; Pulls DATA low: sets its output bit in PB.
;; Out: A = the value written to PB
;; Keeps: X, Y
DATLOW = $ACF1

;; Pulls CLK low: sets its output bit in PB.
;; Out: A = the value written to PB
;; Keeps: X, Y
CLKLO = $ACFA

;; Releases CLK: clears its output bit in PB, so the line floats high.
;; Out: A = the value written to PB
;; Keeps: X, Y
CLKHI = $AD03

;; Reads the bus lines steadily: reads PB until two reads in a row agree. A line's input bit is set while it is
;; pulled: DATIN, CLKIN, and ATN in bit 7.
;; Out: A = the PB value
;; Keeps: X, Y
DEBNC = $AD0C

;; Checks ATN for every wait in the bus code and acts on a change at once. While ATN is being served (bit 1 of FSFLAG)
;; it returns as long as ATN is pulled and goes to A2 when it is released; otherwise it returns as long as ATN is
;; released and, once it is pulled, goes to the ATN server, which drops the caller.
;; Keeps: X, Y
TSTATN = $AD15

TSTATN_RETURN = $AD20

TSTATN_NOT_SERVING = $AD21

TSTATN_ENDED = $AD2C

;; Waits about 40 microseconds: enters DELAY16's loop with a longer count.
;; Keeps: X, Y
DELAY40 = $AD2F

;; Waits about 16 microseconds.
;; Keeps: X, Y
DELAY16 = $AD34

DELAY16_COUNT = $AD37

;; The NMI vector's target, which the UI command reaches through the user table. UI alone goes to JNMI, a restart
;; without the tests. UI+ and UI- are meant to set the slow bus's timing in bit 4 of FSFLAG, but the bit that is
;; looked at is 0 in both, so either clears it, which is the 64's timing.
NNMI = $AD3C

NNMI_SET_TIMING = $AD48

NNMI_RESTART = $AD59

;; The drive as talker, once it is addressed to talk: sends the bytes of the channel that SA names, taking each next
;; one from the file with GET, the last one with EOI, until ATN comes. It returns when the secondary address has no
;; channel ready to talk or the channel has no more to send. When the computer uses the fast bus (bit 5 of FSFLAG) the
;; 8520's serial port sends the byte; otherwise it goes out bit by bit. Interrupts are off except across GET, which
;; can wait for a disk job.
;; In: SA = the secondary address, as FNDRCH takes it
TALK = $AD5C

TALK_NEXT_BYTE = $AD62

TALK_RETURN = $AD69

TALK_READY = $AD6A

TALK_WAIT_LISTENER = $AD79

TALK_EOI_ACK = $AD8C

TALK_EOI_ACK_END = $AD96

TALK_START_BYTE = $ADA0

TALK_FAST_SENT = $ADD0

TALK_SLOW = $ADE7

TALK_NEXT_BIT = $ADEB

TALK_BIT_ONE = $AE02

TALK_BIT_SETUP = $AE05

TALK_BIT_VALID = $AE11

TALK_BIT_END = $AE20

TALK_WAIT_TAKEN = $AE2A

TALK_NO_LISTENER = $AE3F

;; Receives a byte from the talker, over the slow bus or the fast one, whichever brings it. On the slow bus, for each
;; of eight bits it waits for CLK released, which says that DATA holds the bit, and shifts it in, low bit first; if
;; the serial port gets a whole byte meanwhile, that is the byte. A talker that holds CLK back before the first bit
;; marks the byte as the last (EOI): the drive acknowledges by pulsing DATA and clears EOIFLG.
;; Out: A = the byte, EOIFLG = 0 when the byte came with EOI
;; Keeps: Y
ACPTR = $AE42

ACPTR_WAIT_READY = $AE49

ACPTR_WAIT_LISTENERS = $AE58

ACPTR_WAIT_CLOCK = $AE5F

ACPTR_EOI = $AE6E

ACPTR_EOI_PULSE = $AE73

ACPTR_EOI_WAIT = $AE79

ACPTR_WAIT_BIT = $AE87

ACPTR_SLOW_BIT = $AE9C

ACPTR_BIT_END = $AEA4

ACPTR_DONE = $AEB2

;; The drive as listener, once it is addressed to listen: receives each byte the computer sends with ACPTR and hands
;; it to PUT for the channel that SA names. If there is no write channel ready and the secondary address is not an
;; OPEN ($Fx), whose bytes are a file name, it is a bus error. It never returns: it loops for each byte and leaves
;; through ILERR or, when ATN comes, ATNSRV.
;; In: SA = the secondary address, ORGSA = the whole byte
LISTEN = $AEB8

LISTEN_TEST_OPEN = $AEC4

LISTEN_TAKE_BYTE = $AECF

;; The computer did not take a bit: the fast-bus flag is cleared too.
FRMERR = $AED9

;; How the drive gives up on the bus: releases DATA and CLK and goes to the idle loop. The computer sees the lines
;; released and takes it as a device error.
ILERR = $AEDF

;; Turns the fast serial port to input with SPINP and goes to the idle loop.
XIDLE = $AEE4

;; Sets the fast bus's direction, for programs in the drive (JSPINOUT).
;; In: carry = set for output, clear for input
SPINOUT = $AEEA

SPINOUT_OUTPUT = $AEEF

;; The self-test's failure blinker: blinks both LEDs for ever, and never returns. The number of blinks says what
;; failed: one for zero page, two for the ROM checksum, three for the RAM, four for the ROM's signature. This entry is
;; zero page's; the others come in at PERR with the failed test's number in TEMP. The count is kept in the stack
;; pointer, since the RAM may be bad.
PEZRO = $AEF2

;; The other tests' entry: the count is the test's number in TEMP, and goes into the stack pointer.
PERR = $AEF5

;; Starts the blinks again, with the whole count taken back from the stack pointer into X.
PE20 = $AEF8

;; One blink: lights both LEDs.
PE30 = $AEF9

;; The delay with the LED on: each outer pass starts the inner count from Y at first and from 0 after.
PD10 = $AF02

;; The inner count up to 256.
PD20 = $AF03

;; The same delay with the LEDs off. It also counts the blinks down in X: another blink while X stays 0 or more, then
;; six more waits (X down to $F9) before it starts over.
PE40 = $AF12

;; The outer pass of the off delay.
PD11 = $AF13

;; The inner count of the off delay.
PD21 = $AF14

;; The reset vector's target, which the UJ command also reaches: sets the 8520's ports, timer A for the fast bus's
;; clock and its interrupts up, tests the memory, sets the drive's tables up and falls into the idle loop. It never
;; returns. The tests are zero page (each byte takes its own address, counts up 256 times back to it, and clears), the
;; 32K ROM (a checksum) and the RAM from $0100 to $1FFF (an address-sensitive pattern, then its inverse). A failure
;; blinks the LEDs (PEZRO).
DSKINT = $AF24

;; Fills zero page, each byte with its own address.
PU10 = $AF52

;; Each byte: does it still hold its address? If not, zero page failed and the LED blinks once.
PU20 = $AF58

;; Increments the byte 256 times, which must bring it back to the address, then zeroes it, which must read back 0.
PU30 = $AF5D

;; Tests the ROM: counts TEMP up for the failure blinks, then sums the ROM's bytes from $8002 to $FFFF, each carry
;; added into the next byte. The sum and its last carry must come to 1, which CCHKSM sees to.
RM10 = $AF6F

;; Each page, upwards.
RT10 = $AF7D

;; Each byte of the page (from 2 on the first page only). 318045-02 goes on whatever the result: its branch has a
;; displacement of 0. Its eight changed bytes were chosen to keep the sum right all the same.
RT20 = $AF7F

;; The RAM test's first page, 1.
CR20 = $AF8D

;; Sets the page and counts TEMP up once more for the RAM's failure blinks.
CR30 = $AF8F

;; The RAM test: pages $01 to $1F, with their count in X.
RAMTST = $AF93

;; Fills the pages, each byte with its low address plus its page: a pattern in which no two bytes of a page share a
;; value.
RA10 = $AF95

;; Checks each page, downwards...
RA30 = $AFA5

;; Each byte from the top: it must hold the pattern; then it gets the pattern's inverse, which must read back; then it
;; is left 0. Any difference blinks three times. After the tests bit 7 of DEJAVU asks for a boot from the disk.
RA40 = $AFA7

;; A ROM or RAM failure: on to PERR with the test's number in TEMP.
PERR2 = $AFC7

;; The tests passed, and VNMI points here, so a restart by UI comes with no self-test. The vectors and tables are set
;; up, and with bit 7 of DEJAVU set the disk's auto-boot file is run.
DIAGOK = $AFCA

;; Goes idle, with message 73, the DOS's version.
DIAGRTN = $AFDE

;; Sets the drive's tables up: the device number, 8 to 11, from its two switches into TLKADR and LSNADR; then DSKIN0
;; on.
;; Out: A = the result of the controller's restore job, when its reset worked
RESTORE = $AFE9

;; Each buffer's page into BUFIND: 9 buffers from $0300 up, the last two for the BAM.
DSKIN0 = $AFFD

;; Each buffer's pointer, its page from BUFIND; then the command buffer's and the error message's.
INTT1 = $B00A

;; Marks every secondary address as having no channel, $FF in LINTAB.
DSKIN1 = $B02E

;; Frees each channel's buffers. Then the command and error channels take theirs; secondary address 15 is the command
;; channel (for writing, bit 7), the internal address 16 the error channel; the command channel is ready to listen and
;; the error channel to talk. BUFUSE leaves the first seven buffers free. The other defaults follow, and the
;; controller is reset and, if that worked, the head restored. A reset that fails sets the message 76 CONTROLLER
;; ERROR; the result of the restore isn't looked at.
DSKIN2 = $B035

DSKIN2_CONTROLLER_ERROR = $B0AE

;; Sets the disk's own limits, which leaving a partition does too: tracks 1 to 80 as the DOS counts them (0 to 79 for
;; the controller), the directory on track SYSTRACK, from sector SYSDIRSEC.
SETDEF = $B0B3

;; Sets the disk's format: 40 of the DOS's sectors a track, which are 10 of 512 bytes on each side, numbered from 1,
;; and the fill byte and gap for formatting.
PSETDEF = $B0CF

;; The idle loop, which the DOS runs when the bus has nothing for it. Entering it releases the bus lines and runs a
;; command that is waiting in the command channel (CMDWAT). Each pass serves ATN when the interrupt has left it
;; pending (bit 0 of FSFLAG), lights the activity LED while a file is open, a job waits or the track cache is changed,
;; closes the channels when the disk was changed, sets the error LED's bit while there is an error, and writes the
;; track cache out once SIEEETIM has run down. It never returns.
IDLE = $B0F0

IDLE_PASS = $B105

IDLE_TEST_ACTIVITY = $B10F

IDLE_TEST_CHANNEL = $B117

IDLE_NEXT_CHANNEL = $B125

IDLE_ACTIVE = $B131

IDLE_TEST_DISK_CHANGE = $B137

IDLE_TEST_ERROR = $B13E

IDLE_NO_ERROR = $B14B

IDLE_TEST_CACHE = $B151

IDLE_AGAIN = $B158

;; Writes the track cache to the disk if it is changed, keeping JOBNUM, TRACK and SECTOR.
IEEEDUMPTRK = $B15B

IEEEDUMPTRK_RETURN = $B17B

;; Lists the directory as a BASIC program for LOAD "$", through a read channel with one buffer. The program's first
;; two bytes are its load address, $0401. Then each line is a link word (1 and 1, a placeholder, since BASIC links the
;; lines again after the load), the line number, the line's 27 bytes of text from NAMBUF (25 in the first and the
;; BLOCKS FREE line) and a 0, 32 bytes with the line number's two bytes, so a buffer holds eight lines. The first line
;; is the disk's header, which the caller has built; the others come from GETNAM, until the BLOCKS FREE line, then the
;; three zero bytes that end the program.
;; In: NBTEMP = the header line's number, NAMBUF = its text, with the first matching entry already found
;; Out: A = DATA, the channel's first buffer full, or holding all of the listing, with its pointer at 0 and the
;; channel ready to talk
STDIR = $B17C

;; Puts the lines of the next entries into the active buffer, until it is full or the entries end. PUTBYT gives zero
;; when it fills the buffer, so a line's last byte, the 0, ends the loop at the end of the eighth line.
DIR1 = $B1C8

;; Makes the filled buffer ready to read: its pointer goes back to 0, the listing is marked active (DIRLST) and the
;; channel is ready to talk (RDYTLK), and A is DATA. The buffer is full or has the end of the listing in it.
DIR10 = $B1EB

;; Puts in the last line, "BLOCKS FREE" with the drive's free blocks as its number, then the program's end, three
;; zeros: the line's own and the zero link that no next line follows. The channel's last byte is the one before the
;; buffer's pointer, so reading stops there, with EOI. Ends in DIR10.
DIR3 = $B201

;; Puts the 27 bytes of the listing line's text, from NAMBUF, into the active buffer.
;; Out: Y = 27
MOVBUF = $B237

;; Puts each byte.
MOVB1 = $B239

;; Gives the listing's next byte, from the active buffer, and when that was the buffer's last, makes the buffer ready
;; for the lines after it. At the end of the last buffer the channel's status becomes EOIOUT, so the byte goes out
;; with EOI; before it, DIR1 refills the buffer, whose pointer has wrapped to 0.
;; Out: A = the byte
GETDIR = $B245

;; The byte was the buffer's last: if the listing ends in this buffer (LSTCHR is nonzero) the channel's status says
;; the byte is the last, otherwise the next lines are put in.
GETD3 = $B24B

;; Puts the next lines in the buffer (DIR1) and gives the byte again.
GD1 = $B25C

;; V: rebuilds the BAM from the directory. It marks every block free, then used for the directory's own blocks and for
;; each closed file's, and for a relative file's side sectors too. A partition's blocks are marked by its first block
;; and size. An entry of a file that was never closed is deleted, so its blocks stay free. Then the BAM is written.
;; Errors: 66 ILLEGAL TRACK OR SECTOR for a file's first block, or its first side sector, that is not on the disk.
VERDIR = $B262

;; Marks the directory's own chain, which starts with sector 0 of its track, then writes the BAM and ends the command.
VD10 = $B274

;; Marks a closed file's blocks. A relative file's side sectors come first, found by the entry's own pointer to them
;; (bytes 19 and 20); the file's first block's track and sector are kept on the stack meanwhile.
VD15 = $B286

;; Marks the file's chain of data blocks.
VD17 = $B29E

;; Goes on to the next entry in use, and finishes (VD10) when there are none.
VD20 = $B2A7

;; Marks a closed file, whose type byte has bit 7 set; deletes the entry of any other.
VD25 = $B2AC

;; A partition: every block of it.
VD26 = $B2B8

;; Never closed: the entry is deleted.
VD28 = $B2C1

;; Marks as used in the BAM each block of the chain that starts at TRACK and SECTOR, following the links, which it
;; reads through the internal read channel. The first block is checked to be on the disk. A block's link ends the
;; chain with a track of 0. Ends by jumping to FRECHN, which frees the channel again.
;; In: TRACK = the first block's track, SECTOR = its sector
;; Out: TRACK = 0, SECTOR = the last link's second byte
;; Errors: 66 ILLEGAL TRACK OR SECTOR, when the first block is not on the disk.
VMKBAM = $B2C7

;; Reads the link of the block the channel is at: its first two bytes, the next block's track and sector.
MRK2 = $B2D0

;; Marks the block the link names and follows the link to it.
MRK1 = $B2E6

;; Counts a partition's blocks down in LO and HI, and moves TRACK and SECTOR on to the next block. Errors: 67 =
;; ILLEGAL TRACK OR SECTOR, the partition runs over the directory's track.
;; Out: A = 0 and zero set after the last block, carry = set when TRACK moved on to a new track
CALCPAR = $B2EF

CALCPAR_NEXT_BLOCK = $B2FC

CALCPAR_COUNT = $B316

CALCPAR_SYSTEM_TRACK = $B31E

;; Takes a partition's place and size from its directory entry: TRACK and SECTOR, and LO and HI.
;; In: DIRBUF = the entry
SETPARTS = $B323

;; Marks each block of a partition used, after checking that it is on the disk.
;; In: TRACK, SECTOR = its first block, LO, HI = its size
ALLOCPART = $B33C

;; N: formats a disk and gives it a name, or clears the directory of a disk with the same format. In a partition it
;; does the same for the partition. With an ID after the name the disk is formatted. Without one, only the directory
;; is cleared, on a disk that has this DOS's format (73 otherwise). Either way a new header, an empty directory and a
;; new BAM follow. Errors: 33 = SYNTAX ERROR, no ':' in the name; 73 when no ID is given and the disk's version is not
;; VERNUM; and the errors of formatting.
NEW = $B348

;; An ID: it goes into DSKID, the channels of secondary addresses 1 to 14 are freed, and the disk is formatted.
N10 = $B354

;; No ID: the disk is initialized and its version checked.
N20 = $B380

;; The header block, sector 0 of the directory's track: the link to the directory, the version byte, then from byte
;; DSKNAM the name, the ID and the format, 3D.
N30 = $B390

;; Zeros to the block's end, and it is written.
N32 = $B3E6

;; The directory's first block, all zeros but for the $FF in its link, is written; then the BAM, with the header,
;; itself and the directory's block marked used; and the disk is initialized.
N34 = $B3F8

;; TRACK and SECTOR on the directory's track.
;; In: A = the sector
SETTRK = $B435

;; Clears both BAM buffers.
;; Out: A = 0, Y = 0
CLRBAM = $B43D

CLRBAM_NEXT = $B440

;; Builds a new BAM in BAM1 and BAM2, for tracks 1 to 40 and 41 to 80: the link, the version byte and its complement,
;; the ID, IOBYTE and a 0 for no auto-boot, then from byte BINDX six bytes a track, its count of free sectors and a
;; bit for each of its 40 sectors. Tracks outside the partition get none free. The header, the BAM and the directory's
;; first block are marked used. Ends by jumping to NFCALC.
NEWMAP = $B44A

NEWMAP_SECTOR = $B497

NEWMAP_TRACK = $B499

NEWMAP_OUTSIDE = $B4AA

NEWMAP_INSIDE = $B4AC

NEWMAP_STORE_COUNT = $B4C1

NEWMAP_SHIFT_BITS = $B4C4

NEWMAP_STORE_BITS = $B4D4

NEWMAP_MARK_SYSTEM = $B4EB

;; Writes the BAM if it was changed (WBAM), after checking each track's count against its bits (AVCK).
MAPOUT = $B515

;; The first track of each of the BAM's sectors.
SB10 = $B521

;; Each track, six bytes on.
SB20 = $B523

;; Both sectors are written.
SB30 = $B53E

;; WBAM = 0: the BAM on the disk is up to date.
SB40 = $B541

;; Marks a block free in the BAM: its bit is set, its track's count goes up and, off the directory track, so does the
;; count of free blocks. A block that is free already is left alone. A block on the directory track is a slip, as in
;; the 1541's DOS: it branches to USE10 instead, which takes one from the free blocks, where it should leave the
;; count.
;; In: TRACK = the block's track, SECTOR = its sector
FRETS = $B546

;; Returns.
FRE10 = $B571

;; Marks a block used in the BAM: its bit is cleared, its track's count goes down and, off the directory track, so
;; does the count of free blocks. A block that is used already is left alone.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: zero = set when the block was used already
WUSED = $B572

;; Takes one from the count's low byte: FRETS enters here for the directory track, and does not borrow.
USE10 = $B59D

;; Checks that three or more blocks are free, or sets error 72 DISK FULL.
USE20 = $B5A0

;; Zero clear: the block was free.
USE25 = $B5B1

;; Returns.
USE30 = $B5B3

;; Points BMPNT to the track's entry in the BAM. Errors: 74 DRIVE NOT READY, when there is no usable disk.
;; In: TRACK = the track
;; Out: BMPNT = the entry, Y = 0
SETBAM = $B5B4

;; The same without the test: BAM1 holds tracks 1 to 40, BAM2 the rest, six bytes each from byte BINDX.
BAMTRK = $B5BD

STBM20 = $B5CA

;; Finds SECTOR's bit in the track's entry.
;; In: BMPNT = the entry, SECTOR = the sector
;; Out: zero = set when the sector is used, Y = the byte's place in the entry, X = the bit's number
BAMBIT = $B5D8

;; The eight single-bit masks, 1 to 128, by the bit's number. The BAM's routines test and flip a sector's bit with
;; them.
BMASK = $B5EA

;; Reads the BAM's two sectors into BAM1 and BAM2, unless BAM1 is there already (its first byte is not 0).
RDBAM = $B5F2

;; Writes BAM1 and BAM2 to sectors 1 and 2 of the directory's track.
BAMOUT = $B612

;; JOBNUM as it was, and WBAM = 0.
BAMEND = $B62A

;; Reads the disk's header, sector 0 of the directory's track, into JOBNUM's buffer, and the BAM. A changed BAM is
;; written out first.
RDDIR = $B633

;; Sets a job up for a sector of the directory's track.
;; In: A = the job, X = the sector
SETTS = $B643

;; Reads the BAM if it is not there, and points BMPNT to BAM1.
SETBPT = $B64F

;; Only sets BMPNT.
SETBP2 = $B652

;; Copies the count of free blocks into NBTEMP, for the directory listing and for adding to a relative file (ADDR1).
;; Out: NBTEMP = the count, low byte then high
NUMFRE = $B65B

;; Allocates the free block after the active buffer's block, for a file that grows: the next sector in the same track,
;; the interleave (SECINC) on from the block's, or else the next track outward from the block's that has one. The
;; search is on the block's track first, then tracks outward from it on the side of the directory it is, to STARTRK or
;; the last track, then the other side from the directory's neighbour outward. The block is marked used. Relative
;; files use it. On entry at the label: NXTDS = looks from TRACK and SECTOR as they stand, with TEMP the passes to
;; make (3 for a file). Errors: 72 DISK FULL, when no track has a free block; 71 DIR ERROR, when the BAM counts a free
;; block that the bits do not show.
;; Out: TRACK = the block's track, SECTOR = its sector
NXTTS = $B668

;; A track above the directory's: the next one up, and past the last track the directory's neighbour below, from
;; sector 0, and a pass used.
NXTDS = $B675

;; Ends the command with error 72 DISK FULL.
NXTERR = $B6A0

;; A track below the directory's: the next one down.
NXT2 = $B6A5

;; Past the first track: the directory's neighbour above, from sector 0, and a pass used; with none left, DISK FULL.
NXT3 = $B6AF

;; The track has a free block. The next sector is the interleave on from the block's, past the track's last sector
;; wrapping to the start of the track.
FNDNXT = $B6BF

;; Looks for a free sector from there on.
FNDN0 = $B6D9

;; Marks the sector used (WUSED), which ends the routine.
FNDN1 = $B6DE

;; No free sector from there to the track's end: looks again from sector 0, and none there either, when the count said
;; there was one, is a directory error, 71.
FNDN2 = $B6E1

;; Allocates the first block of a new file: the free block of the track nearest the directory's, from sector 0. The
;; tracks are tried in turn below the directory first and then above it, 39, 41, 38, 42 and on, those that do not
;; exist skipped. The block is marked used. Errors: 67 ILLEGAL TRACK OR SECTOR, when the tracks above the directory's
;; run out; 71 DIR ERROR, when the BAM counts a free block that the bits do not show.
;; Out: TRACK = the block's track, SECTOR = its sector
INTTS = $B6ED

;; The track below the directory's by the distance, if there is one, and when its count is not 0 the search is done.
ITS1 = $B6FA

ITS1_IN_RANGE = $B70B

;; The track above the directory's by the distance, which then grows by one; past the last track, error 67.
ITS2 = $B717

;; With free blocks there, the search is done; without, the next distance, below first.
ITS3 = $B72B

;; Gives R0 back, and takes the track's first free sector, which is marked used.
FNDSEC = $B732

;; Ends the command with error 71 DIR ERROR: the BAM counted a free block that the track's bits do not show.
DERR = $B741

;; Finds the first free sector of the track from a sector on, after checking that the track's count agrees with its
;; bits. Errors: 71 DIR ERROR, when it does not.
;; In: TRACK = the track, SECTOR = the first sector to look at
;; Out: SECTOR = the free sector, zero = clear; or, with none, A = 0 and zero = set
GETSEC = $B746

;; Looks at each sector below NUMSEC, from SECTOR, until a bit says free.
GS10 = $B74C

;; No sector is free: A is 0, which sets zero.
GS20 = $B75B

;; Returns.
GS30 = $B75D

;; Checks that the number of bits set in the track's entry is its count. Errors: 71 DIR ERROR, when the count differs.
;; In: BMPNT = the track's entry
;; Out: Y = 0
AVCK = $B75E

;; Counts the bits of each byte, from the last.
AC10 = $B766

;; Counts a bit of the byte, from bit 7.
AC20 = $B76A

;; On to the next bit, and then the next byte, down to the count.
AC30 = $B76F

;; Ends the command with error 71 DIR ERROR.
AC40 = $B77C

;; /: selects a partition, or makes one. "/" alone goes back to the whole disk. "/0:name" selects the partition of
;; that name: it must start at sector 0 of a track, fill whole tracks, three at least, and stay off track 40; the DOS
;; then works between STARTRK and MAXTRK, with the directory on the partition's first track. The command ends with
;; message 02 and the partition's first and last tracks. With a place, a size and C after the name, a partition is
;; made (CREATPART). Errors: 30 = SYNTAX ERROR, no C; 62 = FILE NOT FOUND, no such partition; 63 = FILE EXISTS; 77 =
;; SELECTED PARTITION ILLEGAL.
PART = $B781

PART_NOT_FOUND = $B7A2

PART_SYNTAX = $B7A5

PART_ILLEGAL = $B7A8

PART_NO_ENTRY = $B7AD

PART_SELECT = $B7BF

PART_CHECK_BLOCK = $B7CA

PART_WHOLE_DISK = $B7F7

PART_SELECTED = $B7FA

;; Checks that every block of a partition to be made is free and off track SYSTRACK, by marking each used and free
;; again; the counts and WBAM are kept. Errors: 67 = ILLEGAL TRACK OR SECTOR.
SCANPART = $B811

SCANPART_BLOCK = $B81F

SCANPART_USED = $B841

;; Tells whether the command goes on after the name in it.
;; Out: carry = set when four or more characters follow, LIMIT = the name's end, 17 at most, as the drive number
;; counts in FNDLMT's 16 characters
TESTLIMIT = $B851

;; Takes the new partition's first track and sector and its size, low byte first, from the four bytes after the name's
;; comma, and checks the first block. A size of 0 is error 77, and so is one whose two bytes add up to 256.
;; Out: TRACK, SECTOR = the first block, LO, HI = the size
SETTSLIM = $B85F

SETTSLIM_NO_SIZE = $B888

;; Makes a partition: its blocks are checked, it gets a directory entry of type PARTYP, and its blocks are marked
;; used. Closing the channel writes the entry, with the size as its block count.
CREATPART = $B88D

CREATPART_MARK = $B8A5

;; The fast load without the fast bus: does nothing.
SLODOWN = $B8D2

;; The fast load burst command: finds the file named after "U0" and the command byte and sends it to the computer over
;; the fast bus. Each block goes as a status byte (the job's status, 0 or 1 when good) and then its 254 data bytes,
;; straight from the track cache; the last block goes as $1F, a byte count and the data. A name of "*" loads the file
;; loaded last again, from PRGTRK and PRGSEC. The file must be a program file unless bit 7 of the command byte
;; (SWITCH) is set. A missing file sends status 2 and gives 62 FILE NOT FOUND, no disk 74 DRIVE NOT READY (SYSERR); a
;; disk error sends 2 and reports it (CTLERR). Bit 7 of TMP+4 marks the first block.
FSTLOAD = $B8D5

FSTLOAD_FIND_FILE = $B907

FSTLOAD_CHECK_FOUND = $B934

FSTLOAD_NOT_FOUND = $B939

FSTLOAD_NO_DRIVE = $B93C

FSTLOAD_START = $B941

FSTLOAD_READ_BLOCK = $B94F

FSTLOAD_SEND_BLOCK = $B95F

FSTLOAD_SEND_DATA = $B979

;; The fast load's last block (its link track is 0): sends $1F, then the count and the data. When the last block is
;; also the first, the count sent leaves out the two load-address bytes, which follow it, and then the data; otherwise
;; the count is the number of data bytes and the data follow. Then ends with ENDCMD. A one-block file holding only its
;; load address would send a count of 0 and then 256 bytes, since the loop counts down before testing (not checked on
;; hardware).
END_OF_FILE = $B990

END_OF_FILE_COUNT = $B9B8

END_OF_FILE_SEND_DATA = $B9C5

;; VERROR points here while the file is looked up: a job failed.
;; In: A = the job's result code
FLDERROR = $B9D3

;; A disk error: 2 goes to the computer, and the code to the error handler.
;; In: X = the job's result code
CTLERR = $B9D7

;; Meant for VCMDER2 while the file is looked up. It sends 2 to the computer, and falls into SYSERR with X = 2, which
;; sends 2 again and always reports 62 FILE NOT FOUND, whatever the error was.
FLDCMDERR = $B9DF

;; Ends a fast load that did not start: 62 FILE NOT FOUND, or 74 DRIVE NOT READY.
;; In: X = 2 when the file is not there
SYSERR = $B9EC

SYSERR_NOT_FOUND = $B9F6

;; Sends 2 to the computer, the status of a load that failed.
;; In: X = a code
;; Out: A = the code
FINLD = $B9FB

;; Turns the fast load command into a plain file name for LOOKUP: drops the "U0?" (or "U0?:") from the front of CMDBUF
;; and shortens CMDSIZ to match. A name that starts with "1:" asks for drive 1, which is refused.
;; Out: carry = set when drive 1 was named
SET_FIL = $BA06

SET_FIL_CHECK_COLON = $BA24

SET_FIL_COPY = $BA2E

SET_FIL_COPY_LOOP = $BA30

SET_FIL_DRIVE1 = $BA3E

;; Sends X to the computer over the fast bus with the burst handshake, like HSKRD: waits until the computer's CLK
;; differs from the state kept in bit 2 of FSFLAG, writes the byte to SDR, flips the bit and waits for the 8520 to
;; finish. If ATN is pulled meanwhile it goes to the ATN server and does not return. It is reached through JHANDSK, a
;; jump in RAM that a program may change.
;; In: X = the byte
HANDSK = $BA40

HANDSK_WAIT_CLOCK = $BA40

HANDSK_WAIT_SENT = $BA5B

HANDSK_ATN = $BA61

;; Saves the error vectors, and points VERROR at FLDERROR and VCMDER2 at FLDCMDERR. The last is a slip: the low byte
;; goes into both bytes, so an error in the lookup jumps to $DFDF, where there is no code.
SETVECTORS = $BA64

;; Saves VERROR and VCMDER2 in SAVECTS.
SAVECTORS = $BA7C

;; Puts them back.
RESVECTORS = $BA95

;; A logical read of a disk that is not the DOS's: status %10001101.
LOGICAL_ERR = $BAAE

;; Burst read of the DOS's own 256-byte sectors, bit 7 of SWITCH set: track CMDBUF+3, from sector CMDBUF+4, CMDBUF+5
;; of them. Each is read, and goes out as a status byte and its data.
LOGICAL_RD = $BAB3

;; The status and the data. Bit 6 of SWITCH ignores errors.
LERROR_SW = $BAD6

LERROR_SW_SEND = $BAE1

LERROR_SW_END = $BAF4

;; The disk was changed: status %1011.
NCHNL = $BAF7

;; Drive 1 asked for: status %01001111, no such drive.
NDKRD = $BAFA

;; Puts status A into DKMODE with UPINST, sends DKMODE to the computer as a burst status byte (STATQY), then FINAL.
;; In: A = the job's result code
FAIL = $BAFC

;; Returns when BURST_STAT is 0 or 1 (no error); otherwise goes to EXBAD.
FINAL = $BB02

;; Reports the status on the error channel: ERROR with its low four bits for job 0. It does not return.
;; In: A = the status
EXBAD = $BB0A

;; Burst read: sectors of the disk's own size, on track CMDBUF+3, from sector CMDBUF+4, CMDBUF+5 of them, on the side
;; in bit 4 of SWITCH. Each goes out as a status byte and its data, by the clock handshake (HSKRD). Bit 7 of SWITCH
;; reads the DOS's own sectors instead, and bit 6 ignores errors. A changed disk is refused.
FSTRD = $BB11

;; Each sector: read into the track cache.
FSTREAD = $BB15

;; The status.
ERROR_SW = $BB3F

;; The data, from the cache: a sector of size 3, 1024 bytes, is four pages; the smaller sizes are as many pages as
;; their number.
BUFFER_SW = $BB42

BUFFER_SW_SEND = $BB57

;; The next sector, or the end.
TRANS_SW = $BB66

TRANS_SW_END = $BB71

;; A logical write to a disk that is not the DOS's: the status is noted, and bit 3 of SWITCH ends the write once the
;; computer's data is in.
LOGICAL_WERR = $BB74

;; Burst write of the DOS's own 256-byte sectors, bit 7 of SWITCH set, as LOGICAL_RD reads them.
LOGICAL_WRT = $BB81

;; Each byte: the clock line changes to ask for it, and the serial port gets it.
LFSTWRITE = $BB85

LFSTWRITE_ASK = $BB8D

LFSTWRITE_WAIT = $BB9A

LFSTWRITE_ATN = $BBAE

;; The write fails, with the status noted before.
LABORT_SW = $BBB4

;; Writes the sector, sends the status, and goes on with the next.
LTRANS_SW1 = $BBBA

LTRANS_SW1_NEXT = $BBE8

LTRANS_SW1_END = $BBF3

;; The disk was changed: status %1011, once the data is in.
WNOCHNL = $BBF6

;; Drive 1 asked for: status %01001111, once the data is in.
NDKWRT = $BBF9

;; Burst write, by the same bytes as FSTRD: the controller finds the sector's place in the track cache first, the
;; computer's data goes straight there, and then the status goes out. An error, or a changed disk, still takes the
;; data.
FSTWRT = $BC01

FSTWRT_FIND_PLACE = $BC0C

;; Bit 3 of SWITCH: the write fails once the data is in.
FSTWRT1 = $BC2F

;; Each byte: the clock line changes to ask for it, and the serial port gets it.
FSTWRITE = $BC35

FSTWRITE_ASK = $BC3F

FSTWRITE_WAIT = $BC4C

FSTWRITE_ATN = $BC65

;; The write fails, with the status noted before.
ABORT_SW = $BC6B

;; The sector is in: the status goes out.
TRANS_SW1 = $BC71

;; The next sector, or the end.
BUFFER_SW1 = $BC8B

BUFFER_SW1_END = $BC96

;; Points BUFPNT to a sector's place in the track cache.
;; In: CMDBUF+4 = the sector's number on the disk
;; Out: Y = 0
CACHEPOINT = $BC99

CACHEPOINT_SHIFT = $BCA5

CACHEPOINT_STORE = $BCAC

;; Burst inquire disk: logs a disk in. The head is restored, the disk initialized if it is the DOS's, and a sector's
;; header read on the side in bit 4 of SWITCH. The status goes to the computer. The header's size byte then gives the
;; sectors per track. QUERDK calls it too.
FSTSEK = $BCB2

FSTSEK_NO_DRIVE = $BCE7

FSTSEK_REPORT = $BCE9

FSTSEK_BAD_SIZE = $BD02

;; The sectors on a track side, by the sector size: none for 128 bytes, 16 for 256, 10 for 512 and 5 for 1024.
NSECKS = $BD06

;; Drive 1 asked for: status %01001111.
NONEDR = $BD0A

;; Burst format: with bit 7 of the command byte set, formats with the parameters in the bytes after it, each of which
;; may be left out from the last: the sector size, the last track, the sectors per track, the first track, the fill
;; byte, the first sector's number and the gap. A disk made so is not one of the DOS's.
FSTFMT = $BD12

;; The command that a format without parameters is run as.
FMTFIL = $BD4A

;; No parameters: FMTFIL is run, which makes one of the DOS's own disks.
USENEW = $BD5E

USENEW_COPY = $BD60

;; Each entry from here on fills in one parameter that was left out, and falls through to the next.
CP00 = $BD7C

;; 512 bytes.
SZ00 = $BD7C

;; Track 79.
LT00 = $BD80

;; As many sectors as NSECKS says.
NS00 = $BD85

;; Track 0.
ST00 = $BD8D

;; $E5.
FL00 = $BD92

;; Sectors numbered from 1.
SS00 = $BD97

;; The gap for the sector size.
GAP00 = $BD9B

;; Formats, and puts PMAXTRK, FILLBYTE and STARTRK back afterwards.
STARTFMT = $BDA2

;; It worked.
C_802 = $BDE4

;; It failed, status 6; the status goes into DKMODE, but not to the computer.
C_801 = $BDE7

;; The gap after a sector, by the sector size.
GP3 = $BDF8

;; Burst interleave, which this drive does not have: status %1110 and 31 SYNTAX ERROR.
CPMINT = $BDFC

;; Burst query disk format: logs the disk in with FSTSEK, which sends the first status byte. Then, on track CMDBUF+3
;; if bit 7 of SWITCH is set, it reads headers until a sector comes round again, which gives the track's sector
;; numbers. A second status byte follows, and when there was no error the number of sectors, the logical track, the
;; lowest and the highest sector and an interleave of 1. With bit 5 of SWITCH set the sector numbers themselves
;; follow, in the order read.
QUERDK = $BE06

QUERDK_FIRST_HEADER = $BE2D

QUERDK_NEXT_HEADER = $BE4A

QUERDK_TOO_MANY = $BE6D

QUERDK_STATUS = $BE6F

QUERDK_SEND = $BE79

QUERDK_SEND_SECTOR = $BEAF

QUERDK_RETURN = $BEBA

;; Burst inquire status: with bit 7 of SWITCH set DKMODE is sent (STATQY); with it clear it is set (WRSTAT).
INQST = $BEBB

;; Sends DKMODE to the computer as a burst status byte, and turns the fast bus back to input.
STATQY = $BEBF

;; DKMODE = CMDBUF+3; with bit 5 of SWITCH set the masks that UPINST uses are set too, from the two bytes after it.
;; With bit 6 set the disk is logged in again.
WRSTAT = $BEC8

WRSTAT_TEST_LOGIN = $BEDD

;; Sets the default track and sector sizes, as if the disk had been changed.
FINTDSK = $BEF1

;; Burst backup: not implemented, 31 SYNTAX ERROR. The status meant for DKMODE, %1110, goes into X, where UPINST takes
;; it from A.
DUPLC1 = $BEF8

;; Burst dump of the track cache: writes the cache to the disk if it was changed. With bit 7 of the command byte set
;; it is written whatever its state, to track CMDBUF+3 on the side in bit 6. The status goes to the computer.
DUMPBUF = $BF02

DUMPBUF_IF_CHANGED = $BF24

DUMPBUF_NO_DRIVE = $BF3C

DUMPBUF_CLEAN = $BF3F

DUMPBUF_STATUS = $BF41

;; The DOS counts tracks from 1, the controller from 0.
LCHKSEE = $BF44

;; After a burst read or write, moves the head to the next track in CMDBUF+6, if the command has seven bytes, so that
;; the next command finds it already there.
CHKSEE = $BF47

CHKSEE_RETURN = $BF59

;; Sends DKMODE, and waits for the computer's clock answer (BURST), after a sector was written.
STATQB = $BF5A

;; Notes a job's result: BURST_STAT = the code, and DKMODE = its bit 7, the sector size in bits 4 and 5, and the code.
;; DKANDMASK and DKORAMASK then change it.
;; In: A = the code
;; Out: A = the code
UPINST = $BF66

;; The sector sizes 0 to 3 as they are in DKMODE.
SHFTSIZ = $BF7F

;; HSKRD's ATN check: goes to TSTATN, which goes on to the ATN server when ATN is pulled and not being served already.
;; It is a jump, not a call: if TSTATN returns, HSKRD's byte is still on the stack, and the return goes to a wrong
;; address.
HSKTST = $BF83

;; Sends A to the computer over the fast bus with the burst handshake: waits (checking ATN) until the computer's CLK
;; differs from the state kept in bit 2 of FSFLAG, then shifts the byte out of the 8520 (HSKSND). The port must
;; already be set to output (SPOUT).
;; In: A = the byte
HSKRD = $BF86

HSKRD_WAIT_CLOCK = $BF87

;; Writes the byte to SDR, flips the bit to the new clock state, and waits for the 8520 to finish shifting.
HSKSND = $BF99

HSKSND_WAIT_SENT = $BFA5

;; Sends DKMODE.
HSKSTAT = $BFAB

;; Runs a job whose track and sector are not to be checked: sets bit 6 of JOBRTN, and falls into STBCTR.
;; In: A = the command, X = the job
;; Out: A = the job's result code
STBCTL = $BFB0

;; Runs a job with interrupts allowed. On an error it is tried again with error recovery (STBRET), and the error comes
;; back instead of being reported.
;; In: A = the command, X = the job
;; Out: A = the job's result code
STBCTR = $BFB7

STBCTR_RETURN = $BFC5

;; Tries a failed job again with error recovery, with bit 7 of JOBRTN set for a return.
;; In: X = the job, CMD = the command
STBRET = $BFCE

;; Writes the changed track cache to the disk, with one try and then as many more as bits 0 to 5 of REVCNT say (256
;; for 0). An error is reported unless XJOBRTN or JOBRTN asks for a return. JDUMPTRK is its entry for programs in the
;; drive.
;; In: X = the job
;; Out: A = the job's result code
DUMPTRK = $BFE3

DUMPTRK_RETRY = $C003

DUMPTRK_RETURN = $C018

;; Marks the cache changed again, since the controller takes the mark off.
RETRYDUMP = $C019

;; One try.
FIRSTDUMP = $C01D

;; BURST's ATN check: calls TSTATN, then waits on.
BURTST = $C026

BURST = $C029

BURST_WAIT = $C029

;; Moves a burst command on to the disk's next sector: one up in CMDBUF+4 and, after MAXSEK, back to the first. Going
;; past the last sector always changes to the other side (it flips bit 4 of SWITCH) and, if that bit was set, for the
;; second side, goes to the next track (CMDBUF+3).
SECTNX = $C040

SECTNX_FROM_0 = $C049

SECTNX_LAST = $C05B

SECTNX_FIRST = $C06A

SECTNX_WRAP = $C06E

SECTNX_STORE = $C076

;; Moves a burst command on to the next logical sector: one up in CMDBUF+4 and, after the last of the NUMSEC of the
;; track, sector 0 of the next track (CMDBUF+3).
LSECTNX = $C07A

LSECTNX_NEXT_TRACK = $C08E

LSECTNX_STORE = $C093

;; Finds the lowest and the highest of the sector numbers that a disk's headers gave (PNUMSEC of them, at CMDBUF+11).
;; Out: MINSEK = the lowest, MAXSEK = the highest
MAXMIN = $C097

MINIM = $C09C

NO_MIN = $C0A4

MAXIM = $C0AF

NO_MAX = $C0B7

;; One pass of the disk controller, which the IRQ handler calls through JLCC on each tick of timer B and on the BRK of
;; a routine that waits for a job. It looks through the job queue from job NUMJOB down. A job whose sector is in the
;; track cache is served at once, and the search starts again; of the others the last found, the one with the lowest
;; number, is started (START_CTL). With none left it goes to END_CTL, for the timing work. The stack pointer kept in
;; SAVSP lets any part of a job end at once.
;; In: JOBS = the job queue, HDRS = the jobs' tracks and sectors
;; Out: JOBS = the result codes of the jobs served
LCC = $C0BE

;; Looks at job Y: a command has bit 7 set. For an idle job it clears bit 7 of CACHEOFF, the mark that the job's track
;; and sector have been translated.
LCC0 = $C0C7

;; Goes on to the next job down.
TOP = $C0D4

;; A job to do: finds the command's routine number and its steps, translates its track and sector to the disk's, and
;; looks in the track cache. The top bits of CTL_CMD_INFO say which of these a command needs; each is shifted out in
;; turn.
;; In: A = the command, Y = the job
PRCMD = $C0DE

PRCMD_NEXT = $C0FF

;; Takes the steps that the command's other bits ask for, in order: starts the motor, waits for its speed, reads a
;; header to find the head's track, writes a changed track cache out, steps to the job's track and selects its side.
;; Then it goes to the command's routine. A step that takes time ends the pass, with the job left in the queue for the
;; next one.
START_CTL = $C104

START_CTL_WAIT = $C10B

START_CTL_HEADER = $C112

START_CTL_FLUSH = $C119

START_CTL_TRACK = $C131

START_CTL_STEP = $C140

START_CTL_SIDE = $C149

START_CTL_RUN = $C152

;; What each command needs, by its routine number: bit 7, its track and sector translated from the DOS's to the
;; disk's; 6, a look in the track cache; 5, the motor; 4, the motor at speed; 3, a header read; 2, a changed track
;; cache written out first; 1, the head moved to the track; 0, the side selected.
CTL_CMD_INFO = $C163

;; More of it: bit 7, no translation at all. With a look in the track cache: bit 6, no copy between cache and buffer;
;; 5, a write.
CTL_CMD_INFO1 = $C184

;; The commands' routines, by number.
CTL_CMD = $C1A5

;; The routine number of each command, by its code. $20 is SYNTAXER, for the codes that mean nothing.
CMDINDEX = $C1E7

;; Command $82: sets the controller up. After a delay of about half a second it empties the track cache, sets the disk
;; layout (PSETDEF, SETDEF), sets timer B for 10 ms, writes the WD177x's commands to memory, and tests its track,
;; sector and data registers with every value but 0. Then it finds out which chip is fitted: it zeroes the 8520's
;; time-of-day clock, which stands still with jumper J1 open, for a WD1772. If it is still 0 a little later, the
;; stepping commands get that chip's bits for a 12 ms step rate. Error $0D: a register didn't hold its value.
RESET_CTL = $C2E7

RESET_CTL_TEST = $C349

RESET_CTL_OK = $C386

RESET_CTL_BAD = $C388

;; Ends a job without error.
OKDONE = $C38B

;; In: A = the result code
DONE = $C38D

;; Command $84: the motor on, with its start. The steps in CTL_CMD_INFO have done it all.
MOTON_CTL = $C390

;; Command $86: the motor off after its delay. Nothing is done here.
MOTOFF_CTL = $C393

;; Command $88: the motor on, without waiting.
MOTONI_CTL = $C396

;; Ends a job without error, leaving the motor's timing as it is.
OKFIN = $C399

;; Stores job NEXTJOB's result code and looks through the queue again.
;; In: A = the result code
FIN = $C39B

;; Command $8A: the motor off at once.
MOTOFFI_CTL = $C3A9

;; Command $8C: the head to a track of the disk. It ends when the head is there.
SEEK_CTL = $C3AF

SEEK_CTL_THERE = $C3B8

;; Command $8E: formats one side of the track where the head is, and verifies it. Error 6: the chip was given a byte
;; too late.
FORMAT_CTL = $C3BB

FORMAT_CTL_LATE = $C3D1

FORMAT_CTL_ERROR = $C3D3

;; Writes a whole track in the MFM format: 32 bytes of gap, then for each sector 12 zeros, the header (three sync
;; marks, $FE, the track, the side, the sector, the size code and the CRC), 22 bytes of gap, 12 zeros, and the data
;; (three sync marks, $FB, the bytes and the CRC), followed by GAP3 bytes of gap. In a track write the WD177x writes a
;; sync mark for $F5 and the two bytes of the CRC for $F7. Each loop waits for the chip to ask for a byte.
;; In: CMDTRK = the track, TCACHESIDE = the side number for the headers, PSECTORSIZ = the size code, PSTARTSEC = the
;; first
;; sector, PNUMSEC = the count, FILLBYTE = the data byte, or $F5 for the bytes at IP+4
;; Out: carry = set when the chip stopped too early
FMTRK = $C3D6

;; The gap after the index hole.
CMD7 = $C3EE

V6 = $C3F4

;; A sector: the zeros before the header.
MAIN7 = $C400

CMD70 = $C402

;; The header's sync marks.
CMD71 = $C416

V1 = $C41C

;; Its address mark.
CMD7N = $C429

;; The track.
CMD7F = $C439

;; The side.
CMD7E = $C449

;; The sector.
CMD7D = $C459

;; The size code.
CMD7C = $C469

V2 = $C46F

;; The header's CRC.
CMD7B = $C479

;; The gap between header and data.
CMD72 = $C48A

;; The zeros before the data.
CMD73 = $C49E

V3 = $C4A4

;; The data's sync marks.
CMD74 = $C4B2

;; Its address mark. The size code is also the count of 256-byte pages, but for code 3, which is four.
CMD7A = $C4C5

;; The data.
CMD750 = $C4DB

V4 = $C4E1

V4_WRITE = $C4F3

;; The data's CRC.
CMD7FF = $C4FF

;; The gap after the sector.
CMD7FE = $C511

;; Fills the rest of the track with gap bytes until the chip stops.
FINMFM = $C52D

VFIN = $C53F

V5 = $C544

;; Command $94: the activity LED on.
LEDACTON_CTL = $C546

;; Command $96: the activity LED off.
LEDACTOFF_CTL = $C54F

;; Command $98: the power LED blinks for an error.
ERRLEDON_CTL = $C558

;; Command $9A: the end of the blinking.
ERRLEDOFF_CTL = $C561

;; Command $9C: selects the side in SIDS.
SIDE_CTL = $C56A

SIDE_CTL_1 = $C578

;; Command $9E: copies pages between the job's buffer and the track cache. The first byte of HDRS is the page in the
;; cache. The second holds the direction in bit 7 (set for buffer to cache), "changed" in bit 6 and the page count in
;; bits 4-0. A copy to the cache also takes the cache's track and side from HDRS2 and SIDS.
BUFMOVE_CTL = $C589

BUFMOVE_CTL_FROM = $C5A6

;; Command $A2: writes a changed track cache out. START_CTL has done it by the time this runs.
TRKWRT_CTL = $C5AC

;; Runs the command's routine with interrupts masked, for START_CTL. Our name: 318045-01 jumps straight there.
RUN_CTL = $C5AF

;; Writes the whole track cache to the disk, and goes on to verify it. It starts with the sector after the one whose
;; header passed last, so that no turn of the disk is lost. The NOPs probably give the chip time to take the sector
;; number.
WRTOLD_CTL = $C600

WRTOLD_CTL_ON_TRACK = $C60C

WRTOLD_CTL_PAGE = $C627

WRTOLD_CTL_SCALE = $C62F

WRTOLD_CTL_POINT = $C635

WRTOLD_CTL_FIRST = $C641

WRTOLD_CTL_START = $C643

WRTOLD_CTL_SECTOR = $C65A

WRTOLD_CTL_BYTE = $C667

WRTOLD_CTL_END = $C6CC

WRTOLD_CTL_VERIFY = $C6D4

;; Command $92: whether a disk is in the drive. An error if no header can be read.
DISKIN_CTL = $C6D7

;; Command $A8: the head to the job's track, as the disk counts it.
PSEEK_CTL = $C6D7

;; Command $A6: writes one sector from the buffer at BUFF0, past the track cache. Track and sector are the disk's.
SPWRT_CTL = $C700

SPWRT_CTL_ON_TRACK = $C70C

SPWRT_CTL_BYTE = $C741

SPWRT_CTL_END = $C75F

;; Command $A4: reads one sector to the buffer at BUFF0, past the track cache. Track and sector are the disk's.
SPREAD_CTL = $C800

SPREAD_CTL_ON_TRACK = $C80C

SPREAD_CTL_BYTE = $C841

SPREAD_CTL_END = $C85F

PREAD_CTL = $C900

PWRT_CTL = $C900

;; Commands $80, $AA and $B2, and $90, $AC and $B4 to write: reads a whole track side into the cache, from the sector
;; after the one whose header passed last. The job stays in the queue: found in the cache now, it is served by
;; BUFFER_OP.
READ_CTL = $C900

WRTSD_CTL = $C900

READ_CTL_ON_TRACK = $C90C

READ_CTL_PAGE = $C928

READ_CTL_SCALE = $C930

READ_CTL_POINT = $C936

READ_CTL_FIRST = $C942

READ_CTL_START = $C944

READ_CTL_SECTOR = $C95B

READ_CTL_BYTE = $C969

READ_CTL_END = $C9CE

READ_CTL_ERROR = $C9DE

;; Verifies a track just written, if bit 7 of IOBYTE asks for that, and marks the cache unchanged. It is also command
;; $A0.
WRTVER_CTL = $C9E1

WRTVER_CTL_CLEAN = $C9EB

WRTVER_CTL_SKIP = $C9F0

;; Reads a track and compares it with the cache or, with FILLBYTE other than $F5, with that byte. Error 7: they
;; differ. An error that the chip reports before a sector's last byte, such as a sector not found, ends the job with
;; its code. One reported after the last byte, such as a CRC error in the data, only ends the check: its code comes
;; back in A, and the callers don't look at it.
FMTVER_CTL = $CA00

FMTVER_CTL_ON_TRACK = $CA0C

FMTVER_CTL_PAGE = $CA28

FMTVER_CTL_SCALE = $CA30

FMTVER_CTL_POINT = $CA36

FMTVER_CTL_FIRST = $CA42

FMTVER_CTL_START = $CA44

FMTVER_CTL_SECTOR = $CA5B

FMTVER_CTL_BYTE = $CA69

FMTVER_CTL_COMPARE = $CA81

FMTVER_CTL_END = $CAD6

FMTVER_CTL_RETURN = $CADB

FMTVER_CTL_DIFFERENT = $CADC

FMTVER_CTL_ERROR = $CAE1

;; Command $B8: waits for the header of the job's sector to pass, 60 headers at most. Error 2: it didn't come.
SEEKPHD_CTL = $CAE4

SEEKPHD_CTL_HEADER = $CAF1

SEEKPHD_CTL_STEP = $CB06

;; Command $B0: reads the next header that passes, whichever it is.
SEEKHD_CTL = $CB09

;; Command $C0: moves the head to track 0, the stop.
RESTORE_CTL = $CB0F

;; Commands $E0 and, without the steps that ready the drive, $D0 (JUMPC_CTL): runs the program in the job's buffer,
;; which gets the job's number in A and X.
EXBUF_CTL = $CB26

JUMPC_CTL = $CB26

;; Command $F0: formats the disk from the job's track to PMAXTRK, both sides, one track in each pass. A write that the
;; chip ended early gives no error of its own: the carry from FMTRK isn't looked at.
FORMATDK_CTL = $CB35

FORMATDK_CTL_SIDE = $CB39

FORMATDK_CTL_ERROR = $CB65

FORMATDK_CTL_NEXT = $CB68

;; Command $B6: whether the disk is write-protected. Error 8: it is.
DETWP_CTL = $CB76

DETWP_CTL_OPEN = $CB80

;; A command code that means nothing: error $0E.
SYNTAXER = $CB85

WRONGFMT = $CB88

;; Error 2: the head isn't on the right track.
WRONGTRK = $CB88

;; Sets IP+5 to a page of the track cache. A page past the cache's end, from a disk of another format, gives up the
;; caller and ends the job with error 2.
;; In: A = the page
;; Out: IP+5 = the page's high byte
CHKCACHE = $CB8D

CHKCACHE_PAST = $CB97

;; Starts timer B, whose ticks run the controller, with the period in CTLTIML and CTLTIMH.
RESETIM = $CB9F

;; Starts the spindle motor.
MOTON = $CBB1

;; Stops the spindle motor.
MOTOFF = $CBBA

;; Clears the activity LED's bit. The DOS doesn't use it, and since the bit is 1 for a lit LED, it turns the LED off.
LEDON = $CBC3

;; Sets the activity LED's bit, which turns the LED on. The DOS doesn't use it.
LEDOFF = $CBCC

;; Waits Y milliseconds, 256 for 0.
;; In: Y = the count
XMS = $CBD5

;; Waits about 1.6 ms.
ONE_6 = $CBDC

;; Waits 1 ms.
ONEMS = $CBDF

ONEMS1 = $CBE4

;; Waits until the WD177x has finished its command.
WDUNBUSY = $CBEC

WDUNBUSY_WAIT = $CBEE

;; Gives the WD177x a command, and waits until it has begun it.
;; In: A = the command
WDBUSY = $CBF4

WDBUSY_WAIT = $CBFA

;; Reads the next sector header that passes. With bit 6 of IOBYTE set, as it is after a reset, CRCHEADER has the last
;; word: a header whose CRC does not come to 0 ends the job with error 9, and one whose CRC does comes back with carry
;; clear, whatever the chip reported. Only a drive that isn't ready then comes back with carry set, and A = 3.
;; Out: carry = set on an error, A = its code, HEADER = the track, the side, the sector, the size code and the CRC
SEEKHDR = $CD00

SEEKHDR_CLEAR = $CD02

SEEKHDR_BYTE = $CD17

SEEKHDR_END = $CD2A

SEEKHDR_GOOD = $CD31

SEEKHDR_NOT_READY = $CD39

SEEKHDR_RETURN = $CD3E

;; Waits for the end of the command, then gets its result.
;; Out: A = the result code
GETWDSTAT = $CD3F

;; Turns the WD177x's status into a job's result code: 5 for a CRC error, 2 for a sector not found, 8 for a
;; write-protected disk, 9 for a byte lost. With a lost byte the flags saved at the start stay on the stack, so that
;; the return goes to a wrong address.
;; Out: A = the result code, CONTROLLER_STAT = the same
;; Keeps: carry
WDSTATUS = $CD42

WDSTATUS_LOST = $CD53

;; The codes by bits 3, 4 and 6 of the status, shifted down three places. Bit 6 along with one of the others would
;; look past the table's end.
WDTRANS = $CD5A

;; Starts the motor, unless it is running. A motor that was about to be stopped stays on.
START_MTR = $CD63

START_MTR_ON = $CD76

START_MTR_RETURN = $CD7A

;; Waits for the motor's speed: ends the pass while ACLTIM still counts. Then it checks the drive. A disk that was
;; changed needs a step before the drive shows it, so the head goes one track in and out again. Result code 3: no
;; disk, or the drive isn't ready.
WAIT_MTR = $CD7B

WAIT_MTR_DISK = $CD83

WAIT_MTR_ERROR = $CDA8

WAIT_MTR_READY = $CDAD

WAIT_MTR_LATER = $CDB7

;; Looks at the drive's ready line, which is 0 when it is ready, 30 times.
;; Out: carry = set if the line was 1 once
TSTFOREADY = $CDBC

TSTFOREADY_READ = $CDBE

TSTFOREADY_NOT = $CDCA

;; Ends job NEXTJOB, and looks through the queue again. An error also marks the track cache as empty, so that anything
;; changed in it is lost.
;; In: A = the result code
ERRR = $CDCC

ERRR_SCAN = $CDDD

;; Leaves the job in the queue, to be looked at again now, and starts the motor's stop delay of about ten seconds.
BACK = $CDE2

;; Drops what the job left on the stack, and looks through the queue from job Y.
;; In: Y = the job to start with
ERRET = $CDFA

;; The end of a pass. On a tick of the timer, not after a BRK, it does the timing work: counts SIEEETIM down, blinks
;; the power LED every tenth tick for an error, sets the activity LED, empties the track cache when the disk is taken
;; out, and counts the motor's start and stop delays. Then, in both cases, it moves the head if START_CTL asked for
;; that (bit 6 of DRVST).
END_CTL = $CE00

END_CTL_BLINK = $CE11

END_CTL_ACTIVITY = $CE27

END_CTL_MOTOR = $CE4A

END_CTL_STOP = $CE5E

END_CTL_RETURN = $CE6D

END_CTL_BREAK = $CE71

END_CTL_STEP = $CE73

END_CTL_SETTLE = $CE96

;; Copies from a buffer to the track cache, and marks the cache changed if bit 6 of TMP+1 is set, or else unchanged.
;; In: TMP+1 = the second byte of the job's HDRS
BUFCACHE = $CEA4

BUFCACHE_CLEAN = $CEAB

;; Copies pages between a buffer and the track cache, the way that bit 7 of TMP+1 says. It copies nothing unless bit 5
;; of CTMP+1 is set, a byte that the DOS never writes: bit 5 of TMP+1 was probably meant.
;; In: TMP+1 = the second byte of the job's HDRS
CACHEBUF = $CEAF

CACHEBUF_COPY = $CEB6

CACHEBUF_FROM = $CED9

;; Translates a job's track and sector from the DOS's to the disk's. The DOS's tracks count from 1 and have both
;; sides: the first half of the sectors is on side 0. The disk's sectors are larger, and CACHEOFF keeps the sector's
;; page in the track cache. Its bit 7 stops a second translation while the job waits. A command without bit 7 of
;; CTL_CMD_INFO gives the disk's numbers and the side in SIDS; its page always goes to job 0's CACHEOFF, as the code
;; has counted X down to 0, so such commands work in job 0 only. JTRANS_TS is the entry.
;; In: NEXTJOB = the job, HDRJOB = twice that, INFO = the steps its command needs
;; Out: HDRS2 = the disk's track and sector, TCACHESIDE = the side (left alone for a job already translated), CACHEOFF
;; = the page
TRANS_TS = $CEDC

TRANS_TS_LOGICAL = $CEED

TRANS_TS_SIDE_1 = $CF04

TRANS_TS_PAGE = $CF0B

TRANS_TS_HALVE = $CF1D

TRANS_TS_SECTOR = $CF24

TRANS_TS_PHYSICAL = $CF2A

TRANS_TS_DOUBLE = $CF40

TRANS_TS_OFFSET = $CF47

TRANS_TS_STORE = $CF4A

TRANS_TS_NONE = $CF4E

;; Looks whether the job's track and side are in the track cache. If they are, it doesn't return, but goes on with
;; BUFFER_OP.
TRK_IN_MEM = $CF51

TRK_IN_MEM_NOT = $CF63

;; Serves a read or a write from the track cache, and ends the job. A write only marks the cache changed: the disk is
;; written later. A write to a protected disk ends with WPSTAT's error.
BUFFER_OP = $CF64

BUFFER_OP_OK = $CF87

BUFFER_OP_WRITE = $CF8A

BUFFER_OP_CHANGED = $CF92

BUFFER_OP_NO_COPY = $CF98

BUFFER_OP_PROTECTED = $CFA3

;; Finds out where the head is: reads a header and takes its track and its sector size. An error ends the job.
SEEK = $CFA6

SEEK_ERROR = $CFB4

;; Points IP+4 at the track cache.
CACHEIP = $CFB7

;; Selects a side.
;; In: A = the side, zero = set for side 0
SID_SELECT = $CFC0

SID_SELECT_SET = $CFC4

;; Stops the WD177x's command.
WDABORT = $CFD1

;; Sets the P bit of the two write commands from a track on, and clears it below. The track is PRECMPTRK, compared
;; after PSTARTSEC has been taken away, though that is a sector number. The bit turns the write precompensation off.
;; In: A = the track
PRECMP = $CFE3

PRECMP_BELOW = $CFFC

PRECMP_RETURN = $D00C

;; Copies X pages from the buffer at IP+2 to the track cache at IP+4. The 256 copies are written out one after
;; another, for speed.
;; In: X = the page count, Y = 0
DMA_TO = $D03E

DMA_TO_RETURN = $D548

;; Copies X pages from the track cache at IP+4 to the buffer at IP+2, in the same way.
;; In: X = the page count, Y = 0
DMA_FROM = $D558

DMA_FROM_RETURN = $DA62

;; Checks the CRC of a header itself, with bit 6 of IOBYTE set: runs the six bytes in HEADER through the CRC, which
;; must come to 0. It starts from $B230, the value after three sync marks and the address mark $FE. Error 9 ends the
;; job.
CRCHEADER = $DA63

CRCHEADER_PAIR = $DA82

CRCHEADER_BIT = $DA91

CRCHEADER_CRC_BIT = $DAAA

CRCHEADER_SHIFT = $DABA

CRCHEADER_BAD = $DAF8

;; The interrupt handler: a byte in from the fast bus sets bit 5 of FSFLAG (if bit 3 allows fast bytes), ATN sets bit
;; 0, a tick of timer B runs a pass of the controller, and so does a BRK.
IRQ = $DAFD

IRQ_ATN = $DB12

IRQ_TIMER = $DB1D

IRQ_BREAK = $DB25

IRQ_RETURN = $DB30

;; The burst commands' handlers, by the command's number (bits 4-0 of its third byte): read, write, seek, format,
;; sector interleave, query disk format, status and the copy of the track cache (DUPLC1), each for drives 0 and 1. The
;; same with bit 4 set, but for the interleave (UNUSED) and the cache's dump (DUMPBUF). Then the U0> utilities and the
;; fast load. There is no drive 1.
CMDTBB = $DB36

;; 6: the bytes of a track's entry in the BAM.
BAMSIZ = $DB76

;; 4: where the disk's name starts in the header sector.
DSKNAM = $DB77

;; The DOS commands' letters. A command's number is its index here. The slash is the partition command.
CMDTBL = $DB78

;; The commands' routines, low bytes, in CMDTBL's order. They point to the jump table, so that a program in the drive
;; can change a vector.
CJUMPL = $DB84

;; The same routines' high bytes. The five bytes after them are the syntax masks of copy, rename, scratch, new and
;; load, the bits that each forbids, which the parser reaches through STRUCT.
CJUMPH = $DB90

STRUCT = $DB94

;; OPEN's modes: R, W, A, M.
MODLST = $DBA1

;; The file types that OPEN takes: D, S, P, U, L and C, the partition.
TPLST = $DBA5

;; The first letters of the types' names in a directory: DEL, SEQ, PRG, USR, REL and CBM.
TYPLST = $DBAB

;; Their second letters.
TP1LST = $DBB1

;; Their third letters.
TP2LST = $DBB7

;; 0: BIT with it clears negative and overflow and sets zero.
ER00 = $DBBD

;; $3F: BIT with it clears negative and overflow.
ER0 = $DBBE

;; $7F: BIT with it sets overflow and clears negative.
ER1 = $DBBF

;; $BF: BIT with it sets negative and clears overflow.
ER2 = $DBC0

;; $FF: BIT with it sets negative and overflow.
ER3 = $DBC1

OFFSET = $DBC2

;; Part of SPIN: sets the 8520's port to input, and flips its direction bit on and off again with the bus driver
;; turned to output, probably to clear a byte half shifted.
;; In: A = the value for CRA
SPIN_PATCH = $DBC7

;; Part of SPOUT: sets the port, and flips its direction bit off and on, probably for the same reason.
;; In: A = the value for CRA
SPOUT_PATCH = $DBE0

;; Part of SCRTCH: writes the BAM out before it goes on.
SCRTCH_PATCH = $DBEE

;; Part of the query command: gives the controller a command and, if that went well, has it read the next header.
;; In: A = the command, X = the job
;; Out: A = the job's result code
QUERY_PATCH = $DBF4

QUERY_PATCH_RETURN = $DC00

;; The jump table. Its first 22 entries go through vectors in RAM, which VECTORS copies from VECTS, so that a program
;; in the drive can take a routine over. The others jump to the ROM.
JIDLE = $FF00

JIRQ = $FF03

JNMI = $FF06

JVERDIR = $FF09

JINTDRV = $FF0C

JPART = $FF0F

JMEM = $FF12

JBLOCK = $FF15

JUSER = $FF18

JRECORD = $FF1B

JUTLODR = $FF1E

JDSKCPY = $FF21

JRENAME = $FF24

JSCRTCH = $FF27

JNEW = $FF2A

;; Ends a command with the message for a failed job, through its vector. It never returns.
;; In: A = the job's result code, X = the job
ERROR = $FF2D

JATNSRV = $FF30

JTALK = $FF33

JLISTEN = $FF36

JLCC = $FF39

JTRANS_TS = $FF3C

;; Ends a command with an error message, through its vector. It never returns.
;; In: A = the error's number, in BCD
CMDER2 = $FF3F

;; The entries that jump straight to the ROM.
JSTROBE_CONTROLLER = $FF54

JCBMBOOT = $FF57

JCBMBOOTRTN = $FF5A

JSIGNATURE = $FF5D

JDEJAVU = $FF60

JSPINOUT = $FF63

NEWVECT = $FF63

JALLOCBUF = $FF66

JINTDSK = $FF69

JDUMPTRK = $FF6C

;; The vectors' first values, in the jump table's order.
VECTS = $FF75

;; Copies the vectors to RAM, and points JHANDSK, a jump in RAM, at HANDSK.
VECTORS = $FFAD

VECTORS_COPY = $FFAF

;; The U commands' routines: U1 and U2, then U3 to U8 in the buffer at $0500. The processor's NMI, reset and IRQ
;; vectors follow, and serve U9, U: and U;.
UBLOCK = $FFEA

