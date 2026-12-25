;; DRAGONDOS EQUATES: ITS RAM, DISK AND FILE LAYOUTS, CONTROLLER AND ERROR CODES
;;
;; The RAM DragonDOS adds, in the direct page and from $0600 to $0BFF, where BASIC's first graphics pages would be;
;; the layouts of its disks, directory entries, files and buffers; and the disk controller's registers. DragonDos.asm
;; includes this file after BASIC's equates.
;;
;; The RAM's use is that of Inside the Dragon (Smeed and Sommerville, 1983), appendix 8, and of the ROM's own
;; code where that says less. The names are our own, but for the ones Disk Extended Color BASIC has for the same
;; thing, such as <DCOPC>.

; ----------------------------------------------------------------------------------------------------------------
; Disks: 40 or 80 tracks on one or two sides, with 18 sectors of 256 bytes a side. A sector's number counts from
; the disk's first, both sides of a track before the next track.
; ----------------------------------------------------------------------------------------------------------------

;; The sectors on a side of a track, numbered from 1.
SIDSEC = 18

;; The directory's track. Sectors 1 and 2 have a bit for each of the disk's sectors, 1 when it is free, and
;; sectors 3 to 18 have the <DIRLEN>-byte directory entries, <DIRPER> to a sector.
DIRTRK = 20

;; The track with the directory's copy, which <DIRSYN> brings up to date.
BAKTRK = 16

;; The number of the directory's first sector on a disk with one side; one with two sides has twice that.
DIRSC1 = DIRTRK*SIDSEC

;; The disk sectors that one sector of the free sector map covers: 180 bytes of 8.
MAPSEC = 1440

;; Where the map's first sector has the disk's tracks, then the sectors on a track with both sides, then the
;; complement of each.
;; See: <DRVINF>
MAPTRK = 252

; ----------------------------------------------------------------------------------------------------------------
; A directory entry
; ----------------------------------------------------------------------------------------------------------------

;; The entry's attributes: <ATRDEL>, <ATRMOR>, <ATREND>, <ATRPRT> and <ATRCON>.
DIRATR = 0

;; The file's name, eight characters with zeros after it, then its extension, three.
DIRNAM = 1

;; The file's first four extents, each the first sector's number, two bytes, and the count of sectors.
DIREXT = 12

;; In an entry that continues another, seven extents.
;; See: <ATRCON>
DIRCNX = 1

;; The bytes used in the file's last sector, zero for all 256, or with <ATRMOR> the number of the entry that goes
;; on with it.
DIRCNT = 24

;; The bytes in a directory entry.
DIRLEN = 25

;; The directory entries in a sector.
DIRPER = 10

;; The bytes in an extent.
EXTLEN = 3

ATRDEL = $80                        ;; an unused entry, or a deleted file's
ATRMOR = $20                        ;; another entry has the rest of the file's extents
ATREND = $08                        ;; the directory's end: no entry from here has been used
ATRPRT = $02                        ;; the file is protected
ATRCON = $01                        ;; the entry continues another

; ----------------------------------------------------------------------------------------------------------------
; A file on the disk: a program's starts with a header
; ----------------------------------------------------------------------------------------------------------------

;; The header's first byte, $55; its last, at <HDREND>, is $AA.
HDRMRK = 0

;; The file's type: 1 a BASIC program, 2 machine language.
HDRTYP = 1

;; The address to load it at.
HDRLOD = 2

;; Its bytes after the header.
HDRSIZ = 4

;; The address to run.
HDREXC = 6

;; The header's last byte, $AA.
HDREND = 8

;; The bytes in the header.
HDRLEN = 9

; ----------------------------------------------------------------------------------------------------------------
; A file control block: <FCBTAB> has ten
; ----------------------------------------------------------------------------------------------------------------

;; The file's name and extension, as <DIRNAM>, or zero in the first byte when no file is open.
FCBNAM = 0

;; The file's drive, 1 to 4.
FCBDRV = 11

;; The position the next read starts at, three bytes.
FCBPOS = 12

;; The file's <DIRATR>, or $80 when it is not on the disk.
FCBATR = 15

;; The file's length, three bytes, or $FFFFFF before <FILLEN> finds it.
FCBSIZ = 16

;; The first of the file's sectors that the extent at <FCBST1> has, counted from the file's start.
FCBLS1 = 19

;; An extent of the file: the first sector's number on the disk.
FCBST1 = 21

;; That extent's count of sectors.
FCBCT1 = 23

;; <FCBLS1> for the extent after it.
FCBLS2 = 24

;; <FCBST1> for the extent after it.
FCBST2 = 26

;; <FCBCT1> for the extent after it.
FCBCT2 = 28

;; The number of the file's directory entry.
FCBDIR = 29

