; rom: $F000-$FFFF sha256=e0a47d5b19609511a9385dd6eb72bf6578d4b0a2054870e69a25fb72431d5f2a
; gap: $FFC0-$FFEF
; data: $F355-$F3FF
; data: $F467-$F478
; data: $F4A0-$F4A7
; data: $F4C5-$F4ED
; data: $F7FF-$F7FF
; data: $F96C-$F98D
; data: $FA1C-$FA1C
; data: $FAD6-$FAD6
; data: $FD7F-$FD87
; data: $FEC5-$FFBB
; data: $FFC0-$FFFF
; equate: BNKSW
; equate: CB2CTRL
; equate: CB2INT
; equate: DNIBL
; equate: DPCR
; equate: ENVIRON
; equate: INTERUPT
; equate: NMIVEC
; equate: SYSD1
; equate: SYSD2
; equate: SYSD3
; equate: SYSE0
; equate: SYSE2
; equate: SYSE3
; equate: TIMER1H
; equate: TIMER1L
; equate: TIMLATCH
; equate: ZPREG
; location: ACIACM, ACIACN, ACIAST, ADTO
; location: BEEP, COL40SW, COL80SW, CWRTOFF
; location: CWRTON, DISKOFF, DRV0EN, EXPROM
; location: IODESEL, JOYRDY, KBD, KBDSTRB
; location: KEYBD, KYBD, MOTOROFF, MOTORON
; location: PDLEN, PHASEOFF, Q6H, Q6L
; location: Q7H, Q7L, SLT1, SLT2
; location: SLT3, SLT4, TXTMD
;; The names of the Apple III's boot ROM, $F000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../Apple3Equates.asm"

;; The longest input line, in characters.
;; See: <GETLN>
INBUFLEN = 80

;; The base of the error codes <REGRWTS> returns in <IBSTAT>.
;; See: <IBNODRV>, <IBWPER>, <IBDERR>, <IBRERR>
HRDERRS = 128

;; Error: no drive answered; its motor never seemed to turn.
;; See: <HRDERRS>
IBNODRV = 128

;; Error: the disk is write-protected.
;; See: <HRDERRS>
IBWPER = 129

;; Error: the sector was not found, even after recalibrating.
;; See: <HRDERRS>
IBDERR = 130

;; Error: a read error. The ROM does not return it.
;; See: <HRDERRS>
IBRERR = 131

;; the zero page the diagnostics test, indexed by X
ZRPG = $00

;; the RAM results: eight bytes, one per row of chips, a bit per bad chip
ZRPG1 = $10

;; the RAM test's pointer, low byte
PTRLO = $18

;; the RAM test's pointer, high byte
PTRHI = $19

;; the RAM test's bank pair: 1, then $FF for the system bank
BNK = $1A

;; the text window's first column, in 80-column units
LMARGIN = $58

;; The start of the monitor's screen variables: the text window's bounds, set from <VBOUNDS>.
;; See: <LMARGIN>, <VBOUNDS>
SCRNLOC = $58

;; the text window's right edge, in 80-column units
RMARGIN = $59

;; the text window's first line
WINTOP = $5A

;; the line below the text window
WINBTM = $5B

;; the cursor's column, in 80-column units
CH = $5C

;; the cursor's line
CV = $5D

;; the cursor line's address in the $0400 page: characters, or even columns in 80
BAS4L = $5E

BAS4H = $5F

;; the cursor line's address in the $0800 page: colors, or odd columns in 80
BAS8L = $60

BAS8H = $61

;; a second line address for SCROLL; KEYIN's blink counter
TBAS4L = $62

TBAS4H = $63

TBAS8L = $64

TBAS8H = $65

;; the character that clears the screen: a space, normal or inverse
FORGND = $66

;; the clear screen's color in 40 columns, or a space in 80
BKGND = $67

;; bit 7 set for normal video, bit 6 set for 80 columns
MODES = $68

;; the cursor's character
CURSOR = $69

;; the dump's line mask, or the text mask of the quote commands
MASK = $69

;; the stack pointer when the monitor was entered
STACK = $6A

;; the input line's prompt character
PROMPT = $6B

;; X, kept across COUT
TEMPX = $6C

;; Y, kept across COUT
TEMPY = $6D

;; the character output hook (two bytes)
CSWL = $6E

CSWH = $6F

;; the character input hook (two bytes)
KSWL = $70

KSWH = $71

;; the G command's address (two bytes)
PCL = $72

PCH = $73

;; the commands' first address (two bytes)
A1L = $74

A1H = $75

;; the commands' second address, and the number being read (two bytes)
A2L = $76

A2H = $77

;; where : stores (two bytes)
A3L = $78

A3H = $79

;; the commands' destination, block number or search byte (two bytes)
A4L = $7A

A4H = $7B

;; the command line's mode: 0, or the separator that set it
STATE = $7C

;; the command line's position
YSAV = $7D

;; the input line's address (two bytes), $03A0
INBUF = $7E

;; the input line's length while it is read; a work byte
TEMP = $80

;; the controller's slot number times 16; $60 for the built-in controller
IBSLOT = $81

;; the drive: 0 for the built-in drive, 1 for an external one
IBDRVN = $82

;; the track to seek
IBTRK = $83

;; the sector to read or write
IBSECT = $84

;; each drive's last half-track, indexed by DRVINDX: $85-$8C
DRVOTRK = $85

;; the buffer's address (two bytes)
IBBUFP = $85

;; the command: 0 to seek only, 1 to read, 2 to write
IBCMD = $87

;; the result: 0, or an error code at least HRDERRS
IBSTAT = $88

;; the address field's running checksum while it is read
CSUM = $89

;; the volume number the sector's address field held
IBSMOD = $89

;; the drive of the previous call, to tell whether the motor is already on
IOBPDN = $8A

;; bit 7 clear when the caller had interrupts enabled
IMASK = $8B

;; the head's position, in half-tracks while seeking
CURTRK = $8C

;; interrupts a transfer may still stop for, less one; the listing's bare $08F
SRVCNT = $8F

;; set to $50 before booting, to make the disk routines recalibrate
PREVTRK = $91

;; address fields left to read before recalibrating
RETRYCNT = $93

;; recalibrations left
SEEKCNT = $94

;; the address search's 'must find' count
COUNT = $95

;; the odd bits of an address field byte
LAST = $95

;; half-tracks moved, which picks the stepper timing
TRKCNT = $95

;; the data field's checksum
CKSUM = $96

;; the address field: checksum, sector, track and volume
CSSTV = $97

;; the address field's sector
SECT = $98

;; the motor-on time count, low byte
MONTIMEL = $99

;; the address field's track
TRACK = $99

;; the destination half-track while MYSEEK works
TRKN1 = $99

;; the motor-on time count, high byte
MONTIMEH = $9A

;; the address field's volume
VOLUME = $9A

;; the buffer's address, copied from IBBUFP (two bytes)
BUF = $9B

;; the half-track the head just left, whose phase turns off
PRIOR = $9D

;; the half-track SEEK moves to
TRKN = $9E

;; the caller's environment register, restored on return
ENVTEMP = $9F

;; The character set's work area: CPORTL/CPORTH point at a screen hole, ROWTEMP holds four characters' rows.
;; See: <GENENTR>
ADR = $A0

