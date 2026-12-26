; COMMODORE 1581 DOS: CHANNELS, BUFFERS, THE JOB QUEUE, OPEN AND CLOSE ($8E0D-$9D8D)

; As in Dos1541.Files.asm, with the 1581's track cache under the job queue.

;; Relative, or reading: swaps the buffers and reads the linked block into the new active buffer.
DBL05:
    LDX LINDX
    LDA BUF0,X
    EOR #$80
    STA BUF0,X
    LDA BUF1,X
    EOR #$80
    STA BUF1,X
    JSR RDAB

;; Puts the saved track and sector back.
DBL08:
    PLA
    STA SECTOR
    PLA
    STA TRACK
    JMP DBL20

;; No link: TRACK and SECTOR back, and the swap alone.
DBL10:
    PLA
    STA SECTOR
    PLA
    STA TRACK

;; Swaps the two buffers.
DBL15:
    JSR TGLBUF

;; Waits for the active buffer's job.
DBL20:
    JSR GETACT
    TAX
    JMP WATJOB

;; Error 70, NO CHANNEL (DBSET comes here too).
DBL30:
    LDA #NOCHNL
    JMP CMDERR

;; Marks the current channel as used and gives it an inactive buffer if it has none: DBLBUF without the swap. Relative
;; files use it when blocks are added.
;; In: LINDX = the channel
;; Errors: error 70, NOCHNL, when no buffer is free.
DBSET:
    JSR LRUUPD
    JSR GETINA
    BNE DBS10
    JSR GETBUF
    BMI DBL30
    JMP PUTINA
DBS10:
    RTS

;; Swaps which of the current channel's two buffers is the active one, by flipping the inactive flag, bit 7, of both
;; buffer numbers.
;; In: LINDX = the channel
;; Out: X = the channel
;; Uses: A
TGLBUF:
    LDX LINDX
    LDA BUF0,X
    EOR #$80
    STA BUF0,X
    LDA BUF1,X
    EOR #$80
    STA BUF1,X
    RTS

;; Takes a byte for the internal write channel, secondary address 18 (IWSA), and turns the drive's LED on. A relative
;; file's overflow flag is cleared first, which the copy command relies on.
;; In: DATA = the byte
;; Uses: A, X, Y, SA, LINDX
PIBYTE:
    LDX #IWSA
    STX SA
    JSR FNDWCH
    JSR SETLDS
    JSR TYPFIL
    BCC PBYTE
    LDA #OVRFLO
    JSR CLRFLG

;; Goes on to the command or file path of PUT, by secondary address.
PBYTE:
    LDA SA
    CMP #15
    BEQ L42
    BNE L40

; Takes the byte the bus has received for the current secondary address. Bytes for secondary address 15, and those of
; a name after an OPEN (bit 7 of ORGSA set), go into the command buffer, until it is full, and the last of them
; (EOIFLG clear) tells the main loop a command is waiting (CMDWAT). Other bytes go into the file: a sequential file's,
; a relative file's record or a direct channel's buffer.
; In: DATA = the byte, ORGSA = the secondary address as the bus received it, EOIFLG = 0 for the last byte
; Uses: A, X, Y, LINDX
PUT:
    LDA ORGSA
    AND #$8F
    CMP #15
    BCS L42

;; A file's byte, by type (PIBYTE enters here).
L40:
    JSR TYPFIL
    BCS L41
    LDA DATA
    JMP WRTBYT

;; Relative: WRTREL, the relative file's byte writer.
L41:
    BNE L46
    JMP WRTREL

;; Direct: stores the byte and makes the next one ready (RNGET2).
L46:
    LDA DATA
    JSR PUTBYT
    LDY LINDX
    JMP RNGET2

;; Into the command buffer, unless it is full (PIBYTE enters here).
L42:
    LDA #CMDCHN
    STA LINDX
    JSR GETPNT
    CMP #<(CMDBUF+CMDLEN+1)
    BEQ L50
    LDA DATA
    JSR PUTBYT

;; EOIFLG is not yet 0: more bytes are to come.
L50:
    LDA EOIFLG
    BEQ L45
    RTS

;; The last byte: CMDWAT is raised, a command is to run.
L45:
    INC CMDWAT
    RTS

;; Stores a byte in the active buffer at its pointer, and moves the pointer on.
;; In: A = the byte
;; Out: zero = set when the pointer wrapped to 0, the buffer being full, X = twice the buffer's number
;; Errors: error 61, FILNOP, when the channel has no active buffer.
PUTBYT:
    PHA
    JSR GETACT
    BPL PUTB1
    PLA
    LDA #FILNOP
    JMP CMDERR

