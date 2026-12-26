; retrocore: style=strict

;; The numbers of the functions of MSX-DOS, which a program calls through $0005 with the number in C, and the codes of
;; its errors, which MSX-DOS2 gives in A. The first functions follow CP/M, and those from $40 on are only in MSX-DOS2.

; Functions.

;; Ends the program.
;; Also: _TERM0 (MSXDOS2F)
DOS_TERM0 = $00
;; Waits for a character and shows it.
;; Also: _CONIN (MSXDOS2F)
DOS_CONIN = $01
;; Writes a character.
;; Also: _CONOUT (MSXDOS2F)
DOS_CONOUT = $02
;; Reads from the auxiliary device.
;; Also: _AUXIN (MSXDOS2F)
DOS_AUXIN = $03
;; Writes to the auxiliary device.
;; Also: _AUXOUT (MSXDOS2F)
DOS_AUXOUT = $04
;; Writes to the printer.
;; Also: _LSTOUT (MSXDOS2F)
DOS_LSTOUT = $05
;; Reads a character if there is one, or writes one, without looking for control keys.
;; Also: _DIRIO (MSXDOS2F)
DOS_DIRIO = $06
;; Waits for a character without showing it or looking for control keys.
;; Also: _DIRIN (MSXDOS2F)
DOS_DIRIN = $07
;; Waits for a character without showing it.
;; Also: _INNOE (MSXDOS2F)
DOS_INNOE = $08
;; Writes a text that ends with a dollar sign.
;; Also: _STROUT (MSXDOS2F)
DOS_STROUT = $09
;; Reads a line.
;; Also: _BUFIN (MSXDOS2F)
DOS_BUFIN = $0A
;; Tells whether a character waits.
;; Also: _CONST (MSXDOS2F)
DOS_CONST = $0B
;; Gives the version of CP/M that the functions follow.
;; Also: _CPMVER (MSXDOS2F)
DOS_CPMVER = $0C
;; Writes the buffers out and goes back to drive A.
;; Also: _DSKRST (MSXDOS2F)
DOS_DSKRST = $0D
;; Selects a drive.
;; Also: _SELDSK (MSXDOS2F)
DOS_SELDSK = $0E
;; Opens a file with a control block.
;; Also: _FOPEN (MSXDOS2F)
DOS_FOPEN = $0F
;; Closes a file with a control block.
;; Also: _FCLOSE (MSXDOS2F)
DOS_FCLOSE = $10
;; Finds the first file that fits a control block.
;; Also: _SFIRST (MSXDOS2F)
DOS_SFIRST = $11
;; Finds the next one.
;; Also: _SNEXT (MSXDOS2F)
DOS_SNEXT = $12
;; Deletes files with a control block.
;; Also: _FDEL (MSXDOS2F)
DOS_FDEL = $13
;; Reads the next record with a control block.
;; Also: _RDSEQ (MSXDOS2F)
DOS_RDSEQ = $14
;; Writes the next record with a control block.
;; Also: _WRSEQ (MSXDOS2F)
DOS_WRSEQ = $15
;; Creates a file with a control block.
;; Also: _FMAKE (MSXDOS2F)
DOS_FMAKE = $16
;; Renames files with a control block.
;; Also: _FREN (MSXDOS2F)
DOS_FREN = $17
;; Gives the drives there are.
;; Also: _LOGIN (MSXDOS2F)
DOS_LOGIN = $18
;; Gives the current drive.
;; Also: _CURDRV (MSXDOS2F)
DOS_CURDRV = $19
;; Sets the address for transfers.
;; Also: _SETDTA (MSXDOS2F)
DOS_SETDTA = $1A
;; Gives a disk's clusters and free clusters.
;; Also: _ALLOC (MSXDOS2F)
DOS_ALLOC = $1B
;; Reads any record with a control block.
;; Also: _RDRND (MSXDOS2F)
DOS_RDRND = $21
;; Writes any record with a control block.
;; Also: _WRRND (MSXDOS2F)
DOS_WRRND = $22
;; Gives a file's size in records in a control block.
;; Also: _FSIZE (MSXDOS2F)
DOS_FSIZE = $23
;; Sets a control block's random record from its sequential one.
;; Also: _SETRND (MSXDOS2F)
DOS_SETRND = $24
;; Writes any number of records with a control block.
;; Also: _WRBLK (MSXDOS2F)
DOS_WRBLK = $26
;; Reads any number of records with a control block.
;; Also: _RDBLK (MSXDOS2F)
DOS_RDBLK = $27
;; Writes any record, and fills what is new before it with zeros.
;; Also: _WRZER (MSXDOS2F)
DOS_WRZER = $28
;; Gives the date.
;; Also: _GDATE (MSXDOS2F)
DOS_GDATE = $2A
;; Sets the date.
;; Also: _SDATE (MSXDOS2F)
DOS_SDATE = $2B
;; Gives the time.
;; Also: _GTIME (MSXDOS2F)
DOS_GTIME = $2C
;; Sets the time.
;; Also: _STIME (MSXDOS2F)
DOS_STIME = $2D
;; Has writes checked, or not.
;; Also: _VERIFY (MSXDOS2F)
DOS_VERIFY = $2E
;; Reads sectors.
;; Also: _RDABS (MSXDOS2F)
DOS_RDABS = $2F
;; Writes sectors.
;; Also: _WRABS (MSXDOS2F)
DOS_WRABS = $30
;; Gives a disk's parameters.
;; Also: _DPARM (MSXDOS2F)
DOS_DPARM = $31
;; Finds the first entry that fits a path.
;; Also: _FFIRST (MSXDOS2F)
DOS_FFIRST = $40
;; Finds the next one.
;; Also: _FNEXT (MSXDOS2F)
DOS_FNEXT = $41
;; Finds or makes the entry for a new file.
;; Also: _FNEW (MSXDOS2F)
DOS_FNEW = $42
;; Opens a file and gives its handle.
;; Also: _OPEN (MSXDOS2F)
DOS_OPEN = $43
;; Creates a file or directory.
;; Also: _CREATE (MSXDOS2F)
DOS_CREATE = $44
;; Closes a handle.
;; Also: _CLOSE (MSXDOS2F)
DOS_CLOSE = $45
;; Writes a handle's file out to the disk.
;; Also: _ENSURE (MSXDOS2F)
DOS_ENSURE = $46
;; Makes a second handle for an open file.
;; Also: _DUP (MSXDOS2F)
DOS_DUP = $47
;; Reads from a handle.
;; Also: _READ (MSXDOS2F)
DOS_READ = $48
;; Writes to a handle.
;; Also: _WRITE (MSXDOS2F)
DOS_WRITE = $49
;; Moves a handle's place in its file.
;; Also: _SEEK (MSXDOS2F)
DOS_SEEK = $4A
;; Asks about a handle's device, or sets its mode.
;; Also: _IOCTL (MSXDOS2F)
DOS_IOCTL = $4B
;; Tells whether a handle is of a certain file.
;; Also: _HTEST (MSXDOS2F)
DOS_HTEST = $4C
;; Deletes a file or directory.
;; Also: _DELETE (MSXDOS2F)
DOS_DELETE = $4D
;; Renames a file or directory.
;; Also: _RENAME (MSXDOS2F)
DOS_RENAME = $4E
;; Moves a file or directory.
;; Also: _MOVE (MSXDOS2F)
DOS_MOVE = $4F
;; Gives or sets a file's attributes.
;; Also: _ATTR (MSXDOS2F)
DOS_ATTR = $50
;; Gives or sets a file's date and time.
;; Also: _FTIME (MSXDOS2F)
DOS_FTIME = $51
;; Deletes a handle's file.
;; Also: _HDELETE (MSXDOS2F)
DOS_HDELETE = $52
;; Renames a handle's file.
;; Also: _HRENAME (MSXDOS2F)
DOS_HRENAME = $53
;; Moves a handle's file.
;; Also: _HMOVE (MSXDOS2F)
DOS_HMOVE = $54
;; Gives or sets the attributes of a handle's file.
;; Also: _HATTR (MSXDOS2F)
DOS_HATTR = $55
;; Gives or sets the date and time of a handle's file.
;; Also: _HFTIME (MSXDOS2F)
DOS_HFTIME = $56
;; Gives the address for transfers.
;; Also: _GETDTA (MSXDOS2F)
DOS_GETDTA = $57
;; Tells whether writes are checked.
;; Also: _GETVFY (MSXDOS2F)
DOS_GETVFY = $58
;; Gives a drive's current directory.
;; Also: _GETCD (MSXDOS2F)
DOS_GETCD = $59
;; Changes the current directory.
;; Also: _CHDIR (MSXDOS2F)
DOS_CHDIR = $5A
;; Takes a path apart.
;; Also: _PARSE (MSXDOS2F)
DOS_PARSE = $5B
;; Takes a file's name apart.
;; Also: _PFILE (MSXDOS2F)
DOS_PFILE = $5C
;; Checks a character of a name.
;; Also: _CHKCHR (MSXDOS2F)
DOS_CHKCHR = $5D
;; Gives the whole path of the last file found.
;; Also: _WPATH (MSXDOS2F)
DOS_WPATH = $5E
;; Writes the buffers out.
;; Also: _FLUSH (MSXDOS2F)
DOS_FLUSH = $5F
;; Starts a child process.
;; Also: _FORK (MSXDOS2F)
DOS_FORK = $60
;; Goes back to the parent process.
;; Also: _JOIN (MSXDOS2F)
DOS_JOIN = $61
;; Ends the program with an error code.
;; Also: _TERM (MSXDOS2F)
DOS_TERM = $62
;; Sets the program's routine for its end.
;; Also: _DEFAB (MSXDOS2F)
DOS_DEFAB = $63
;; Sets the program's routine for disk errors.
;; Also: _DEFER (MSXDOS2F)
DOS_DEFER = $64
;; Gives the last error code.
;; Also: _ERROR (MSXDOS2F)
DOS_ERROR = $65
;; Gives an error code's text.
;; Also: _EXPLAIN (MSXDOS2F)
DOS_EXPLAIN = $66
;; Formats a disk.
;; Also: _FORMAT (MSXDOS2F)
DOS_FORMAT = $67
;; Makes the RAM disk, removes it or tells its size.
;; Also: _RAMD (MSXDOS2F)
DOS_RAMD = $68
;; Sets the number of sector buffers.
;; Also: _BUFFER (MSXDOS2F)
DOS_BUFFER = $69
;; Has a drive's letter mean another drive.
;; Also: _ASSIGN (MSXDOS2F)
DOS_ASSIGN = $6A
;; Gives an environment item.
;; Also: _GENV (MSXDOS2F)
DOS_GENV = $6B
;; Sets an environment item.
;; Also: _SENV (MSXDOS2F)
DOS_SENV = $6C
;; Finds an environment item's name.
;; Also: _FENV (MSXDOS2F)
DOS_FENV = $6D
;; Has boot sectors checked, or not.
;; Also: _DSKCHK (MSXDOS2F)
DOS_DSKCHK = $6E
;; Gives the versions of MSX-DOS.
;; Also: _DOSVER (MSXDOS2F)
DOS_DOSVER = $6F
;; Tells whether the console is redirected, or sets it.
;; Also: _REDIR (MSXDOS2F)
DOS_REDIR = $70

