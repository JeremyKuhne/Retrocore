; COMMODORE 1581 DOS: THE DIRECTORY, VALIDATE, NEW, THE BAM AND PARTITIONS ($B17C-$B8D1)

; As in Dos1541.Directory.asm, with a BAM of two sectors and the / command's partitions.

;; Lists the directory as a BASIC program for LOAD "$", through a read channel with one buffer. The program's first
;; two bytes are its load address, $0401. Then each line is a link word (1 and 1, a placeholder, since BASIC links the
;; lines again after the load), the line number, the line's 27 bytes of text from NAMBUF (25 in the first and the
;; BLOCKS FREE line) and a 0, 32 bytes with the line number's two bytes, so a buffer holds eight lines. The first line
;; is the disk's header, which the caller has built; the others come from GETNAM, until the BLOCKS FREE line, then the
;; three zero bytes that end the program.
;; In: NBTEMP = the header line's number, NAMBUF = its text, with the first matching entry already found
;; Out: A = DATA, the channel's first buffer full, or holding all of the listing, with its pointer at 0 and the
;; channel ready to talk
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
    LDA #0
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
    STA CHNRDY,Y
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
    STA CHNRDY,Y
    LDA DATA
    RTS

;; Puts the next lines in the buffer (DIR1) and gives the byte again.
GD1:
    PHA
    JSR DIR1
    PLA
    RTS

;; V: rebuilds the BAM from the directory. It marks every block free, then used for the directory's own blocks and for
;; each closed file's, and for a relative file's side sectors too. A partition's blocks are marked by its first block
;; and size. An entry of a file that was never closed is deleted, so its blocks stay free. Then the BAM is written.
;; Errors: 66 ILLEGAL TRACK OR SECTOR for a file's first block, or its first side sector, that is not on the disk.
VERDIR:
    JSR SIMPRS
    JSR INITDR
    JSR NEWMAP
    LDA #0
    STA DELIND
    JSR SRCHST
    BNE VD25

;; Marks the directory's own chain, which starts with sector 0 of its track, then writes the BAM and ends the command.
VD10:
    LDA #0
    STA SECTOR
    LDA DIRTRK
    STA TRACK
    JSR VMKBAM
    JSR MAPOUT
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
    BPL VD28
    AND #7
    CMP #5
    BNE VD15

;; A partition: every block of it.
VD26:
    JSR SETPARTS
    JSR ALLOCPART
    JMP VD20

;; Never closed: the entry is deleted.
VD28:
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

;; Counts a partition's blocks down in LO and HI, and moves TRACK and SECTOR on to the next block. Errors: 67 =
;; ILLEGAL TRACK OR SECTOR, the partition runs over the directory's track.
;; Out: A = 0 and zero set after the last block, carry = set when TRACK moved on to a new track
CALCPAR:
    LDA LO
    BNE CALCPAR_NEXT_BLOCK
    LDA HI
    BEQ CALCPAR_COUNT
    DEC HI
CALCPAR_NEXT_BLOCK:
    DEC LO
    INC SECTOR
    LDA NUMSEC
    CMP SECTOR
    BNE CALCPAR_COUNT
    LDA #0
    STA SECTOR
    LDA TRACK
    CMP DIRTRK
    BEQ CALCPAR_SYSTEM_TRACK
    INC TRACK
    SEC
    .byte SKIP1
CALCPAR_COUNT:
    CLC
    LDA HI
    ORA LO
    RTS
CALCPAR_SYSTEM_TRACK:
    LDA #SYSTS
    JMP CMDER2

;; Takes a partition's place and size from its directory entry: TRACK and SECTOR, and LO and HI.
;; In: DIRBUF = the entry
SETPARTS:
    LDY #1
    LDA (DIRBUF),Y
    STA TRACK
    INY
    LDA (DIRBUF),Y
    STA SECTOR
    LDY #$1C
    LDA (DIRBUF),Y
    STA LO
    INY
    LDA (DIRBUF),Y
    STA HI
    RTS