;; the screen hole being filled, low byte: $78 or $F8
CPORTL = $A0

;; its page, $04-$0B
CPORTH = $A1

;; a work byte: a character code, a count, or the pass
CTEMP = $A2

;; the CB2 mode VRETRCE sets
CTEMP1 = $A3

;; the next byte of CHRSET, counting down
YTEMP = $A4

;; four characters' rows, 32 bytes; $C0 in the listing
ROWTEMP = $B4

;; the last byte of zero page, where the zero-page register test marks each page
STK0 = $FF

;; The first nibble buffer: 256 six-bit values, the high six bits of each data byte, for the disk routines.
;; See: <NBUF2>, <PRENIB16>, <POSTNIB16>
NBUF1 = $0200

;; The second nibble buffer: 86 six-bit values, each holding the low two bits of three data bytes.
;;
;; It starts at $0302 so that NBUF2-2 is a page boundary; the nibble conversion indexes it from both ends.
;; See: <NBUF1>, <PRENIB16>
NBUF2 = $0302

;; Where the U command jumps: $03F8, where the listing's earlier revision has $0358.
;; See: <USER>
USERADR = $03F8

;; The X-byte of the RAM test's pointer: with zero page at $1800, (<PTRLO>),Y takes its bank from here.
;; See: <PTRLO>, <RAMSET>, <ZPREG>
IBNK = $1419

;; <ZRPG1> as the RAM test sees it with zero page at $1800, which the results are copied back from.
;; See: <ZRPG1>, <USRENTRY>
PHPR = $1810

;; Reads or writes one 256-byte sector of a 16-sector disk, or only seeks, as the call block at <IBSLOT> says.
;;
;; It saves the environment and the caller's interrupt state, starts the drive's motor, seeks to the track, finds
;; the sector's address field and reads or writes its data, then turns the motor off. If the motor was off it waits
;; for it to spin up, and a drive whose motor never seems to turn is reported missing. It retries 127 address fields
;; before recalibrating once (seeking to track 0 and back). While it waits it lets a few interrupts be serviced
;; (<CHKINT>, <SERVICE>); an interrupt during a transfer makes it retry the sector.
;;
;; Data moves at 1 MHz, with the nibble conversion at 2 MHz. Where the listing's earlier revision continues
;; reading address fields after a recalibration or a missed interrupt ("BMI TRYADR", "BCC TRYADR"), this ROM goes
;; back to <TRYTRK2>, renewing the retry count; and after an interrupted write it branches to <REGRWTS_1>, a branch
;; to <TRYADR2>, where the listing branches to <TRYADR2> itself.
;; In: IBSLOT = slot times 16, IBDRVN = drive, IBTRK = track, IBSECT = sector, IBBUFP = buffer, IBCMD = command
;; Out: carry = set on an error, IBSTAT = 0 or the error code, A = the same
;; Uses: A, X, Y, BUF, CURTRK, NBUF1, NBUF2
;; See: <BLOCKIO>, <HRDERRS>, <READ16>, <WRITE16>, <SEEK>
REGRWTS = $F000

DRVSEL = $F035

DRVWAIT = $F041

OK = $F048

MOTOF = $F052

CONWAIT = $F054

NODRIVERR = $F064

TRYTRK = $F069

TRYTRK2 = $F07F

TRYADR = $F083

TRYADR2 = $F08A

GOCAL1 = $F0A6

GOCAL = $F0A7

RDRIGHT = $F0AC

RTTRK = $F0C0

CORRECTVOL = $F0C4

REGRWTS_1 = $F0C8

;; Ends a call to <REGRWTS> with no error.
;;
;; <ALLDONE> clears carry and returns 0; <DRVERR> and <HNDLERR> set carry and return an error code. Each turns the
;; motor off, lets a pending interrupt in when the caller allowed them, and restores the environment register.
;; In: X = slot times 16, A = the error code (at HNDLERR)
;; Out: carry = set on an error, IBSTAT = A = 0 or the error code
;; Entry: DRVERR = returns IBDERR, HNDLERR = returns the code in A
;; See: <REGRWTS>
ALLDONE = $F0E3

DRVERR = $F0E8

HNDLERR = $F0EA

ALDONE1 = $F0EB

;; Writes the sector whose address field was just read, for <REGRWTS>.
;;
;; A write-protected disk ends the call with <IBWPER>; an interrupt during the write (overflow set) retries the
;; sector. The listing branches to <TRYADR2>; this ROM to <REGRWTS_1>, which branches there.
;; In: X = slot times 16
;; See: <WRITE16>, <REGRWTS>
WRIT = $F0F9

;; Seeks the drive to a track.
;;
;; It turns every phase off, remembers the drive's last position from <DRVOTRK>, seeks in half-tracks, and turns
;; the phases off again. <SEEK1> takes a half-track.
;; In: A = track, X = slot times 16
;; Out: carry = clear, CURTRK = the track, X = IBSLOT
;; Uses: A, Y
;; Entry: SEEK1 = A = half-track, GOSEEK = seeks from CURTRK to TRKN1 with the phases already off
;; See: <SEEK>, <SETTRK>, <ALLOFF>
MYSEEK = $F104

SEEK1 = $F105

GOSEEK = $F115

;; Turns all four stepper phases off and halves <CURTRK> back to a track number.
;; In: X = slot times 16
;; Out: carry = clear, X = IBSLOT
;; Uses: A, Y
;; See: <CLRPHASE>, <MYSEEK>
ALLOFF = $F118

NXOFF = $F11A

;; Sets the half-track the current drive is taken to be at.
;; In: A = half-track, X = slot times 16
;; Uses: X
;; See: <DRVOTRK>, <DRVINDX>
SETTRK = $F125

;; Tells whether the drive's motor is stopped: a stopped drive's data latch does not change.
;;
;; It reads the latch 256 times, a little over 100 microseconds apart.
;; In: X = slot times 16
;; Out: zero = set if the motor is stopped, Y = 0 then
;; Uses: A
;; See: <REGRWTS>
CHKDRV = $F12B

CHKDRV1 = $F12D

CKDRTS = $F13D

;; Turns the slot number in X into an index to the drive's entry in <DRVOTRK>: slot times 2, plus the drive.
;; In: X = slot times 16
;; Out: X = the index
;; Keeps: A
;; See: <DRVOTRK>
DRVINDX = $F13E

;; Reads a sector's data field into <NBUF2> (high to low) and <NBUF1> (low to high), still encoded.
;;
;; It finds the data mark D5 AA AD, reads 342 disk bytes and the checksum, and checks the closing DE AA. It polls
;; the interrupt line until about 1 millisecond is left, and takes an interrupt (<SERVICE>) when the caller allowed
;; them, which ends the read with an error. The timing assumes 1 MHz, and the loops' branches must not cross a page.
;; In: X = slot times 16, the drive in read mode
;; Out: carry = set on an error, A = $AA on success, Y = 0 on success, X = unchanged
;; Uses: CKSUM
;; See: <POSTNIB16>, <RDADR16>, <REGRWTS>
READ16 = $F148

RSYNC = $F14A

RD1 = $F14D

RSYNC1 = $F152

