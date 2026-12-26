; COMMODORE 1581 DOS: THE SIDE SECTORS AND THE RELATIVE FILES ($9D8E-$A601)

; As in Dos1541.Relative.asm, with super side sectors for files larger than six side sectors list.

;; Starts a write of the active buffer to the block at TRACK and SECTOR, through SJ10. The caller waits for the job
;; (WATJOB).
;; In: TRACK = the track, SECTOR = the sector
WRTAB:
    LDA #WRTSD_DV
    STA CMD
    BNE SJ10

;; Starts a read of the block at TRACK and SECTOR into the active buffer, through SJ10. The caller waits for the job
;; (WATJOB).
;; In: TRACK = the track, SECTOR = the sector
RDAB:
    LDA #READ_DV
    STA CMD
    BNE SJ10

;; Starts a write of the active buffer to the block its header names, and clears the buffer's dirty bit. It does not
;; test the bit first (SCRUB does); the caller waits (WATJOB). The three instructions after it, the same for a read,
;; are reached by nothing.
WRTOUT:
    LDA #WRTSD_DV
    STA CMD
    BNE SJ20
    LDA #READ_DV
    STA CMD
    BNE SJ20

;; Starts a write of the channel's side-sector buffer to the block its header names. It sets the command and branches
;; into RDS5. The caller waits (WATJOB).
WRTSS:
    LDA #WRTSD_DV
    STA CMD
    BNE RDS5

;; Starts a read of the channel's side-sector buffer from the block its header names. It falls into RDS5.
RDSS:
    LDA #READ_DV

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

;; The tail the block starters share. It sets the active buffer's job header from TRACK and SECTOR (SETHDR) and clears
;; its LSTJOB entry.
;; In: CMD = the job, TRACK, SECTOR = the block
SJ10:
    JSR SETHDR
    JSR GETACT
    TAX
    LDA #0
    STA LSTJOB,X

;; Clears the active buffer's dirty bit (CDIRTY) and takes the buffer's number into X, then starts the job.
SJ20:
    JSR CDIRTY
    JSR GETACT
    TAX

;; Starts the job in CMD on buffer X (SETLJB).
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

;; Reads a side sector into buffer A and waits. Its track and sector are at (DIRBUF),Y. The write version after the
;; branch is reached by nothing.
;; In: A = the buffer's number, DIRBUF, Y = where the track and sector are
;; Out: JOBNUM = the buffer
IBRD:
    STA JOBNUM
    LDA #READ_DV
    BNE IBOP
    STA JOBNUM                      ; retrocore: ignore=unreachable -- nothing comes here, as in the original
    LDA #WRTSD_DV

;; Puts the track and sector into the buffer's header, and runs the job in A and waits (DOIT2).
IBOP:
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

;; The block count of a file with a super side sector, or of the part of one that ADDREL adds, in RESULT: 726 for each
;; whole group (six side sectors and their 720 data blocks), 121 for each whole side sector, and the last one's
;; entries.
;; In: R3 = the groups, T4 = the side sectors, T3 = the entries' bytes (2 per entry)
;; Out: RESULT = the count
SSSCAL:
    JSR ZERRES
    JSR ZERACC
    LDY R3

;; Each group.
SSSCA1:
    DEY
    BMI SSSCA2
    LDX #>726
    LDA #<726
    JSR ADDLIT
    JMP SSSCA1

;; Each side sector.
SSSCA2:
    LDY T4
SSSCA3:
    DEY
    BMI SSSCA4
    LDX #0
    LDA #NSSP+1
    JSR ADDLIT
    JMP SSSCA3

;; Half of T3, the entries.
SSSCA4:
    LDA T3
    LSR
    LDX #0
    JMP ADDLIT

;; Clears ACCUM+1 to ACCUM+3.
;; Out: X = 0
ZERACC:
    LDX #0
    STX ACCUM+1
    STX ACCUM+2
    STX ACCUM+3
    RTS

;; Adds a number to RESULT. ACCUM+3 must be 0.
;; In: A = the number's low byte, X = its high byte
ADDLIT:
    STX ACCUM+2
    STA ACCUM+1
    JMP ADDRES