;; Marks each block of a partition used, after checking that it is on the disk.
;; In: TRACK, SECTOR = its first block, LO, HI = its size
ALLOCPART:
    JSR TSCHK
    JSR WUSED
    JSR CALCPAR
    BNE ALLOCPART
    RTS

;; N: formats a disk and gives it a name, or clears the directory of a disk with the same format. In a partition it
;; does the same for the partition. With an ID after the name the disk is formatted. Without one, only the directory
;; is cleared, on a disk that has this DOS's format (73 otherwise). Either way a new header, an empty directory and a
;; new BAM follow. Errors: 33 = SYNTAX ERROR, no ':' in the name; 73 when no ID is given and the disk's version is not
;; VERNUM; and the errors of formatting.
NEW:
    JSR ONEDRV
    LDA FILDRV
    BPL N10
    LDA #BADFN
    JMP CMDERR

;; An ID: it goes into DSKID, the channels of secondary addresses 1 to 14 are freed, and the disk is formatted.
N10:
    LDA #0
    STA NODRV
    STA WPSTAT
    JSR SETLDS
    LDX #0
    LDY FILTBL+1
    CPY CMDSIZ
    BEQ N20
    LDA CMDBUF,Y
    STA DSKID,X
    LDA CMDBUF+1,Y
    STA DSKID+1,X
    JSR CLRCHN
    JSR JINTDSK
    JSR FORMAT
    JSR CLRBAM
    JMP N30

;; No ID: the disk is initialized and its version checked.
N20:
    JSR JINTDSK
    JSR INITDR
    LDA DSKVER
    CMP VERNUM
    BEQ N30
    JMP VNERR

;; The header block, sector 0 of the directory's track: the link to the directory, the version byte, then from byte
;; DSKNAM the name, the ID and the format, 3D.
N30:
    LDA JOBNUM
    TAY
    ASL
    TAX
    LDA DSKNAM
    STA BUFTAB,X
    LDX FILTBL
    LDA #27
    JSR TRNAME
    LDY #0
    STY DIRBUF
    LDA DIRTRK
    STA (DIRBUF),Y
    INY
    LDA #SYSDIRSEC
    STA DIRST
    STA (DIRBUF),Y
    INY
    LDA VERNUM
    STA DSKVER
    STA (DIRBUF),Y
    INY
    LDA #0
    STA (DIRBUF),Y
    LDY #22
    LDA DSKID
    STA (DIRBUF),Y
    INY
    LDA DSKID+1
    STA (DIRBUF),Y
    INY
    LDA #160
    STA (DIRBUF),Y
    INY
    LDA DOSVER
    STA (DIRBUF),Y
    INY
    LDA DSKVER
    STA (DIRBUF),Y
    INY
    LDA #160
    STA (DIRBUF),Y
    INY
    STA (DIRBUF),Y
    INY
    LDA #0

;; Zeros to the block's end, and it is written.
N32:
    STA (DIRBUF),Y
    INY
    BNE N32
    LDA #0
    JSR SETTRK
    JSR DRTWRT
    LDA #0
    STA DIRBUF
    TAY

;; The directory's first block, all zeros but for the $FF in its link, is written; then the BAM, with the header,
;; itself and the directory's block marked used; and the disk is initialized.
N34:
    STA (DIRBUF),Y
    INY
    BNE N34
    INY
    LDA #$FF
    STA (DIRBUF),Y
    LDA DIRST
    JSR SETTRK
    JSR DRTWRT
    JSR NEWMAP
    LDA DIRTRK
    STA TRACK
    LDA #0
    STA SECTOR
    JSR WUSED
    INC SECTOR
    JSR WUSED
    INC SECTOR
    JSR WUSED
    LDA DIRST
    STA SECTOR
    JSR WUSED
    JSR BAMOUT
    JSR INITDR
    JMP ENDCMD

;; TRACK and SECTOR on the directory's track.
;; In: A = the sector
SETTRK:
    STA SECTOR
    LDA DIRTRK
    STA TRACK
    RTS

;; Clears both BAM buffers.
;; Out: A = 0, Y = 0
CLRBAM:
    LDA #0
    TAY
CLRBAM_NEXT:
    STA BAM1,Y
    STA BAM2,Y
    INY
    BNE CLRBAM_NEXT
    RTS

