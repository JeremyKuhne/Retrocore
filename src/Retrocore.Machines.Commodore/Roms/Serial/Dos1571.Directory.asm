; COMMODORE 1571 DOS 3.0: THE DIRECTORY, VALIDATE, NEW AND THE BAM ($EC9E-$F258)

; As in Dos1541.Directory.asm, with the second side's BAM.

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
STDIR:
    LDA #0
    STA SA
    LDA #1
    JSR GETRCH
    LDA #0
    JSR SETPNT
    LDX LINDX
    LDA #0
    STA LSTCHR,X
    JSR GETACT
    TAX
    LDA DRVNUM
    STA LSTJOB,X
    LDA #1
    JSR PUTBYT
    LDA #4
    JSR PUTBYT
    LDA #1
    JSR PUTBYT
    JSR PUTBYT
    LDA NBTEMP
    JSR PUTBYT
    LDA #0
    JSR PUTBYT
    JSR MOVBUF
    JSR GETACT
    ASL
    TAX
    DEC BUFTAB,X
    DEC BUFTAB,X
    LDA #0
    JSR PUTBYT

;; Puts the lines of the next entries into the active buffer, until it is full or the entries end. PUTBYT gives zero
;; when it fills the buffer, so a line's last byte, the 0, ends the loop at the end of the eighth line.
DIR1:
    LDA #1
    JSR PUTBYT
    JSR PUTBYT
    JSR GETNAM
    BCC DIR3
    LDA NBTEMP
    JSR PUTBYT
    LDA NBTEMP+1
    JSR PUTBYT
    JSR MOVBUF
    LDA #0
    JSR PUTBYT
    BNE DIR1

;; Makes the filled buffer ready to read: its pointer goes back to 0, the listing is marked active (DIRLST) and the
;; channel is ready to talk (RDYTLK), and A is DATA. The buffer is full or has the end of the listing in it.
DIR10:
    JSR GETACT
    ASL
    TAX
    LDA #0
    STA BUFTAB,X
    LDA #RDYTLK
    LDY LINDX
    STA DIRLST
    STA a:CHNRDY,Y
    LDA DATA
    RTS

;; Puts in the last line, "BLOCKS FREE" with the drive's free blocks as its number, then the program's end, three
;; zeros: the line's own and the zero link that no next line follows. The channel's last byte is the one before the
;; buffer's pointer, so reading stops there, with EOI. Ends in DIR10.
DIR3:
    LDA NBTEMP
    JSR PUTBYT
    LDA NBTEMP+1
    JSR PUTBYT
    JSR MOVBUF
    JSR GETACT
    ASL
    TAX
    DEC BUFTAB,X
    DEC BUFTAB,X
    LDA #0
    JSR PUTBYT
    JSR PUTBYT
    JSR PUTBYT
    JSR GETACT
    ASL
    TAY
    LDA a:BUFTAB,Y
    LDX LINDX
    STA LSTCHR,X
    DEC LSTCHR,X
    JMP DIR10

;; Puts the 27 bytes of the listing line's text, from NAMBUF, into the active buffer.
;; Out: Y = 27
MOVBUF:
    LDY #0

;; Puts each byte.
MOVB1:
    LDA NAMBUF,Y
    JSR PUTBYT
    INY
    CPY #27
    BNE MOVB1
    RTS

;; Gives the listing's next byte, from the active buffer, and when that was the buffer's last, makes the buffer ready
;; for the lines after it. At the end of the last buffer the channel's status becomes EOIOUT, so the byte goes out
;; with EOI; before it, DIR1 refills the buffer, whose pointer has wrapped to 0.
;; Out: A = the byte
GETDIR:
    JSR GETBYT
    BEQ GETD3
    RTS

;; The byte was the buffer's last: if the listing ends in this buffer (LSTCHR is nonzero) the channel's status says
;; the byte is the last, otherwise the next lines are put in.
GETD3:
    STA DATA
    LDY LINDX
    LDA LSTCHR,Y
    BEQ GD1
    LDA #EOIOUT
    STA a:CHNRDY,Y
    LDA DATA
    RTS

;; Puts the next lines in the buffer (DIR1) and gives the byte again.
GD1:
    PHA
    JSR DIR1
    PLA
    RTS

