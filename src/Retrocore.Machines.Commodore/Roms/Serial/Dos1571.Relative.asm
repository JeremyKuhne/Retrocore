; COMMODORE 1571 DOS 3.0: THE SIDE SECTORS AND THE RELATIVE FILES ($DDF1-$E4FB)

; As in Dos1541.Relative.asm.

;; Writes the active buffer back to its block if it is dirty, and waits for the write to finish. A clean buffer is
;; left alone.
SCRUB:
    JSR GAFLGS
    BVC SCR1
    JSR WRTOUT
    JSR WATJOB

;; The return of SCRUB.
SCR1:
    RTS

;; Puts TRACK and SECTOR into the active buffer as its link, its first two bytes, and marks the buffer dirty (SDIRTY).
;; In: TRACK = the link's track, SECTOR = the link's sector
;; Out: DIRBUF = the buffer's start, Y = 1
SETLNK:
    JSR SET00
    LDA TRACK
    STA (DIRBUF),Y
    INY
    LDA SECTOR
    STA (DIRBUF),Y
    JMP SDIRTY

;; Reads the active buffer's link into TRACK and SECTOR. The buffer's own pointer is not moved.
;; Out: TRACK = the link's track, SECTOR = the link's sector, DIRBUF = the buffer's start, Y = 1
GETLNK:
    JSR SET00
    LDA (DIRBUF),Y
    STA TRACK
    INY
    LDA (DIRBUF),Y
    STA SECTOR
    RTS

;; Makes the active buffer the last block of its file: the link's track is 0 and its sector byte is the channel's
;; next-record place NR less 1, which is the offset of the last byte in use.
;; Out: DIRBUF = the buffer's start, Y = 1
NULLNK:
    JSR SET00
    LDA #0
    STA (DIRBUF),Y
    INY
    LDX LINDX
    LDA NR,X
    TAX
    DEX
    TXA
    STA (DIRBUF),Y
    RTS

;; Points DIRBUF at the start of the active buffer.
;; Out: DIRBUF = the buffer's start, A = 0, Y = 0, X = twice the buffer's number
SET00:
    JSR GETACT
    ASL
    TAX
    LDA BUFTAB+1,X
    STA DIRBUF+1
    LDA #0
    STA DIRBUF
    LDY #0
    RTS

;; Finds the read channel for the secondary address in SA (FNDRCH), ignores whether one was found, and falls into
;; GETHDR.
;; In: SA = the secondary address
CURBLK:
    JSR FNDRCH

;; Reads the block the active buffer holds from its job header into TRACK and SECTOR.
;; Out: TRACK = the block's track, SECTOR = its sector, JOBNUM = the buffer's number
GETHDR:
    JSR GETACT
    STA JOBNUM
    ASL
    TAY
    LDA a:HDRS,Y
    STA TRACK
    LDA a:HDRS+1,Y
    STA SECTOR
    RTS

;; Starts a write of the active buffer to the block at TRACK and SECTOR, through SJ10. The caller waits for the job
;; (WATJOB).
;; In: TRACK = the track, SECTOR = the sector
WRTAB:
    LDA #WRITE
    STA CMD
    BNE SJ10

;; Starts a read of the block at TRACK and SECTOR into the active buffer, through SJ10. The caller waits for the job
;; (WATJOB).
;; In: TRACK = the track, SECTOR = the sector
RDAB:
    LDA #READ
    STA CMD
    BNE SJ10

;; Starts a write of the active buffer to the block its header names, and clears the buffer's dirty bit. It does not
;; test the bit first (SCRUB does); the caller waits (WATJOB).
WRTOUT:
    LDA #WRITE
    STA CMD
    BNE SJ20

;; Starts a read of the active buffer from the block its header names. Nothing in this ROM calls it, as with the 1541
;; DOS it comes from.
RDIN:
    LDA #READ
    STA CMD
    BNE SJ20

;; Starts a write of the channel's side-sector buffer to the block its header names. It sets the command and branches
;; into RDS5. The caller waits (WATJOB).
WRTSS:
    LDA #WRITE
    STA CMD
    BNE RDS5

;; Starts a read of the channel's side-sector buffer from the block its header names. It falls into RDS5.
RDSS:
    LDA #READ

;; Takes the command in A, takes the channel's side-sector buffer into X, and starts the job on it (SJ30). A channel
;; with no side-sector buffer has $FF there, which is negative, so the routine falls on into SJ10 and uses the active
;; buffer instead.
;; In: A = READ or WRITE
RDS5:
    STA CMD
    LDX LINDX
    LDA SS,X
    TAX
    BPL SJ30

;; The tail the block starters share. It sets the active buffer's job header from TRACK and SECTOR (SETHDR) and notes
;; the drive in its LSTJOB entry.
;; In: CMD = the job, TRACK, SECTOR = the block, DRVNUM = the drive
SJ10:
    JSR SETHDR
    JSR GETACT
    TAX
    LDA DRVNUM
    STA LSTJOB,X