;; Builds a new BAM in BAM1 and BAM2, for tracks 1 to 40 and 41 to 80: the link, the version byte and its complement,
;; the ID, IOBYTE and a 0 for no auto-boot, then from byte BINDX six bytes a track, its count of free sectors and a
;; bit for each of its 40 sectors. Tracks outside the partition get none free. The header, the BAM and the directory's
;; first block are marked used. Ends by jumping to NFCALC.
NEWMAP:
    LDA #0
    STA TRACK
    LDA DIRTRK
    STA BAM1
    LDA #0
    STA BAM2
    LDA #2
    STA BAM1+1
    LDA #$FF
    STA BAM2+1
    LDA VERNUM
    STA BAM1+2
    STA BAM2+2
    EOR #$FF
    STA BAM1+3
    STA BAM2+3
    LDA DSKID
    STA BAM1+4
    STA BAM2+4
    LDA DSKID+1
    STA BAM1+5
    STA BAM2+5
    LDA IOBYTE
    STA BAM1+6
    STA BAM2+6
    LDA #0
    STA BAM1+7
    STA BAM2+7
    JSR SETBP2
NEWMAP_SECTOR:
    LDY #BINDX
NEWMAP_TRACK:
    INC TRACK
    LDA TRACK
    CMP STARTRK
    BEQ NEWMAP_INSIDE
    BCC NEWMAP_OUTSIDE
    CMP MAXTRK
    BEQ NEWMAP_OUTSIDE
    BCC NEWMAP_INSIDE
NEWMAP_OUTSIDE:
    CLC
    .byte SKIP1
NEWMAP_INSIDE:
    SEC
    PHP
    LDA #0
    STA T0
    STA T1
    STA T2
    STA T3
    STA T4
    LDX NUMSEC
    TXA
    BCS NEWMAP_STORE_COUNT
    LDA #0
NEWMAP_STORE_COUNT:
    STA (BMPNT),Y
    INY
NEWMAP_SHIFT_BITS:
    PLP
    PHP
    ROL T0
    ROL T1
    ROL T2
    ROL T3
    ROL T4
    DEX
    BNE NEWMAP_SHIFT_BITS
    PLP
NEWMAP_STORE_BITS:
    LDA T0,X
    STA (BMPNT),Y
    INY
    INX
    CPX #5
    BCC NEWMAP_STORE_BITS
    TYA
    BNE NEWMAP_TRACK
    LDA BMPNT+1
    CMP #>BAM2
    BEQ NEWMAP_MARK_SYSTEM
    INC BMPNT+1
    BNE NEWMAP_SECTOR
NEWMAP_MARK_SYSTEM:
    LDA #1
    STA WBAM
    LDA #0
    STA NDBL
    LDA DIRTRK
    STA TRACK
    LDA #0
    STA SECTOR
    JSR WUSED
    INC SECTOR
    JSR WUSED
    INC SECTOR
    JSR WUSED
    LDA DIRST
    STA SECTOR
    JSR WUSED
    JMP NFCALC

;; Writes the BAM if it was changed (WBAM), after checking each track's count against its bits (AVCK).
MAPOUT:
    LDA WBAM
    BEQ SB40
    LDA MAXTRK
    STA CONT
    JSR SETBP2

;; The first track of each of the BAM's sectors.
SB10:
    LDA #BINDX

;; Each track, six bytes on.
SB20:
    STA BMPNT
    JSR AVCK
    DEC CONT
    BEQ SB30
    CLC
    LDA BMPNT
    ADC #6
    BCC SB20
    LDA BMPNT+1
    CMP #>BAM2
    BEQ SB30
    INC BMPNT+1
    JMP SB10

;; Both sectors are written.
SB30:
    JSR BAMOUT

;; WBAM = 0: the BAM on the disk is up to date.
SB40:
    LDA #0
    STA WBAM
    RTS