;; Tests whether entry SSIND of side sector SSNUM is in the buffer and used. With a super side sector, the first side
;; sector of group GRPNUM is read in first. The exits are: negative and overflow clear, the entry is in the buffer and
;; used; negative clear and overflow set, the side sector exists but is not in the buffer; negative set, past the end.
;; In: SSNUM, SSIND = the entry
;; Out: negative = set when the entry is past the file's end, overflow = set when the side sector is not in the
;; buffer: with negative clear it exists, and with negative set it doesn't
SSTEST:
    JSR HUGEREL
    BNE ST50
    LDA GRPNUM
    JSR RDSS1
    BEQ ST50
    BIT ER3
    RTS

;; The side sector in the buffer against SSNUM, then the entry's track.
ST50:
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
    STX LBUSED
    LDA BUF0,X
    BPL GA3
    TXA
    CLC
    ADC #MXCHNS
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
    JMP DBLBUF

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
    LDA NR,Y
    BEQ RELP07
    LDY #2

;; The next place (past the link if the block ended): is it the record's end?
RELP05:
    TYA
    LDY LINDX
    CMP NR,Y
    BNE RELP10

;; It is: sets the overflow flag.
RELP07:
    LDA #OVRFLO
    JMP SETFLG

;; Moves the pointer on. If it wraps, bit 4 of RELSW notes that the channel has moved to another block, which BH10
;; reads, and NRBUF gets the block.
RELP10:
    INC BUFTAB,X
    BNE RELP20
    LDA RELSW
    ORA #BIT4
    STA RELSW
    JMP NRBUF

;; Done.
RELP20:
    RTS

;; Takes a byte sent to a relative channel. It puts the byte in the record, adding blocks first past the file's end.
;; At EOI it fills the record's rest with zeros, moves to the next record, and reports 51 OVERFLOW IN RECORD if it was
;; too long. A byte past the record's end without EOI is dropped.
;; In: DATA = the byte, EOIFLG = 0 at EOI
;; Errors: 51 OVERFLOW IN RECORD at EOI after a record that was too long, and the errors of ADDREL (52, 50, 67, 72,
;; 71).
WRTREL:
    LDA #LRF+OVRFLO
    JSR TSTFLG
    BNE WR50

;; Puts DATA (RELPUT). Jumped to after the file was extended.
WR10:
    LDA DATA
    JSR RELPUT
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
    JSR GETPRE
    LDA BUFTAB,X
    CMP LSTCHR,Y
    BEQ RD40
    INC BUFTAB,X
    BNE RD20
    LDA RELSW
    ORA #BIT4
    STA RELSW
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
    STA CHNRDY,Y
    LDA BUFTAB,X
    CMP LSTCHR,Y
    BEQ RD30
    RTS

;; The record's last byte: EOI.
RD30:
    LDA #RNDEOI
    STA CHNRDY,Y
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
;; and the pointer at its last entry: the last data block. With a super side sector the last group is found first
;; (RDLG). Errors: 67 ILLEGAL TRACK OR SECTOR (BREAK), when the side sectors' links are not in order.
SSEND:
    JSR HUGEREL
    BNE SSEND1
    JSR RDLG

;; From the table's sixth entry back.
SSEND1:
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
    LDA #$67
    JSR CMDER2

; The P (position) command. Sets the channel on the secondary address in the command to the record and byte given,
; through the side sectors. The command buffer holds the secondary address at 1, the record number at 2 and 3 and the
; byte offset at 4. Past the end it reports 50 RECORD NOT PRESENT, and 51 OVERFLOW IN RECORD for a byte past the
; record's size. Errors: 70 NO CHANNEL, 64 FILE TYPE MISMATCH, 50 RECORD NOT PRESENT, 51 OVERFLOW IN RECORD, 67
; ILLEGAL TRACK OR SECTOR.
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

;; A relative file: the record number and ready state are set, then the offset.
R30:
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
    BCC R40
    LDA #RECOVF
    STA ERWORD
    LDA #0