;; Clears the active buffer's dirty bit (CDIRTY) and takes the buffer's number into X, then starts the job.
SJ20:
    JSR CDIRTY
    JSR GETACT
    TAX

;; Starts the job in CMD on buffer X with the drive of its last job (SETLJB).
;; In: X = the buffer, CMD = the job
SJ30:
    JMP SETLJB

;; Reads the active buffer's link into TRACK and SECTOR through its pointer, which is left at 2, past the link.
;; Out: TRACK, SECTOR = the link
RDLNK:
    LDA #0
    JSR SETPNT
    JSR GETBYT
    STA TRACK
    JSR GETBYT
    STA SECTOR
    RTS

;; Copies A bytes, counting down, from the start of buffer Y to the start of buffer X. A count of 1 to 129 copies that
;; many bytes; 0 and 130 to 255 copy one, as the loop ends on a test of the negative flag. Its one caller copies 16
;; bytes.
;; In: A = the count, Y = the source buffer's number, X = the destination buffer's number
B0TOB0:
    PHA
    LDA #0
    STA TEMP
    STA TEMP+2
    LDA BUFIND,Y
    STA TEMP+1
    LDA BUFIND,X
    STA TEMP+3
    PLA
    TAY
    DEY
B02:
    LDA (TEMP),Y
    STA (TEMP+2),Y
    DEY
    BPL B02
    RTS

;; Fills buffer A with zeros.
;; In: A = the buffer's number
;; Out: A = 0, Y = 0
CLRBUF:
    TAY
    LDA BUFIND,Y
    STA TEMP+1
    LDA #0
    STA TEMP
    TAY
CB10:
    STA (TEMP),Y
    INY
    BNE CB10
    RTS

;; Points DIRBUF at the start of the channel's side-sector buffer and reads the side sector's own number from its byte
;; 2.
;; Out: A = the side sector's number, DIRBUF = the buffer's start, X = the buffer's number, Y = 2
SSSET:
    LDA #0
    JSR SSDIR
    LDY #2
    LDA (DIRBUF),Y
    RTS

;; Points DIRBUF at byte A of the channel's side-sector buffer.
;; In: A = the offset
;; Out: DIRBUF = the buffer's start plus A, X = the buffer's number
SSDIR:
    STA DIRBUF
    LDX LINDX
    LDA SS,X
    TAX
    LDA BUFIND,X
    STA DIRBUF+1
    RTS

;; Points DIRBUF and the side-sector buffer's own pointer (BUFTAB) at byte A of the buffer.
;; In: A = the offset
;; Out: A = the offset, X = twice the buffer's number
SETSSP:
    PHA
    JSR SSDIR
    PHA
    TXA
    ASL
    TAX
    PLA
    STA BUFTAB+1,X
    PLA
    STA BUFTAB,X
    RTS

;; Puts side sector SSNUM into the side-sector buffer, reading it if it exists and is not there, and points at its
;; entry SSIND. Past the file's end it points at the file's last entry instead (SSEND).
;; In: SSNUM, SSIND = the side sector and the entry wanted
;; Out: overflow = clear when the entry exists and is pointed at, set when it is past the file's end
;; Errors: 67 ILLEGAL TRACK OR SECTOR, when the side sectors' links do not make sense (BREAK).
SSPOS:
    JSR SSTEST
    BMI SSP10
    BVC SSP20
    LDX LINDX
    LDA SS,X
    JSR IBRD
    JSR SSTEST
    BPL SSP20

;; Past the end: points at the last entry (SSEND) and returns with overflow set.
SSP10:
    JSR SSEND
    BIT ER1
    RTS

;; In the file: points at entry SSIND and returns with overflow clear.
SSP20:
    LDA SSIND
    JSR SETSSP
    BIT ER0
    RTS

;; Reads a side sector into buffer A and waits. Its track and sector are at (DIRBUF),Y, and the drive comes from the
;; file type of channel X.
;; In: A = the buffer's number, X = the channel, DIRBUF, Y = where the track and sector are
;; Out: JOBNUM = the buffer
IBRD:
    STA JOBNUM
    LDA #READ
    BNE IBOP

;; Would write a side sector the same way. Nothing in this ROM calls it, and it falls into IBOP.
IBWT:
    STA JOBNUM
    LDA #WRITE

;; Builds the command from the channel's drive and the job in A, puts the track and sector into the buffer's header,
;; and runs the job and waits (DOIT2).
IBOP:
    PHA
    LDA FILTYP,X
    AND #1
    STA DRVNUM
    PLA
    ORA DRVNUM
    STA CMD
    LDA (DIRBUF),Y
    STA TRACK
    INY
    LDA (DIRBUF),Y
    STA SECTOR
    LDA JOBNUM
    JSR SETH
    LDX JOBNUM
    JMP DOIT2

;; Gets the side-sector buffer's pointer, with DIRBUF there.
;; Out: A = the pointer's low byte
GSSPNT:
    LDX LINDX
    LDA SS,X
    JMP GP1