;; The number of the last directory entry the file has.
FCBLST = 30

;; The bytes in a file control block.
FCBLEN = 31

;; The file control blocks, and so the files that can be open.
FCBCNT = 10

; ----------------------------------------------------------------------------------------------------------------
; A sector buffer's descriptor: <BUFTAB> has four
; ----------------------------------------------------------------------------------------------------------------

;; The number of the sector in the buffer.
BUFSEC = 0

;; What the buffer holds: 0 nothing, 1 the sector as it is on the disk, $FE or $FF a sector to write back, or
;; <BUFRSV>. <NEWBUF> passes over $FF once, making it $FE, before it takes the buffer.
BUFSTA = 2

;; The sector's drive.
BUFDRV = 3

;; The order the buffers were last used in, 1 the longest ago to 4.
BUFAGE = 4

;; Where the buffer is.
BUFADR = 5

;; The bytes in a descriptor.
BUFLEN = 7

;; The sector buffers.
BUFCNT = 4

BUFRSV = $55                        ;; <BUFSTA> for a buffer FWRITE keeps to itself

; ----------------------------------------------------------------------------------------------------------------
; A drive's descriptor: <DRVTAB> has four
; ----------------------------------------------------------------------------------------------------------------

;; The number of the directory's first sector: <DIRSC1>, or twice that for two sides.
DRVDIR = 0

;; The free sectors <EXTFIL> has set aside for the drive's next extents: taken off the map, but in no file yet.
DRVRSV = 2

;; The first of the sectors set aside.
DRVRST = 3

;; The files open on the drive, though <OPNFIL> counts them in the next drive's descriptor.
;; See: <OPNFIL>
DRVOPN = 5

;; The bytes in a descriptor.
DRVLEN = 6

; ----------------------------------------------------------------------------------------------------------------
; The direct page
; ----------------------------------------------------------------------------------------------------------------

;; <DSKCON>'s operation, 0 to 7: 0 restores the head to track 0, 1 seeks, 2 reads a sector, 3 writes one and
;; checks it, 4 writes one, 5 writes a track, 6 reads a sector's address, and 7 checks that a sector can be read.
;;
;; <DSKVAR> points programs at this and the five arguments after it.
;; See: <DSKCON>, <DSKOPS>
DCOPC = $EA

;; The drive, 1 to 4.
;; See: <DSKCON>
DCDRV = $EB

;; The track, from 0.
;; See: <DSKCON>
DCTRK = $EC

;; The sector, from 1. One past <SIDSEC> is on the second side.
;; See: <DSKCON>
DSEC = $ED

;; Where the sector's data goes to or comes from.
;; See: <DSKCON>
DCBPT = $EE

;; <DSKCON>'s status: 0 when it worked, or the controller's error bits; or $FC for an operation there is not, $FD
;; for a drive there is not, $FE when the controller did not answer, and $FF when the head is on the wrong track.
;; See: <DSKERR>
DCSTA = $F0

;; The number of the file control block in use, from 0.
;; See: <FCBADR>
CURFCB = $F1

;; The bytes FWRITE has put in its buffer, or DSKINIT's count of tracks.
;; See: <PUTDSK>, <DSKINI>
BUFPOS = $F2

;; The bytes left of the length after FOR in FREAD, FLREAD and FWRITE, or the side DSKINIT is formatting.
;; See: <FILOPT>, <RECFLG>
RECLFT = $F3

;; Nonzero when FREAD, FLREAD or FWRITE has a FOR; and DSKINIT's sides: 0 for one, 1 for two, and $FF for two
;; with 80 tracks.
;; See: <FILOPT>, <DSKINI>
RECFLG = $F4

;; What <RDWFIL> does: 0 reads, 1 writes, and $FF checks that what was written can be read.
IOMODE = $F5

;; Nonzero while the disk's data is changing, so that the interrupt handler leaves the motors on and the buffers
;; alone.
;; See: <DOSIRQ>
DSKBSY = $F6

.if SUPERDOS
;; The sector <DSKCON> gave the controller, which it checks before each try.
SECWNT = $F8
.endif

; ----------------------------------------------------------------------------------------------------------------
; The RAM from $0600
; ----------------------------------------------------------------------------------------------------------------

;; Nonzero once <DSKTRY> has started again after a drive that was not ready.
DSKRST = $0600

;; The stack pointer <ALCSEC> returns with, two bytes.
ALCSTK = $0601

;; An error code kept over a call, or where in <LINBUF> FREAD's item starts.
;; See: <BAKXFR>, <REDITM>
SAVERR = $0603

;; The bytes in <LINBUF> that FREAD has not used.
;; See: <REDITM>
REDCNT = $0604

;; Counts down to turning the motors off, at each field sync interrupt.
;; See: <DOSIRQ>, <SELDRV>
MOTCNT = $0605