;; Marks a block free in the BAM: its bit is set, its track's count goes up and, off the directory track, so does the
;; count of free blocks. A block that is free already is left alone. A block on the directory track is a slip, as in
;; the 1541's DOS: it branches to USE10 instead, which takes one from the free blocks, where it should leave the
;; count.
;; In: TRACK = the block's track, SECTOR = its sector
FRETS:
    JSR SETBAM
    JSR BAMBIT
    BNE FRE10
    LDA (BMPNT),Y
    ORA BMASK,X
    STA (BMPNT),Y
    LDA #1
    STA WBAM
    LDY #0
    CLC
    LDA (BMPNT),Y
    ADC #1
    STA (BMPNT),Y
    LDA TRACK
    CMP DIRTRK
    BEQ USE10
    INC NDBL
    BNE FRE10
    INC NDBH

;; Returns.
FRE10:
    RTS

;; Marks a block used in the BAM: its bit is cleared, its track's count goes down and, off the directory track, so
;; does the count of free blocks. A block that is used already is left alone.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: zero = set when the block was used already
WUSED:
    JSR SETBAM
    JSR BAMBIT
    BEQ USE30
    LDA (BMPNT),Y
    EOR BMASK,X
    STA (BMPNT),Y
    LDA #1
    STA WBAM
    LDY #0
    LDA (BMPNT),Y
    SEC
    SBC #1
    STA (BMPNT),Y
    LDA TRACK
    CMP DIRTRK
    BEQ USE20
    LDA NDBL
    BNE USE10
    DEC NDBH

;; Takes one from the count's low byte: FRETS enters here for the directory track, and does not borrow.
USE10:
    DEC NDBL

;; Checks that three or more blocks are free, or sets error 72 DISK FULL.
USE20:
    LDA NDBH
    BNE USE30
    LDA NDBL
    CMP #3
    BCS USE25
    LDA #DSKFUL
    JMP ERRMSG

;; Zero clear: the block was free.
USE25:
    LDA #1

;; Returns.
USE30:
    RTS

;; Points BMPNT to the track's entry in the BAM. Errors: 74 DRIVE NOT READY, when there is no usable disk.
;; In: TRACK = the track
;; Out: BMPNT = the entry, Y = 0
SETBAM:
    LDA NODRV
    BEQ BAMTRK
    LDA #NODRIV
    JSR CMDER2

;; The same without the test: BAM1 holds tracks 1 to 40, BAM2 the rest, six bytes each from byte BINDX.
BAMTRK:
    JSR SETBP2
    LDA TRACK
    CMP #41
    BCC STBM20
    SBC #40
    INC BMPNT+1
STBM20:
    ASL
    STA BMPNT
    ASL
    CLC
    ADC BMPNT
    ADC #BINDX-6
    STA BMPNT
    LDY #0
    RTS

;; Finds SECTOR's bit in the track's entry.
;; In: BMPNT = the entry, SECTOR = the sector
;; Out: zero = set when the sector is used, Y = the byte's place in the entry, X = the bit's number
BAMBIT:
    LDA SECTOR
    LSR
    LSR
    LSR
    TAY
    INY
    LDA SECTOR
    AND #$07
    TAX
    LDA (BMPNT),Y
    AND BMASK,X
    RTS

;; The eight single-bit masks, 1 to 128, by the bit's number. The BAM's routines test and flip a sector's bit with
;; them.
BMASK:
    .byte 1,2,4,8,16,32,64,128

;; Reads the BAM's two sectors into BAM1 and BAM2, unless BAM1 is there already (its first byte is not 0).
RDBAM:
    LDA JOBNUM
    STA TMPJBN
    LDA BAM1
    BNE BAMEND
    LDA #$07
    LDX #1
    JSR SETTS
    JSR DOREAD
    LDA #$08
    LDX #2
    JSR SETTS
    JSR DOREAD
    JMP BAMEND

;; Writes BAM1 and BAM2 to sectors 1 and 2 of the directory's track.
BAMOUT:
    LDA JOBNUM
    STA TMPJBN
    LDA #$07
    LDX #1
    JSR SETTS
    JSR DOWRIT
    LDA #$08
    LDX #2
    JSR SETTS
    JSR DOWRIT

;; JOBNUM as it was, and WBAM = 0.
BAMEND:
    LDA TMPJBN
    STA JOBNUM
    LDA #0
    STA WBAM
    RTS