;; Stores the byte on the stack into buffer A (PUTSS, the side sector's writer, enters here).
PUTB1:
    ASL
    TAX
    PLA
    STA (BUFTAB,X)
    INC BUFTAB,X
    RTS

;; I: initializes the disk, as INITDR does, with the default track and sector sizes set first. If INITDR found the
;; disk's auto-boot flag set (bit 6 of DEJAVU), the disk's own program is then loaded and run (CBMBOOT); otherwise
;; ENDCMD.
INTDRV:
    JSR SIMPRS
    JSR PSETDEF
    JSR SETDEF
    JSR INITDR
    BIT DEJAVU
    BVC INTDRV_NO_BOOT
    JMP CBMBOOT
INTDRV_NO_BOOT:
    JMP ENDCMD

;; Tries the disk: has the controller read any header that passes, on the track where the head is (SEEKHD_DV), in a
;; free buffer that is given back at once (FB2 flips its bit). The job's header is set to track DIRTRK, sector 0, for
;; the read that INITDR does next. It also asks whether the disk is write protected, into WPSTAT.
;; Out: A = the job's result code, JOBNUM = the buffer
ITRIAL:
    JSR GETBUF
    STA JOBNUM
    TAX
    JSR FB2
    LDX #0
    STX SECTOR
    LDX DIRTRK
    STX TRACK
    JSR SETH
    LDA #SEEKHD_DV
    JSR DOJOB
    LDX JOBNUM
    PHA
    LDA #DETWP_DV
    JSR STROBE_CONTROLLER
    STA WPSTAT
    PLA
    RTS

;; Initializes the disk: closes the channels, finds the directory track, reads its sector 0 for the directory's first
;; sector and the DOS version, then the BAM for the ID and the disk's flags. Until all of that has worked, bit 7 of
;; DKORAMASK says that the disk is not one of the DOS's. A disk that does not have 512-byte sectors, or whose BAM has
;; not the right version byte and its complement, is left that way (NMF21). The BAM's byte 6 is IOBYTE: bit 7 verifies
;; writes, bit 6 checks CRCs, and bit 5 clear allows super side sectors, which goes into RELSW. The BAM's byte 7 is
;; the auto-boot flag, kept in bit 6 of DEJAVU.
INITDR:
    LDA DEJAVU
    AND #ALL-BIT6
    STA DEJAVU
    LDA DKORAMASK
    ORA #BIT7
    STA DKORAMASK
    JSR CLDCHN
    JSR ITRIAL
    CMP #2
    BCS INITDR_NOT_DOS
    LDA PSECTORSIZ
    CMP #SYSIZ
    BEQ INITDR_READ_BAM
INITDR_NOT_DOS:
    JMP NMF21
INITDR_READ_BAM:
    JSR DOREAD
    LDA JOBNUM
    ASL
    TAX
    LDA #1
    STA BUFTAB,X
    LDA (BUFTAB,X)
    STA DIRST
    LDA #2
    STA BUFTAB,X
    LDA (BUFTAB,X)
    STA DSKVER
    LDA #0
    STA BAM1
    JSR SETBPT
    LDA #0
    STA WPSW
    STA NODRV
    LDY #2
    LDA (BMPNT),Y
    CMP VERNUM
    BNE NMF21
    INY
    LDA (BMPNT),Y
    EOR #$FF
    CMP VERNUM
    BNE NMF21
    LDA DKORAMASK
    AND #ALL-BIT7
    STA DKORAMASK
    LDY #4
    LDA (BMPNT),Y
    STA DSKID
    INY
    LDA (BMPNT),Y
    STA DSKID+1
    INY
    LDA (BMPNT),Y
    STA IOBYTE
    AND #BIT5
    STA RELSW
    INY
    LDA (BMPNT),Y
    BPL NFCALC
    LDA DEJAVU
    ORA #BIT6
    STA DEJAVU

;; Counts the blocks the BAM shows free from STARTRK up to MAXTRK, leaving out the directory track's, into NDBL and
;; NDBH.
;; Out: X = 0
;; Keeps: TRACK
NFCALC:
    LDA TRACK
    PHA
    LDX #0
    STX NDBL
    STX NDBH
    LDX STARTRK
    .byte SKIP1

;; The next track. Its count is the first byte of its entry in the BAM (BAMTRK).
NMF10:
    INX
    STX TRACK
    CPX DIRTRK
    BEQ NMF10
    CPX MAXTRK
    BCS NMF20
    JSR BAMTRK
    LDA (BMPNT),Y
    CLC
    ADC NDBL
    STA NDBL
    BCC NMF10
    INC NDBH
    BNE NMF10

;; TRACK as it was.
NMF20:
    PLA
    STA TRACK
    LDX #0
    RTS

;; Not a disk of the DOS: the directory's first sector and IOBYTE get their usual values, and the rest is cleared.
NMF21:
    LDX #SYSDIRSEC
    STX DIRST
    LDX #SYSIOB
    STX IOBYTE
    LDX #0
    STX RELSW
    STX WPSW
    STX NODRV
    STX NDBL
    STX NDBH
    STX DSKID
    STX DSKID+1
    RTS

;; Reads the block at TRACK and SECTOR into the active buffer, waits for it, and leaves its link in TRACK and SECTOR.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: TRACK = the link's track, 0 for the file's last block, SECTOR = the link's sector
STRRD:
    JSR SETHDR
    JSR RDBUF
    JSR WATJOB
    JSR GETBYT
    STA TRACK
    JSR GETBYT
    STA SECTOR
    RTS

;; Reads a file's block as STRRD does and, when the file goes on, starts the read of its next block into a second
;; buffer. Relative files use it.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: TRACK = the first block's link track, SECTOR = its link sector
STRDBL:
    JSR STRRD
    LDA TRACK
    BNE STR1
    RTS

;; The second buffer, and the read started in it.
STR1:
    JSR DBLBUF
    JSR SETHDR
    JSR RDBUF
    JMP DBLBUF

;; Starts a read job on the active buffer. Its header, the track and sector, is the caller's to set already. The
;; buffer's pointer is zeroed.
;; Out: X = the buffer
RDBUF:
    LDA #READ_DV
    BNE STRTIT

;; Starts a write job on the active buffer. Its header is the caller's to set already. The buffer's pointer is zeroed
;; and, for a channel of a type below relative, the channel's block count goes up. The block goes into the track
;; cache; the controller writes the track to the disk later.
;; Out: X = the buffer
WRTBUF:
    LDA #WRTSD_DV

;; Starts the job in A on the active buffer and zeroes its pointer; for types below relative the channel's block count
;; (NBKL, NBKH) goes up.
;; In: A = the job command
;; Out: X = the buffer
STRTIT:
    STA CMD
    JSR GETACT
    TAX
    JSR SETLJB
    TXA
    PHA
    ASL
    TAX
    LDA #0
    STA BUFTAB,X
    JSR TYPFIL
    CMP #4
    BCS WRTC1
    INC NBKL,X
    BNE WRTC1
    INC NBKH,X

;; Restores X to the buffer and returns.
WRTC1:
    PLA
    TAX
    RTS

;; Finds the channel a secondary address reads: its number goes into LINDX. Secondary address 15 reads the error
;; channel; addresses above 18 are taken modulo 16.
;; In: SA = the secondary address
;; Out: X = the channel, or the address's index in LINTAB when it has none, carry = set when the address has no read
;; channel, clear (with LINDX = the channel) when it has
;; Uses: A
FNDRCH:
    LDA SA
    CMP #MAXSA+1
    BCC FNDC20
    AND #$F

;; Secondary address 15 reads the error channel (secondary address 16).
FNDC20:
    CMP #CMDSA
    BNE FNDC25
    LDA #ERRSA

;; The secondary address's entry in LINTAB: bit 7 is clear for a read channel.
FNDC25:
    TAX
    SEC
    LDA LINTAB,X
    BMI FNDC30
    AND #$F
    STA LINDX
    TAX
    CLC
FNDC30:
    RTS

;; Finds the channel a secondary address writes: bit 7 of its entry in LINTAB marks a write channel, and bit 6 a
;; relative file's, which is written too. Addresses above 18 are taken modulo 16.
;; In: SA = the secondary address
;; Out: X = the channel, or the address's index in LINTAB when it has none, carry = set when the address has no write
;; channel, clear (with LINDX = the channel) when it has
;; Uses: A, Y
FNDWCH:
    LDA SA
    CMP #MAXSA+1
    BCC FNDW13
    AND #$F
FNDW13:
    TAX
    LDA LINTAB,X
    TAY
    ASL
    BCC FNDW15
    BMI FNDW20

;; The channel is found: LINDX = it, carry clear.
FNDW10:
    TYA
    AND #$0F
    STA LINDX
    TAX
    CLC
    RTS
FNDW15:
    BMI FNDW10
FNDW20:
    SEC
    RTS

;; Gets the current channel's file type, and compares it with the relative type.
;; In: LINDX = the channel
;; Out: A = the file type, X = the channel, zero = set for relative, carry = set for relative or above
TYPFIL:
    LDX LINDX
    LDA FILTYP,X
    LSR
    AND #7
    CMP #RELTYP
    RTS

;; Gets the indexes the byte routines use: the active buffer's place in the pointer table, and the channel. The
;; relative files' routines use it too.
;; In: LINDX = the channel
;; Out: X = twice the active buffer's number, Y = the channel
;; Uses: A
GETPRE:
    JSR GETACT
    ASL
    TAX
    LDY LINDX
    RTS

;; Takes the next byte of the active buffer, and moves its pointer on. In a file's last block, whose last byte's place
;; is known (LSTCHR), the pointer goes to 0 after that byte, so the zero flag marks it as the buffer's end does.
;; In: LINDX = the channel
;; Out: A = the byte, zero = set when the pointer reached 0: the buffer's last byte, or the file's, X = twice the
;; buffer's number, Y = the channel
GETBYT:
    LDX LINDX
    LDA BUF0,X
    BPL GETBYT_BUFFER
    LDA BUF1,X
GETBYT_BUFFER:
    AND #$BF
    ASL
    TAX
    LDY LINDX
    LDA LSTCHR,Y
    BEQ GETB1
    LDA (BUFTAB,X)
    PHA
    LDA BUFTAB,X
    CMP LSTCHR,Y
    BNE GETB2
    LDA #$FF
    STA BUFTAB,X

;; Moves the pointer on and returns the byte.
GETB2:
    PLA
    INC BUFTAB,X
    RTS

;; No last byte known: the zero flag is set when the pointer wraps.
GETB1:
    LDA (BUFTAB,X)
    INC BUFTAB,X
    RTS

;; Reads a sequential file's next byte. At a buffer's end the next block becomes the active one and the block after it
;; is started reading; with the file's last byte the channel is marked as ready to send it with EOI.
;; In: LINDX = the channel
;; Out: A = the byte
;; Errors: any a read job's error gives.
RDBYT:
    JSR GETBYT
    BNE RD3
    STA DATA
RD0:
    LDA LSTCHR,Y
    BEQ RD1
    LDA #EOIOUT

;; CHNRDY = A, and the byte returned.
RD01:
    STA CHNRDY,Y
    LDA DATA
    RTS

;; The other buffer becomes the active one.
RD1:
    JSR DBLBUF
    LDA #0
    STA TEMP
    LDX LINDX
    LDA BUF0,X
    BPL RDYPNT
    LDA BUF1,X

;; Its link: track 0 marks the file's last block. Otherwise the block after it is read into the buffer that was just
;; emptied, and the first byte's turn comes next.
RDYPNT:
    AND #$BF
    ASL
    TAX
    LDA BUFTAB+1,X
    STA DIRBUF+1
    LDA TEMP
    STA BUFTAB,X
    STA DIRBUF
    JSR GETBYT
    CMP #0
    BEQ RD4
    STA TRACK
    JSR GETBYT
    STA SECTOR
    JSR DBLBUF
    LDX LINDX
    LDA BUF0,X
    BPL RDYDRV
    LDA BUF1,X
RDYDRV:
    AND #$BF
    TAX
    LDX LINDX
    LDA BUF0,X
    BPL RDYDR1
    LDA BUF1,X

;; The header of that buffer's job = TRACK and SECTOR, and the read starts.
RDYDR1:
    AND #$BF
    ASL
    TAY
    LDA TRACK
    STA a:HDRS,Y
    LDA SECTOR
    STA a:HDRS+1,Y
    JSR RDBUF
    JSR DBLBUF
    LDA DATA

;; Returns.
RD3:
    RTS

;; Link track 0: LSTCHR gets the last byte's place.
RD4:
    JSR GETBYT
    LDY LINDX
    STA LSTCHR,Y
    LDA DATA
    RTS

;; Writes a byte into a file. When the buffer fills, it goes out: a next block is allocated, linked and started
;; writing.
;; In: A = the byte
;; Errors: error 72, DSKFUL, when no block is free.
WRTBYT:
    JSR PUTBYT
    BEQ WRT0
    RTS

;; Allocates the next block, links the full buffer to it, starts its write, and swaps to the other buffer with its
;; pointer at 2 (APPEND enters here).
WRT0:
    JSR NXTTS
    LDA #0
    JSR SETPNT
    LDA TRACK
    JSR PUTBYT
    LDA SECTOR
    JSR PUTBYT
    JSR WRTBUF
    JSR DBLBUF
    JSR SETHDR
    LDA #2
    JMP SETPNT

;; Moves the active buffer's pointer on by A, and DIRBUF with it.
;; In: A = the amount
;; Out: A = the new pointer, X = twice the buffer's number
INCPTR:
    STA TEMP
    JSR GETPNT
    CLC
    ADC TEMP
    STA BUFTAB,X
    STA DIRBUF
    RTS

;; Turns the boot at reset on or off, by bit 7 of DEJAVU. JDEJAVU is its entry for programs in the drive.
;; In: carry = set for on
;; Out: A = the new DEJAVU
VUJADE:
    LDA DEJAVU
    AND #ALL-BIT7
    STA DEJAVU
    LDA #0
    ROR
    ORA DEJAVU
    STA DEJAVU
    RTS

;; Allocates a write channel: GETRCH with carry set.
;; In: A = the number of buffers wanted, 0 to 2
;; Errors: error 70, NOCHNL.
GETWCH:
    SEC
    BCS GETR2

;; Frees the secondary address's old channel and gives it a new one, with the buffers asked for. LINTAB records it,
;; with bit 7 set for a write channel, and the channel's buffer slots are emptied.
;; In: A = the number of buffers wanted, 0 to 2, SA = the secondary address, carry = set for a write channel
;; Out: LINDX = the channel
;; Errors: error 70, NOCHNL, when no channel or buffer is free; the buffers taken are released.
GETRCH:
    CLC

;; Carry set for a write channel (GETWCH enters here).
GETR2:
    PHP
    STA TEMP
    JSR FRECHN
    JSR FNDLNX
    STA LINDX
    LDX SA
    PLP
    BCC GETR55
    ORA #$80

;; The secondary address's entry in LINTAB = the channel.
GETR55:
    STA LINTAB,X
    AND #$3F
    TAY
    LDA #$FF
    STA a:BUF0,Y
    STA a:BUF1,Y
    STA SS,Y
    DEC TEMP
    BMI GETR4
    JSR GETBUF
    BPL GETR5

;; Releases the buffers and gives error 70, NO CHANNEL (OPNRCH and OPNWCH come here without a side-sector buffer).
GBERR:
    JSR RELBUF
    LDA #NOCHNL
    JMP CMDERR

;; The first buffer is the channel's BUF0; the second, if wanted, comes next into BUF1.
GETR5:
    STA a:BUF0,Y
    DEC TEMP
    BMI GETR4
    JSR GETBUF
    BMI GBERR
    STA a:BUF1,Y

;; Returns.
GETR4:
    RTS

;; Frees a secondary address's channel, except for 15's, which is never freed.
;; In: SA = the secondary address
FRECHN:
    LDA SA
    CMP #$F
    BNE FREEIT
    RTS

;; Frees it whatever the address: its entry in LINTAB is cleared, its status set not ready, its buffers released and
;; its place marked free in LINUSE.
FREEIT:
    LDX SA
    LDA LINTAB,X
    CMP #$FF
    BEQ FRE25
    AND #$3F
    STA LINDX
    LDA #$FF
    STA LINTAB,X
    LDX LINDX
    LDA #0
    STA CHNRDY,X
    JSR RELBUF
    LDX LINDX
    LDA #1
REL15:
    DEX
    BMI REL10
    ASL
    BNE REL15
REL10:
    ORA LINUSE
    STA LINUSE

;; Returns.
FRE25:
    RTS

;; Frees the current channel's buffers, its two data buffers and its side sector's, and empties their slots.
;; In: LINDX = the channel
;; Uses: A, X, Y
RELBUF:
    LDX LINDX
    LDA BUF0,X
    CMP #$FF
    BEQ REL1
    PHA
    LDA #$FF
    STA BUF0,X
    PLA
    JSR FREBUF

;; The second buffer.
REL1:
    LDX LINDX
    LDA BUF1,X
    CMP #$FF
    BEQ REL2
    PHA
    LDA #$FF
    STA BUF1,X
    PLA
    JSR FREBUF

;; The side sector's buffer.
REL2:
    LDX LINDX
    LDA SS,X
    CMP #$FF
    BEQ REL3
    PHA
    LDA #$FF
    STA SS,X
    PLA
    JMP FREBUF

;; Returns.
REL3:
    RTS

;; Takes a free buffer (FNDBUF), or steals an inactive one (STLBUF) when none is free. Once the buffer's last job is
;; done its JOBS and LSTJOB entries are cleared, and its pointer is set to 2.
;; Out: A = the buffer's number, X = the same, negative (A = $FF) when there is none
;; Keeps: Y
GETBUF:
    TYA
    PHA
    JSR FNDBUF
    BPL GBF1
    JSR STLBUF
    TAX
    BMI GBF2

;; Waits for the buffer's job, then sets it up.
GBF1:
    LDA JOBS,X
    BMI GBF1
    LDA #0
    STA JOBS,X
    STA LSTJOB,X
    TXA
    ASL
    TAY
    LDA #2
    STA a:BUFTAB,Y

;; Restores Y; A = X.
GBF2:
    PLA
    TAY
    TXA
    RTS

;; Finds the first free buffer in BUFUSE, from buffer 7 down, and marks it used.
;; Out: X = the buffer's number, negative when none is free, A = the same when one is
FNDBUF:
    LDX #7

;; Each buffer's bit.
FB1:
    LDA BUFUSE
    AND BMASK,X
    BEQ FB2
    DEX
    BPL FB1
    RTS

;; Flips the buffer's bit: marks the free one found as used. ITRIAL comes here to give a buffer back.
;; In: X = the buffer
;; Out: A = X
FB2:
    LDA BUFUSE
    EOR BMASK,X
    STA BUFUSE
    TXA
    RTS

;; Frees the current channel's inactive buffer, if it has one. When that is BUF1, the code empties BUF0's slot, the
;; active buffer's, instead: a slip, as the 1571 moves X on first. Nothing calls it here.
;; In: LINDX = the channel
;; Uses: A, X, Y
FREIAC:
    LDX LINDX
    LDA BUF0,X
    BMI FRI10
    LDA BUF1,X
    BPL FREB3
FRI10:
    CMP #$FF
    BEQ FREB3
    PHA
    LDA #$FF
    STA BUF0,X
    PLA

;; Marks a buffer free in BUFUSE, by rotating its eight bits once round, and carry with them, and clearing the
;; buffer's on the way.
;; In: A = the buffer's number
FREBUF:
    AND #$F
    TAY
    INY
    LDX #8
FREB1:
    ROR BUFUSE
    DEY
    BNE FREB2
    CLC

;; Each bit, and carry last.
FREB2:
    DEX
    BPL FREB1

;; Returns; FREIAC ends here when there is nothing to free.
FREB3:
    RTS

;; Frees the channels of secondary addresses 14 down to 1. The NEW command uses it.
;; Uses: A, X, Y, SA, LINDX
CLRCHN:
    LDA #14
    STA SA
CLRC1:
    JSR FRECHN
    DEC SA
    BNE CLRC1
    RTS

;; Frees every channel, of secondary addresses 14 down to 0, whose active buffer's last job has bit 0 clear. The older
;; drives keep the drive number there; all of the 1581's jobs are even numbers, so every channel is freed.
CLDCHN:
    LDA #14
    STA SA

;; The next one's active buffer.
CLSD:
    LDX SA
    LDA LINTAB,X
    CMP #$FF
    BEQ CLD2
    AND #$3F
    STA LINDX
    JSR GETACT
    TAX
    LDA LSTJOB,X
    AND #1
    BNE CLD2
    JSR FRECHN
CLD2:
    DEC SA
    BPL CLSD
    RTS

;; Takes an inactive buffer from a channel, trying the least recently used channels first (LRUTBL). Only a buffer
;; whose job finished without an error, or with code 15 (the older drives' no disk, which this controller doesn't
;; give; its own is 3), is taken; its slot is emptied.
;; Out: A = the buffer's number, negative (A = $FF) when there is none
;; Keeps: T0
STLBUF:
    LDA T0
    PHA
    LDY #0

;; Each channel's first buffer.
STL05:
    LDX LRUTBL,Y
    LDA BUF0,X
    BPL STL10
    CMP #$FF
    BNE STL30

;; Meant for its second buffer, but the step is one too long, as BUF1 is MXCHNS places after BUF0: this is the second
;; buffer of the next channel up.
STL10:
    TXA
    CLC
    ADC #MXCHNS+1
    TAX
    LDA BUF0,X
    BPL STL20
    CMP #$FF
    BNE STL30

;; The next in LRUTBL.
STL20:
    INY
    CPY #MXCHNS-1
    BCC STL05
    LDX #$FF
    BNE STL60

;; An inactive buffer: T0 = its slot.
STL30:
    STX T0
    AND #$3F
    TAX

;; Waits for its job; one with an error is passed over.
STL40:
    LDA JOBS,X
    BMI STL40
    CMP #2
    BCC STL50
    CMP #15
    BEQ STL50
    LDX T0
    CPX #MXCHNS+1
    BCC STL10
    BCS STL20

;; The buffer's slot is cleared.
STL50:
    LDY T0
    LDA #$FF
    STA a:BUF0,Y

;; T0 back; A = the buffer.
STL60:
    PLA
    STA T0
    TXA
    RTS

;; Finds the first free channel in LINUSE and marks it used.
;; Out: A = the channel
;; Errors: error 70, NOCHNL, when all are used.
FNDLNX:
    LDY #0
    LDA #1
FND10:
    BIT LINUSE
    BNE FND30
    INY
    ASL
    BNE FND10
    LDA #NOCHNL
    JMP CMDERR
FND30:
    EOR #$FF
    AND LINUSE
    STA LINUSE
    TYA
    RTS

;; Takes the next byte of a secondary address's read channel, with the drive's LED on. The copy command uses it.
;; In: SA = the secondary address
;; Out: A = the byte
GBYTE:
    JSR FNDRCH
    JSR SETLDS
    JSR GET
    LDX LINDX
    LDA CHNDAT,X
    RTS

; Makes the current channel's next byte ready for the bus to send: CHNDAT gets it and CHNRDY says it is ready. A
; relative file's comes from its record (RDREL), the error channel's from the message, a directory listing's from the
; listing, and a file's from its block, or the direct channel's buffer. After the last byte only a direct channel goes
; on.
; In: LINDX = the channel, SA = the secondary address
GET:
    LDX LINDX
    JSR TYPFIL
    BNE GET00
    JMP RDREL
GET00:
    LDA SA
    CMP #$F
    BEQ GETERC
    LDA CHNRDY,X
    AND #EOISND
    BNE GET1
    JSR TYPFIL
    CMP #DIRTYP
    BNE GET0
    LDA #RNDRDY
    STA CHNRDY,X
    JMP RNDGET

;; The last byte went with EOI: the channel is marked not ready.
GET0:
    LDA #NOTRDY
    STA CHNRDY,X
    RTS

;; Not after EOI: secondary address 0, a load, is the listing or the file; others by type.
GET1:
    LDA SA
    BEQ GET6
    JSR TYPFIL
    CMP #4
    BCC SEQGET

;; A direct channel's next byte; after the last the pointer wraps. The direct type (7) gets here, and a partition
;; opened as a file (type 5); a user channel (type 3) takes SEQGET.
RNDGET:
    JSR GETPRE
    LDA BUFTAB,X
    CMP LSTCHR,Y
    BNE RNGET1
    LDA #0
    STA BUFTAB,X

;; The pointer on, then the byte (the block commands enter here).
RNGET1:
    INC BUFTAB,X

;; The byte at the pointer goes into CHNDAT. At LSTCHR the channel is marked ready with EOI; before it CHNRDY is left
;; as it is (PUT and the block commands enter here).
RNGET2:
    LDA (BUFTAB,X)
    STA CHNDAT,Y
    LDA BUFTAB,X
    CMP LSTCHR,Y
    BNE RNGET3
    LDA #RNDEOI
    STA CHNRDY,Y

;; Returns.
RNGET3:
    RTS

;; A sequential file's byte, through RDBYT.
SEQGET:
    JSR RDBYT

;; The byte in A goes into CHNDAT.
GET3:
    LDX LINDX
    STA CHNDAT,X
    RTS

;; With the directory listing active, the listing's next byte.
GET6:
    LDA DIRLST
    BEQ SEQGET
    JSR GETDIR
    JMP GET3

;; The error channel: after the message's last byte comes a RETURN with EOI, and the error is reset to 00, OK.
GETERC:
    JSR GETPNT
    CMP #<(ERRBUF-1)
    BNE GE10
    LDA DIRBUF+1
    CMP #>ERRBUF
    BNE GE10
    LDA #CR
    STA DATA
    JSR ERROFF
    LDA #0
    JSR ERRTS0
    DEC CB+2
    LDA #EOIOUT
    BNE GE30

;; The message's next byte.
GE10:
    JSR GETBYT
    STA DATA
    BNE GE20

;; The message's last byte went: the pointer goes back before ERRBUF, so a RETURN comes next (the memory-read command
;; enters here).
GE15:
    LDA #<(ERRBUF-1)
    JSR SETPNT
    LDA #>ERRBUF
    STA BUFTAB+1,X