; Errors.

;; Incompatible disk.
;; Also: NCOMP (MSXDOS2P)
DOSERR_NCOMP = $FF
;; Write error.
;; Also: WRERR (MSXDOS2P)
DOSERR_WRERR = $FE
;; Disk error.
;; Also: DISK (MSXDOS2P)
DOSERR_DISK = $FD
;; Not ready.
;; Also: NRDY (MSXDOS2P)
DOSERR_NRDY = $FC
;; Verify error.
;; Also: VERFY (MSXDOS2P)
DOSERR_VERFY = $FB
;; Data error.
;; Also: DATA (MSXDOS2P)
DOSERR_DATA = $FA
;; Sector not found.
;; Also: RNF (MSXDOS2P)
DOSERR_RNF = $F9
;; Write protected disk.
;; Also: WPROT (MSXDOS2P)
DOSERR_WPROT = $F8
;; Unformatted disk.
;; Also: UFORM (MSXDOS2P)
DOSERR_UFORM = $F7
;; Not a DOS disk.
;; Also: NDOS (MSXDOS2P)
DOSERR_NDOS = $F6
;; Wrong disk.
;; Also: WDISK (MSXDOS2P)
DOSERR_WDISK = $F5
;; Wrong disk for file.
;; Also: WFILE (MSXDOS2P)
DOSERR_WFILE = $F4
;; Seek error.
;; Also: SEEK (MSXDOS2P)
DOSERR_SEEK = $F3
;; Bad file allocation table.
;; Also: IFAT (MSXDOS2P)
DOSERR_IFAT = $F2
;; Used inside the kernel: no buffer is left to write out.
;; Also: NOUPB (MSXDOS2P)
DOSERR_NOUPB = $F1
;; Cannot format this drive.
;; Also: IFORM (MSXDOS2P)
DOSERR_IFORM = $F0
;; Internal error.
;; Also: INTER (MSXDOS2P)
DOSERR_INTER = $DF
;; Not enough memory.
;; Also: NORAM (MSXDOS2P)
DOSERR_NORAM = $DE
;; Invalid MSX-DOS call.
;; Also: IBDOS (MSXDOS2P)
DOSERR_IBDOS = $DC
;; Invalid drive.
;; Also: IDRV (MSXDOS2P)
DOSERR_IDRV = $DB
;; Invalid filename.
;; Also: IFNM (MSXDOS2P)
DOSERR_IFNM = $DA
;; Invalid pathname.
;; Also: IPATH (MSXDOS2P)
DOSERR_IPATH = $D9
;; Pathname too long.
;; Also: PLONG (MSXDOS2P)
DOSERR_PLONG = $D8
;; File not found.
;; Also: NOFIL (MSXDOS2P)
DOSERR_NOFIL = $D7
;; Directory not found.
;; Also: NODIR (MSXDOS2P)
DOSERR_NODIR = $D6
;; Root directory full.
;; Also: DRFUL (MSXDOS2P)
DOSERR_DRFUL = $D5
;; Disk full.
;; Also: DKFUL (MSXDOS2P)
DOSERR_DKFUL = $D4
;; Duplicate filename.
;; Also: DUPF (MSXDOS2P)
DOSERR_DUPF = $D3
;; Invalid directory move.
;; Also: DIRE (MSXDOS2P)
DOSERR_DIRE = $D2
;; Read only file.
;; Also: FILRO (MSXDOS2P)
DOSERR_FILRO = $D1
;; Directory not empty.
;; Also: DIRNE (MSXDOS2P)
DOSERR_DIRNE = $D0
;; Invalid attributes.
;; Also: IATTR (MSXDOS2P)
DOSERR_IATTR = $CF
;; Invalid . or .. operation. The program interface's document calls it `.DOT`.
DOSERR_DOT = $CE
;; System file exists.
;; Also: SYSX (MSXDOS2P)
DOSERR_SYSX = $CD
;; Directory exists.
;; Also: DIRX (MSXDOS2P)
DOSERR_DIRX = $CC
;; File exists.
;; Also: FILEX (MSXDOS2P)
DOSERR_FILEX = $CB
;; File already in use.
;; Also: FOPEN (MSXDOS2P)
DOSERR_FOPEN = $CA
;; Cannot transfer above 64K.
;; Also: OV64K (MSXDOS2P)
DOSERR_OV64K = $C9
;; File allocation error.
;; Also: FILE (MSXDOS2P)
DOSERR_FILE = $C8
;; End of file.
;; Also: EOF (MSXDOS2P)
DOSERR_EOF = $C7
;; File access violation.
;; Also: ACCV (MSXDOS2P)
DOSERR_ACCV = $C6
;; Invalid process id.
;; Also: IPROC (MSXDOS2P)
DOSERR_IPROC = $C5
;; No spare file handles.
;; Also: NHAND (MSXDOS2P)
DOSERR_NHAND = $C4
;; Invalid file handle.
;; Also: IHAND (MSXDOS2P)
DOSERR_IHAND = $C3
;; File handle not open.
;; Also: NOPEN (MSXDOS2P)
DOSERR_NOPEN = $C2
;; Invalid device operation.
;; Also: IDEV (MSXDOS2P)
DOSERR_IDEV = $C1
;; Invalid environment string.
;; Also: IENV (MSXDOS2P)
DOSERR_IENV = $C0
;; Environment string too long.
;; Also: ELONG (MSXDOS2P)
DOSERR_ELONG = $BF
;; Invalid date.
;; Also: IDATE (MSXDOS2P)
DOSERR_IDATE = $BE
;; Invalid time.
;; Also: ITIME (MSXDOS2P)
DOSERR_ITIME = $BD
;; RAM disk (drive H:) already exists.
;; Also: RAMDX (MSXDOS2P)
DOSERR_RAMDX = $BC
;; RAM disk does not exist.
;; Also: NRAMD (MSXDOS2P)
DOSERR_NRAMD = $BB
;; File handle has been deleted.
;; Also: HDEAD (MSXDOS2P)
DOSERR_HDEAD = $BA
;; Used inside the kernel: the end of a line.
;; Also: EOL (MSXDOS2P)
DOSERR_EOL = $B9
;; Invalid sub-function number.
;; Also: ISBFN (MSXDOS2P)
DOSERR_ISBFN = $B8
;; Ctrl+STOP pressed.
;; Also: STOP (MSXDOS2P)
DOSERR_STOP = $9F
;; Ctrl+C pressed.
;; Also: CTRLC (MSXDOS2P)
DOSERR_CTRLC = $9E
;; Disk operation aborted.
;; Also: ABORT (MSXDOS2P)
DOSERR_ABORT = $9D
;; Error on standard output.
;; Also: OUTERR (MSXDOS2P)
DOSERR_OUTERR = $9C
;; Error on standard input.
;; Also: INERR (MSXDOS2P)
DOSERR_INERR = $9B
;; Wrong version of COMMAND.
;; Also: BADCOM (MSXDOS2P)
DOSERR_BADCOM = $8F
;; Unrecognized command.
;; Also: BADCM (MSXDOS2P)
DOSERR_BADCM = $8E
;; Command too long.
;; Also: BUFUL (MSXDOS2P)
DOSERR_BUFUL = $8D
;; Used inside the command program.
;; Also: OKCMD (MSXDOS2P)
DOSERR_OKCMD = $8C
;; Invalid parameter.
;; Also: IPARM (MSXDOS2P)
DOSERR_IPARM = $8B
;; Too many parameters.
;; Also: INP (MSXDOS2P)
DOSERR_INP = $8A
;; Missing parameter.
;; Also: NOPAR (MSXDOS2P)
DOSERR_NOPAR = $89
;; Invalid option.
;; Also: IOPT (MSXDOS2P)
DOSERR_IOPT = $88
;; Invalid number.
;; Also: BADNO (MSXDOS2P)
DOSERR_BADNO = $87
;; File for HELP not found.
;; Also: NOHELP (MSXDOS2P)
DOSERR_NOHELP = $86
;; Wrong version of MSX-DOS.
;; Also: BADVER (MSXDOS2P)
DOSERR_BADVER = $85
;; Cannot concatenate destination file.
;; Also: NOCAT (MSXDOS2P)
DOSERR_NOCAT = $84
;; Cannot create destination file.
;; Also: BADEST (MSXDOS2P)
DOSERR_BADEST = $83
;; File cannot be copied onto itself.
;; Also: COPY (MSXDOS2P)
DOSERR_COPY = $82
;; Cannot overwrite previous destination file.
;; Also: OVDEST (MSXDOS2P)
DOSERR_OVDEST = $81