;; 2 for the disk's second side, which goes in a controller's command, else 0. SuperDOS leaves it 0, as Tandy's
;; controller has the side in <DSKREG>.
SIDSEL = $0606

;; What <DSKREG> is to have, but for write precompensation, which <PRECMP> adds without keeping it here, and in SuperDOS
;; bit 7, which halts the processor in an operation.
DRGRAM = $0607

;; Nonzero when what is written is read back to check it, which VERIFY ON sets.
VERFLG = $0608

;; The controller's status bits that are errors for the operation at hand. Bit 7 also asks <DSKCON> to check a
;; sector it wrote.
STAMSK = $0609

;; The drive a command without one uses, which DRIVE sets.
DEFDRV = $060A

;; FWRITE's buffer: its descriptor's address.
WRTBUF = $060B

;; AUTO's line number, less <AUTINC>.
AUTNUM = $060D

;; AUTO's increment.
AUTINC = $060F

;; Nonzero when LOAD goes on to run what it loads; also the count of the bytes in <LINBUF> from where FREAD's item
;; starts.
;; See: <LOADFL>, <REDITM>
RUNFLG = $0611

;; Nonzero for FLREAD, whose strings a comma or colon does not end.
LINFLG = $0612

;; Nonzero while AUTO numbers lines.
AUTFLG = $0613

;; Nonzero when an error goes to the line in <ERRDST>, which ERROR GOTO sets.
ERRFLG = $0614

;; The line ERROR GOTO names.
ERRDST = $0615

;; The line of the last error, for ERL.
ERRLIN = $0617

;; The code of the last error, for ERR.
ERRCOD = $0619

;; The drives' descriptors, from drive 1's, laid out from <DRVDIR>.
;; See: <DRVINF>
DRVTAB = $061C

;; The sector buffers' descriptors, laid out from <BUFSEC>.
BUFTAB = $0634

;; The end of <BUFTAB>.
BUFEND = BUFTAB+BUFCNT*BUFLEN

;; A file's name as <PRSNAM> leaves it: eight characters, zeros after a shorter name. Also the header of a file
;; being loaded or saved, and SAVE's addresses.
;; See: <HDRMRK>
NAMBUF = $0650

;; The name's extension, three characters.
NAMEXT = $0658

;; The name's drive.
NAMDRV = $065B

;; The directory sector <OPNFIL> is searching.
SCNSEC = $065C

;; The end of the entries in that sector.
SCNEND = $065E

;; The directory sectors <OPNFIL> has left to search, or whether <PRSNAM> has seen the extension's dot.
SCNCNT = $0660

;; The bytes <RDWFIL> has left to move.
IOCNT = $0661

;; Where in a sector <RDWFIL> starts.
IOPOS = $0663

;; The position FROM gives, or without it the file's end, three bytes: where FWRITE writes, and with FROM where FREAD
;; and FLREAD start.
RECPOS = $0664

;; The descriptor of <RDWFIL>'s buffer.
IOBUF = $0667

;; The sector of the file <RDWFIL> is at.
IOSEC = $0669

;; The sectors in the file's extents up to and with the one <FNDEXT> is at.
EXTSEC = $066B

;; The sector of the file <FNDEXT> looks for.
EXTWNT = $066D

;; The directory sector being searched or read.
DIRSEC = $066F

;; Where <WRTFIL> writes from.
WRTADR = $0671

;; The bytes <WRTFIL> writes.
WRTCNT = $0673

;; The position <WRTFIL> writes at, three bytes.
WRTPOS = $0675

;; The address of the file control block <CREFIL> was given.
CREFCB = $0678

;; The new file's extension, while <CREFIL> uses <NAMEXT> for BAK, three bytes.
CREEXT = $067A

;; The number of the file control block <CREFIL> was given. In SuperDOS also nonzero while <FNDDIR> has the first
;; entry to leave.
CRENUM = $067D

;; <FNDDIR>'s count of entries, or whether FREAD has a FROM.
;; See: <FNDDIR>, <FILOPT>
SCNFLG = $067E

;; The descriptor of the buffer with the directory entry <GETDIR> read.
DIRBUF = $067F

;; The number of the directory entry <OPNFIL> is at.
SCNNUM = $0681

;; The number of the directory entry whose extents <FNDEXT> is at.
EXTDIR = $0682

;; The addresses of USR0 to USR9, ten of two bytes, which the cold start moves here to make room for the command
;; tables.
;; See: <DKINIT>
DOSUSR = $0683

;; Nonzero at a drive's number, 1 to 4, once <DRVINF> has read what disk is in it.
DRVVAL = $0696

;; The track each drive's head is on, at its number.
DR0TRK = $069A