;; The channel is marked ready to talk (the memory-read command enters here).
GE20:
    LDA #RDYTLK

;; Stores CHNRDY and CHNDAT for the error channel.
GE30:
    STA CHNRDY+ERRCHN
    LDA DATA
    STA CHNDAT+ERRCHN
    RTS

;; Moves to the file's next block when the active buffer links to one, through RDBYT.
;; Out: zero = set when there is no next block (only that case is meaningful)
NXTBUF:
    JSR GETACT
    ASL
    TAX
    LDA #0
    STA BUFTAB,X
    LDA (BUFTAB,X)
    BEQ NXTB1
    DEC BUFTAB,X
    JMP RDBYT
NXTB1:
    RTS

;; Reads TRACK and SECTOR into the buffer of JOBNUM, and waits for it.
;; In: JOBNUM = the job, TRACK = the block's track, SECTOR = its sector
DRTRD:
    LDA #READ_DV
    BNE DRT

;; Writes the buffer of JOBNUM to TRACK and SECTOR, and waits for it.
;; In: JOBNUM = the job, TRACK = the block's track, SECTOR = its sector
DRTWRT:
    LDA #WRTSD_DV

;; Runs the job in A with its header set, and waits (DRTRD and DRTWRT enter here).
;; In: A = the job command
DRT:
    STA CMD
    LDA JOBNUM
    JSR SETH
    LDX JOBNUM
    JMP DOIT2

