; COMMODORE 1581 DOS: THE TABLES, THE JUMP TABLE AND THE VECTORS ($DB36-$FFFF)

; The commands' and file types' tables, four patches, the copyright message, the jump table at $FF00 with the vectors
; that it goes through, and the processor's vectors.

;; The burst commands' handlers, by the command's number (bits 4-0 of its third byte): read, write, seek, format,
;; sector interleave, query disk format, status and the copy of the track cache (DUPLC1), each for drives 0 and 1. The
;; same with bit 4 set, but for the interleave (UNUSED) and the cache's dump (DUMPBUF). Then the U0> utilities and the
;; fast load. There is no drive 1.
CMDTBB:
    .word FSTRD
    .word NDKRD
    .word FSTWRT
    .word NDKWRT
    .word FSTSEK
    .word NDKRD
    .word FSTFMT
    .word FSTFMT
    .word CPMINT
    .word CPMINT
    .word QUERDK
    .word NDKRD
    .word INQST
    .word NDKRD
    .word DUPLC1
    .word DUPLC1
    .word FSTRD
    .word NDKRD
    .word FSTWRT
    .word NDKWRT
    .word FSTSEK
    .word NDKRD
    .word FSTFMT
    .word FSTFMT
    .word UNUSED
    .word UNUSED
    .word QUERDK
    .word NDKRD
    .word DUMPBUF
    .word DUMPBUF
    .word CHGUTL
    .word FSTLOAD

;; 6: the bytes of a track's entry in the BAM.
BAMSIZ:
    .byte 6

;; 4: where the disk's name starts in the header sector.
DSKNAM:
    .byte 4

;; The DOS commands' letters. A command's number is its index here. The slash is the partition command.
CMDTBL:
    .byte "VI/MBUP&CRSN"

;; The commands' routines, low bytes, in CMDTBL's order. They point to the jump table, so that a program in the drive
;; can change a vector.
CJUMPL:
    .byte <JVERDIR,<JINTDRV,<JPART
    .byte <JMEM,<JBLOCK,<JUSER
    .byte <JRECORD
    .byte <JUTLODR
    .byte <JDSKCPY
    .byte <JRENAME,<JSCRTCH,<JNEW

;; The same routines' high bytes. The five bytes after them are the syntax masks of copy, rename, scratch, new and
;; load, the bits that each forbids, which the parser reaches through STRUCT.
CJUMPH:
    .byte >JVERDIR,>JINTDRV,>JPART
    .byte >JMEM,>JBLOCK,>JUSER
    .byte >JRECORD
    .byte >JUTLODR
    .byte >JDSKCPY
    .byte >JRENAME,>JSCRTCH,>JNEW
    .byte %01010001
    .byte %11011101
    .byte %00011100
    .byte %10011110
    .byte %00011100

;; OPEN's modes: R, W, A, M.
MODLST:
    .byte "RWAM"

;; The file types that OPEN takes: D, S, P, U, L and C, the partition.
TPLST:
    .byte "DSPULC"

;; The first letters of the types' names in a directory: DEL, SEQ, PRG, USR, REL and CBM.
TYPLST:
    .byte "DSPURC"

;; Their second letters.
TP1LST:
    .byte "EERSEB"

;; Their third letters.
TP2LST:
    .byte "LQGRLM"

;; 0: BIT with it clears negative and overflow and sets zero.
ER00:
    .byte 0

;; $3F: BIT with it clears negative and overflow.
ER0:
    .byte $3F

;; $7F: BIT with it sets overflow and clears negative.
ER1:
    .byte $7F

;; $BF: BIT with it sets negative and clears overflow.
ER2:
    .byte $BF

;; $FF: BIT with it sets negative and overflow.
ER3:
    .byte $FF

; The head offsets that the older drives' error recovery steps through, 1, -1, -1, 1, ended by 0. Nothing here uses
; them.
OFFSET:
    .byte 1,$FF,$FF,1,0

;; Part of SPIN: sets the 8520's port to input, and flips its direction bit on and off again with the bus driver
;; turned to output, probably to clear a byte half shifted.
;; In: A = the value for CRA
SPIN_PATCH:
    STA CRA
    LDA PB
    ORA #FSDIR
    STA PB
    LDA CRA
    ORA #$40
    STA CRA
    AND #$BF
    STA CRA
    RTS