;; Reads the disk's header, sector 0 of the directory's track, into JOBNUM's buffer, and the BAM. A changed BAM is
;; written out first.
RDDIR:
    JSR MAPOUT
    LDX #0
    LDA JOBNUM
    JSR SETTS
    JSR DOREAD
    JMP RDBAM

;; Sets a job up for a sector of the directory's track.
;; In: A = the job, X = the sector
SETTS:
    STA JOBNUM
    STX SECTOR
    LDX DIRTRK
    STX TRACK
    JMP SETH

;; Reads the BAM if it is not there, and points BMPNT to BAM1.
SETBPT:
    JSR RDBAM

;; Only sets BMPNT.
SETBP2:
    LDA #>BAM1
    STA BMPNT+1
    LDA #0
    STA BMPNT
    RTS

;; Copies the count of free blocks into NBTEMP, for the directory listing and for adding to a relative file (ADDR1).
;; Out: NBTEMP = the count, low byte then high
NUMFRE:
    LDA NDBL
    STA NBTEMP
    LDA NDBH
    STA NBTEMP+1
    RTS

;; Allocates the free block after the active buffer's block, for a file that grows: the next sector in the same track,
;; the interleave (SECINC) on from the block's, or else the next track outward from the block's that has one. The
;; search is on the block's track first, then tracks outward from it on the side of the directory it is, to STARTRK or
;; the last track, then the other side from the directory's neighbour outward. The block is marked used. Relative
;; files use it. On entry at the label: NXTDS = looks from TRACK and SECTOR as they stand, with TEMP the passes to
;; make (3 for a file). Errors: 72 DISK FULL, when no track has a free block; 71 DIR ERROR, when the BAM counts a free
;; block that the bits do not show.
;; Out: TRACK = the block's track, SECTOR = its sector
NXTTS:
    JSR GETHDR
    LDA #3
    STA TEMP
    LDA #1
    ORA WBAM
    STA WBAM

;; A track above the directory's: the next one up, and past the last track the directory's neighbour below, from
;; sector 0, and a pass used.
NXTDS:
    JSR SETBAM
    LDA (BMPNT),Y
    BNE FNDNXT
    LDA TRACK
    CMP DIRTRK
    BEQ NXTERR
    BCC NXT2
    INC TRACK
    LDA TRACK
    CMP MAXTRK
    BNE NXTDS
    LDX DIRTRK
    DEX
    STX TRACK
    CPX STARTRK
    BCC NXT3
    LDA #0
    STA SECTOR
    DEC TEMP
    BNE NXTDS

;; Ends the command with error 72 DISK FULL.
NXTERR:
    LDA #DSKFUL
    JSR CMDERR

;; A track below the directory's: the next one down.
NXT2:
    LDA TRACK
    CMP STARTRK
    BCC NXT3
    DEC TRACK
    BNE NXTDS

;; Past the first track: the directory's neighbour above, from sector 0, and a pass used; with none left, DISK FULL.
NXT3:
    LDX DIRTRK
    INX
    STX TRACK
    LDA #0
    STA SECTOR
    DEC TEMP
    BNE NXTDS
    BEQ NXTERR

;; The track has a free block. The next sector is the interleave on from the block's, past the track's last sector
;; wrapping to the start of the track.
FNDNXT:
    LDA SECTOR
    CLC
    ADC SECINC
    STA SECTOR
    LDA NUMSEC
    STA CMD
    CMP SECTOR
    BCS FNDN0
    SEC
    LDA SECTOR
    SBC NUMSEC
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
;; tracks are tried in turn below the directory first and then above it, 39, 41, 38, 42 and on, those that do not
;; exist skipped. The block is marked used. Errors: 67 ILLEGAL TRACK OR SECTOR, when the tracks above the directory's
;; run out; 71 DIR ERROR, when the BAM counts a free block that the bits do not show.
;; Out: TRACK = the block's track, SECTOR = its sector
INTTS:
    LDA #1
    ORA WBAM
    STA WBAM
    LDA R0
    PHA
    LDA #1
    STA R0