;; Opens the internal read channel, secondary address 17 (IRSA), on TRACK and SECTOR as a file, and sets its pointer
;; to 2.
;; In: TRACK = the first block's track, SECTOR = its sector
OPNIRD:
    LDA #1

;; Opens it as a file of the type in A (the utility loader enters here).
;; In: A = the file type
OPNTYP:
    STA TYPE
    LDA #IRSA
    STA SA
    JSR OPNRCH
    LDA #2
    JMP SETPNT

;; Opens the internal write channel, secondary address 18 (IWSA).
OPNIWR:
    LDA #IWSA
    STA SA
    JMP OPNWCH

;; Adds a block to the directory: allocates the next free sector of the directory track (SECINC is 1 meanwhile), links
;; the current one to it and writes it, then clears the buffer for the new block, whose link is 0 and $FF. Errors: 72
;; = DISK FULL, no sector is free.
NXDRBK:
    JSR CURBLK
    LDA #1
    STA TEMP
    LDA SECINC
    PHA
    LDA #1
    STA SECINC
    JSR NXTDS
    PLA
    STA SECINC
    LDA #0
    JSR SETPNT
    LDA TRACK
    JSR PUTBYT
    LDA SECTOR
    JSR PUTBYT
    JSR WRTBUF
    JSR WATJOB
    LDA #0
    JSR SETPNT

;; Zeros to the buffer's end.
NXDB1:
    JSR PUTBYT
    BNE NXDB1
    JSR PUTBYT
    LDA #$FF
    JMP PUTBYT

;; Sets the active buffer's pointer, and DIRBUF with it.
;; In: A = the pointer
;; Out: A = the pointer, X = twice the buffer's number
SETPNT:
    STA TEMP
    JSR GETACT
    ASL
    TAX
    LDA BUFTAB+1,X
    STA DIRBUF+1
    LDA TEMP
    STA BUFTAB,X
    STA DIRBUF
    RTS

;; Frees the internal read and write channels, secondary addresses 17 and 18.
;; Uses: A, X, Y, SA, LINDX
FREICH:
    LDA #IRSA
    STA SA
    JSR FRECHN
    LDA #IWSA
    STA SA
    JMP FRECHN

;; Sets DIRBUF to the active buffer's pointer.
;; Out: A = its low byte, X = twice the buffer's number
GETPNT:
    JSR GETACT

;; The same for buffer A.
;; In: A = the buffer
GP1:
    ASL
    TAX
    LDA BUFTAB+1,X
    STA DIRBUF+1
    LDA BUFTAB,X
    STA DIRBUF
    RTS

;; Reads a byte of the active buffer, without moving its pointer.
;; In: A = the byte's place in the buffer
;; Out: A = the byte, X = the buffer, Y = 0
DRDBYT:
    STA TEMP+2
    JSR GETACT
    TAX
    LDA BUFIND,X
    STA TEMP+3
    LDY #0
    LDA (TEMP+2),Y
    RTS

;; Sets the default track and sector sizes after a disk change, and clears the change flag. Without a change it does
;; nothing. JINTDSK is its entry for programs in the drive.
INTDSK:
    LDA #BIT0
    BIT WPSW
    BEQ INTDSK_RETURN
    EOR #BIT0
    STA WPSW
    JSR PSETDEF
    JMP SETDEF
INTDSK_RETURN:
    RTS

;; Starts job X with the command in CMD: loads it and falls into SETJOB.
;; In: X = the job, CMD = the command
SETLJB:
    LDA CMD

;; Starts a job, after a check of its header unless bit 6 of JOBRTN says not to. The track must be from 1 to below
;; MAXTRK. For a write the sector must be at most NUMSEC less 1 and the disk of this DOS's version. CMD holds the
;; header's sector while it is checked.
;; In: A = the command, X = the job
;; Out: JOBNUM = the job
SETJOB:
    PHA
    STX JOBNUM
    BIT JOBRTN
    BVS SJB1
    TXA
    ASL
    TAX
    LDA HDRS+1,X
    STA CMD
    LDA HDRS,X
    BEQ TSERR
    CMP MAXTRK
    BCS TSERR
    PLA
    PHA
    CMP #WRTSD_DV
    BNE SJB1
    LDA DSKVER
    CMP VERNUM
    BNE VNERR
    LDA NUMSEC
    CMP CMD
    BEQ TSERR
    BCS SJB1

;; Reports error 66, ILLEGAL TRACK OR SECTOR, for the job's header, which goes into TRACK and SECTOR for the message.
;; It does not return. Errors: error 66, BADTS.
TSERR:
    JSR HED2TS

;; Reports 66 with TRACK and SECTOR as they are; TSCHK branches here.
TSER1:
    LDA #BADTS
    JMP CMDER2