;; The body of the block-count loop: adds NSSP (120, the entries of a whole side sector) to the count in T1 and T2. It
;; falls into SSCALC, which counts X down through it.
;; In: X = the number of side sectors
SCAL1:
    LDA #NSSP
    JSR ADDT12

;; Adds 120 per side sector to the count in T1 and T2, X times, then half of T3 (the entries) and T4 (the side
;; sectors' own blocks): a file's block count. Falls into ADDT12.
;; In: X = the number of side sectors, T1, T2 = the count so far, T3 = the entries' bytes (2 per entry), T4 = the side
;; sectors' blocks
;; Out: T1, T2 = the count
SSCALC:
    DEX
    BPL SCAL1
    LDA T3
    LSR
    JSR ADDT12
    LDA T4

;; Adds A to the two-byte count in T1 and T2.
;; In: A = the amount
;; Out: T1, T2 = the count plus A
ADDT12:
    CLC
    ADC T1
    STA T1
    BCC ADDRTS
    INC T2

;; No carry out of the low byte: returns.
ADDRTS:
    RTS

;; Tests whether entry SSIND of side sector SSNUM is in the buffer and used.
;; In: SSNUM, SSIND = the entry
;; Out: negative = set when the entry is past the file's end, overflow = set when the side sector exists but is not in
;; the buffer
;; The exits are: negative and overflow clear, the entry is in the buffer and used; negative clear and overflow set,
;; the side sector exists but is not in the buffer; negative set, past the end, with overflow clear if the side sector
;; is in the buffer and set if it has no link.
SSTEST:
    JSR SSSET
    CMP SSNUM
    BNE ST20
    LDY SSIND
    LDA (DIRBUF),Y
    BEQ ST10
    BIT ER0
    RTS

;; The side sector is in the buffer but the entry is empty: past the end.
ST10:
    BIT ER2
    RTS

;; Another side sector is wanted: looks for its link in the buffer's table of side sectors (byte 4 on).
ST20:
    LDA SSNUM
    CMP #NSSL
    BCS ST30
    ASL
    TAY
    LDA #4
    STA DIRBUF
    LDA (DIRBUF),Y
    BNE ST40

;; The number is 6 or more, or has no link: past the end.
ST30:
    BIT ER3
    RTS

;; The side sector exists but is not in the buffer.
ST40:
    BIT ER1
    RTS

;; Gets the active buffer of the current channel: BUF0's byte if its top bit is clear, else BUF1's, with the dirty bit
;; (bit 6) taken off.
;; In: LINDX = the channel
;; Out: A = the buffer's number, X = LINDX
GETACT:
    LDX LINDX
    LDA BUF0,X
    BPL GA1
    LDA BUF1,X

;; Takes the dirty bit off.
GA1:
    AND #$BF
    RTS

;; As GETACT, and also notes where the buffer's byte is kept (LBUSED), for writing it back, and its flags: negative
;; and overflow come from the byte's bits 7 and 6, and overflow is the dirty bit.
;; In: LINDX = the channel
;; Out: A = the buffer's number with the dirty bit off, LBUSED = the byte's index, T1 = the byte, overflow = the dirty
;; bit
GAFLGS:
    LDX LINDX
GA2:
    STX LBUSED
    LDA BUF0,X
    BPL GA3
    TXA
    CLC
    ADC #MXCHNS+1
    STA LBUSED
    LDA BUF1,X

;; The buffer number, with the flags taken from the byte's top bits.
GA3:
    STA T1
    AND #$1F
    BIT T1
    RTS

;; Gets the inactive buffer of the current channel, the byte with bit 7 set.
;; Out: A = the byte, zero = set if it has none ($FF), X = LINDX
GETINA:
    LDX LINDX
    LDA BUF0,X
    BMI GI10
    LDA BUF1,X

;; Compares with $FF, the byte for none.
GI10:
    CMP #$FF
    RTS

;; Puts buffer A, with bit 7 set, into the slot the active buffer is not in.
;; In: A = the buffer's number
PUTINA:
    LDX LINDX
    ORA #$80
    LDY BUF0,X
    BPL PI1
    STA BUF0,X
    RTS

;; The first slot is the active one: puts the buffer into the second.
PI1:
    STA BUF1,X
    RTS

;; Moves the channel to its next record. The record number goes up, and if the record starts in the next block the
;; buffers move on (NRBUF). The record's first byte goes into DATA, NR is put past the record, and its last byte is
;; found (SETLST). At the file's end it sets the last-record flag and gives a carriage return. On entry at the label:
;; NXOUT = with A the next record's place and carry set if it is in the next block (POSITN enters here).
;; In: LINDX = the channel
;; Out: DATA = the record's first byte, or CR at the file's end
NXTREC:
    LDA #OVRFLO
    JSR CLRFLG
    LDA #LRF
    JSR TSTFLG
    BNE NXTR40
    LDX LINDX
    INC RECL,X
    BNE NXTR15
    INC RECH,X

;; NR of 0 means there is no next record. Otherwise, if the pointer is at or past NR, the next record starts in the
;; next block, and NRBUF gets that block first.
NXTR15:
    LDX LINDX
    LDA NR,X
    BEQ NXTR45
    JSR GETPNT
    LDX LINDX
    CMP NR,X
    BCC NXTR20
    JSR NRBUF

;; Puts the pointer at the record's start, its first byte into DATA, and reckons the place after it (ADDNR).
NXTR20:
    LDX LINDX
    LDA NR,X
    JSR SETPNT
    LDA (BUFTAB,X)
    STA DATA
    LDA #OVRFLO
    JSR CLRFLG
    JSR ADDNR

;; With A the next record's place and carry set if it is in the next block: in the last block (track link 0) that
;; place is the file's end; otherwise it is stored in NR.
NXOUT:
    PHA
    BCC NXTR30
    LDA #0
    JSR DRDBYT
    BNE NXTR30
    PLA
    CMP #2
    BEQ NXTR50

;; Sets the last-record flag, then falls into NXTR40.
NXTR45:
    LDA #LRF
    JSR SETFLG

;; Sets the channel's last character to its pointer and DATA to a carriage return.
NXTR40:
    JSR GETPRE
    LDA BUFTAB,X
    STA LSTCHR,Y
    LDA #CR
    STA DATA
    RTS

;; The last record ends at the last block's end: its end is found and the next record's place is 0.
NXTR50:
    JSR NXTR35
    LDX LINDX
    LDA #0
    STA NR,X
    RTS

;; Not the end: A comes back, then NXTR35.
NXTR30:
    PLA

;; Puts A into NR and goes on to SETLST. Called with a subroutine call inside the routine, and fallen into.
NXTR35:
    LDX LINDX
    STA NR,X
    JMP SETLST

;; Goes on to the next block of a relative file. It writes the active buffer if it is dirty, swaps to the other
;; buffer, which the read-ahead filled, and reads the block there now if the last job on it was a write. Then it
;; starts reading the block after into the buffer it left; that read-ahead happens only on the clean path.
NRBUF:
    JSR SETDRN
    JSR RDLNK
    JSR GAFLGS
    BVC NRBU50
    JSR WRTOUT
    JSR DBLBUF
    LDA #2
    JSR SETPNT
    JSR TSTWRT
    BNE NRBU20
    JSR RDAB
    JMP WATJOB

;; The buffer is clean: swaps without writing.
NRBU50:
    JSR DBLBUF
    JSR TSTWRT
    BNE NRBU70
    JSR RDAB
    JSR WATJOB

;; Starts reading the following block into the inactive buffer, unless this is the last.
NRBU70:
    JSR RDLNK
    LDA TRACK
    BEQ NRBU20
    JSR DBLBUF
    JSR RDAB
    JSR DBLBUF

;; Done.
NRBU20:
    RTS

;; Puts DATA into the active buffer at its pointer and marks the buffer dirty. At the record's end (NR) it sets the
;; overflow flag, and at the block's end it goes on to NRBUF.
;; In: DATA = the byte
RELPUT:
    JSR SDIRTY
    JSR GETACT
    ASL
    TAX
    LDA DATA
    STA (BUFTAB,X)
    LDY BUFTAB,X
    INY
    BNE RELP05
    LDY LINDX
    LDA a:NR,Y
    BEQ RELP07
RELP06:
    LDY #2

;; The next place (past the link if the block ended): is it the record's end?
RELP05:
    TYA
    LDY LINDX
    CMP a:NR,Y
    BNE RELP10

;; It is: sets the overflow flag.
RELP07:
    LDA #OVRFLO
    JMP SETFLG

;; Moves the pointer on, to NRBUF if it wraps.
RELP10:
    INC BUFTAB,X
    BNE RELP20
    JSR NRBUF

;; Done.
RELP20:
    RTS

;; Takes a byte sent to a relative channel. It puts the byte in the record, adding blocks first past the file's end.
;; At EOI it fills the record's rest with zeros, moves to the next record, and reports 51 RECORD OVERFLOW if it was
;; too long. A byte past the record's end without EOI is dropped.
;; In: DATA = the byte, EOIFLG = 0 at EOI
;; Errors: 51 RECORD OVERFLOW at EOI after a record that was too long, and the errors of ADDREL (52, 50, 67, 72, 71).
WRTREL:
    LDA #LRF+OVRFLO
    JSR TSTFLG
    BNE WR50

;; Puts DATA (RELPUT). Jumped to after the file was extended.
WR10:
    LDA DATA
    JSR RELPUT
WR20:
    LDA EOIFLG
    BEQ WR40
    RTS

;; EOI after an overflow: the overflow error goes into ERWORD.
WR30:
    LDA #OVRFLO
    JSR TSTFLG
    BEQ WR40
    LDA #RECOVF
    STA ERWORD

;; Fills the record's rest (CLREC), moves to the next record (RD40), and reports the error in ERWORD, or OK.
WR40:
    JSR CLREC
    JSR RD40
    LDA ERWORD
    BEQ WR45
    JMP CMDERR

;; No error: OKERR.
WR45:
    JMP OKERR

;; The last-record or overflow flag is set: past the last record, extends the file; otherwise drops the byte.
WR50:
    AND #LRF
    BNE WR60
    LDA EOIFLG
    BEQ WR30
WR51:
    RTS

;; Past the last record: ADDREL, keeping DATA, then clears LRF and goes on to WR10.
WR60:
    LDA DATA
    PHA
    JSR ADDREL
    PLA
    STA DATA
    LDA #LRF
    JSR CLRFLG
    JMP WR10

;; Puts zeros in the rest of the record, until the overflow flag says it is full.
CLREC:
    LDA #OVRFLO
    JSR TSTFLG
    BNE CLR10
    LDA #0
    STA DATA
    JSR RELPUT
    JMP CLREC
CLR10:
    RTS

;; Sets the channel's changed-file flag (DYFILE) and the active buffer's dirty bit.
SDIRTY:
    LDA #DYFILE
    JSR SETFLG
    JSR GAFLGS
    ORA #$40
    LDX LBUSED
    STA BUF0,X
    RTS

;; Clears the active buffer's dirty bit.
CDIRTY:
    JSR GAFLGS
    AND #$BF
    LDX LBUSED
    STA BUF0,X
    RTS

;; Readies a relative channel's next byte in CHNDAT, with EOI on the record's last. At a record's end it readies the
;; next record's first byte; past the file's end it reports 50 RECORD NOT PRESENT. On entry at the label: RD15 = the
;; byte at the active buffer's pointer, readied (POSITN enters here); RD05 = past the end. Errors: 50 RECORD NOT
;; PRESENT, after a carriage return with EOI is readied.
RDREL:
    LDA #LRF
    JSR TSTFLG
    BNE RD05

;; The record is in the file: if the pointer is already at the record's last byte, goes to the next record (RD40);
;; otherwise steps the pointer on, to NRBUF if it wraps.
RD10:
    JSR GETPRE
    LDA BUFTAB,X
    CMP LSTCHR,Y
    BEQ RD40
    INC BUFTAB,X
    BNE RD20
    JSR NRBUF
RD15:
    JSR GETPRE

;; Loads the byte at the pointer.
RD20:
    LDA (BUFTAB,X)

;; Stores it into CHNDAT and marks the channel ready, or ready with EOI if it is the record's last (LSTCHR).
RD25:
    STA CHNDAT,Y
    LDA #RNDRDY
    STA a:CHNRDY,Y
    LDA BUFTAB,X
    CMP LSTCHR,Y
    BEQ RD30
    RTS

;; The record's last byte: EOI.
RD30:
    LDA #RNDEOI
    STA a:CHNRDY,Y
    RTS

;; Moves to the next record (NXTREC) and readies its first byte.
RD40:
    JSR NXTREC
    JSR GETPRE
    LDA DATA
    JMP RD25

;; Past the end: a carriage return with EOI is readied, and 50 RECORD NOT PRESENT is reported. It does not return.
RD05:
    LDX LINDX
    LDA #CR
    STA CHNDAT,X
    LDA #RNDEOI
    STA CHNRDY,X
    LDA #NOREC
    JSR CMDERR

;; Sets the channel's last character, LSTCHR, to the place of the record's last nonzero byte, looking in the next
;; buffer first if the record runs into it. An all-zero record ends at its first byte.
SETLST:
    LDX LINDX
    LDA NR,X
    STA R1
    DEC R1
    CMP #2
    BNE SETL01
    LDA #$FF
    STA R1

;; Takes the record size into R2: the number of bytes to look at. R1, the record's last place (NR less 1, or $FF if
;; the record ends the block), is set before.
SETL01:
    LDA RS,X
    STA R2
    JSR GETPNT
    LDX LINDX
    CMP R1
    BCC SETL10
    BEQ SETL10
    JSR DBLBUF
    JSR FNDLST
    BCC SETL05
    LDX LINDX
    STA LSTCHR,X
    JMP DBLBUF