RD2 = $F157

RD3 = $F163

RD4 = $F16E

RD5 = $F180

RD5A = $F181

RD6 = $F195

RDCKSUM = $F1A0

;; Lets a pending interrupt in, when the caller of <REGRWTS> had interrupts enabled, or when <SRVCNT> has run out.
;; In: IMASK, SRVCNT
;; See: <SERVICE>, <IMASK>
CHKINT = $F1AA

CHKINT_1 = $F1B2

CHKINT_2 = $F1B3

;; Services an interrupt that arrived during a read, then fails the read.
;; Out: carry = set
;; Entry: RDERR = only fails the read
;; See: <SERVICE>, <READ16>
GOSERV = $F1B4

RDERR = $F1B7

;; Reads the next address field: its volume, track, sector and checksum.
;;
;; It looks through up to about 2K disk bytes for the mark D5 AA 96, reads the four 4-and-4 encoded bytes into
;; <CSSTV> and checks their checksum and the closing DE AA. It leaves interrupts disabled. The timing assumes 1 MHz,
;; and the loops' branches must not cross a page.
;; In: X = slot times 16, the drive in read mode
;; Out: carry = set on an error, A = $AA on success, Y = 0 on success, X = unchanged, CSSTV..CSSTV+3 = the field
;; Uses: COUNT, LAST, CSUM
;; See: <READ16>, <REGRWTS>
RDADR16 = $F1B9

RDASYN = $F1BD

RDA1 = $F1C4

RDASN1 = $F1C9

RDA2 = $F1CE

RDA3 = $F1D9

RDAFLD = $F1E5

RDA4 = $F1E7

RDA5 = $F1EF

;; Reads the two closing marks of an address or data field, DE AA.
;; In: X = slot times 16
;; Out: carry = set on an error
;; Entry: RDEXIT = clears carry and returns, WEXIT = returns
;; See: <RDADR16>, <READ16>
RDA6 = $F201

RDA7 = $F20B

RDEXIT = $F214

WEXIT = $F215

;; Writes a sector's data field from <NBUF2> (high to low) and <NBUF1> (low to high), already encoded.
;;
;; It writes five sync bytes, the data mark D5 AA AD, 342 bytes, the checksum and DE AA EB FF. Every byte takes
;; exactly 32 cycles at 1 MHz, so the loops' branches must not cross a page. It polls the interrupt line until about
;; 1 millisecond is left, and stops for an interrupt the caller allows (<SERVICE>), returning with overflow set.
;; In: X = slot times 16, the drive in read mode
;; Out: carry = set on an error, overflow = clear for write protection or set for an interrupt, Y = 0 on success
;; Uses: A
;; See: <PRENIB16>, <REGRWTS>
WRITE16 = $F216

WRIT1 = $F220

WSYNC = $F22D

WINTRPT = $F24B

VRYFRST = $F253

WRTFRST = $F255

WNTRPT1 = $F264

WMIDLE = $F267

WDATA2 = $F26E

WDATA3 = $F27E

WRCKSUM = $F292

WRBITSLMK = $F297

;; Takes the controller out of write mode, back to read mode.
;; In: X = slot times 16
;; Uses: A
;; See: <WRITE16>
NOWRITE = $F2A3

;; Lets the interrupt that stopped a read or write in.
;;
;; It sets overflow to say the transfer was interrupted, and counts the interrupt in <SRVCNT>. Once the count runs
;; out it sets bit 7 of <IMASK>, so that later transfers no longer stop for interrupts; <CHKINT> still lets them in
;; between transfers.
;; Out: overflow = set
;; Uses: A
;; See: <CHKINT>, <SEV>
SERVICE = $F2AA

SERVICE_1 = $F2B6

;; Writes one disk byte with exact timing: <WNIBL9> after 9 cycles, <WNIBL7> after 7, <WNIBL> at once.
;;
;; Each keeps carry, and leaves the latch's value ORed into A.
;; In: A = the byte, X = slot times 16
;; Entry: WNIBL7 = writes after 7 cycles, WNIBL = writes at once
;; See: <WRITE16>
WNIBL9 = $F2BA

WNIBL7 = $F2BB

WNIBL = $F2BD

;; Encodes 256 bytes at (<BUF>) into the 342 six-bit values of <NBUF1> and <NBUF2>, then into disk bytes.
;;
;; <NBUF2> takes the low two bits of three bytes at a time and <NBUF1> the high six bits of each. Each value is
;; then replaced by its exclusive OR with the one before, turned into a disk byte through <NIBL>, and the last one
;; becomes the checksum in <CKSUM>. It ends at 1 MHz.
;; In: BUF = the data's address
;; Out: CKSUM = the checksum's disk byte
;; Uses: A, X, Y
;; See: <POSTNIB16>, <WRITE16>, <NIBL>
PRENIB16 = $F2C4

PRENIB1 = $F2C8

PRENIB3 = $F2E2

PRENIB2 = $F2E5

PRENIB4 = $F2F6

;; The denibblize table: the six-bit value of each disk byte $96-$FF, read at DNIBL+byte.
;;
;; The table itself is the part of <NIBL> and <BITSLIPMK> from $F396 on: valid disk bytes have their value there,
;; and the bytes between are other values that are never used. DNIBL is placed so that DNIBL+$96 is $F396.
;; See: <POSTNIB16>, <NIBL>
DNIBL = $F300

;; Decodes the disk bytes <READ16> left in <NBUF1> and <NBUF2> into 256 bytes at (<BUF>), checking the
;; checksum.
;;
;; A byte with no value in <DNIBL> or a bad checksum fails it. Where the listing's earlier revision loops back
;; to PRENIB1 after the first buffer ("BPL PRENIB1"), this ROM loops to <PNIBL1>. It ends at 1 MHz.
;; In: BUF = where the data goes, CKSUM = the checksum read
;; Out: carry = set on an error
;; Uses: A, X, Y
;; Entry: POSTERR = sets 1 MHz, leaving carry set
;; See: <PRENIB16>, <READ16>, <DNIBL>
POSTNIB16 = $F30F

PNIBL1 = $F314

PNIBL2 = $F323

POST1 = $F336

POST2 = $F338

;; Sets the CPU to 1 MHz, keeping carry.
;; Uses: A
;; Entry: SEV = only returns; its RTS, $60, is a byte with bit 6 set for BIT to set overflow from
;; See: <ONEMEG>, <SERVICE>
POSTERR = $F34C

SET1MEG = $F34C

SEV = $F354

;; The 64 disk bytes, indexed by six-bit value.
;;
;; Valid disk bytes have bit 7 set, at most one pair of adjacent zero bits, and at least one pair of adjacent one
;; bits besides bits 6 and 7. From $F396 the table continues as <DNIBL>.
;; See: <PRENIB16>, <DNIBL>
NIBL = $F355

;; The four bytes that close a data field, DE AA EB FF, which also start the rest of <DNIBL>.
;; See: <WRITE16>, <DNIBL>
BITSLIPMK = $F3C0