;; Sets TRACK and SECTOR to the header of JOBNUM's job, a track and a sector byte per job.
;; In: JOBNUM = the job
;; Out: TRACK, SECTOR = its header
;; Uses: A, X
HED2TS:
    LDA JOBNUM
    ASL
    TAX
    LDA HDRS,X
    STA TRACK
    LDA HDRS+1,X
    STA SECTOR
    RTS

;; Checks TRACK, from STARTRK to below MAXTRK, and SECTOR, below NUMSEC, and returns if they are good, inside the disk
;; or the current partition.
;; In: TRACK = the block's track, SECTOR = its sector
TSCHK:
    LDA TRACK
    BEQ TSER1
    CMP MAXTRK
    BCS TSER1
    CMP STARTRK
    BCC TSER1
    LDA NUMSEC
    CMP SECTOR
    BEQ TSER1
    BCC TSER1
    RTS

;; Reports error 73 (the disk's DOS version is not this one's) for the job's header. NEW jumps here too. Errors: error
;; 73, CBMV2.
VNERR:
    JSR HED2TS
    LDA #CBMV2
    JMP CMDER2

;; The tail of SETJOB, reached with the command on the stack: puts it in CMD and in the job's last-job entry, and has
;; the controller run it.
;; In: JOBNUM = the job, the stack = the command
SJB1:
    LDX JOBNUM
    PLA
    STA CMD
    STA LSTJOB,X
    JMP STROBE_CONTROLLER

;; Reads the job's sector and waits, by running DOJOB with the read command.
;; In: JOBNUM = the job
DOREAD:
    LDA #READ_DV
    BNE DOJOB

;; Writes the job's sector and waits: DOJOB with the write command.
;; In: JOBNUM = the job
DOWRIT:
    LDA #WRTSD_DV

;; Runs the job command in A for JOBNUM's job and waits for it, through WATJOB.
;; In: A = the command, JOBNUM = the job
;; Out: A = the job's result code
DOJOB:
    LDX JOBNUM

;; Runs command A for job X.
;; In: A = the command, X = the job
DOIT:
    STA CMD

;; Runs CMD again for job X, after a caller has set a new header.
;; In: X = the job, CMD = the command
DOIT2:
    LDA CMD
    JSR SETJOB

;; Waits for job X to finish, recovering from its errors, and then clears JOBRTN.
;; In: X = the job
;; Out: A = the job's result code
WATJOB:
    JSR TSTJOB
    PHA
    LDA #0
    STA JOBRTN
    PLA
    RTS

;; Tests job X's result. Below 2 it has worked. Codes 3 (no disk, or the drive isn't ready) and 8 (write protected)
;; are not tried again, nor are 11 and 15, the older drives' ID mismatch and no disk, which this controller doesn't
;; give; the others go to RECOV.
;; In: X = the job
;; Out: carry = clear, A = the job's result code
TSTJOB:
    JSR TEST_CONTROLLER
    CMP #2
    BCC OK
    CMP #8
    BEQ TJ10
    CMP #11
    BEQ TJ10
    CMP #$3
    BEQ TJ10
    CMP #$F
    BNE RECOV

;; An error that is not retried: returned if bit 7 of XJOBRTN or JOBRTN asks for that, else reported.
TJ10:
    BIT XJOBRTN
    BMI OK
    BIT JOBRTN
    BPL QUIT2

; Carry clear: done.
OK:
    CLC
    RTS

;; Error recovery: tries the job again (DOREC). If that fails, bit 7 of REVCNT says whether the head is not to be
;; restored for more tries.
RECOV:
    TYA
    PHA
    JSR DOREC
    CMP #2
    BCC REC92
    BIT REVCNT
    BPL REC7

;; Recovery failed. The test for a write is left from the older drives: here the byte on the stack is the first tries'
;; result code or, straight from RECOV, the Y kept there.
QUIT:
    PLA
    CMP #WRTSD_DV
    BNE QUIT2
    STA LSTJOB,X

;; Reports the job's code as a DOS error through ERROR, which does not return.
QUIT2:
    LDA #0
    STA JOBRTN
    LDA JOBS,X
    JSR ERROR

;; Returns the error if XJOBRTN or JOBRTN asks; else has the head restored, and tries the job again.
REC7:
    BIT XJOBRTN
    BMI REC95
    BIT JOBRTN
    BMI REC95
    PHA
    LDA #RESTORE_DV
    JSR STROBE_CONTROLLER
    JSR DOREC
    CMP #2
    BCS QUIT

;; The job worked. The byte on the stack is the first tries' result code, not the write command the test looks for, so
;; this goes on to REC95.
REC9:
    PLA
    CMP #WRTSD_DV
    BNE REC95
    STA LSTJOB,X
    JSR DOREC

;; The first tries' result.
REC92:
    CMP #2
    BCS QUIT2

;; Y back; A = the job's code, carry clear.
REC95:
    PLA
    TAY
    LDA JOBS,X
    CLC
    RTS

;; Runs the job's last command again until it works, as often as bits 0 to 5 of REVCNT say, with the error LED's bit
;; set in LEDPRINT meanwhile.
;; In: X = the job
;; Out: A = the job's result code
DOREC:
    LDA REVCNT
    AND #$3F
    TAY

;; Sets the bit and runs the job.
DOREC1:
    LDA LEDPRINT
    ORA #PWR_LED
    STA LEDPRINT
    LDA LSTJOB,X
    JSR STROBE_CONTROLLER
    CMP #2
    BCC DOREC3
    DEY
    BNE DOREC1

;; Clears the bit and returns the code.
DOREC3:
    PHA
    LDA LEDPRINT
    AND #ALL-PWR_LED
    STA LEDPRINT
    PLA
    RTS

;; Sets the active buffer's job header to TRACK and SECTOR.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: X = 0
SETHDR:
    JSR GETACT

;; The same for buffer A.
;; In: A = the buffer
;; Out: X = 0
SETH:
    ASL
    TAY
    LDA TRACK
    STA a:HDRS,Y
    LDA SECTOR
    STA a:HDRS+1,Y
    LDA #0
    TAX
    RTS

;; Runs the controller on whatever jobs are waiting, and gets job X's result.
;; In: X = the job
;; Out: A = the job's result code
TEST_CONTROLLER:
    PHP
    CLI
    JMP BRK_CONTROLLER

;; Puts command A in the queue for job X, has the controller run it, and waits for the result. JSTROBE_CONTROLLER is
;; its entry for programs in the drive.
;; In: A = the command, X = the job
;; Out: A = the job's result code
STROBE_CONTROLLER:
    PHP
    CLI
    STA JOBS,X

;; The BRK takes the DOS into the interrupt handler, which runs the controller (LCC); the NOP is the byte a BRK skips.
;; Bit 7 of the job's entry is clear when it is done.
BRK_CONTROLLER:
    BRK
    NOP
BRK_CONTROLLER_WAIT:
    LDA JOBS,X
    BMI BRK_CONTROLLER_WAIT
    PLP
    LDA JOBS,X
    RTS

;; Writes the directory entry for the file being opened, in the first deleted slot or, when there is none, in a new
;; block: its type, first track and sector, name, side sector and record size. The file name table and the channel
;; then hold its place in the directory.
;; In: TRACK = the file's first block's track, SECTOR = its sector, TYPE = its type, SA = its secondary address, LINDX
;; = its channel
;; Out: ENTSEC, ENTIND = the entry's place, DSEC, DIND = the channel's copy of it
;; Keeps: LINDX, SA
ADDFIL:
    LDA SA
    PHA
    LDA LINDX
    PHA
    LDA SECTOR
    PHA
    LDA TRACK
    PHA
    LDA #IRSA
    STA SA
    JSR CURBLK
    LDA TYPE
    PHA
    LDX JOBNUM
    LDA FILDRV
    EOR LSTJOB,X
    LSR
    BCC AF08
    LDX #1
    STX DELIND
    JSR SRCHST
    BEQ AF15
    BNE AF20

;; The last search's sector is the drive's: its first deleted slot, read in if need be.
AF08:
    LDA DELSEC
    BEQ AF10
    CMP SECTOR
    BEQ AF20
    STA SECTOR
    JSR DRTRD
    JMP AF20

;; The directory track is full: 72 DISK FULL.
AF09:
    LDA #DSKFUL
    JSR CMDERR

;; No deleted slot noted: the search goes on for one.
AF10:
    LDA #1
    STA DELIND
    JSR SEARCH
    BNE AF20

;; None: a new block, its first slot. A sector below SYSDIRSEC, where the disk's name and the BAM are, means that the
;; directory track had no other free.
AF15:
    JSR NXDRBK
    LDA SECTOR
    CMP #SYSDIRSEC
    BCC AF09
    STA DELSEC
    LDA #2
    STA DELIND

;; The entry at DELIND.
AF20:
    LDA DELIND
    JSR SETPNT
    PLA
    STA TYPE
    CMP #RELTYP
    BNE AF25
    ORA #$80

;; The type.
AF25:
    JSR PUTBYT
    PLA
    STA FILTRK
    JSR PUTBYT
    PLA
    STA FILSEC
    JSR PUTBYT
    JSR GETACT
    TAY
    LDA FILTBL
    TAX
    LDA #16
    JSR TRNAME
    LDY #16
    LDA #0