;; Nothing in the next buffer: looks back from the block's end.
SETL05:
    JSR DBLBUF
    LDA #$FF
    STA R1

;; Looks in the active buffer.
SETL10:
    JSR FNDLST
    BCS SETL40
    JSR GETPNT

;; Stores the place in LSTCHR.
SETL40:
    LDX LINDX
    STA LSTCHR,X
    RTS

;; Looks back from byte R1 of the active buffer, down to byte 2 and for at most R2 bytes, for one that is not zero.
;; In: R1 = the place to start, R2 = how many bytes to look at
;; Out: carry = set if found, with A = its place
FNDLST:
    JSR SET00
    LDY R1

;; Each byte.
FNDL10:
    LDA (DIRBUF),Y
    BNE FNDL20
    DEY
    CPY #2
    BCC FNDL30
    DEC R2
    BNE FNDL10

;; Not found: carry clear.
FNDL30:
    DEC R2
    CLC
    RTS

;; Found: carry set, A = its place.
FNDL20:
    TYA
    SEC
    RTS

;; Finds the file's last side sector from the link table and puts it in the buffer, with SSNUM its number, and SSIND
;; and the pointer at its last entry: the last data block. Errors: 67 ILLEGAL TRACK OR SECTOR (BREAK), when the side
;; sectors' links are not in order.
SSEND:
    JSR SSSET
    STA SSNUM
    LDA #4
    STA DIRBUF
    LDY #SSIOFF-6
    BNE SE20