;; Moves the head from <CURTRK> to a half-track, accelerating and slowing the stepper with <ONTABLE> and
;; <OFFTABLE>.
;;
;; It counts the motor's time in <MONTIMEL>/<MONTIMEH> as it waits, so that a seek counts toward the motor's
;; spin-up, and leaves the destination's phase on.
;; In: A = the half-track, X = slot times 16, CURTRK = the head's half-track
;; Out: CURTRK = TRKN = the half-track, PRIOR = the half-track before the last step, X = unchanged
;; Uses: A, Y, TRKCNT
;; See: <MYSEEK>, <SETPHASE>, <MSWAIT>
SEEK = $F400

SEEK2 = $F40A

OUT = $F41B

MINTST = $F41F

MAXTST = $F425

STEP = $F429

STEP2 = $F42B

SEEKEND = $F444

;; Turns the phase for <CURTRK> on, or with <CLRPHASE> a half-track's phase on or off.
;; In: X = slot times 16 (IBSLOT), carry = set for on, A = the half-track (at CLRPHASE)
;; Out: X = IBSLOT
;; Uses: A
;; Entry: CLRPHASE = A = the half-track, SEEKRTS = returns
;; See: <SEEK>, <PHASEOFF>
SETPHASE = $F448

CLRPHASE = $F44A

SEEKRTS = $F455

;; Waits A times 100 microseconds at 1 MHz, counting each 100 microseconds in <MONTIMEL>/<MONTIMEH>.
;; In: A = the count, 0 for 256
;; Out: A = 0, X = 0, carry = set
;; Keeps: Y
;; See: <SEEK>, <REGRWTS>
MSWAIT = $F456

MSW1 = $F458

MSW2 = $F461

;; How long <SEEK> leaves each phase on, in 100 microseconds, by the number of steps moved or left.
;; See: <OFFTABLE>, <SEEK>
ONTABLE = $F467

;; How long <SEEK> waits after turning a phase off, in 100 microseconds.
;; See: <ONTABLE>, <SEEK>
OFFTABLE = $F470

;; Reads or writes one 512-byte block: two sectors of a 16-sector disk, in ProDOS-style order.
;;
;; Block N is on track N/8; its two sectors come from <SECTABL> and the next sector number but one. The other
;; parameters are those of <REGRWTS>.
;; In: A = the block's low byte, X = its high byte, IBCMD = 1 to read or 2 to write, IBBUFP = the buffer
;; Out: carry = set on an error, A = IBSTAT
;; Uses: X, Y, IBTRK, IBSECT
;; See: <REGRWTS>, <SECTABL>, <BOOT>
BLOCKIO = $F479

TRKSEC = $F47E

QUIT = $F49D

;; The first sector of each of a track's eight blocks.
;; See: <BLOCKIO>
SECTABL = $F4A0

;; Times an analog input: starts the VIA timer, waits for the analog timeout, and reads the timer.
;;
;; The input must already be selected and its ramp started. An interrupt while waiting spoils the time.
;; In: A = the timer's starting high byte
;; Out: carry = clear on success, set if interrupted, A = the timer's high byte, Y = its low byte
;; See: <ADTO>, <TIMER1H>
ANALOG = $F4A8

ANLOG1 = $F4AB

GOODTIME = $F4C4

;; Which row of chips each part of memory is on, for <RAM>: an entry per 8K of the address, two banks of rows
;; packed in a byte, or a negative entry for the switched banks.
;; See: <RAM>
RAMTBL = $F4C5

;; The diagnostics' messages, each ended by a character with bit 7 set: RAM, ROM, VIA, ACIA, A/D, DIAGNOSTIC,
;; ZP and RETRY. <STRWT> prints the one at an offset.
;; See: <STRWT>, <MESSERR>
CHPG = $F4CD

;; Starts the machine: the reset vector's target, at power-up and on Control-RESET.
;;
;; It sets 2 MHz, the I/O page and the ROM, with video off; sets zero page, the bank and the VIAs' data directions;
;; and puts the disk and video switches in a known state. Then, unless Control is held, it tests zero page and the
;; stack, hanging at <NOGOOD> if either fails, and sizes RAM, marking missing chips in <ZRPG1>. It goes on to
;; <ERRLP> to show the results and run the other tests. Holding Control goes straight to <RECON>.
;; See: <RECON>, <ERRLP>, <RESET>
DIAGN = $F4EE

DISK1 = $F513

NXBYT = $F524

NXBIT = $F526

NOGOOD = $F52A

CNTWR = $F532

PULBT = $F53A

NOMEM = $F548

NMEM1 = $F54F

NMEM2 = $F562

;; Shows the diagnostics' results and runs the rest of the tests.
;;
;; It sets up the screen (<SETUP>), prints DIAGNOSTIC and the RAM results, a row of eight dots or ones per row of
;; chips, then tests the zero-page register and the stack's page, the ROM's checksum, the VIAs, the ACIA, the
;; analog inputs and the keyboard. A failing test prints its name and sets the error flag (<ERRFLAG>). With no
;; error and a keyboard it boots (<RECON>); otherwise it runs the system exerciser (<SEX>), which comes back here.
;; See: <DIAGN>, <MESSERR>, <SEX>
ERRLP = $F575

ERRLP1 = $F593

RAMWT1 = $F5A1

RAMWT2 = $F5A5

RAMWT4 = $F5AD

ZP1 = $F5BE

ZP2 = $F5D4

ZP3 = $F5E2

ROMTST = $F5E7

ROMTST1 = $F5F2

ROMTST2 = $F5FE

VIATST = $F60D

ACIA = $F63E

ATD = $F653

ADCTST1 = $F663

ADCTST3 = $F669

ADCERR = $F676

KEYPLUG = $F67B

;; Reconfigures the system for use and boots: the NMI handler's and Control-RESET's way in when the diagnostics are
;; skipped.
;;
;; It turns the screen on at 2 MHz, sets up the monitor and the character set (<CLDSTRT>), clears the keyboard
;; strobe and deselects the slots' ROMs. Holding Open Apple enters the monitor (<ENTRY>) first. It then reads
;; block 0 of the built-in drive to $A000 and jumps to it, printing RETRY and waiting for a key after each failure.
;; See: <DIAGN>, <BLOCKIO>, <NMIRQ>
RECON = $F686

;; Reads block 0 of the built-in drive to $A000 and runs it; on failure prints RETRY and tries again after a key.
;; See: <RECON>, <BLOCKIO>
BOOT = $F6A1

GOBOOT = $F6BF

;; The system exerciser: reads every I/O location and slot space, then runs the RAM test (<USRENTRY>), and back
;; through <ERRLP>, over and over.
;;
;; It is where the diagnostics go after a failed test or without a keyboard, so that the hardware keeps being
;; exercised for a technician. It skips $C04E-$C04F.
;; See: <ERRLP>, <USRENTRY>
SEX = $F6C2

SEX1 = $F6C4

SEX2 = $F6CE

SEX3 = $F6D4

;; Tests the RAM of every bank: writes a rotating pattern and its complement to each byte, then reads it back.
;;
;; It runs with zero page at $1800, where extended addressing reaches the bank pairs through <IBNK>, and records
;; bad bits per row of chips in <ZRPG1>. It then copies the results to page zero, sets the error flag and shows them
;; at <ERRLP>.
;; See: <RAMSET>, <PTRINC>, <RAMWT>, <SEX>
USRENTRY = $F6E6