;; Each drive's step rate, at its number: the low bits of the controller's restore and seek commands. The cold
;; start sets 2.
STPRAT = $069E

;; The tracks on each drive's disk, at its number.
DRVTRK = $06A2

;; The sectors on a track of each drive's disk, both sides, at its number.
DRVSEC = $06A6

;; Which directory sectors have changed: at a sector's number, a bit for each drive, bit 0 for drive 1.
;; See: <DIRSYN>, <PUTBUF>
DIRCHG = $06AA

;; The file control blocks, laid out from <FCBNAM>.
FCBTAB = $06BD

;; The end of <FCBTAB>.
FCBEND = FCBTAB+FCBCNT*FCBLEN

;; The four sector buffers, 256 bytes each, up to BASIC's graphics pages at $0C00.
SECBUF = $0800

;; Where BOOT loads another system. It starts with "OS", and the code to run follows.
;; See: <BOOT>
BOOTAD = $2600

;; A second ROM in the cartridge: if it starts with "EI", DragonDOS jumps past that when it has started. SuperDOS
;; does not look for one.
;; See: <DKINIT>
ROMEXT = $E000

; ----------------------------------------------------------------------------------------------------------------
; The disk controller
; ----------------------------------------------------------------------------------------------------------------

.if SUPERDOS
;; The WD1793 controller's command register when written, and its status register when read.
;;
;; Its track register follows at +1, its sector register at +2 and its data register at +3. DRQ, which asks for
;; each byte, lets the processor go on when <DSKREG> has it halted; INTRQ, which ends an operation, raises NMI when
;; <DSKREG> lets it.
FDCREG = $FF48

;; The drive control latch of Tandy's controller, which can only be written.
;;
;; Bits 0, 1 and 2 select drives 1, 2 and 3, bit 3 turns the motors on, bit 4 sets write precompensation, bit 5 selects
;; double density and lets INTRQ raise NMI, bit 6 selects the drive's second side, where Tandy's Disk BASIC selects its
;; last drive, and bit 7 halts the processor until the controller asks for a byte or ends the operation.
;; See: <DRGRAM>, <DRVBIT>
DSKREG = $FF40
.else
;; The WD2797 controller's command register when written, and its status register when read.
;;
;; Its track register follows at +1, its sector register at +2 and its data register at +3. DRQ, which asks for
;; each byte, is wired to the cartridge's CART line, and so sets PIA 1's CB1 flag and raises FIRQ; INTRQ, which
;; ends an operation, raises NMI when <DSKREG> lets it.
FDCREG = $FF40

;; The drive control latch, which can only be written.
;;
;; Bits 0 and 1 select the drive, bit 2 turns the motors on and lets a drive be selected, bit 3 selects single
;; density, bit 4 sets write precompensation, and bit 5 lets INTRQ raise NMI.
;; See: <DRGRAM>
DSKREG = $FF48
.endif

;; The direct page while a sector moves, which reaches the PIAs and the controller.
FDCDP = $FF

; ----------------------------------------------------------------------------------------------------------------
; Tokens and error codes
; ----------------------------------------------------------------------------------------------------------------

TK_FROM = $E5                       ;; FROM

DOS_FSTCMD = $CE                    ;; the first of DragonDOS's commands, AUTO
DOS_CMDS = 26                       ;; DragonDOS's commands
DOS_FSTFUN = $A2                    ;; the first of DragonDOS's functions, LOF
DOS_FUNS = 7                        ;; DragonDOS's functions

; DragonDOS's error codes: <DERRTAB> has their names. Some, such as FD, are BASIC's names too, with other codes.
DERR_NR = 128                       ;; not ready
DERR_SK = 130                       ;; the head did not reach the track
DERR_WP = 132                       ;; the disk is write protected
DERR_RT = 134                       ;; the record type is wrong; a write fault, the same bit, is not looked at
DERR_RF = 136                       ;; the sector was not found
DERR_CC = 138                       ;; the sector's check characters are wrong
DERR_LD = 140                       ;; a byte came or was wanted before BASIC was ready
DERR_BT = 142                       ;; the disk has no system to boot
DERR_IV = 144                       ;; the disk is not DragonDOS's
DERR_FD = 146                       ;; the directory is full
DERR_DF = 148                       ;; the disk is full
DERR_FS = 150                       ;; the file's name is not one
DERR_PT = 152                       ;; the file is protected
DERR_PE = 154                       ;; the position is past the file's end
DERR_FF = 156                       ;; the file was not found
DERR_FE = 158                       ;; the file exists
DERR_NE = 160                       ;; the file does not exist
DERR_TF = 162                       ;; too many files are open
DERR_PR = 164                       ;; a parameter is wrong
DERR_UK = 166                       ;; ?? ERROR, when a checked write finds the drive not ready