;; The 11 bytes after the name (DIRBUF+16 to +26, the entry's bytes 19 to 29 counted from its type) cleared.
AF30:
    STA (DIRBUF),Y
    INY
    CPY #27
    BCC AF30
    LDA TYPE
    CMP #RELTYP
    BNE AF50
    LDY #16
    LDA TRKSS
    STA (DIRBUF),Y
    INY
    LDA SECSS
    STA (DIRBUF),Y
    INY
    LDA REC
    STA (DIRBUF),Y

;; The sector written; the variables back.
AF50:
    JSR DRTWRT
    PLA
    STA LINDX
    TAX
    PLA
    STA SA
    LDA DELSEC
    STA ENTSEC
    STA DSEC,X
    LDA DELIND
    STA ENTIND
    STA DIND,X
    LDA TYPE
    STA PATTYP
    LDA #0
    STA FILDRV
    RTS

; OPEN, for a secondary address other than 15: takes the name sent, looks it up in the directory and opens a channel
; for it, by the mode and type the name gives. "*" loads the last program, "$" the directory and "#" a direct channel;
; anything else is read, write, replace (with "@"), append or modify. A file opened to read, write, replace or modify
; ends through ENDSAV, the others and append through ENDCMD, but for the directory as a program (LOADIR), which just
; returns.
; In: SA = the secondary address, CMDBUF = the name, as sent
; Errors: error 30, BADSYN, for more than a drive before the colon; error 33, BADFN, for a pattern to write; error 50,
; NOREC, for a record size that differs; error 60, FILOPN, for a file not closed; error 62, FLNTFD, for a file to read
; that is not there; error 63, FLEXST; error 64, MISTYP; and any the directory search or the channel's opening gives.
OPEN:
    LDA SA
    STA TEMPSA
    JSR CMDSET
    STX CMDNUM
    LDX CMDBUF
    LDA TEMPSA
    BNE OP021
    CPX #'*'
    BNE OP021
    LDA PRGTRK
    BEQ OP0415
    STA TRACK
    LDA #0
    STA FILDRV
    LDA #PRGTYP
    STA PATTYP
    LDA PRGSEC
    STA SECTOR
    JSR SETLDS
    JSR OPNRCH
    LDA #PRGTYP+PRGTYP

;; Stores the file type in A, and ends the command.
;; In: A = twice the file type, Y = the channel
ENDRD:
    LDX LINDX
    STA a:FILTYP,Y
    JMP ENDCMD

;; "$": the directory.
OP021:
    CPX #'$'
    BNE OP041
    LDA TEMPSA
    BNE OP04
    JMP LOADIR

;; Not secondary address 0: the directory as a sequential file.
OP04:
    JSR SIMPRS
    LDA DIRTRK
    STA TRACK
    LDA #0
    STA SECTOR
    JSR OPNRCH
    LDA #SEQTYP+SEQTYP
    JMP ENDRD

;; "#": a direct channel (the block command's).
OP041:
    CPX #'#'
    BNE OP042
    JMP OPNBLK

;; No program loaded yet: the disk is initialized, and its first program taken.
OP0415:
    LDA #PRGTYP
    STA TYPFLG
    JSR INITDR

;; The name, after a colon if there is one.
OP042:
    JSR PRSCLN
    BNE OP049
    LDX #0
    BEQ OP20

;; More than a drive before it is error 30, SYNTAX ERROR.
OP049:
    TXA
    BEQ OP10
    LDA #BADSYN
    JMP CMDERR

;; Back to the drive number, if any.
OP10:
    DEY
    BEQ OP20
    DEY

;; The name is parsed into the file name tables and looked up; then the type and mode, if given.
OP20:
    STY FILTBL
    LDA #$8D
    JSR PARSE
    INX
    STX F2CNT
    JSR ONEDRV
    JSR OPTSCH
    JSR FFST
    LDX #0
    STX REC
    STX MODE
    STX TYPE
    INX
    CPX F1CNT
    BCS OP40
    JSR CKTM
    INX
    CPX F1CNT
    BCS OP40
    CPY #RELTYP
    BEQ OP60
    JSR CKTM

;; Secondary address back; secondary address 0 or 1, a load or save, is read or write mode, program type.
OP40:
    LDX TEMPSA
    STX SA
    CPX #2
    BCS OP45
    STX MODE
    LDA TYPE
    BNE OP50
    LDA #PRGTYP
    STA TYPE

;; The type given, else the file's, else sequential.
OP45:
    LDA TYPE
    BNE OP50
    LDA PATTYP
    AND #TYPMSK
    STA TYPE
    LDA FILTRK
    BNE OP50
    LDA #SEQTYP
    STA TYPE

;; Write mode, or read.
OP50:
    LDA MODE
    CMP #WTMODE
    BEQ OP75
    JMP OP90

;; A relative file: its record size follows; one that is not there is opened for writing.
OP60:
    LDY FILTBL,X
    LDA CMDBUF,Y
    STA REC
    LDA FILTRK
    BNE OP40
    LDA #WTMODE
    STA MODE
    BNE OP40

;; A pattern or an existing file needs @; a file not closed has its entry deleted first.
OP75:
    LDA PATTYP
    AND #$80
    TAX
    BNE OP81
    LDA #$20
    BIT PATTYP
    BEQ OP80
    JSR DELDIR
    JMP OPWRIT

;; A closed entry: there, it needs @; not there, it is written.
OP80:
    LDA FILTRK
    BNE OP81
    JMP OPWRIT

;; There: error 63, FILE EXISTS, unless @; for a pattern, error 33.
OP81:
    LDA CMDBUF
    CMP #'@'
    BEQ OP82
    TXA
    BNE OP815
    LDA #FLEXST
    JMP CMDERR

;; Error 33, BADFN (a pattern).
OP815:
    LDA #BADFN
    JMP CMDERR

;; A replace: the new file's chain is opened first, and the old entry keeps its file, marked with bit 5 and with the
;; new chain's start in bytes 26 and 27, until CLSDIR swaps them.
OP82:
    LDA PATTYP
    AND #TYPMSK
    CMP TYPE
    BNE OP115
    CMP #RELTYP
    BEQ OP115
    JSR OPNWCH
    LDA LINDX
    STA WLINDX
    LDA #IRSA
    STA SA
    JSR FNDRCH
    LDA INDEX
    JSR SETPNT
    LDY #0
    LDA (DIRBUF),Y
    ORA #$20
    STA (DIRBUF),Y
    LDY #26
    LDA TRACK
    STA (DIRBUF),Y
    INY
    LDA SECTOR
    STA (DIRBUF),Y
    LDX WLINDX
    LDA ENTSEC
    STA DSEC,X
    LDA ENTIND
    STA DIND,X
    JSR CURBLK
    JSR DRTWRT
    JMP OPFIN

;; Reading: error 62, FILE NOT FOUND, if not there.
OP90:
    LDA FILTRK
    BNE OP100
    LDA #FLNTFD
    JMP CMDERR

;; Unless modifying, a file not closed is error 60, WRITE FILE OPEN.
OP100:
    LDA MODE
    CMP #MDMODE
    BEQ OP110
    LDA #$20
    BIT PATTYP
    BEQ OP110
    LDA #FILOPN
    JMP CMDERR

;; Its type must be the one asked.
OP110:
    LDA PATTYP
    AND #TYPMSK
    CMP TYPE
    BEQ OP120

;; Error 64, FILE TYPE MISMATCH.
OP115:
    LDA #MISTYP
    JMP CMDERR

;; Append (not relative): the entry marked not closed, and written.
OP120:
    LDY #0
    STY F2PTR
    LDX MODE
    CPX #APMODE
    BNE OP125
    CMP #RELTYP
    BEQ OP115
    LDA (DIRBUF),Y
    AND #$4F
    STA (DIRBUF),Y
    LDA SA
    PHA
    LDA #IRSA
    STA SA
    JSR CURBLK
    JSR DRTWRT
    PLA
    STA SA

;; Opens the file for reading; append then goes on to APPEND.
OP125:
    JSR OPREAD
    LDA MODE
    CMP #APMODE
    BNE OPFIN
    JSR APPEND
    JMP ENDCMD

;; Opens a read channel on the file the search found: the side sector and record size from its directory entry, and
;; the entry's place for the channel. A record size given that differs from the entry's is an error.
;; In: DIRBUF = the entry, F2PTR = the name's place in the file name tables, REC = the size asked, 0 for none
;; Errors: error 50, NOREC, when the record size differs.
OPREAD:
    LDY #19
    LDA (DIRBUF),Y
    STA TRKSS
    INY
    LDA (DIRBUF),Y
    STA SECSS
    INY
    LDA (DIRBUF),Y
    LDX REC
    STA REC
    TXA
    BEQ OP130
    CMP REC
    BEQ OP130
    LDA #NOREC
    JSR CMDERR

;; The channel on its first block.
OP130:
    LDX F2PTR
    LDA FILTRK,X
    STA TRACK
    LDA FILSEC,X
    STA SECTOR
    JSR OPNRCH
    LDY LINDX
    LDX F2PTR
    LDA ENTSEC,X
    STA DSEC,Y
    LDA ENTIND,X
    STA DIND,Y
    RTS

;; Opens a write channel, and adds the file's directory entry; it falls into the end of OPEN.
OPWRIT:
    JSR OPNWCH
    JSR ADDFIL

;; A load or save keeps the file's start (PRGTRK, PRGSEC) for "*"; the command ends (OPEN enters here).
OPFIN:
    LDA SA
    CMP #2
    BCS OPF1
    JSR GETHDR
    LDA TRACK
    STA PRGTRK
    LDA SECTOR
    STA PRGSEC

;; On to the command's end, ENDSAV.
OPF1:
    JMP ENDSAV

;; Reads one parameter of the name, after its first, as a mode letter (R, W, A, M) or a file type letter, and sets
;; MODE or TYPE if it is one.
;; In: X = the parameter's place in the file name tables
;; Uses: A, Y
CKTM:
    LDY FILTBL,X
    LDA CMDBUF,Y
    LDY #NMODES
CKM1:
    DEY
    BMI CKM2
    CMP MODLST,Y
    BNE CKM1
    STY MODE

;; Then the types.
CKM2:
    LDY #NTYPES
CKT1:
    DEY
    BMI CKT2
    CMP TPLST,Y
    BNE CKT1
    STY TYPE

;; Returns.
CKT2:
    RTS

; Prepares to append to a file: reads on to its last block, then turns the channel into a write channel at the file's
; end, in a new block if the last is full. Errors: any a read job's error gives.
APPEND:
    JSR GCBYTE
    LDA #LRF
    JSR TSTFLG
    BEQ APPEND
    JSR RDLNK
    LDX SECTOR
    INX
    TXA
    BNE AP30
    JSR WRT0
    LDA #2

;; The pointer; CHNRDY ready to listen, LINTAB marked for writing.
AP30:
    JSR SETPNT
    LDX LINDX
    LDA #RDYLST
    STA CHNRDY,X
    LDA #$80
    ORA LINDX
    LDX SA
    STA LINTAB,X
    RTS

;; Opens the directory for a load, secondary address 0: parses the pattern ("$", "$0" or "$:name") and starts the
;; listing, leaving its first byte ready.
;; In: CMDBUF = the command, CMDSIZ = its length
LOADIR:
    LDA #LDCMD
    STA CMDNUM
    LDA #0
    LDX CMDSIZ
    DEX
    BEQ LD02
    DEX
    BNE LD03
    LDA CMDBUF+1
    JSR TST0V1
    BMI LD03

;; No name: the pattern "*".
LD02:
    STA FILDRV
    INC F1CNT
    INC F2CNT
    INC FILTBL
    LDA #$80
    STA PATTYP
    LDA #'*'
    STA CMDBUF
    STA CMDBUF+1
    BNE LD10

;; A name, after a colon or not.
LD03:
    JSR PRSCLN
    BNE LD05
    JSR CMDRST
    LDY #3

;; The name is parsed into the file name tables.
LD05:
    DEY
    DEY
    STY FILTBL
    JSR TC35
    JSR FS1SET
    JSR ALLDRS

;; The disk, the header, the first match, the listing.
LD10:
    JSR OPTSCH
    JSR NEWDIR
    JSR FFST
    JSR STDIR
    JSR GETBYT
    LDX LINDX
    STA CHNDAT,X
    LDA #4
    STA FILTYP,X
    LDA #0
    STA BUFTAB+CBPTR
    RTS

; CLOSE: closes a secondary address's channel. Address 0 closes the directory listing and the internal channels, 1 the
; internal channels too, and 15 every channel. Addresses 0 and 1 end at FREICH, without ENDCMD; from 2 up the
; command's status is reported at the end, the last error (SCREN1) or the command's end (ENDCMD).
; In: SA = the secondary address
; Errors: any a write channel's last block gives.
CLOSE:
    LDA SA
    BNE CLS10
    LDA #0
    STA DIRLST
    JSR FRECHN

;; The internal channels.
CLS05:
    JMP FREICH

;; Not secondary address 0: secondary address 15 closes every channel; others their own, secondary address 1 the
;; internal ones too.
CLS10:
    CMP #$F
    BEQ CLSALL
    JSR CLSCHN
    LDA SA
    CMP #2
    BCC CLS05
    LDA ERWORD
    BNE CLS15
    JSR MAPOUT
    JMP ENDCMD

;; The last command's error.
CLS15:
    JMP SCREN1

;; Secondary address 15: addresses 14 down to 0, each closed.
CLSALL:
    LDA #14
    STA SA

;; The next one.
CLS20:
    JSR CLSCHN
    DEC SA
    BPL CLS20
    LDA ERWORD
    BNE CLS25
    JSR MAPOUT
    JMP ENDCMD

;; The last command's error.
CLS25:
    JMP SCREN1

;; Closes a secondary address's channel by its type: a direct channel writes the BAM, a relative file goes through its
;; own steps, and a write channel writes its last block and closes its directory entry. The channel is then freed.
;; In: SA = the secondary address
CLSCHN:
    LDX SA
    LDA LINTAB,X
    CMP #$FF
    BNE CLSC28
    RTS

;; The channel, by type.
CLSC28:
    AND #$F
    STA LINDX
    JSR TYPFIL
    CMP #DIRTYP
    BEQ CLSC30
    CMP #RELTYP
    BEQ CLSREL
    JSR FNDWCH
    BCS CLSC31
    JSR CLSWRT
    JSR CLSDIR

;; The BAM is written out, through MAPOUT.
CLSC30:
    JSR MAPOUT

;; The channel is then freed.
CLSC31:
    JMP FRECHN

;; A relative file: its record written, its last side sector found, and the block count worked out from it by SSCALC,
;; or by CLSBIG with a super side sector.
CLSREL:
    JSR SCRUB
    JSR DBLBUF
    JSR SSEND
    LDX SSNUM
    STX T4
    JSR HUGEREL
    BEQ CLSBIG
    INC T4
    LDA #0
    STA T1
    STA T2
    LDA SSIND
    SEC
    SBC #SSIOFF-2
    STA T3
    JSR SSCALC
    LDX LINDX
    LDA T1
    STA NBKL,X
    LDA T2
    STA NBKH,X

;; A changed file closes its directory entry.
CLSRE1:
    LDA #DYFILE
    JSR TSTFLG
    BEQ CLSR1
    JSR CLSDIR

;; The channel is then freed.
CLSR1:
    JMP FRECHN

;; The block count of a file with a super side sector: SSSCAL's, and 2 more.
CLSBIG:
    LDA SSIND
    SEC
    SBC #SSIOFF-2
    STA T3
    LDA GRPNUM
    STA R3
    JSR SSSCAL
    LDX #0
    LDA #2
    JSR ADDLIT
    LDX LINDX
    LDA RESULT
    STA NBKL,X
    LDA RESULT+1
    STA NBKH,X
    JMP CLSRE1

;; Writes a sequential file's last block: a file with nothing in it gets a RETURN. When the last buffer is empty it
;; counts the block out of NBKL and NBKH and rewrites the previous block's link as 0 and $FF, but does not give the
;; block back: the one WRTBYT allocated stays marked used in the BAM (the same slip as in the 1541's code). The link
;; is set to 0, with the last byte's place, and the block is written and waited for.
;; In: LINDX = the channel
CLSWRT:
    LDX LINDX
    LDA NBKL,X
    ORA NBKH,X
    BNE CLSW10
    JSR GETPNT
    CMP #2
    BNE CLSW10
    LDA #CR
    JSR PUTBYT

;; The buffer's pointer.
CLSW10:
    JSR GETPNT
    CMP #2
    BNE CLSW20
    JSR DBLBUF
    LDX LINDX
    LDA NBKL,X
    BNE CLSW15
    DEC NBKH,X

;; One block fewer.
CLSW15:
    DEC NBKL,X
    LDA #0

;; The last byte's place = pointer - 1.
CLSW20:
    SEC
    SBC #1
    PHA
    LDA #0
    JSR SETPNT
    JSR PUTBYT
    PLA
    JSR PUTBYT
    JSR WRTBUF
    JSR WATJOB
    JMP DBLBUF

;; Closes a written file's directory entry: sets its closed bit and block count. A replace (the entry's replace bit)
;; swaps the new chain in and deletes the old one.
;; In: LINDX = the channel, SA = the secondary address
CLSDIR:
    LDX LINDX
    STX WLINDX
    LDA SA
    PHA
    LDA DSEC,X
    STA SECTOR
    LDA DIND,X
    STA INDEX
    LDA DIRTRK
    STA TRACK
    JSR GETACT
    PHA
    STA JOBNUM
    JSR DRTRD
    LDY #0
    LDA BUFIND,X
    STA R0+1
    LDA INDEX
    STA R0
    LDA (R0),Y
    AND #$20
    BEQ CLSD5
    JSR TYPFIL
    CMP #RELTYP
    BEQ CLSD6
    LDA (R0),Y
    AND #$8F
    STA (R0),Y
    INY
    LDA (R0),Y
    STA TRACK
    STY TEMP+2
    LDY #27
    LDA (R0),Y
    PHA
    DEY
    LDA (R0),Y
    BNE CLSD4
    STA TRACK
    PLA
    STA SECTOR
    LDA #$67
    JSR CMDER2

;; The new chain's start into the entry, bytes 26 and 27 cleared, and the old chain deleted.
CLSD4:
    PHA
    LDA #0
    STA (R0),Y
    INY
    STA (R0),Y
    PLA
    LDY TEMP+2
    STA (R0),Y
    INY
    LDA (R0),Y
    STA SECTOR
    PLA
    STA (R0),Y
    JSR DELFIL
    JMP CLSD6

;; Closed bit set.
CLSD5:
    LDA (R0),Y
    AND #$F
    ORA #$80
    STA (R0),Y

;; The block count, the sector written, SA and LINDX back.
CLSD6:
    LDX WLINDX
    LDY #28
    LDA NBKL,X
    STA (R0),Y
    INY
    LDA NBKH,X
    STA (R0),Y
    PLA
    TAX
    LDA #WRTSD_DV
    JSR DOIT
    PLA
    STA SA
    JMP FNDWCH

;; Opens a read channel with one buffer on TRACK and SECTOR, of file type TYPE; the first block is read and its first
;; byte made ready. If it is also the last block, LSTCHR = its link's sector, the last byte's place. A relative file
;; also gets read-write mode, its record size, its side sector read and its first record.
;; In: TRACK = the first block's track, SECTOR = its sector, TYPE = the type, REC = the record size for a relative
;; file, SA = the secondary address
OPNRCH:
    LDA #1
    JSR GETRCH
    JSR INITP
    LDA TYPE
    PHA
    ASL
    STA FILTYP,X
    JSR STRRD
    LDX LINDX
    LDA TRACK
    BNE OR10
    LDA SECTOR
    STA LSTCHR,X

;; A relative file: read-write mode (bit 6 in LINTAB), the record size, and a buffer for the side sector. Other types
;; go on to OR30.
OR10:
    PLA
    CMP #RELTYP
    BNE OR30
    LDY SA
    LDA a:LINTAB,Y
    ORA #$40
    STA a:LINTAB,Y
    LDA REC
    STA RS,X
    JSR GETBUF
    BPL OR20
    JMP GBERR

;; SS = the buffer; the side sector is read into it.
OR20:
    LDX LINDX
    STA SS,X
    PHA
    JSR HUGEREL
    BEQ OR21
    PLA
    LDY TRKSS
    STY TRACK
    LDY SECSS
    STY SECTOR
    JSR SETH
    JSR RDSS
    JSR WATJOB
    JMP OROW

;; With a super side sector the entry's TRKSS and SECSS are that block's: noted in SSSTRK and SSSSEC, with SSSGRP =
;; $FF, nothing read yet.
OR21:
    PLA
    LDA TRKSS
    STA SSSTRK,X
    LDA SECSS
    STA SSSSEC,X
    LDA #ALL
    STA SSSGRP,X

;; The next record is 2, the first record is set up, and TRACK and SECTOR are put back (OPNWCH enters here for a new
;; relative file).
OROW:
    LDX LINDX
    LDA #2
    STA NR,X
    LDA #0
    JSR SETPNT
    JSR RD40
    JMP GETHDR

;; The first byte into CHNDAT, ready to talk.
OR30:
    JSR RDBYT
    LDX LINDX
    STA CHNDAT,X
    LDA #RDYTLK
    STA CHNRDY,X
    RTS

;; Sets both of the current channel's buffers' pointers to 2, makes its second buffer inactive and clears its block
;; count and last byte's place.
;; In: LINDX = the channel
INITP:
    LDX LINDX
    LDA BUF0,X
    ASL
    BMI INITP0
    TAY
    LDA #2
    STA a:BUFTAB,Y

;; The second buffer.
INITP0:
    LDA BUF1,X
    ORA #$80
    STA BUF1,X
    ASL
    BMI INITP1
    TAY
    LDA #2
    STA a:BUFTAB,Y

;; The counts.
INITP1:
    LDA #0
    STA LSTCHR,X
    STA NBKL,X
    STA NBKH,X
    RTS

;; Opens a write channel with one buffer on the first free block, ready to listen. A relative file also gets its first
;; side sector, and its first block of empty records, written.
;; In: TYPE = the type, REC = the record size for a relative file, SA = the secondary address
OPNWCH:
    JSR INTTS

;; The same on the block in TRACK and SECTOR.
OPNWCH1:
    LDA #1
    JSR GETWCH
    JSR SETHDR
    JSR INITP
    LDX LINDX
    LDA TYPE
    PHA
    ASL
    STA FILTYP,X
    PLA
    CMP #RELTYP
    BEQ OW10
    LDA #RDYLST
    STA CHNRDY,X
    RTS

;; Read-write, its record size, a side-sector buffer.
OW10:
    LDY SA
    LDA a:LINTAB,Y
    AND #$3F
    ORA #$40
    STA a:LINTAB,Y
    LDA REC
    STA RS,X
    JSR GETBUF
    BPL OW20
    JMP GBERR

;; The side sector: its block, its header (link, last byte, number, record size, its own place), the first data block;
;; written; then the super side sector if there is one.
OW20:
    LDX LINDX
    STA SS,X
    JSR CLRBUF
    JSR NXTTS
    LDA TRACK
    STA TRKSS
    LDA SECTOR
    STA SECSS
    LDX LINDX
    LDA SS,X
    JSR SETH
    LDA #0
    JSR SETSSP
    LDA #0
    JSR PUTSS
    LDA #SSIOFF+1
    JSR PUTSS
    LDA #0
    JSR PUTSS
    LDA REC
    JSR PUTSS
    LDA TRACK
    JSR PUTSS
    LDA SECTOR
    JSR PUTSS
    LDA #SSIOFF
    JSR SETSSP
    JSR GETHDR
    LDA TRACK
    JSR PUTSS
    LDA SECTOR
    JSR PUTSS
    JSR WRTSS
    JSR WATJOB
    JSR HUGEREL
    BNE OW21
    JSR OWBREL

;; The first data block, full of empty records, is written, and the BAM.
OW21:
    LDA #2
    JSR SETPNT
    LDX LINDX
    SEC
    LDA #0
    SBC RS,X
    STA NR,X
    JSR NULBUF
    JSR NULLNK
    JSR WRTOUT
    JSR WATJOB
    JSR MAPOUT
    JMP OROW

;; Makes a new relative file's super side sector and writes it: the link is the first side sector's block, byte 2 is
;; $FE, and the first group's entry is that block again. TRKSS and SECSS become the super side sector's place, for the
;; directory entry.
OWBREL:
    LDX LINDX
    LDA SS,X
    JSR CLRBUF
    JSR SETSSP
    LDA TRKSS
    JSR PUTSS
    LDA SECSS
    JSR PUTSS
    LDA #ALL-1
    JSR PUTSS
    LDA TRKSS
    JSR PUTSS
    LDA SECSS
    JSR PUTSS
    JSR NXTTS
    LDX LINDX
    LDA TRACK
    STA SSSTRK,X
    STA TRKSS
    LDA SECTOR
    STA SSSSEC,X
    STA SECSS
    LDA #ALL
    STA SSSGRP,X
    JSR WRTSSS
    JMP GETHDR

;; Puts a byte into the side sector's buffer at its pointer, through PUTB1. The branch after the jump is reached by
;; nothing.
;; In: A = the byte
;; Out: zero = set when the pointer wrapped to 0
PUTSS:
    PHA
    LDX LINDX
    LDA SS,X
    JMP PUTB1
    BCC CLRFLG

;; Sets bits A in the current channel's file type, which holds the relative files' flags.
;; In: A = the bits
;; Uses: A, X
SETFLG:
    LDX LINDX
    ORA FILTYP,X
    BNE CLRF10

;; Clears bits A in the current channel's file type, which holds the relative files' flags.
;; In: A = the bits
;; Uses: A, X
CLRFLG:
    LDX LINDX
    EOR #$FF
    AND FILTYP,X

;; Stores A in the file type (SETFLG ends here).
CLRF10:
    STA FILTYP,X
    RTS

;; Tests bits A of the current channel's file type.
;; In: A = the bits
;; Out: A = the file type ANDed with them, zero = set when they are clear, X = the channel
TSTFLG:
    LDX LINDX
    AND FILTYP,X
    RTS

;; Tests whether the active buffer's last job was a write.
;; Out: zero = set for a write
;; Uses: A, X
TSTWRT:
    JSR GETACT
    TAX
    LDA LSTJOB,X
    AND #ALL-BIT0
    CMP #WRTSD_DV
    RTS

;; Looks for a channel, of secondary address 0 up, that has the directory entry found open: the same drive, and the
;; same directory place.
;; In: ENTFND = the entry's place in the file name tables
;; Out: carry = clear when a channel has it, with Y = the channel, set when none has it
TSTCHN:
    LDX #0

;; Each secondary address.
TSTC20:
    STX TEMP+2
    LDA LINTAB,X
    CMP #$FF
    BNE TSTC40

;; Not it: the next.
TSTC30:
    LDX TEMP+2
    INX
    CPX #MAXSA-2
    BCC TSTC20
    RTS

;; The channel's drive, entry sector and entry index against the entry's.
TSTC40:
    STX TEMP+2
    AND #$3F
    TAY
    LDA a:FILTYP,Y
    AND #1
    STA TEMP+1
    LDX ENTFND
    LDA FILDRV,X
    AND #1
    CMP TEMP+1
    BNE TSTC30
    LDA DSEC,Y
    CMP ENTSEC,X
    BNE TSTC30
    LDA DIND,Y
    CMP ENTIND,X
    BNE TSTC30
    CLC
    RTS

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
