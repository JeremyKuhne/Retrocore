;; DOS 2.0S: THE FILE MANAGER'S STORAGE
;;
;; The variables, a table each for the drives and the sector buffers, the file control blocks and the directory's
;; buffer. DOS sets all of it before it uses it, but for DRVMDL and DRVLBT, so the values are leftover: they are what
;; the disk has, from when its DOS.SYS was written.

;; The data in a sector of the drive's, DRVMDL itself; the two after it are for <DRIVE_128> and <DRIVE_256>.
DRVMDL:
    .byte DATA_128, DATA_128, DATA_256

;; The offset of a sector's last byte, the count, for the drive, DRVLBT itself; the two after it are for <DRIVE_128>
;; and <DRIVE_256>.
DRVLBT:
    .byte 127, 127, 255

;; The drive's type: <DRIVE_128> or <DRIVE_256>.
DRVTYP:
    .byte $01

;; The tries left for a disk command, less 1.
RETRY:
    .byte $03

;; The stack pointer <RETURN> puts back.
ENTSTK:
    .byte $F7

;; The command's IOCB and file control block, by offset.
CURFCB:
    .byte $10

;; The sector of the first free directory entry <SFDIR> passed, or $FF for none.
DHOLES:
    .byte $00

;; The free entry's offset in its sector.
DHOLED:
    .byte $00

;; The free entry's file number.
DHFNUM:
    .byte $00

;; The directory entry's offset in its sector.
CDIRD:
    .byte $00

;; The directory entry's sector, 0 to 7.
CDIRS:
    .byte $00

;; The directory entry's file number, 0 to 63.
SFNUM:
    .byte $00

;; The byte being read or written.
SVDBYT:
    .byte $9B

;; The first of the caller's three bytes that a sector's link goes over, in <WTBUR>.
SVD1:
    .byte $20

;; The second of the three.
SVD2:
    .byte $48

;; The third of the three.
SVD3:
    .byte $45

;; Bit 7 set once <FNDCODE> has come to the name's period.
EXTSW:

;; Working storage, the same byte as EXTSW.
FMSTEMP1:
    .byte $00

;; Working storage.
FMSTEMP2:
    .byte $03

;; Working storage: <CVDIGIT>'s place value.
FMSTEMP3:
    .byte $0A

;; Working storage; the next character's place in the directory's line, with bit 7 set after the last line.
FMSTEMP4:
    .byte $00

;; Bit 7 set when whole sectors are being written, clear when they are being read.
BURTYP:
    .byte $C0

;; Each drive's type, from D1: <DRIVE_NONE>, <DRIVE_128> or <DRIVE_256>.
DRVTBL:
    .byte $01, $01, $00, $00, $00, $00, $00, $00

;; Each sector buffer: 0 when it is free, a negative number when it is in use or there is none.
SECTBL:
    .byte $80, $00, $00, $FF, $FE, $FD, $FC, $FB, $FA, $F9, $F8, $F7, $F6, $F5, $F4, $F3

;; Each drive's VTOC buffer, low byte.
DBUFAL:
    .byte $FC, $7C, $00, $00, $00, $00, $00, $00

;; Each drive's VTOC buffer, high byte.
DBUFAH:
    .byte $1A, $1A, $00, $00, $00, $00, $00, $00

;; Each sector buffer's address, low byte.
SABUFL:
    .byte $7C, $FC, $7C, $CA, $00, $00, $44, $44, $4F, $53, $20, $20, $20, $1C, $1C, $1D

;; Each sector buffer's address, high byte.
SABUFH:
    .byte $1B, $1B, $1C, $1B, $00, $00, $00, $00, $00, $00, $00, $00, $00, $44, $4F, $53

;; The file's name, 11 characters with blanks, and one more.
FNAME:
    .byte $44, $4F, $53, $20, $20, $20, $20, $20, $53, $59, $53, $20

;; A second name; the file manager doesn't use it.
AFNAME:
    .byte $20, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00

;; The highest drive; the file manager doesn't use it.
MDRV:
    .byte $00

; Leftover: room to put the control blocks at $1381.

    .byte $00, $00, $00, $00, $00, $00, $00, $08, $00, $00, $80, $7D, $00, $00, $00

; The file control blocks, <FCB_SIZE> bytes for each IOCB, at its offset: the first's bytes have the names.

;; The file's number, times 4, as each sector's link has it.
FCBFNO:
    .byte $00

;; The open mode, from ICAX1; 0 for a file that isn't open.
FCBOTC:
    .byte $00

    .byte $00                       ; unused

;; <DFDNLD> for a file with a count in every sector, 0 for DOS 1's.
FCBSLT:
    .byte $00

;; The file's flags: <FCBFAS> and <FCBFSM>.
FCBFLG:
    .byte $00

;; The data in the sector: all it can have, or, when reading, all it has.
FCBMLN:
    .byte $00

;; The next byte's place in the sector.
FCBDLN:
    .byte $00

;; The file's sector buffer, from 1, or 0 for none.
FCBBUF:
    .byte $00

;; The sector in the buffer.
FCBCSN:
    .byte $00, $00

;; The next sector, or 0 for none.
FCBLSN:
    .byte $00, $00

;; An append's first new sector.
FCBSSN:
    .byte $00, $00

;; How many sectors have been written.
FCBCNT:
    .byte $00, $00

    ; the other seven
    .byte $00, $08, $00, $00, $80, $7D, $00, $01, $1C, $00, $00, $00, $00, $00, $18, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00

;; The directory sector's buffer, of which only 128 bytes are used: its first entry is the DOS.SYS being written. The
;; other half has the end of an earlier build of the resident part.
FILDIR:
    .byte $43, $00, $00, $04, $00, $44, $4F, $53, $20, $20, $20, $20, $20, $53, $59, $53
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $20, $8D, $16, $30, $15, $A0, $00, $60, $A9, $03, $9D, $42, $03, $A9
    .byte $9B, $9D, $44, $03, $A9, $14, $9D, $45, $03, $4C, $56, $E4, $8C, $FC, $14, $20
    .byte $8D, $16, $A9, $21, $9D, $42, $03, $20, $DB, $14, $A0, $00, $60, $4C, $56, $A9

; Leftover: up to the resident part's start.

    .byte $00, $8D, $55, $15, $A9, $51, $85, $0A, $A9, $17, $85, $0B, $A9, $9A, $8D, $0A
    .byte $02, $A9, $19, $8D, $0B, $02, $A9, $5D, $8D, $0C, $02, $A9, $19, $8D, $0D, $02
    .byte $20, $E0, $07, $A5, $08, $D0, $15, $A9, $C0, $8D, $54, $03, $A9, $16, $8D, $55
    .byte $03, $20, $4A, $15, $A9, $C0, $20, $5D, $15, $4C, $21, $19, $AD, $54, $15