RAMTST0 = $F6F4

RAMTST1 = $F6FD

RAMTST4 = $F70F

RAMTST6 = $F72A

;; Prints one of the diagnostics' messages from <CHPG>, then ends the line.
;; In: X = the message's offset in CHPG
;; Out: X = the offset after the message
;; Uses: A
;; See: <CHPG>, <COUT>
STRWT = $F738

;; Finds which row of chips holds a byte of RAM, as an index into the results at <ZRPG1>.
;;
;; It looks the address's 8K piece up in <RAMTBL>, and for the switched banks works the row out from the bank
;; register.
;; In: X = the address's high byte, BNKSW = the bank
;; Out: X = the row, 0-7
;; Keeps: A
;; See: <RAMTBL>, <RAMERR>
RAM = $F748

RAM0 = $F76B

RAM00 = $F772

RAM1 = $F776

;; Prints a test's name and sets the error flag.
;;
;; The error flag is the environment register's 1 MHz bit: <ERRFLAG> sets the register to $F3, and <KEYPLUG>
;; reads the bit back. The listing calls ERRFLAG ERROR, a name the monitor also gives a routine.
;; In: X = the name's offset in CHPG
;; Uses: A, X
;; Entry: ERRFLAG = only sets the flag
;; See: <STRWT>, <ERRLP>
MESSERR = $F77B

ERRFLAG = $F77E

;; Points the RAM test at the first byte to test, $0200 of bank pair 1, with the pattern $AA.
;;
;; <RAMSET1> points it at $0200 of the bank pair in <BNK>.
;; Out: A = $AA, Y = 0, carry = set (the bit the pattern rotates in), X = 0
;; Entry: RAMSET1 = keeps A and the flags
;; See: <USRENTRY>, <PTRINC>
RAMSET = $F784

RAMSET1 = $F78D

;; Steps the RAM test's pointer to the next byte, through bank pair 1 and then the system bank.
;;
;; In the system bank it skips $1400-$14FF and $1800-$19FF, which hold the X-bytes and the test's own zero page
;; and stack.
;; Out: zero = set when every byte has been tested, X = BNK
;; Keeps: A
;; See: <USRENTRY>, <RAMSET>
PTRINC = $F7A1

PINC2 = $F7B6

PINC1 = $F7B8

RETS = $F7C3

;; Records the bits of a byte that read back wrong in the results for its row of chips.
;; In: A = the value expected, PTRLO/PTRHI and BNK = where
;; Out: Y = 0
;; Keeps: A
;; Uses: X
;; See: <RAM>, <RAMRD>
RAMERR = $F7C9

RAMERR2 = $F7D6

RAMERR3 = $F7DA

RAMERR4 = $F7E9

RAMERR5 = $F7F0

;; Writes the complement of A to the RAM test's byte and checks it.
;;
;; <RAMRD> only checks that the byte holds A. A difference is recorded (<RAMERR>).
;; In: A = the value, Y = 0
;; Out: A = the value written
;; Entry: RAMRD = checks without writing
;; See: <RAMERR>, <USRENTRY>
RAMWT = $F7F6

RAMRD = $F7FA

;; Returns: the end of the diagnostics and the first byte of the monitor, the target of <DELAY>'s branches.
;; See: <DELAY>
RET1 = $F7FE

;; The ROM's checksum byte: it makes the exclusive OR of the ROM's bytes, less $FFC0-$FFEF, zero.
;; See: <ROMTST>
ROMSUM = $F7FF

;; Waits by counting A down in steps of 4 cycles: enter at $F800 + 4 * (64 - n) to count down from A for up to n
;; steps.
;;
;; Each step subtracts 1 and returns when A reaches zero; the chain ends at <RET2> after 64 steps. The branches of
;; the first 32 steps reach back to <RET1>; the rest are too far from it and go to <RET2>, through <RET3> from the
;; 32nd. Nothing in the ROM calls it.
;; In: A = the count, carry = set
;; Out: A = 0 if the count ran out, zero = set then
;; See: <RET1>, <RET2>
DELAY = $F800

RET3 = $F882

;; Returns: the end of <DELAY>.
;; See: <DELAY>
RET2 = $F900

ENTRY = $F901

;; Enters the monitor: rings the bell and reads command lines until a command leaves it.
;;
;; It keeps the stack pointer it was entered with, so that each line starts with the stack as it was. The prompt
;; is $DF. A line holds hexadecimal numbers and one-letter commands: G (go), J (jump), M (move), R and W (read and
;; write disk blocks), S (search), U (user), V (verify) and X (repeat the line), and the separators space, ", ',
;; :, ., /, < and Return. An unknown character ends the line with the bell.
;; See: <MON>, <SCAN>, <CMDTAB>, <RECON>
MONITOR = $F901

;; Rings the bell and reads the next command line, after an error or a command.
;; Entry: MONZ = without the bell
;; See: <ENTRY>
MON = $F904

MONZ = $F908

;; Runs the commands on the input line, from the start.
;; Entry: NXTINP = from position Y
;; See: <ENTRY>, <GETNUM>, <TOSUB>
SCAN = $F912

NXTINP = $F915

CMDSRCH = $F91C

;; Reads a hexadecimal number from the input line into <A2L>/<A2H>, and copies it to A1 and A3 unless a separator
;; set <STATE>.
;; In: Y = the position in the input line
;; Out: A = the character after the number, encoded as <CMDTAB> lists them, Y = the position after it
;; Uses: X
;; See: <SCAN>, <CMDTAB>
GETNUM = $F92C

NXTCHR = $F932

DIGIT = $F941

NXTBIT = $F947

NXTBAS = $F94F

NXTBS2 = $F959

;; Runs a command: pushes its address less one from <CMDVEC> and returns to it.
;; In: Y = the command's index in CMDTAB
;; Out: A = the old STATE, which the command gets
;; See: <CMDVEC>, <SCAN>
TOSUB = $F95E

;; Clears <STATE>, the command line's mode.
;; Out: Y = 0
;; Entry: DIGRET = returns
;; See: <SCAN>
ZSTATE = $F967

DIGRET = $F96B

;; The monitor's command characters, as <GETNUM> returns them: G, J, M, R, S, U, V, W, X, space, ", ', :, ., /,
;; < and Return.
;; See: <CMDVEC>, <SCAN>
CMDTAB = $F96C

;; The low bytes of the commands' addresses less one, in <CMDTAB>'s order; the high byte is $FA.
;; See: <CMDTAB>, <TOSUB>
CMDVEC = $F97D

;; Steps both <A1L> and <A4L> on by one, and tells whether A1 has passed <A2L>.
;; Out: carry = set when A1 was past A2, or wrapped
;; Uses: A
;; Entry: NXTA1 = steps only A1, TSTA1 = only compares
;; See: <TSTA1>, <MOVE>
NXTA4 = $F98E

NXTA1 = $F994

TSTA1 = $F99D

RETA1 = $F9AD

;; Prints A as two hexadecimal digits.
;; Uses: A
;; Entry: PRHEX = prints A's low four bits, PRHEXZ = prints a digit 0-15
;; See: <PRBYCOL>, <COUT>
PRBYTE = $F9AE

PRHEX = $F9B7