;; Part of SPOUT: sets the port, and flips its direction bit off and on, probably for the same reason.
;; In: A = the value for CRA
SPOUT_PATCH:
    STA CRA
    AND #$BF
    STA CRA
    ORA #$40
    STA CRA
    RTS

;; Part of SCRTCH: writes the BAM out before it goes on.
SCRTCH_PATCH:
    JSR MAPOUT
    JMP SC20

;; Part of the query command: gives the controller a command and, if that went well, has it read the next header.
;; In: A = the command, X = the job
;; Out: A = the job's result code
QUERY_PATCH:
    JSR STROBE_CONTROLLER
    CMP #2
    BCS QUERY_PATCH_RETURN
    LDA #SEEKHD_DV
    JSR STROBE_CONTROLLER
QUERY_PATCH_RETURN:
    RTS
    .byte "(C)1987 COMMODORE ELECTRONICS LTD., ALL RIGHTS RESERVED"
    .res $FF00-*,$FF

;; The jump table. Its first 22 entries go through vectors in RAM, which VECTORS copies from VECTS, so that a program
;; in the drive can take a routine over. The others jump to the ROM.
JIDLE:
    JMP (VIDLE)

JIRQ:
    JMP (VIRQ)

JNMI:
    JMP (VNMI)

JVERDIR:
    JMP (VVERDIR)

JINTDRV:
    JMP (VINTDRV)

JPART:
    JMP (VPART)

JMEM:
    JMP (VMEM)

JBLOCK:
    JMP (VBLOCK)

JUSER:
    JMP (VUSER)

JRECORD:
    JMP (VRECORD)

JUTLODR:
    JMP (VUTLODR)

JDSKCPY:
    JMP (VDSKCPY)

JRENAME:
    JMP (VRENAME)

JSCRTCH:
    JMP (VSCRTCH)

JNEW:
    JMP (VNEW)

;; Ends a command with the message for a failed job, through its vector. It never returns.
;; In: A = the job's result code, X = the job
ERROR:
    JMP (VERROR)

JATNSRV:
    JMP (VATNSRV)

JTALK:
    JMP (VTALK)

JLISTEN:
    JMP (VLISTEN)

JLCC:
    JMP (VLCC)

JTRANS_TS:
    JMP (VTRANS_TS)

;; Ends a command with an error message, through its vector. It never returns.
;; In: A = the error's number, in BCD
CMDER2:
    JMP (VCMDER2)
    .res $FF54-*,$FF

;; The entries that jump straight to the ROM.
JSTROBE_CONTROLLER:
    JMP STROBE_CONTROLLER

JCBMBOOT:
    JMP CBMBOOT

JCBMBOOTRTN:
    JMP CBMBOOTRTN

JSIGNATURE:
    JMP SIGNATURE

JDEJAVU:
    JMP VUJADE

NEWVECT:

JSPINOUT:
    JMP SPINOUT

JALLOCBUF:
    JMP ALLOCBUF

JINTDSK:
    JMP INTDSK

JDUMPTRK:
    JMP DUMPTRK
    .res $FF75-*,$FF

;; The vectors' first values, in the jump table's order.
VECTS:
    .word IDLE
    .word IRQ
    .word DIAGOK
    .word VERDIR
    .word INTDRV
    .word PART
    .word MEM
    .word BLOCK
    .word USER
    .word RECORD
    .word UTLODR
    .word DSKCPY
    .word RENAME
    .word SCRTCH
    .word NEW
    .word JERROR
    .word ATNSRV
    .word TALK
    .word LISTEN
    .word LCC
    .word TRANS_TS
    .word JCMDER2
    .res $FFAD-*,$FF

;; Copies the vectors to RAM, and points JHANDSK, a jump in RAM, at HANDSK.
VECTORS:
    LDY #LENV-1
VECTORS_COPY:
    LDA VECTS,Y
    STA SVECTS,Y
    DEY
    BPL VECTORS_COPY
    LDA #$4C
    STA JHANDSK
    LDA #<HANDSK
    STA JHANDSK+1
    LDA #>HANDSK
    STA JHANDSK+2
    RTS
    .res $FFEA-*,$FF

;; The U commands' routines: U1 and U2, then U3 to U8 in the buffer at $0500. The processor's NMI, reset and IRQ
;; vectors follow, and serve U9, U: and U;.
UBLOCK:
    .word UBLKRD
    .word UBLKWT
    .word $0500
    .word $0503
    .word $0506
    .word $0509
    .word $050C
    .word $050F
    .word NNMI
    .word DSKINT
    .word JIRQ