;; The V command: the BAM is rebuilt from the directory. It marks every block free, then used for the directory's own
;; blocks and for each closed file's, and for a relative file's side sectors too. An entry of a file that was never
;; closed is deleted, so its blocks stay free. Then the BAM is written. The command ends by jumping to ENDCMD. The
;; new, empty BAM comes from a patch, which on a double-sided disk in 1571 mode also builds the second side's map. In
;; -03 that patch (PTCH32) also clears byte 3 of the BAM sector for a single-sided disk; in -05 it is PTCH58, which
;; does so only in 1571 mode (through PTCH32A). Errors: 66 ILLEGAL TRACK OR SECTOR for a file's first block, or its
;; first side sector, that is not on the disk.
VERDIR:

;; Another name for VERDIR, at the same address.
VALDAT:
    JSR SIMPRS
    JSR INITDR
    LDA #$40
    STA WBAM
.if REVISION = 3
    JSR PTCH32
.else
    JSR PTCH58
.endif
    LDA #0
    STA DELIND
    JSR SRCHST
    BNE VD25

;; Marks the directory's own chain, which starts with the BAM sector, 18/0, then writes the BAM (SCRBAM) and ends the
;; command.
VD10:
    LDA #0
    STA SECTOR
    LDA DIRTRK
    STA TRACK
    JSR VMKBAM
    LDA #0
    STA WBAM
    JSR SCRBAM
    JMP ENDCMD

;; Marks a closed file's blocks. A relative file's side sectors come first, found by the entry's own pointer to them
;; (bytes 19 and 20); the file's first block's track and sector are kept on the stack meanwhile.
VD15:
    INY
    LDA (DIRBUF),Y
    PHA
    INY
    LDA (DIRBUF),Y
    PHA
    LDY #19
    LDA (DIRBUF),Y
    BEQ VD17
    STA TRACK
    INY
    LDA (DIRBUF),Y
    STA SECTOR
    JSR VMKBAM

;; Marks the file's chain of data blocks.
VD17:
    PLA
    STA SECTOR
    PLA
    STA TRACK
    JSR VMKBAM

;; Goes on to the next entry in use, and finishes (VD10) when there are none.
VD20:
    JSR SRRE
    BEQ VD10

;; Marks a closed file, whose type byte has bit 7 set; deletes the entry of any other.
VD25:
    LDY #0
    LDA (DIRBUF),Y
    BMI VD15
    JSR DELDIR
    JMP VD20

;; Marks as used in the BAM each block of the chain that starts at TRACK and SECTOR, following the links, which it
;; reads through the internal read channel. The first block is checked to be on the disk. A block's link ends the
;; chain with a track of 0. Ends by jumping to FRECHN, which frees the channel again.
;; In: TRACK = the first block's track, SECTOR = its sector
;; Out: TRACK = 0, SECTOR = the last link's second byte
;; Errors: 66 ILLEGAL TRACK OR SECTOR, when the first block is not on the disk.
VMKBAM:
    JSR TSCHK
    JSR WUSED
    JSR OPNIRD

;; Reads the link of the block the channel is at: its first two bytes, the next block's track and sector.
MRK2:
    LDA #0
    JSR SETPNT
    JSR GETBYT
    STA TRACK
    JSR GETBYT
    STA SECTOR
    LDA TRACK
    BNE MRK1
    JMP FRECHN

;; Marks the block the link names and follows the link to it.
MRK1:
    JSR WUSED
    JSR NXTBUF
    JMP MRK2

; The N command: formats a disk and gives it a name, or clears the directory of a disk with the same format. With an
; ID after the name the disk is formatted (every channel is freed and the format routine runs, FORMAT in 1541 mode or
; JFORMAT in 1571 mode, with MAXTRK set to 36 or 71 by the mode). Without one, only the directory is cleared, on a
; disk that has this DOS's format (73 otherwise). Either way a new BAM follows, with the name and ID, the DOS version
; and the format letter. The BAM sector and the directory's first block are marked used, the BAM is written, and an
; empty directory block is written to 18/1. The command ends by jumping to ENDCMD.
; In: CMDBUF = the command, with the drive, the name and the ID
; Errors: 73 when no ID is given and the disk's format is not VERNUM, and the errors of the format routine.
NEW:
    JSR ONEDRV
    LDA FILDRV
    BPL N101
    LDA #BADFN
    JMP CMDERR

;; Takes the drive's number from the command (error 33 if the drive was not given), lights its LED (through PTCH11,
;; which also stores the drive in NODRV), and looks for the ID after the name's comma: with one, the ID goes to DSKID
;; for the drive, the channels are freed, the format runs and the BAM's buffer is cleared (PTCH27, which also sets
;; MAXTRK from the mode).
N101:
    AND #1
    STA DRVNUM
    JSR PTCH11
    LDA DRVNUM
    ASL
    TAX
    LDY FILTBL+1
    CPY CMDSIZ
    BEQ N108
    LDA CMDBUF,Y
    STA DSKID,X
    LDA CMDBUF+1,Y
    STA DSKID+1,X
    JSR CLRCHN
    LDA #1
    STA TRACK
    JSR PATCH7
    JMP PTCH27