PRHEXZ = $F9B9

PRHEX2 = $F9C1

;; Prints A as two hexadecimal digits, then a colon.
;; Uses: A
;; Entry: PRCOLON = prints only the colon
;; See: <PRBYTE>
PRBYCOL = $F9C4

PRCOLON = $F9C7

;; Sets <MASK> for a memory dump's line: 8 bytes a line in 40 columns, 16 in 80.
;; Out: A = MASK = 7 or $0F
;; Entry: SVMASK = stores A in MASK
;; See: <DUMP>
TST80WID = $F9CB

SVMASK = $F9D3

;; Copies <A1L>/<A1H> to <PCL>/<PCH> when a number was given (X not zero).
;; In: X = 1 to copy, 0 to keep the old PC
;; Out: X = $FF if copied
;; Uses: A
;; Entry: OLDPC = returns
;; See: <GO>
A1PC = $F9D6

A1PC1 = $F9D9

OLDPC = $F9E0

;; Stores the rest of the line as text from <A3L>, with bit 7 set or clear as A says, for the " and ' commands.
;;
;; Text runs to Return; a second " or ' switches the high bit back, and returns when it already is that way.
;; In: A = $FF for high-bit text, $7F for plain
;; Entry: ASCII2 = with MASK already set
;; See: <ASCII>, <STOR1>
ASCII1 = $F9E1

ASCII2 = $F9E3

ASCII3 = $F9F4

CRCHK = $F9FD

ASCDONE = $FA08

;; The S command, A1.A2<B S: prints the address and contents of each byte from A1 to A2 that equals B.
;; In: A1L/A1H = the start, A2L/A2H = the end, A4L = the byte
;; See: <PRINTA1>, <NXTA1>
SEARCH = $FA09

SRCH1 = $FA15

;; The " command: after a colon, stores the rest of the line as high-bit text; <ASCII0>, ', as plain text.
;; In: A = the old STATE, which must be ':'
;; Entry: ASCII0 = plain text, CKMDE = carry chooses
;; See: <ASCII1>
ASCII = $FA1B

ASCII0 = $FA1D

CKMDE = $FA1E

BITON = $FA25

BITOFF = $FA29

;; The X command: runs the input line again from the start, until a key is pressed.
;; See: <SCAN>
REPEAT = $FA2D

REPEAT1 = $FA35

;; The Return command: dumps the next 8 or 16 bytes if the line was empty, then reads another line.
;; See: <BL1>, <MONZ>
CRMON = $FA3A

;; The M command, A4<A1.A2M: copies A1 through A2 to A4.
;; In: A1L/A1H = the start, A2L/A2H = the end, A4L/A4H = the destination
;; See: <VRFY>, <NXTA4>
MOVE = $FA40

MOVNXT = $FA45

;; The V command, A4<A1.A2V: compares A1 through A2 with A4, printing each difference.
;; See: <MOVE>, <MISMATCH>
VRFY = $FA4F

VRFY1 = $FA54

VRFY2 = $FA60

;; Prints a difference <VRFY> found: A4's address and byte, then A1's.
;; Uses: A
;; See: <PRINTA1>
MISMATCH = $FA66

;; Prints a space, A1's address and a colon, and the byte at A1.
;; In: Y = 0
;; Uses: A
;; Entry: PRA1BYTE = only the byte and a space, PRBYTSP = A and a space, PRSPC = a space
;; See: <MISMATCH>, <DUMP>
PRINTA1 = $FA75

PRA1BYTE = $FA82

PRBYTSP = $FA84

PRSPC = $FA87

;; The U command: jumps to <USERADR>.
;; See: <USERADR>
USER = $FA8C

;; The J command: jumps to an address, or to the last one, with the monitor's return address dropped.
;; See: <GO>
JUMP = $FA8F

;; The G command, A G: calls the program at A, or at the last address when none is given.
;; In: X = 1 when an address was given
;; See: <JUMP>, <A1PC>
GO = $FA91

;; Reports a disk error from the R or W commands: prints its code and "!", then returns to the monitor.
;; In: A = the error code
;; Entry: ERROR2 = only ends the line, ERROR = returns to the monitor with the bell
;; See: <RWLOOP>, <MON>
RWERROR = $FA97

ERROR2 = $FA9F

ERROR = $FAA2

;; The < separator: copies the number before it, in A2, to <A4L>/<A4H>, the destination.
;; See: <MOVE>
DEST = $FAA5

;; The / separator: ends the command; a lone / dumps the next 8 or 16 bytes.
;; See: <SPCE>
SEP = $FAAE

;; Ends a group on the command line: Return or /. With no number since the last group, dumps the next line of bytes.
;; See: <DUMP8>
BL1 = $FAB4

;; The space separator: after a number, stores it (in store mode) or dumps from A1 to it.
;; In: A = STATE, X = the number of digits read
;; See: <STOR>, <TSTDUMP>
SPCE = $FAB8

;; Stores the number just read, A2L, at <A3L> and steps A3 on.
;; Entry: STOR1 = stores A, DUMMY = returns
;; See: <SETMODE>
STOR = $FABF

STOR1 = $FAC3

DUMMY = $FACB

;; The : and . separators: sets <STATE> to the separator.
;; Entry: SETMDZ = sets STATE to A
;; See: <SPCE>
SETMODE = $FACC

SETMDZ = $FAD1

;; The R command, A1<B.A2R: reads disk blocks from block B into A1 until A2.
;;
;; <WRTE>, W, writes them. Each block is 512 bytes of the built-in drive; an error is reported by <RWERROR>.
;; In: A1L/A1H = the memory, A2L/A2H = the end, A4L/A4H = the first block
;; Entry: WRTE = writes, SAVCMD = A = the command
;; See: <BLOCKIO>, <RWERROR>
READ = $FAD4

WRTE = $FAD7

SAVCMD = $FAD9

RWLOOP = $FADB

NOVER = $FAF3

;; Dumps the next line of memory from A1: 8 bytes in 40 columns, 16 in 80.
;; See: <DUMP>
DUMP8 = $FAFD

;; After a space: dumps memory if the separator before was ., or stops with the bell otherwise.
;; In: A = STATE
;; Entry: ERROR1 = carry set stops with the bell
;; See: <DUMP>
TSTDUMP = $FB0A

ERROR1 = $FB0B

;; Dumps memory from A1 to A2: the address, then 8 or 16 bytes a line in hexadecimal, then the same as text.
;; Entry: DUMP0 = with MASK set
;; See: <DUMPASC>, <TST80WID>
DUMP = $FB0D

DUMP0 = $FB10

DUMP1 = $FB1D

DUMP2 = $FB20

DUMP3 = $FB30

;; Prints the bytes of a dump line again as text, from A4 to A1, with a period for each control character.
;; See: <DUMP>
DUMPASC = $FB35

ASC1 = $FB40

ASC2 = $FB4C

ASC3 = $FB5A

;; Escape 8: switches to 80 columns and clears the screen.
;; See: <COL40>, <CLSCRN>
COL80 = $FB5D

;; Escape 4: switches to 40 columns and clears the screen.
;;
;; It sets <MODES>, <FORGND> and <BKGND>: in 40 columns the background is the color $F0, in 80 a space.
;; Entry: SET80 = carry set for 80 columns, clear for 40
;; See: <COL80>
COL40 = $FB63