;; Sets the offset in the record, RECPTR: the command's offset less 1 (0 if it gave none or 1) when that is inside the
;; record, else 0 after 51 OVERFLOW IN RECORD is noted in ERWORD. Then finds the record and its side sector (FNDREL,
;; SSPOS).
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
;; RECPTR = the offset wanted in the record Errors: 67 ILLEGAL TRACK OR SECTOR (BREAK), if the record size is under
;; RECPTR. The code after the jump to RD15 is dead: it would end the command with 51 OVERFLOW IN RECORD.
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
;; the block is already there nothing is read. If the other buffer holds the wanted block, it swaps to it, and the
;; block after that, if there is one, is read into the buffer it left. Otherwise it reads both.
;; In: DIRBUF = the side-sector entry (the block's track and sector)
POSBUF:
    LDA DIRBUF
    STA R3
    LDA DIRBUF+1
    STA R4
    JSR BHERE
    BEQ P20
    JSR SCRUB
    JSR GETLNK
    LDA TRACK
    BEQ P80
    JSR DBLBUF
    JSR BHERE
    BNE P80
    JSR GETLNK
    LDA TRACK
    BEQ P20
    JSR DBLBUF
    JSR RDAB
    JMP DBLBUF

;; The block is there.
P20:
    RTS

;; ...and reads the block wanted, and the one after into the other buffer (STRDBL).
P80:
    LDY #0
    LDA (R3),Y
    STA TRACK
    INY
    LDA (R3),Y
    STA SECTOR
    JMP STRDBL

;; Tests whether the active buffer holds the block named at (R3).
;; In: R3 = the address of the track and sector wanted
;; Out: zero = set if it does
BHERE:
    JSR GETHDR
    LDY #0
    LDA (R3),Y
    CMP TRACK
    BEQ BH10
    RTS

;; The track matches: compares the sector. If bit 4 of RELSW is set, the channel has moved on to a new block since the
;; bit was last cleared: the bit is cleared and the answer is no, so the block is read again.
BH10:
    INY
    LDA (R3),Y
    CMP SECTOR
    BNE BH10_RETURN
    LDA RELSW
    AND #BIT4
    BEQ BH10_RETURN
    LDA RELSW
    AND #ALL-BIT4
    STA RELSW
    EOR #BIT4
BH10_RETURN:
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

;; Each record in the block: $FF at its start.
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
    JSR ADRELS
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

;; The side-sector pointer past the file's last entry. A seventh side sector needs a super side sector, where it is
;; the first of the next group.
AR10:
    LDA R1
    CLC
    ADC #2
    JSR SETSSP
    LDA SSNUM
    CMP #NSSL
    BCC AR25
    JSR HUGEREL
    BNE AR20
    STA SSNUM
    INC GRPNUM
    BNE AR25

;; 52 FILE TOO LARGE: more than 6 side sectors without a super side sector, or not enough free blocks. It does not
;; return.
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
    PHA
    JSR HUGEREL
    BEQ ADDBIG
    PLA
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
    BEQ AR34

;; The count with a super side sector: the side sectors past the end are taken modulo 6, borrowing a group.
ADDBIG:
    PLA
    STA T3
    LDA SSNUM
    SBC R0
    BCS ADDBI1
    INC R3
    ADC #6

;; The groups between, and SSSCAL's count of them all. A count of 0 returns.
ADDBI1:
    STA T4
    LDA GRPNUM
    SEC
    SBC R3
    STA R3
    JSR SSSCAL
    LDA RESULT+1
    BNE AR35
    LDX RESULT
    BNE ADDBI2
    RTS
ADDBI2:
    DEX
    BNE AR35

;; One block: R2 set, so that AR40 goes straight to the last.
AR34:
    INC R2

;; Compares with the free blocks (NBTEMP). The low byte compared is T1's, which only the count without a super side
;; sector sets.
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
    JSR HUGEREL
    BNE AR61
    LDA R5
    CMP GRPNUM
    BCC AR45

;; More blocks if this is not yet the side sector and entry wanted.
AR61:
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

;; Finds the file's last block: SSEND, and the block in the active buffer. Its place is kept in R0 (the side sector),
;; R1 (the entry) and, with a super side sector, R3 and R5 (the group). R2 and RECPTR are cleared.
;; Out: A = 0
ADRELS:
    JSR SSEND
    JSR POSBUF
    JSR HUGEREL
    BNE ADREL1
    LDA GRPNUM
    STA R5
    STA R3

;; Without a super side sector there is no group.
ADREL1:
    LDA SSIND
    STA R1
    LDA SSNUM
    STA R0
    LDA #0
    STA R2
    STA RECPTR
    RTS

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
    JSR HUGEREL
    BNE NEWSS1
    JMP NEWSS3

;; The old side sector's first 16 bytes are copied, with the number one higher and the new block in the table at the
;; number's place. R3 = that place, R4 = the one before it.
NEWSS1:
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

;; Its own track and sector are put in the table and into R1 and R2; the link is 0 and the last byte used 17, the end
;; of the first block's entry. It is written.
NEWSS2:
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
;; its link to the new block (TRACK, SECTOR). For the first side sector of a new group (R0 = $FF) the old one is
;; written, the new one's track and sector go into the super side sector at the next group's place, and the group is
;; read back in.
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
    JSR HUGEREL
    BNE NS50
    LDA R0
    CMP #ALL
    BNE NS50
    LDA SECTOR
    PHA
    LDA TRACK
    PHA
    JSR WRTOUT
    JSR WATJOB
    JSR DBLBUF
    JSR RDSSSA
    INC R5
    LDA R5
    ASL
    CLC
    ADC #3
    JSR SETSSP
    PLA
    JSR PUTSS
    PLA
    JSR PUTSS
    JSR WRTSSS
    LDA R5
    PHA
    JMP RDSS1D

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

;; With a super side sector: the sixth side sector of a group ends it.
NEWSS3:
    LDA R0
    CMP #NSSL-1
    BCS NEWSS4
    JMP NEWSS1

;; A new group: its first side sector has number 0 and a table of its own. R0 = $FF notes it.
NEWSS4:
    LDA #ALL
    STA R0
    LDA #0
    JSR SETPNT
    LDY #2
    STA (DIRBUF),Y
    LDX LINDX
    LDA RS,X
    INY
    STA (DIRBUF),Y
    INY
    BEQ NEWSS5                      ; retrocore: ignore=never-taken -- never: Y is 4, as the original has it
    JMP NEWSS2

;; Never reached: Y is 4 at the test before it.
NEWSS5:
    JMP NEWSS1

;; Tells whether relative files have a super side sector, which lists up to 126 groups of six side sectors. Bit 5 of
;; RELSW comes from the disk's BAM (INITDR).
;; Out: zero = set when they have
HUGEREL:
    LDA RELSW
    AND #BIT5
    RTS

;; Reads the channel's super side sector into its side-sector buffer, unless it is there ($FE in SSSGRP).
RDSSS:
    LDX LINDX
    LDA #ALL-1
    CMP SSSGRP,X
    BNE RDSSSA
    RTS

;; The read, even if it is there.
RDSSSA:
    LDA #READ_DV
    .byte SKIP2

;; Writes the channel's side-sector buffer to its super side sector and waits. $FE in SSSGRP then says that the buffer
;; holds it; while the job runs it is $FF, unknown.
WRTSSS:
    LDA #WRTSD_DV
    PHA
    LDX LINDX
    LDA SSSTRK,X
    STA TRACK
    LDA SSSSEC,X
    STA SECTOR
    LDA #ALL
    STA SSSGRP,X
    LDA SS,X
    STA JOBNUM
    JSR SETH
    PLA
    JSR DOJOB
    LDX LINDX
    LDA #ALL-1
    STA SSSGRP,X
    RTS

;; Reads the last group's first side sector: GRPNUM counts down from 90 until the super side sector lists the group.
;; Out: GRPNUM = the last group
RDLG:
    LDA #$5A
    STA GRPNUM
    JSR RDSS1
    BNE RDLG1
    RTS

;; The next group down.
RDLG1:
    DEC GRPNUM
    LDA GRPNUM
    JSR RDSS1C
    BNE RDLG1
    RTS

;; Reads the first side sector of a group into the channel's side-sector buffer, unless SSSGRP says that one of the
;; group's is there.
;; In: A = the group
;; Out: zero = set when the group exists, clear when there is no such group, with A = $FF
RDSS1:
    LDX LINDX
    CMP SSSGRP,X
    BNE RDSS1A
    RTS

;; The super side sector first.
RDSS1A:
    PHA
    JSR RDSSS

;; With the super side sector in the buffer and the group on the stack: DIRBUF at the list of groups, from byte 3.
RDSS1D:
    LDA #3
    JSR SSDIR
    PLA

;; The group's entry; track 0 is no group.
;; In: A = the group
RDSS1C:
    TAX
    ASL
    TAY
    LDA (DIRBUF),Y
    BNE RDSS1B
    ORA #ALL
    RTS

;; Reads the side sector, and notes the group in SSSGRP.
RDSS1B:
    STA TRACK
    INY
    LDA (DIRBUF),Y
    STA SECTOR
    TXA
    PHA
    LDA #ALL
    LDX LINDX
    STA SSSGRP,X
    LDA SS,X
    STA JOBNUM
    JSR SETH
    LDA #READ_DV
    JSR DOJOB
    LDX LINDX
    PLA
    STA SSSGRP,X
    LDA #0
    RTS