;; The track below the directory's by the distance, if there is one, and when its count is not 0 the search is done.
ITS1:
    LDA DIRTRK
    SEC
    SBC R0
    STA TRACK
    PHP
    CMP STARTRK
    BCS ITS1_IN_RANGE
    PLP
    JMP ITS2
ITS1_IN_RANGE:
    PLP
    BCC ITS2
    BEQ ITS2
    JSR SETBAM
    LDA (BMPNT),Y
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

;; With free blocks there, the search is done; without, the next distance, below first.
ITS3:
    JSR SETBAM
    LDA (BMPNT),Y
    BEQ ITS1

;; Gives R0 back, and takes the track's first free sector, which is marked used.
FNDSEC:
    PLA
    STA R0
    LDA #0
    STA SECTOR
    JSR GETSEC
    BEQ DERR
    JMP WUSED

;; Ends the command with error 71 DIR ERROR: the BAM counted a free block that the track's bits do not show.
DERR:
    LDA #DIRERR
    JSR CMDER2

;; Finds the first free sector of the track from a sector on, after checking that the track's count agrees with its
;; bits. Errors: 71 DIR ERROR, when it does not.
;; In: TRACK = the track, SECTOR = the first sector to look at
;; Out: SECTOR = the free sector, zero = clear; or, with none, A = 0 and zero = set
GETSEC:
    JSR SETBAM
    JSR AVCK

;; Looks at each sector below NUMSEC, from SECTOR, until a bit says free.
GS10:
    LDA SECTOR
    CMP NUMSEC
    BCS GS20
    JSR BAMBIT
    BNE GS30
    INC SECTOR
    BNE GS10

;; No sector is free: A is 0, which sets zero.
GS20:
    LDA #0

;; Returns.
GS30:
    RTS

;; Checks that the number of bits set in the track's entry is its count. Errors: 71 DIR ERROR, when the count differs.
;; In: BMPNT = the track's entry
;; Out: Y = 0
AVCK:
    LDA #0
    STA FTNUM
    LDY BAMSIZ
    DEY

;; Counts the bits of each byte, from the last.
AC10:
    LDX #8
    LDA (BMPNT),Y

;; Counts a bit of the byte, from bit 7.
AC20:
    ASL
    BCC AC30
    INC FTNUM

;; On to the next bit, and then the next byte, down to the count.
AC30:
    DEX
    BNE AC20
    DEY
    BNE AC10
    LDA (BMPNT),Y
    CMP FTNUM
    BNE AC40
    RTS

;; Ends the command with error 71 DIR ERROR.
AC40:
    LDA #DIRERR
    JSR CMDER2

;; /: selects a partition, or makes one. "/" alone goes back to the whole disk. "/0:name" selects the partition of
;; that name: it must start at sector 0 of a track, fill whole tracks, three at least, and stay off track 40; the DOS
;; then works between STARTRK and MAXTRK, with the directory on the partition's first track. The command ends with
;; message 02 and the partition's first and last tracks. With a place, a size and C after the name, a partition is
;; made (CREATPART). Errors: 30 = SYNTAX ERROR, no C; 62 = FILE NOT FOUND, no such partition; 63 = FILE EXISTS; 77 =
;; SELECTED PARTITION ILLEGAL.
PART:
    JSR AUTOI
    LDA CMDSIZ
    CMP #2
    BCC PART_WHOLE_DISK
    LDA #1
    STA FILTBL
    JSR ONEDRV
    JSR LOOKUP
    LDA FILTRK
    BEQ PART_NO_ENTRY
    JSR TESTLIMIT
    BCC PART_SELECT
    LDA #FLEXST
    .byte SKIP2
PART_NOT_FOUND:
    LDA #FLNTFD
    .byte SKIP2
PART_SYNTAX:
    LDA #BADSYN
    .byte SKIP2
PART_ILLEGAL:
    LDA #ILLPAR
    JSR CMDERR
PART_NO_ENTRY:
    JSR TESTLIMIT
    BCC PART_NOT_FOUND
    LDX LIMIT
    LDA CMDBUF+6,X
    CMP #'C'
    BNE PART_SYNTAX
    JMP CREATPART