SET80 = $FB67

SET80A = $FB6F

SET80B = $FB7B

;; Escape S: clears the text window and puts the cursor at its top left.
;; See: <CLEOP>
CLSCRN = $FB7D

;; Escape P: clears from the cursor to the end of the window, leaving the cursor where it is.
;; See: <CLEOL>, <CLSCRN>
CLEOP = $FB85

CLEOP1 = $FB8E

;; Escape L: clears from the cursor to the end of the line.
;; See: <CLEOL1>
CLEOL = $FBA2

;; Handles a control character for <COUT2>: Return, backspace, the bell and line feed; others are displayed.
;; In: A = the character
;; Entry: TSTCR = with A known to be at least $80, CARRAGE = Return
;; See: <COUT2>, <TSTBACK>
CONTROL = $FBA7

TSTCR = $FBAB

CARRAGE = $FBAF

;; Moves the cursor up a line, to the window's bottom line from its top.
;; Entry: CURUP1 = A = the line below
;; See: <CURDOWN>
CURUP = $FBB8

CURUP1 = $FBC2

;; Sets the cursor's line and its base addresses.
;; In: A = the line
;; Entry: BASCALC = for the line in CV, CURDN1 = the same
;; See: <BASCALC1>
SETCV = $FBC5

BASCALC = $FBC7

CURDN1 = $FBC7

;; Moves the cursor right one column, two in 40 columns, and to the next line from the right margin.
;; Out: carry = set if the screen must scroll
;; See: <CURLEFT>, <SETCHZ>
CURIGHT = $FBCB

RIGHT1 = $FBD1

;; Puts the cursor at the left margin of the next line when carry is set, or leaves it when clear.
;; In: carry = set for a new line
;; Entry: SETCVH = A = the column to put the cursor at on the next line
;; See: <CURDOWN>
SETCHZ = $FBD7

SETCVH = $FBDB

;; Moves the cursor down a line, to the window's top line from its bottom.
;; Out: carry = set when it wrapped
;; See: <CURUP>, <LNFD>
CURDOWN = $FBDD

;; Handles backspace for <CONTROL>, or goes on to the bell.
;; See: <CURLEFT>, <TSTBELL>
TSTBACK = $FBE9

;; Moves the cursor left one column, two in 40 columns, and to the end of the line above from the left margin.
;; See: <CURIGHT>
CURLEFT = $FBED

LEFT80 = $FBF3

LEFTUP = $FBFD

;; The screen's character output, where the output hook <CSWL> points: displays the character and moves the cursor.
;;
;; Control characters ($80-$9F) are handled by <CONTROL> and characters below $80 are displayed as they are; in
;; inverse mode (MODES bit 7 clear) the others are displayed with bit 7 clear.
;; In: A = the character
;; Entry: DISPLAYX = displays A, INCHORZ = only moves the cursor right, NXTLIN = scrolls if carry is set
;; See: <COUT>, <DISPLAY>, <HOOKS>
COUT2 = $FC06

DISPLAYX = $FC10

INCHORZ = $FC13

NXTLIN = $FC16

;; Computes a line's base addresses in the $0400 and $0800 pages, <BAS4L> and <BAS8L>.
;; In: A = the line, 0-23
;; Keeps: X, Y, P
;; Entry: CTRLRET = returns
;; See: <SETCV>
BASCALC1 = $FC19

BSCLC2 = $FC2D

CTRLRET = $FC38

;; Prints a character through the output hook, <CSWL>, keeping the registers.
;; In: A = the character
;; Keeps: A, X, Y
;; See: <COUT1>, <COUT2>, <CROUT>
COUT = $FC39

;; Prints a character through the output hook, <CSWL>, as <COUT> does but without keeping the registers.
;; In: A = the character
;; See: <COUT>, <COUT2>
COUT1 = $FC47

;; Rings the bell for <CONTROL>, or goes on to line feed.
;; Entry: BELL = rings the bell
;; See: <BEEP>
TSTBELL = $FC4A

BELL = $FC4E

;; Handles line feed for <CONTROL>: moves the cursor down, scrolling at the bottom.
;; See: <CURDOWN>, <SCROLL>
LNFD = $FC52

;; Scrolls the text window up a line and clears the bottom line.
;; Uses: A, X, Y
;; See: <LASTLN>
SCROLL = $FC5B

SCRL1 = $FC61

SCRL2 = $FC63

SCRL3 = $FC7A

;; Clears the last line of the window from the left margin.
;; Entry: CLEOL1 = from column A
;; See: <SCROLL>, <CLEOL>
LASTLN = $FC87

CLEOL1 = $FC89

CLEOL2 = $FC91

;; Puts a character on the screen at the cursor; in 40 columns it also sets the cell's color to <BKGND>.
;; In: A = the character
;; Out: Y = the byte's offset in the line
;; See: <DSPL80>, <COUT2>
DISPLAY = $FC9D

DSPBKGND = $FCAA

;; Puts a character in 80-column mode: odd columns in the $0800 page, even ones in the $0400 page.
;; In: A = the character
;; See: <DISPLAY>
DSPL80 = $FCAD

;; Echoes the character just typed, and handles backspace, cancel and a full line, for <GETLN>.
;; In: Y = the character's position in the line
;; See: <GETLN>
NOTCR = $FCB8

;; Cancels the input line: prints a backslash and starts it again.
;; See: <GETLN>
CANCEL = $FCCD

GETLN = $FCD5

;; Reads a line of input after printing the prompt in <PROMPT>.
;;
;; The line goes to (<INBUF>) from offset 1 and ends with a Return, which is printed. Backspace deletes a
;; character (past the start, it starts the line again), Control-X cancels the line, and the right arrow copies the
;; character under the cursor; escape sequences move the cursor (<ESCAPE>). A line of <INBUFLEN> characters is
;; cancelled.
;; Out: (INBUF),1.. = the line, Y = its length with the Return
;; Uses: A, TEMP
;; Entry: GETLN = the same, BKSPCE = deletes a character, NXTCHAR = reads the next character
;; See: <RDCHAR>, <MONZ>
GETLNZ = $FCD5

BKSPCE = $FCDE

NXTCHAR = $FCE4

;; Prints a Return, first pausing while the space bar is pressed, or stopping the command for Control-I.
;;
;; A key pressed during output is read: space waits for another key, Control-I ends the command and returns to the
;; monitor (<ERROR2>), and anything else is ignored.
;; Keeps: X, Y
;; See: <NOSTOP>, <COUT>
CROUT = $FCEF

STOPLST = $FD02

;; Prints a Return.
;;
;; CROUT1 is the diagnostics' name for it.
;; Keeps: X, Y
;; See: <CROUT>, <COUT>
CROUT1 = $FD07

NOSTOP = $FD07

;; Reads a key through the input hook, <KSWL>.
;; Out: A = the key, with bit 7 set
;; See: <KEYIN>, <RDCHAR>
RDKEY = $FD0C