;; Steps back a link.
SE10:
    DEY
    DEY
    BMI BREAK

;; Tests the link; the first one in use names the last side sector, which is read if it is not the one in the buffer.
SE20:
    LDA (DIRBUF),Y
    BEQ SE10
    TYA
    LSR
    CMP SSNUM
    BEQ SE30
    STA SSNUM
    LDX LINDX
    LDA SS,X
    JSR IBRD

;; Its own link must be 0 (else BREAK); its byte 1, the last used, less 1, is the last entry.
SE30:
    LDY #0
    STY DIRBUF
    LDA (DIRBUF),Y
    BNE BREAK
    INY
    LDA (DIRBUF),Y
    TAY
    DEY
    STY SSIND
    TYA
    JMP SETSSP

;; Ends the command with error 67 ILLEGAL TRACK OR SECTOR: the side sectors do not make sense. It does not return.
BREAK:
    LDA #SYSTS
    JSR CMDER2

; The P (position) command. Sets the channel on the secondary address in the command to the record and byte given,
; through the side sectors. The command buffer holds the secondary address at 1, the record number at 2 and 3 and the
; byte offset at 4. Past the end it reports 50 RECORD NOT PRESENT, and 51 RECORD OVERFLOW for a byte past the record's
; size. Errors: 70 NO CHANNEL, 64 FILE TYPE MISMATCH, 50 RECORD NOT PRESENT, 51 RECORD OVERFLOW, 67 ILLEGAL TRACK OR
; SECTOR.
RECORD:
    JSR CMDSET
    LDA CMDBUF+1
    STA SA
    JSR FNDRCH
    BCC R20
    LDA #NOCHNL
    JSR CMDERR