PART_SELECT:
    LDA PATTYP
    AND #TYPMSK
    CMP #PARTYP
    BNE PART_NOT_FOUND
    JSR SETPARTS
PART_CHECK_BLOCK:
    JSR TSCHK
    JSR CALCPAR
    BNE PART_CHECK_BLOCK
    BCC PART_ILLEGAL
    LDY #2
    LDA (DIRBUF),Y
    BNE PART_ILLEGAL
    DEY
    LDA TRACK
    TAX
    SBC (DIRBUF),Y
    CMP #2
    BEQ PART_ILLEGAL
    BCC PART_ILLEGAL
    LDA (DIRBUF),Y
    STA DIRTRK
    STA STARTRK
    STX MAXTRK
    DEX
    DEX
    STX PMAXTRK
    JMP PART_SELECTED
PART_WHOLE_DISK:
    JSR SETDEF
PART_SELECTED:
    JSR CLRCHN
    JSR INITDR
    LDA STARTRK
    STA TRACK
    LDY MAXTRK
    DEY
    STY SECTOR
    LDA #2
    LDY #0
    JMP PARTEND

;; Checks that every block of a partition to be made is free and off track SYSTRACK, by marking each used and free
;; again; the counts and WBAM are kept. Errors: 67 = ILLEGAL TRACK OR SECTOR.
SCANPART:
    LDA WBAM
    PHA
    LDA NDBL
    PHA
    LDA NDBH
    PHA
    JSR SETTSLIM
SCANPART_BLOCK:
    JSR TSCHK
    LDA TRACK
    CMP #SYSTRACK
    BEQ SCANPART_USED
    JSR WUSED
    BEQ SCANPART_USED
    JSR FRETS
    JSR CALCPAR
    BNE SCANPART_BLOCK
    PLA
    STA NDBH
    PLA
    STA NDBL
    PLA
    STA WBAM
    RTS
SCANPART_USED:
    PLA
    STA NDBH
    PLA
    STA NDBL
    PLA
    STA WBAM
    LDA #SYSTS
    JMP CMDER2

;; Tells whether the command goes on after the name in it.
;; Out: carry = set when four or more characters follow, LIMIT = the name's end, 17 at most, as the drive number
;; counts in FNDLMT's 16 characters
TESTLIMIT:
    LDX #1
    JSR FNDLMT
    LDA CMDSIZ
    SEC
    SBC LIMIT
    CMP #4
    RTS

;; Takes the new partition's first track and sector and its size, low byte first, from the four bytes after the name's
;; comma, and checks the first block. A size of 0 is error 77, and so is one whose two bytes add up to 256.
;; Out: TRACK, SECTOR = the first block, LO, HI = the size
SETTSLIM:
    LDY LIMIT
    INY
    LDA CMDBUF,Y
    STA TRACK
    INY
    LDA CMDBUF,Y
    STA SECTOR
    INY
    LDA CMDBUF,Y
    STA LO
    INY
    LDA CMDBUF,Y
    STA HI
    CLC
    LDA LO
    ADC HI
    BEQ SETTSLIM_NO_SIZE
    JMP TSCHK
SETTSLIM_NO_SIZE:
    LDA #ILLPAR
    JSR CMDERR

;; Makes a partition: its blocks are checked, it gets a directory entry of type PARTYP, and its blocks are marked
;; used. Closing the channel writes the entry, with the size as its block count.
CREATPART:
    JSR SCANPART
    LDA #PARTYP
    STA TYPE
    LDA #IWSA
    STA SA
    JSR SETTSLIM
    JSR OPNWCH1
    JSR ADDFIL
    JSR SETTSLIM
CREATPART_MARK:
    JSR TSCHK
    LDA TRACK
    JSR WUSED
    JSR CALCPAR
    BNE CREATPART_MARK
    JSR SETTSLIM
    LDX LINDX
    LDA LO
    STA NBKL,X
    LDA HI
    STA NBKH,X
    LDA #0
    JSR PUTBYT
    LDA #IWSA
    STA SA
    JSR CLSCHN
    JMP ENDCMD