;; The keyboard's input routine, where the input hook <KSWL> points: blinks the cursor until a key is pressed.
;;
;; The cursor alternates with the character under it, using <TBAS4L>/<TBAS4H> to time the blink.
;; Out: A = the key, carry = set
;; Uses: X, Y
;; Entry:
;;   KEYIN3 = reads the key at once; keeps X, Y
;;   KEYIN4 = only clears the strobe
;; See: <RDKEY>, <KEYWAIT>, <HOOKS>
KEYIN = $FD0F

KEYIN1 = $FD16

KEYIN2 = $FD24

KEYIN3 = $FD2E

KEYIN4 = $FD31

;; Waits for a key or for the blink count in <TBAS4L>/<TBAS4H> to run out.
;; Out: carry = set if a key is waiting
;; Uses: A
;; Entry: KEYRET = returns
;; See: <KEYIN>
KEYWAIT = $FD35

KWAIT2 = $FD42

KEYRET = $FD47

;; Escape mode: reads keys with a + cursor and moves the cursor or clears the screen for them, until another key.
;;
;; The keys are L, P and S (<CLEOL>, <CLEOP>, <CLSCRN>), 4 and 8 (<COL40>, <COL80>) and the arrows; any other key
;; ends escape mode and is read as usual (<RDCHAR>).
;; Entry: ESC3 = runs the key Y names, ESC1 = with the cursor set
;; See: <ESCTABL>, <ESCVECT>, <RDCHAR>
ESC3 = $FD48

ESCAPE = $FD4B

ESC1 = $FD53

ESC2 = $FD58

;; Reads a key for the input line, with the escape keys and the right arrow handled.
;;
;; Escape enters escape mode (<ESCAPE>); the right arrow returns the character under the cursor.
;; Out: A = the character
;; Uses: Y
;; See: <GETLN>, <RDKEY>
RDCHAR = $FD60

;; Runs an escape key's routine: pushes its address less one from <ESCVECT> and returns to it.
;; In: Y = the key's index in ESCTABL
;; See: <ESCVECT>, <ESCAPE>
GOESC = $FD77

;; The low bytes of the escape keys' routines less one, in <ESCTABL>'s order; the high byte is $FB.
;; See: <ESCTABL>, <GOESC>
ESCVECT = $FD7F

;; Reads the character under the cursor.
;; Out: A = the character
;; Uses: Y
;; See: <DISPLAY>, <KEYIN>
PICK = $FD88

PICK40 = $FD95

;; Sets zero page to page 3 and sets up the monitor, the screen and the character set.
;; See: <SETUP>, <RECON>
CLDSTRT = $FD98

;; Sets up the monitor: the NMI and IRQ vectors in RAM, the input and output hooks, the text window, the input
;; line's address, the built-in drive, 40 columns, and the character set (<GENENTR>).
;;
;; Until SOS replaces them, an NMI restarts the machine through <RECON> and an IRQ returns at once.
;; Uses: A, X, Y
;; See: <CLDSTRT>, <NMIRQ>, <HOOKS>, <VBOUNDS>
SETUP = $FD9D

SETUP1 = $FDA2

;; Builds the character set in character RAM.
;;
;; The 64 shapes in <CHRSET>, 5 by 6 dots each, are unpacked four at a time into <ROWTEMP> and moved, with their
;; character codes, into the screen holes, the unused bytes at $xx78-$xx7F and $xxF8-$xxFF of the text pages. During
;; vertical retrace with <CWRTON> on, the video circuits copy the holes into character RAM. Each batch is loaded for
;; its codes and again for the alternate codes (<ALTCHR>), the second pass with underlines (<GEN2>).
;; Uses: A, X, Y
;; See: <SETUP>, <CHRSET>, <NXTPORT>, <VRETRCE>
GENENTR = $FDC6

ZIPTEMPS = $FDD5

GENASC = $FDE1

GASCI1 = $FDE3

GASCI2 = $FDE5

GASCI3 = $FDE7

GASCI4 = $FDF4

CBYTES = $FE01

CCOLMS = $FE05

CSHFT = $FE07

SHFTCNT = $FE1A

;; Moves four characters' rows from <ROWTEMP> into the screen holes; once they are all there, loads the character
;; RAM (<GENDONE>).
;; Out: A = CPORTH
;; Entry: STORSET = from row X, STOROW = from row X and byte Y
;; See: <GENENTR>
DONE = $FE28

STORCHRS = $FE28

STORSET = $FE2A

STOROW = $FE2C

;; Loads character RAM from the screen holes: during two vertical retraces, for each set of codes, twice.
;;
;; The second time it puts an underline in the last row of the holes' characters (<GEN2>), and then raises every
;; character code by 8 for the next batch (<NXTASCI>).
;; See: <VRETRCE>, <ALTCHR>, <GENENTR>
GENDONE = $FE44

GEN1 = $FE48

NXTASCI = $FE63

NXTASC2 = $FE65

GEN2 = $FE75

UNDER = $FE79

;; Changes every character code in the screen holes to its alternate, flipping bit 5.
;; See: <GENDONE>
ALTCHR = $FE88

ALTC1 = $FE8A

;; Steps <CPORTL>/<CPORTH> to the next screen hole: $xx78 to $xxF8, then $xxF8 to the next page's $xx78, from page
;; $0B back to $04.
;; Out: A = CPORTH, carry = set when it went back to page $04
;; See: <GENENTR>
NXTPORT = $FE99

NOHIGH = $FEA3

PORTDN = $FEAD

;; Waits for vertical retrace, with VIA E's CB2 input set as A asks.
;; In: A = the CB2 mode, bits 5-7 of CB2CTRL
;; Uses: A
;; See: <CB2CTRL>, <CB2INT>, <GENDONE>
VRETRCE = $FEAE

VWAIT = $FEBF

;; The character set: 64 shapes of 5 by 6 dots, 30 bits each, packed into 239 bytes that <GENENTR> reads from
;; the end; the first bits come from the pattern it starts with.
;; See: <GENENTR>
CHRSET = $FEC5

;; The output and input hooks <SETUP> copies to <CSWL> and <KSWL>: the screen and the keyboard.
;; See: <COUT2>, <KEYIN>
HOOKS = $FFB4

;; The text window <SETUP> copies to <LMARGIN>: columns 0-79 (in 80-column units) and lines 0-23.
;; See: <SETUP>
VBOUNDS = $FFB8

;; The NMI and IRQ handlers <SETUP> copies to <NMIVEC>: an NMI restarts the machine at <RECON>, and an IRQ returns.
;; See: <NMIVEC>, <IRQVEC>
NMIRQ = $FFBC

;; Apple's copyright notice, in high-bit text; the VIAs at $FFD0-$FFEF hide most of it.
;; See: <ROMSUM>
COPYRIGHT = $FFC0

;; The escape keys, in <ESCVECT>'s order: L, P, S, 4, 8 and the left, right, down and up arrows.
;; See: <ESCVECT>, <ESCAPE>
ESCTABL = $FFF0

;; The NMI vector: <NMIVEC>, a JMP in RAM.
;; See: <NMIRQ>
NMI = $FFFA

;; The reset vector: the diagnostics, <DIAGN>.
;; See: <DIAGN>
RESET = $FFFC

;; The IRQ vector: <IRQVEC>, a JMP in RAM.
;; See: <NMIRQ>
IRQ = $FFFE