;; The channel is found (else 70 NO CHANNEL) and its flags are cleared. It must be a relative file, or 64 FILE TYPE
;; MISMATCH.
R20:
    LDA #LRF+OVRFLO
    JSR CLRFLG
    JSR TYPFIL
    BEQ R30
    LDA #MISTYP
    JSR CMDERR

;; A relative file: the drive, record number and ready state are set, then the offset.
R30:
    LDA FILTYP,X
    AND #1
    STA DRVNUM
    LDA CMDBUF+2
    STA RECL,X
    LDA CMDBUF+3
    STA RECH,X
    LDX LINDX
    LDA #RNDRDY
    STA CHNRDY,X
    LDA CMDBUF+4
    BEQ R40
    SEC
    SBC #1
    BEQ R40
    CMP RS,X
    BCC R35
    LDA #RECOVF
    STA ERWORD
    LDA #0
R35:

;; Sets the offset in the record, RECPTR: the command's offset less 1 (0 if it gave none or 1) when that is inside the
;; record, else 0 after 51 RECORD OVERFLOW is noted in ERWORD. Then finds the record and its side sector (FNDREL,
;; SSPOS). The listing labelled this address twice, R35 and R40; it is one address.
R40:
    STA RECPTR
    JSR FNDREL
    JSR SSPOS
    BVC R50
    LDA #LRF
    JSR SETFLG
    JMP RD05

;; In the file: goes to POSITN.
R50:
    JSR POSITN
    LDA #LRF
    JSR TSTFLG
    BEQ R60
    JMP RD05

;; Ends the command (ENDCMD), which reports the error in ERWORD if there is one.
R60:
    JMP ENDCMD

;; With the side sector placed, puts the record's block in the active buffer (POSBUF), the pointer at RELPTR, NR past
;; the record, and the record's first wanted byte readied (RD15). Also reached after ADDREL has extended the file.
;; In: DIRBUF = the side-sector entry for the record's block, RELPTR = the place of the wanted byte in its block,
;; RECPTR = the offset wanted in the record
;; Errors: 67 ILLEGAL TRACK OR SECTOR (BREAK), if the record size is under RECPTR. The code after the jump to RD15 is
;; dead: it would end the command with 51 RECORD OVERFLOW.
POSITN:
    JSR POSBUF
    LDA RELPTR
    JSR SETPNT
    LDX LINDX
    LDA RS,X
    SEC
    SBC RECPTR
    BCS P2
    JMP BREAK

;; The record's end: RELPTR plus the record size less RECPTR, plus 2 if it runs into the next block.
P2:
    CLC
    ADC RELPTR
    BCC P30
    ADC #1
    SEC

;; Goes to NXOUT, then readies the byte at RD15.
P30:
    JSR NXOUT
    JMP RD15
    LDA #RECOVF
    JSR CMDERR