;; Where the format patch returns: on to N110.
RTCH27:
    JMP N110

;; No ID: only the directory is cleared, by initializing the drive, and the disk's format must be the DOS's, else
;; error 73.
N108:
    JSR INITDR
    LDX DRVNUM
    LDA DSKVER,X
    CMP VERNUM
    BEQ N110
    JMP VNERR

;; Writes a new BAM and an empty first directory block. The BAM has every block free (PTCH32, which also marks a
;; double-sided disk and builds the second side's map in 1571 mode), the name in the disk label (27 bytes), then the
;; ID, the DOS version and the format letter after it, and the format letter again in the BAM sector's third byte. The
;; BAM sector and the directory's first block are marked used, the BAM is written, and the BAM's buffer is cleared and
;; written to 18/1 as the empty directory block, linked to nothing. The BAM is then read back.
N110:
    JSR PTCH32
    LDA JOBNUM
    TAY
    ASL
    TAX
    LDA DSKNAM
    STA BUFTAB,X
    LDX FILTBL
    LDA #27
    JSR TRNAME
    LDY #$12
    LDX DRVNUM
    LDA VERNUM
    STA DSKVER,X
    TXA
    ASL
    TAX
    LDA DSKID,X
    STA (DIRBUF),Y
    INY
    LDA DSKID+1,X
    STA (DIRBUF),Y
    INY
    INY
    LDA #DOSVER+$30
    STA (DIRBUF),Y
    INY
    LDA VERNUM
    STA (DIRBUF),Y
    LDY #2
    STA (BMPNT),Y
    LDA DIRTRK
    STA TRACK
    JSR USEDTS
    LDA #1
    STA SECTOR
    JSR USEDTS
    JSR SCRBAM
    JSR CLRBAM
    LDY #1
    LDA #$FF
    STA (BMPNT),Y
    JSR DRTWRT
    DEC SECTOR
    JSR INITDR
    JMP ENDCMD

;; Builds a new BAM in the BAM's buffer, with every block of every track free, the link to the directory's first block
;; and no images of its entries. Each track's entry is its count of free sectors, from MAXSEC, and three bytes of bits
;; with one bit set for each of those sectors. Ends by jumping to NFCALC, which counts the free blocks for the drive.
;; In: BMPNT = the BAM's buffer, as SETBPT gives it
;; Errors: those of NFCALC.
NEWMAP:

;; Another name for NEWMAP, at the same address.
NEWMPV:
    JSR CLNBAM
    LDY #0
    LDA #18
    STA (BMPNT),Y
    INY
    TYA
    STA (BMPNT),Y
    INY
    INY
    INY

;; Starts a track's entry, with Y at it: its three bytes of bits cleared, and its count of free sectors stored, from
;; the track, which is Y divided by four.
NM10:
    LDA #0
    STA T0
    STA T1
    STA T2
    TYA
    LSR
    LSR
    JSR MAXSEC
    STA (BMPNT),Y
    INY
    TAX

;; Sets one bit for each of the track's sectors, in the three bytes T0 to T2, low bit first.
NM20:
    SEC
    ROL T0
    ROL T1
    ROL T2
    DEX
    BNE NM20

;; Stores the three bytes of bits after the count, with X from 0 to 2, and goes on to the next track, until the
;; entries end ($90, 35 tracks of four bytes).
NM30:
    LDA T0,X
    STA (BMPNT),Y
    INY
    INX
    CPX #3
    BCC NM30
    CPY #$90
    BCC NM10
    JMP NFCALC

;; Writes the BAM of the drive that the active buffer's last job used, as SCRBAM does.
MAPOUT:
    JSR GETACT
    TAX
    LDA LSTJOB,X

;; Takes the drive number from bit 0 of A into DRVNUM, then falls into SCRBAM.
;; In: A = the drive in bit 0
MO10:
    AND #1
    STA DRVNUM

;; Writes the drive's BAM when it has changed: the track images go back into the BAM's buffer, each track's count is
;; checked against its bits, and the buffer is written. Does nothing when it has not. On the 1571, for a double-sided
;; disk in 1571 mode, a patch (PTCH39) also checks the second side's tracks (CHK_BLK) and the second map is written
;; with the BAM (WRT_BAM). Ends by jumping to WRT_BAM.
;; In: DRVNUM = the drive
;; Errors: 71 DIR ERROR, when a track's count differs from its bits; 70 NO CHANNEL, when the BAM has no buffer.
SCRBAM:
    LDY DRVNUM
    LDA MDIRTY,Y
    BNE SB10
    RTS

;; Clears the drive's flag, finds the BAM's buffer, and puts both of the drive's images back into it.
SB10:
    LDA #0
    STA MDIRTY,Y
    JSR SETBPT
    LDA DRVNUM
    ASL
    PHA
    JSR PUTBAM
    PLA
    CLC
    ADC #1
    JSR PUTBAM
    LDA TRACK
    PHA
    LDA #1
    STA TRACK

;; Checks the count of each track, from 1: its entry is four bytes at the track times four in the buffer.
SB20:
    ASL
    ASL
    STA BMPNT
    JSR PTCH39
    INC TRACK
    LDA TRACK
    CMP MAXTRK
    BCC SB20
    PLA
    STA TRACK
    JMP WRT_BAM

;; Points BMPNT to the start of the drive's BAM buffer, reading the BAM into one if it has none.
;; Out: BMPNT = the buffer, JOBNUM = its number
;; Errors: 70 NO CHANNEL, when the BAM has no buffer and none is free.
SETBPT:
    JSR BAM2A
    TAX
    JSR REDBAM
    LDX JOBNUM
    LDA BUFIND,X
    STA BMPNT+1
    LDA #0
    STA BMPNT
    RTS

;; Copies the drive's count of free blocks into NBTEMP, for the directory listing and the messages.
;; Out: NBTEMP = the count, low byte then high
NUMFRE:
    LDX DRVNUM
    LDA NDBL,X
    STA NBTEMP
    LDA NDBH,X
    STA NBTEMP+1
    RTS

;; Does what FIXBAM does, then frees the block as FRETS does. Nothing calls it.
;; In: TRACK = the block's track, SECTOR = its sector
WFREE:
    JSR FIXBAM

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
FRETS:
    JMP PTCH33

;; The 1541-side half of FRETS, which the patch jumps back to after FREUSE has found the bit.
FRETS2:
    SEC
    BNE FRERTS
    LDA (BMPNT),Y
    ORA BMASK,X
    STA (BMPNT),Y
    JSR DTYBAM
    LDY TEMP
    CLC
    LDA (BMPNT),Y
    ADC #1
    STA (BMPNT),Y
    LDA TRACK
    CMP DIRTRK
    BEQ USE10

;; Adds one to the drive's count of free blocks.
FRE20:
    INC NDBL,X
    BNE FRE10
    INC NDBH,X

;; Returns.
FRE10:

;; Returns.
FRERTS:
    RTS

;; Sets the drive's flag that its BAM has changed.
;; Out: X = DRVNUM
DTYBAM:
    LDX DRVNUM
    LDA #1
    STA MDIRTY,X
    RTS

;; Does what FIXBAM does, then marks the block used as USEDTS does.
;; In: TRACK = the block's track, SECTOR = its sector
WUSED:
    JSR FIXBAM

;; Marks a block used in the BAM, through the patch PTCH34: its bit is cleared, its track's count goes down and, off
;; the directory track, so does the drive's count of free blocks. A block that is used already is left alone. With
;; fewer than three blocks left, whichever block it was, it sets error 72 DISK FULL, which the error channel reports
;; while the command goes on. On the second side (track 36 and up in 1571 mode) the patch marks the second map and
;; does not count track 53. In -03 the check is a compare and a branch in place. In -05 it is the patch PTCH66, which
;; gives the same error and returns with A = 1 in the cases that it reaches.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: zero = set when the block was used already and nothing was done (after a change the flag should not be used)
;; Errors: those of SETBAM; error 72 is set as a message, not ended with.
USEDTS:
    JMP PTCH34

;; Where the patch returns for the first side: ends if the block was used already (BEQ to USERTS), else clears its
;; bit.
RTCH34:
    BEQ USERTS
    LDA (BMPNT),Y
    EOR BMASK,X
    STA (BMPNT),Y
    JSR DTYBAM
    LDY TEMP
    LDA (BMPNT),Y
    SEC
    SBC #1
    STA (BMPNT),Y
    LDA TRACK
    CMP DIRTRK
    BEQ USE20

;; Takes one from the drive's count of free blocks, with a borrow into the high byte.
USE30:
    LDA NDBL,X
    BNE USE10
    DEC NDBH,X

;; Takes one from the drive's count of free blocks, the low byte only: FRETS enters here for the directory track, and
;; does not borrow.
USE10:
    DEC NDBL,X

;; Checks that three or more blocks are free, or sets error 72 DISK FULL.
USE20:
    LDA NDBH,X
    BNE USERTS
    LDA NDBL,X
.if REVISION = 3
    CMP #3
    BCS USERTS
.else
    JMP PTCH66
    NOP
.endif
    LDA #DSKFUL
    JSR ERRMSG

;; Returns.
USERTS:
    RTS

;; Finds where a sector's bit is in the BAM: the track's image is made current (SETBAM), and its byte and bit found.
;; The image's first byte is the track's count, and the bits follow, so the sector's byte is its sector divided by 8,
;; plus 1.
;; In: TRACK = the track, SECTOR = the sector
;; Out: BMPNT = the track's image, Y = the offset in it of the byte with the sector's bit, X = the bit's number, A =
;; the byte masked to that bit: zero set when the sector is used
;; Errors: those of SETBAM. On entry at the label: FREUS3 = takes the image as it is, with BMPNT and TEMP set (GETSEC
;; enters here for each sector of a track).
FREUSE:
    JSR SETBAM
    TYA

;; Takes A as the offset of the track's count into TEMP, and falls into FREUS3.
FREUS2:
    STA TEMP

;; Finds the bit of the sector in SECTOR, in the image that BMPNT is at, whose count is at TEMP.
FREUS3:
    LDA SECTOR
    LSR
    LSR
    LSR
    SEC
    ADC TEMP
    TAY
    LDA SECTOR
    AND #7
    TAX
    LDA (BMPNT),Y
    AND BMASK,X
    RTS

;; The eight single-bit masks, 1 to 128, by the bit's number. The BAM's routines test and flip a sector's bit with
;; them.
BMASK:
    .byte 1,2,4,8,16,32,64,128

;; Writes the BAM now, if a write is pending and writes are not held back, clearing WBAM for it. WBAM's bit 7 says a
;; write is waiting and bit 6 holds it back; a byte of 0, or with only the lower bits, is not a write. When it writes,
;; it ends by jumping to WRT_BAM.
;; Out: WBAM = 0 when it wrote
FIXBAM:
    LDA #$FF
    BIT WBAM
    BEQ FBAM10
    BPL FBAM10
    BVS FBAM10
    LDA #0
    STA WBAM
    JMP WRT_BAM

;; Returns.
FBAM10:
    RTS

;; Clears the BAM's buffer, all 256 bytes, for the N command, through the patch PTCH25 which first points at the
;; buffer (SETBPT) and in 1571 mode clears the second side's map (105 bytes at OVRBUF+$46).
;; Out: BMPNT = the buffer, A = 0, Y = 0
;; Errors: 70 NO CHANNEL, when the BAM has no buffer and none is free.
CLRBAM:
    JMP PTCH25

;; Where the patch returns: clears the buffer.
RTCH25:
    LDY #0
    TYA

;; Clears each byte.
CLB1:
    STA (BMPNT),Y
    INY
    BNE CLB1
    RTS

;; Makes the image of the track's entry current and points BMPNT to it. The drive keeps two images of its BAM's track
;; entries, outside the BAM buffer, four bytes each, and UBAM notes the one used last; when neither has the track,
;; SWAP brings it in. A drive with no disk (NODRV set) goes to the error exit with error 74 in A: in -03 through
;; CMDER3, which sets no message, in -05 through CMDER2, which sets one.
;; In: TRACK = the track, DRVNUM = the drive
;; Out: BMPNT = the track's image, Y = 0, UBAM = the image's number
;; Errors: 70 NO CHANNEL, when the BAM has no buffer and none is free; 74 DRIVE NOT READY (in -05).
SETBAM:
    LDA T0
    PHA
    LDA T1
    PHA
    JMP PTCH52
    NOP

;; Where the patch returns after testing NODRV for the drive: a drive with no disk is an error.
RTCH52:
    BEQ SBM10
    LDA #NODRIV
.if REVISION = 3
    JSR CMDER3
.else
    JSR CMDER2
.endif

;; Finds the BAM's channel index and the drive's two images, T0 and T1 kept for them, and looks for the track among
;; them.
SBM10:
    JSR BAM2A
    STA T0
    TXA
    ASL
    STA T1
    TAX
    LDA TRACK
    CMP TBAM,X
    BEQ SBM30
    INX
    STX T1
    CMP TBAM,X
    BEQ SBM30
    JSR SWAP

;; Notes the image used as the drive's last and points BMPNT to it, the images being four bytes each, and puts T0 and
;; T1 back.
SBM30:
    LDA T1
    LDX DRVNUM
    STA UBAM,X
    ASL
    ASL
    CLC
    ADC #<BAM
    STA BMPNT
    LDA #>BAM
    ADC #0
    STA BMPNT+1
    LDY #0
    PLA
    STA T1
    PLA
    STA T0
    RTS

; Brings the track's four bytes of the BAM into an image, in place of the one used less recently, which goes back to
; the BAM's buffer. The track's bytes in the buffer are cleared as they are taken. Then the buffer is written, unless
; WBAM is not 0, when the write is only marked pending.
; In: TRACK = the track, T0 = the BAM's channel index
; Out: T1 = the image's number, TBAM = the track for it
; Errors: 70 NO CHANNEL, when the BAM has no buffer and none is free.
SWAP:
    LDX T0
    JSR REDBAM
    LDA DRVNUM
    TAX
    ASL
    ORA UBAM,X
    EOR #1
    AND #3
    STA T1
    JSR PUTBAM
    LDA JOBNUM
    ASL
    TAX
    LDA TRACK
    ASL
    ASL
    STA BUFTAB,X
    LDA T1
    ASL
    ASL
    TAY

;; Moves each of the four bytes into the image, clearing it in the buffer.
SWAP3:
    LDA (BUFTAB,X)
    STA BAM,Y
    LDA #0
    STA (BUFTAB,X)
    INC BUFTAB,X
    INY
    TYA
    AND #3
    BNE SWAP3
    LDX T1
    LDA TRACK
    STA TBAM,X
    LDA WBAM
    BNE SWAP4
    JMP WRT_BAM

;; The write is left for later: WBAM's bit 7 is set.
SWAP4:
    ORA #$80
    STA WBAM
    RTS

;; Puts an image back into the BAM's buffer, at its track's place, and empties the image and its track. An image with
;; no track, which is empty, is left alone.
;; In: A = the image's number, 0 to 3, JOBNUM = the BAM's buffer
PUTBAM:
    TAY
    LDA TBAM,Y
    BEQ SWAP2
    PHA
    LDA #0
    STA TBAM,Y
    LDA JOBNUM
    ASL
    TAX
    PLA
    ASL
    ASL
    STA BUFTAB,X
    TYA
    ASL
    ASL
    TAY

;; Moves each of the four bytes into the buffer, clearing it in the image.
SWAP1:
    LDA BAM,Y
    STA (BUFTAB,X)
    LDA #0
    STA BAM,Y
    INC BUFTAB,X
    INY
    TYA
    AND #3
    BNE SWAP1

;; Returns.
SWAP2:
    RTS

;; Forgets the drive's two images: their tracks are cleared, so nothing is put back for them.
;; In: DRVNUM = the drive
CLNBAM:
    LDA DRVNUM
    ASL
    TAX
    LDA #0
    STA TBAM,X
    INX
    STA TBAM,X
    RTS

;; Reads the BAM into a buffer, when it has none. The buffer is one that may be taken for another use, being marked
;; inactive. The sector read is the directory track's first; a patch (PTCH23) finishes the read.
;; In: X = the BAM's channel index
;; Out: JOBNUM = the BAM's buffer
;; Errors: 70 NO CHANNEL, when no buffer is free.
REDBAM:
    LDA BUF0,X
    CMP #$FF
    BNE RBM20
    TXA
    PHA
    JSR GETBUF
    TAX
    BPL RBM10
    LDA #NOCHNL
    JSR CMDERR

;; The buffer is the BAM's, marked inactive, and the BAM is read into it.
RBM10:
    STX JOBNUM
    PLA
    TAY
    TXA
    ORA #$80
    STA a:BUF0,Y
    ASL
    TAX
    LDA DIRTRK
    STA HDRS,X
    LDA #0
    STA HDRS+1,X
    JMP PTCH23

;; The BAM has its buffer already: its number is the entry's low bits.
RBM20:
    AND #$F
    STA JOBNUM
    RTS

;; Gives the BAM's place in BUF0 and BUF1 for the drive. The BAM's buffer is the seventh entry of one table or the
;; other: BLINDX for drive 1 and, for drive 0, the second table's, MXCHNS + 1 on.
;; In: DRVNUM = the drive
;; Out: A = the index, X = DRVNUM
BAM2A:
    LDA #BLINDX
    LDX DRVNUM
    BNE B2X10
    CLC
    ADC #MXCHNS+1

;; Returns.
B2X10:
    RTS

;; Gives the BAM's channel index in X, as BAM2A gives it in A.
;; Out: A = X = the index
BAM2X:
    JSR BAM2A
    TAX
    RTS

;; Allocates the free block after the active buffer's block, for a file that grows: the next sector in the same track,
;; the interleave (SECINC) on from the block's, or else the next track outward from the block's that has one. The
;; search is on the block's track first, then tracks outward from it on the side of the directory it is, to track 1 or
;; the last track, then the other side from the directory's neighbour outward. The block is marked used. The BAM's
;; writes are deferred (WBAM's bit 0), so the caller writes it. Relative files use it.
;; Out: TRACK = the block's track, SECTOR = its sector
;; Errors: 72 DISK FULL, when no track has a free block; 71 DIR ERROR, when the BAM counts a free block that the bits
;; do not show; and those of SETBAM. On entry at the label: NXTDS = looks from TRACK and SECTOR as they stand, with
;; TEMP the passes to make (3 for a file).
NXTTS:
    JSR GETHDR
    LDA #3
    STA TEMP
    LDA #1
    ORA WBAM
    STA WBAM

;; Same address as NXT1.
NXTDS:

;; Looks at the track for a free block (through PTCH36, which also handles tracks 36 and up in 1571 mode, where track
;; 53 counts as having none), going to others: the track is the directory's, none free is DISK FULL; a track below it
;; goes down to track 1, then up from the directory's neighbour; a track above goes up to the last, then down from the
;; neighbour; each change of side costs a pass.
NXT1:
    JMP PTCH36

;; Where the patch returns for the first side's tracks.
RTCH36:
    JSR SETBAM
    PLA
    STA TEMP
    LDA (BMPNT),Y

;; Where the patch returns with the track's count in A: nonzero means a free block.
RTCH36A:
    BNE FNDNXT
    LDA TRACK
    CMP DIRTRK
    BEQ NXTERR
    BCC NXT2
    INC TRACK
    LDA TRACK
    CMP MAXTRK
    BNE NXT1
    LDX DIRTRK
    DEX
    STX TRACK
    LDA #0
    STA SECTOR
    DEC TEMP
    BNE NXT1

;; Ends the command with error 72 DISK FULL.
NXTERR:
    LDA #DSKFUL
    JSR CMDERR

;; A track below the directory's: the next one down, and past track 1 the directory's neighbour above, from sector 0,
;; and a pass used; with none left, DISK FULL.
NXT2:
    DEC TRACK
    BNE NXT1
    LDX DIRTRK
    INX
    STX TRACK
    LDA #0
    STA SECTOR
    DEC TEMP
    BNE NXT1
    BEQ NXTERR

;; The track has a free block. The next sector is the interleave on from the block's, past the track's last sector
;; wrapping to the start of the track. The track's count of sectors goes in LSTSEC, and in CMD, which the listing also
;; sets here and nothing reads.
FNDNXT:
    LDA SECTOR
    CLC
    ADC SECINC
    STA SECTOR
    LDA TRACK
    JSR MAXSEC
    STA LSTSEC
    STA CMD
    CMP SECTOR
    BCS FNDN0
    SEC
    LDA SECTOR
    SBC LSTSEC
    STA SECTOR
    BEQ FNDN0
    DEC SECTOR

;; Looks for a free sector from there on.
FNDN0:
    JSR GETSEC
    BEQ FNDN2

;; Marks the sector used (WUSED), which ends the routine.
FNDN1:
    JMP WUSED

;; No free sector from there to the track's end: looks again from sector 0, and none there either, when the count said
;; there was one, is a directory error, 71.
FNDN2:
    LDA #0
    STA SECTOR
    JSR GETSEC
    BNE FNDN1
    JMP DERR

;; Allocates the first block of a new file: the free block of the track nearest the directory's, from sector 0. The
;; tracks are tried in turn below the directory first and then above it, 17, 19, 16, 20 and on, those that do not
;; exist skipped. The block is marked used. The BAM's writes are deferred (WBAM's bit 0), so the caller writes it.
;; Out: TRACK = the block's track, SECTOR = its sector
;; Errors: 67 ILLEGAL TRACK OR SECTOR, when the tracks above the directory's run out; 71 DIR ERROR, when the BAM
;; counts a free block that the bits do not show; and those of SETBAM.
INTTS:
    LDA #1
    ORA WBAM
    STA WBAM
    LDA R0
    PHA
    LDA #1
    STA R0

;; The track below the directory's by the distance, if there is one, and when its count is not 0 the search is done
;; (through PTCH37 for the second side).
ITS1:
    LDA DIRTRK
    SEC
    SBC R0
    STA TRACK
    BCC ITS2
    BEQ ITS2
    JMP PTCH37

;; Where the patch returns for the first side.
RTCH37:
    LDA (BMPNT),Y

;; Where the patch returns for the second side, with the count in A.
RTCH37A:
    BNE FNDSEC

;; The track above the directory's by the distance, which then grows by one; past the last track, error 67.
ITS2:
    LDA DIRTRK
    CLC
    ADC R0
    STA TRACK
    INC R0
    CMP MAXTRK
    BCC ITS3
    LDA #SYSTS
    JSR CMDER2

;; With free blocks there, the search is done; without, the next distance, below first (through PTCH38 for the second
;; side).
ITS3:
    JMP PTCH38

;; Where the patch returns for the first side.
RTCH38:
    LDA (BMPNT),Y

;; Where the patch returns for the second side, with the count in A.
RTCH38A:
    BEQ ITS1

;; Gives R0 back, and takes the track's first free sector, which is marked used.
FNDSEC:
    PLA
    STA R0
    LDA #0
    STA SECTOR
    JSR GETSEC
    BEQ FND2
    JMP WUSED

;; Reached when a search for a free sector of a track that has one finds none.
FND2:

;; Ends the command with error 71 DIR ERROR: the BAM counted a free block that the track's bits do not show.
DERR:
    LDA #DIRERR
    JSR CMDER2

;; Finds the first free sector of the track from a sector on, after checking that the track's count agrees with its
;; bits. Through the patch PTCH35, which on the second side searches the second map.
;; In: TRACK = the track, SECTOR = the first sector to look at
;; Out: SECTOR = the free sector, zero = clear; or, with none, A = 0 and zero = set
;; Errors: 71 DIR ERROR, when the track's count differs from its bits; and those of SETBAM.
GETSEC:
    JMP PTCH35

;; Where the patch returns for the first side.
RTCH35:
    TYA
    PHA
    JSR AVCK
    LDA TRACK
    JSR MAXSEC
    STA LSTSEC
    PLA
    STA TEMP

;; Looks at each sector below the track's last, from SECTOR, until a bit says free.
GS10:
    LDA SECTOR
    CMP LSTSEC
    BCS GS20
    JSR FREUS3
    BNE GS30
    INC SECTOR
    BNE GS10

;; No sector is free: A is 0, which sets zero.
GS20:
    LDA #0

;; Returns.
GS30:
    RTS

;; Checks that the number of bits set in the track's entry is its count.
;; In: BMPNT = the track's entry, or its image
;; Out: Y = 0
;; Errors: 71 DIR ERROR, when the count differs.
AVCK:
    LDA TEMP
    PHA
    LDA #0
    STA TEMP
    LDY BAMSIZ
    DEY

;; Counts the bits of each byte, from the last.
AC10:
    LDX #7

;; Counts a bit of the byte, from bit 7.
AC20:
    LDA (BMPNT),Y
    AND BMASK,X
    BEQ AC30
    INC TEMP

;; On to the next bit, and then the next byte, down to the count.
AC30:
    DEX
    BPL AC20
    DEY
    BNE AC10
    LDA (BMPNT),Y
    CMP TEMP
    BNE AC40
    PLA
    STA TEMP
    RTS

;; Ends the command with error 71 DIR ERROR.
AC40:
    LDA #DIRERR
    JSR CMDER2

;; Gives the number of sectors on a track, from its zone: 21 on tracks 1 to 17, 19 on 18 to 24, 18 on 25 to 30 and 17
;; on 31 to 35. In 1571 mode, a patch (PTCH26) first takes a track from 36 up back to 1 to 35 by subtracting 35, so
;; the second side uses the same zones.
;; In: A = the track
;; Out: A = the sectors on the track, X = the zone's number
MAXSEC:
    JSR PTCH26

;; Goes through the zones from the one of tracks 1 to 17 outward, comparing with TRKNUM from its last byte (18, 25,
;; 31, 36), each the first track past its zone, until the track is below one.
MAX1:
    CMP TRKNUM-1,X
    DEX
    BCS MAX1
    LDA NUMSEC,X
    RTS

;; Does nothing and returns. B-E (BLKEXC), M-W and M-E (MEM) and the utility loader (BOOT4) call it before they run
;; code in the drive. Its name in the listing, KILLP, is "kill protection".
KILLP:
    RTS