;; Makes the active buffer hold the data block the side-sector pointer names, and the other buffer the block after. If
;; the block is already there nothing is read. If the wanted block is the buffer's next, it swaps buffers and frees
;; the old one, reading nothing after. Otherwise it reads.
;; In: DIRBUF = the side-sector entry (the block's track and sector)
POSBUF:
    LDA DIRBUF
    STA R3
    LDA DIRBUF+1
    STA R4
    JSR BHERE
    BNE P10
    RTS

;; Not in the buffer: writes it if dirty (SCRUB) and takes its link. If that is 0 (the last block) it goes to P80;
;; else, if the block wanted is that link, it swaps and frees the old buffer (FREIAC), reading nothing.
P10:
    JSR SCRUB
    JSR GETLNK
    LDA TRACK
    BEQ P80
    JSR BHERE2
    BNE P75
    JSR DBLBUF
    JMP FREIAC

;; Not the next: frees the inactive buffer (FREIAC)...
P75:
    JSR FREIAC

;; ...and reads the block wanted, and the one after into the other buffer (STRDBL).
P80:
    LDY #0
    LDA (R3),Y
    STA TRACK
    INY
    LDA (R3),Y
    STA SECTOR
    JMP STRDBL

;; Tests whether the active buffer holds the block named at (R3): its header's block (GETHDR), then BHERE2.
;; In: R3 = the address of the track and sector wanted
;; Out: zero = set if it does
BHERE:
    JSR GETHDR

;; Tests whether TRACK and SECTOR are the block named at (R3).
;; In: TRACK, SECTOR, R3 = the address of the track and sector to compare with
;; Out: zero = set if they are the same
BHERE2:
    LDY #0
    LDA (R3),Y
    CMP TRACK
    BEQ BH10
    RTS

;; The track matches: compares the sector.
BH10:
    INY
    LDA (R3),Y
    CMP SECTOR
    RTS

;; Makes the active buffer a block of empty records: zeros after the link, with $FF at each record's start, from NR
;; (where the last record ended in the block before). It leaves NR at the last record's place, or 0 if it ends the
;; block.
NULBUF:
    JSR SET00
    LDY #2
    LDA #0

;; Each byte from 2 to the block's end.
NB10:
    STA (DIRBUF),Y
    INY
    BNE NB10
    JSR ADDNR

;; Each record in the block: $FF at its start (the listing's comment says a carriage return).
NB20:
    STA NR,X
    TAY
    LDA #$FF
    STA (DIRBUF),Y
    JSR ADDNR
    BCC NB20
    BNE NB30
    LDA #0
    STA NR,X

;; Done.
NB30:
    RTS

;; Reckons the next record's place: NR plus the record size; an NR of 0 gives 2.
;; In: LINDX = the channel
;; Out: A = the place, carry = set if that is in the next block, X = LINDX
;; In the next block the place is moved past the link; exactly the block's end gives 2 with zero set.
ADDNR:
    LDX LINDX
    LDA NR,X
    SEC
    BEQ AN05
    CLC
    ADC RS,X
    BCC AN10
    BNE AN05
    LDA #2
    BIT ER00
    RTS

;; In the next block: 2 more, for its link.
AN05:
    ADC #1
    SEC

;; Done.
AN10:
    RTS

;; Extends the file to the record wanted. It counts the blocks and side sectors needed against the free blocks, then
;; adds blocks of empty records, with new side sectors as they fill, writes the BAM, and ends at the record (POSITN).
;; On entry at the label: ADDR1 = with the end found (the C command's relative copy enters here). Errors: 52 FILE TOO
;; LARGE, 50 RECORD NOT PRESENT, 67 ILLEGAL TRACK OR SECTOR (a bad side sector), and 72 DISK FULL and 71 DIR ERROR
;; from allocating a block (NXTTS).
ADDREL:
    JSR SETDRN
    JSR SSEND
    JSR POSBUF
    JSR DBSET
    LDA SSIND
    STA R1
    LDA SSNUM
    STA R0
    LDA #0
    STA R2
    LDA #0
    STA RECPTR
    JSR FNDREL

;; With the end found: counts the free blocks (NUMFRE) and what is needed.
ADDR1:
    JSR NUMFRE
    LDY LINDX
    LDX RS,Y
    DEX
    TXA
    CLC
    ADC RELPTR
    BCC AR10
    INC SSIND
    INC SSIND
    BNE AR10
    INC SSNUM
    LDA #SSIOFF
    STA SSIND

;; The side-sector pointer past the file's last entry.
AR10:
    LDA R1
    CLC
    ADC #2
    JSR SETSSP
    LDA SSNUM
    CMP #NSSL
    BCC AR25

;; 52 FILE TOO LARGE: more than 6 side sectors, or not enough free blocks. It does not return.
AR20:
    LDA #BIGFIL
    JSR CMDERR

;; The entries needed...
AR25:
    LDA SSIND
    SEC
    SBC R1
    BCS AR30
    SBC #SSIOFF-1
    CLC

;; ...and the side sectors, into SSCALC's count; R2 is set if it is one block.
AR30:
    STA T3
    LDA SSNUM
    SBC R0
    STA T4
    LDX #0
    STX T1
    STX T2
    TAX
    JSR SSCALC
    LDA T2
    BNE AR35
    LDX T1
    DEX
    BNE AR35
    INC R2

;; Compares with the free blocks (NBTEMP).
AR35:
    CMP NBTEMP+1
    BCC AR40
    BNE AR20
    LDA NBTEMP
    CMP T1
    BCC AR20

;; Room: NR from the last block's sector link, and a new block linked to it.
AR40:
    LDA #1
    JSR DRDBYT
    CLC
    ADC #1
    LDX LINDX
    STA NR,X
    JSR NXTTS
    JSR SETLNK
    LDA R2
    BNE AR50
    JSR WRTOUT

;; Each new block but the last: in the other buffer, linked to one more new block, filled with empty records.
AR45:
    JSR DBLBUF
    JSR SETHDR
    JSR NXTTS
    JSR SETLNK
    JSR NULBUF
    JMP AR55

;; The last new block: empty records, link ended (NULLNK).
AR50:
    JSR DBLBUF
    JSR SETHDR
    JSR NULBUF
    JSR NULLNK

;; Writes the block and puts its track and sector into the side sector, starting a new side sector (NEWSS) if that one
;; is full.
AR55:
    JSR WRTOUT
    JSR GETLNK
    LDA TRACK
    PHA
    LDA SECTOR
    PHA
    JSR GETHDR
    LDA SECTOR
    PHA
    LDA TRACK
    PHA
    JSR GSSPNT
    TAX
    BNE AR60
    JSR NEWSS
    LDA #SSIOFF
    JSR SETSSP
    INC R0

;; The entry is put (PUTSS); goes on while blocks remain.
AR60:
    PLA
    JSR PUTSS
    PLA
    JSR PUTSS
    PLA
    STA SECTOR
    PLA
    STA TRACK
    BEQ AR65
    LDA R0
    CMP SSNUM
    BNE AR45
    JSR GSSPNT
    CMP SSIND
    BCC AR45
    BEQ AR50

;; Ends the side sector (link 0, its last byte), writes it and the BAM, and finds the record again.
AR65:
    JSR GSSPNT
    PHA
    LDA #0
    JSR SSDIR
    LDA #0
    TAY
    STA (DIRBUF),Y
    INY
    PLA
    SEC
    SBC #1
    STA (DIRBUF),Y
    JSR WRTSS
    JSR WATJOB
    JSR MAPOUT
    JSR FNDREL
    JSR DBLBUF
    JSR SSPOS
    BVS AR70
    JMP POSITN

;; Still not in the file: 50 RECORD NOT PRESENT. It does not return.
AR70:
    LDA #LRF
    JSR SETFLG
    LDA #NOREC
    JSR CMDERR

;; Starts a side sector in a new block. It copies the link table into it, adds itself to the table, writes it, makes
;; it the side-sector buffer, links the old one to it, and adds it to every earlier side sector's table.
NEWSS:
    JSR NXTTS
    JSR DBLBUF
    JSR SCRUB
    JSR GETACT
    PHA
    JSR CLRBUF
    LDX LINDX
    LDA SS,X
    TAY
    PLA
    TAX
    LDA #SSIOFF
    JSR B0TOB0
    LDA #0
    JSR SSDIR
    LDY #2
    LDA (DIRBUF),Y
    PHA
    LDA #0
    JSR SETPNT
    PLA
    CLC
    ADC #1
    STA (DIRBUF),Y
    ASL
    ADC #4
    STA R3
    TAY
    SEC
    SBC #2
    STA R4
    LDA TRACK
    STA R1
    STA (DIRBUF),Y
    INY
    LDA SECTOR
    STA R2
    STA (DIRBUF),Y
    LDY #0
    TYA
    STA (DIRBUF),Y
    INY
    LDA #SSIOFF+1
    STA (DIRBUF),Y
    LDA #SSIOFF
    JSR SETPNT
    JSR WRTAB
    JSR WATJOB

;; Swaps the new side sector in as the channel's side-sector buffer, puts the old one in the active buffer and sets
;; its link to the new block (TRACK, SECTOR). Reached only by falling through.
NS20:
    LDX LINDX
    LDA SS,X
    PHA
    JSR GAFLGS
    LDX LINDX
    STA SS,X
    PLA
    LDX LBUSED
    STA BUF0,X
    LDA #0
    JSR SETPNT
    LDY #0
    LDA TRACK
    STA (DIRBUF),Y
    INY
    LDA SECTOR
    STA (DIRBUF),Y
    JMP NS50

;; The side sector before is read into the active buffer...
NS40:
    JSR GETACT
    LDX LINDX
    JSR IBRD
    LDA #0
    JSR SETPNT

;; ...the new side sector's track and sector are put in its table and written; goes on while earlier ones remain.
NS50:
    DEC R4
    DEC R4
    LDY R3
    LDA R1
    STA (DIRBUF),Y
    INY
    LDA R2
    STA (DIRBUF),Y
    JSR WRTOUT
    JSR WATJOB
    LDY R4
    CPY #3
    BCS NS40
    JMP DBLBUF
