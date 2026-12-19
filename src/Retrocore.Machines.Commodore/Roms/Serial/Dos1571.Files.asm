; COMMODORE 1571 DOS 3.0: CHANNELS, BUFFERS, THE JOB QUEUE, OPEN AND CLOSE ($CE0E-$DDF0)

; As in Dos1541.Files.asm, with the second side and the 1571's hooks.

;; Works out where the current channel's record lies in its relative file: its block, and the side sector and entry
;; that list that block. The record's byte offset (MULPLY) is divided by 254, the data bytes in a block; the remainder
;; plus 2 for the link is the place in the block (RELPTR). The quotient, the block's number, is divided by 120, the
;; blocks one side sector lists: the quotient is the side sector number (SSNUM) and the remainder, doubled and added
;; to 16, the entry in it (SSIND).
;; In: LINDX = the channel, RECL = the record number low byte, RECH = its high byte, RS = the record sizes, RECPTR =
;; the byte in the record
;; Out: RELPTR = the place in the block, SSNUM = the side sector, SSIND = the entry in it
FNDREL:
    JSR MULPLY
    JSR DIV254
    LDA ACCUM+1
    STA RELPTR
    JSR DIV120
    INC RELPTR
    INC RELPTR
    LDA RESULT
    STA SSNUM
    LDA ACCUM+1
    ASL
    CLC
    ADC #16
    STA SSIND
    RTS

;; Multiplies out where the current channel's record starts: (record - 1) x record size + RECPTR, the byte's offset in
;; the file's data. Records 0 and 1 are both the first, offset 0. A shift-and-add multiplication: each bit of the
;; record size, low first, adds the record number, doubled once for each bit passed, to RESULT.
;; In: LINDX = the channel, RECL = the record number low byte, RECH = its high byte, RS = the record sizes, RECPTR =
;; the byte in the record
;; Out: RESULT = the offset, three bytes
;; Uses: A, X, ACCUM, TEMP
MULPLY:
    JSR ZERRES
    STA ACCUM+3
    LDX LINDX
    LDA RECL,X
    STA ACCUM+1
    LDA RECH,X
    STA ACCUM+2
    BNE MUL25
    LDA ACCUM+1
    BEQ MUL50

;; Takes 1 from the record number.
MUL25:
    LDA ACCUM+1
    SEC
    SBC #1
    STA ACCUM+1
    BCS MUL50
    DEC ACCUM+2

;; Puts the record size into TEMP, the multiplier.
MUL50:
    LDA RS,X
    STA TEMP

;; Each bit of the size, low first: a 1 adds the shifted record number to RESULT.
MUL100:
    LSR TEMP
    BCC MUL200
    JSR ADDRES

;; Doubles the record number for the next bit.
MUL200:
    JSR ACCX2
    LDA TEMP
    BNE MUL100
    LDA RECPTR
    CLC
    ADC RESULT
    STA RESULT
    BCC MUL400
    INC RESULT+1
    BNE MUL400
    INC RESULT+2

;; The byte in the record has been added: done.
MUL400:
    RTS

;; Divides RESULT by 254, the data bytes in a block: the quotient goes into RESULT, the remainder into ACCUM+1. It
;; loads the divisor and skips DIV120's own load of 120 with a BIT, so DIV120 must follow it.
;; In: RESULT = the dividend, three bytes
;; Out: RESULT = the quotient, ACCUM+1 = the remainder
;; Uses: A, X, ACCUM, TEMP
DIV254:
    LDA #254
    .byte SKIP2

;; Divides RESULT by 120, the blocks a side sector lists, or by the 254 that DIV254 has already stored: the quotient
;; goes into RESULT, the remainder into ACCUM+1. Each pass moves the dividend's whole 256s (for 120, its 128s) into
;; the quotient and adds back what they were short of the divisor, until under 256 is left; the divisor is then taken
;; off once more if it fits.
;; In: RESULT = the dividend, three bytes
;; Out: RESULT = the quotient, ACCUM+1 = the remainder
;; Uses: A, X, ACCUM, TEMP
DIV120:
    LDA #120
    STA TEMP
    LDX #3

;; Swaps RESULT with ACCUM+1 to +3: the dividend goes into the accumulator.
DIV100:
    LDA ACCUM,X
    PHA
    LDA RESULT-1,X
    STA ACCUM,X
    PLA
    STA RESULT-1,X
    DEX
    BNE DIV100
    JSR ZERRES

;; Each step: the accumulator divided by 256.
DIV150:
    LDX #0

;; A byte at a time, leaving the low byte in ACCUM.
DIV200:
    LDA ACCUM+1,X
    STA ACCUM,X
    INX
    CPX #4
    BCC DIV200
    LDA #0
    STA ACCUM+3
    BIT TEMP
    BMI DIV300
    ASL ACCUM
    PHP
    LSR ACCUM
    PLP
    JSR ACC200

;; Adds the step's quotient to RESULT and makes it the leftover: times 2 for 254, times 8 for 120.
DIV300:
    JSR ADDRES
    JSR ACCX2
    BIT TEMP
    BMI DIV400
    JSR ACCX4

;; Adds the low byte back in.
DIV400:
    LDA ACCUM
    CLC
    ADC ACCUM+1
    STA ACCUM+1
    BCC DIV500
    INC ACCUM+2
    BNE DIV500
    INC ACCUM+3

;; Another step while what is left is 256 or more.
DIV500:
    LDA ACCUM+3
    ORA ACCUM+2
    BNE DIV150
    LDA ACCUM+1
    SEC
    SBC TEMP
    BCC DIV700
    INC RESULT
    BNE DIV600
    INC RESULT+1
    BNE DIV600
    INC RESULT+2

;; Under 256 but not under the divisor: one more in RESULT, the divisor off the remainder.
DIV600:
    STA ACCUM+1

;; Done.
DIV700:
    RTS

;; Clears RESULT's three bytes.
;; Out: A = 0, RESULT = 0
;; Keeps: X, Y
ZERRES:
    LDA #0
    STA RESULT
    STA RESULT+1
    STA RESULT+2
    RTS

;; Multiplies ACCUM+1 to +3 by 4, by doubling twice.
;; Out: carry = the bit shifted out of the top byte
ACCX4:
    JSR ACCX2

;; Multiplies ACCUM+1 to +3 by 2: clears carry, then rotates them left through it.
;; Out: carry = the bit shifted out of the top byte
ACCX2:
    CLC

;; Rotates ACCUM+1 to +3 left through carry, as a 24-bit shift.
;; In: carry = the bit that enters the low byte
;; Out: carry = the bit shifted out of the top byte
ACC200:
    ROL ACCUM+1
    ROL ACCUM+2
    ROL ACCUM+3
    RTS

;; Adds ACCUM+1 to +3 to RESULT, a byte at a time, as a 24-bit sum.
;; Out: carry = set when the sum overflows three bytes, X = 0
;; Uses: A
ADDRES:
    CLC
    LDX #$FD

;; Each byte of the sum, X counting up from $FD.
ADD100:
    LDA RESULT+3,X
    ADC ACCUM+4,X
    STA RESULT+3,X
    INX
    BNE ADD100
    RTS

;; Starts the list of channels in order of use afresh: channels 0 to 3, then the BAM's channel last, five entries in
;; LRUTBL, which STLBUF reads.
;; Out: X = CMDCHN
;; Uses: A
;; Keeps: Y
LRUINT:
    LDX #0
LRUILP:
    TXA
    STA LRUTBL,X
    INX
    CPX #CMDCHN
    BNE LRUILP
    LDA #BLINDX
    STA LRUTBL,X
    RTS

;; Makes the current channel the most recently used, by moving it to the end of LRUTBL and shifting the others down. A
;; channel the list does not hold resets it (LRUINT), which ends the routine.
;; In: LINDX = the channel
;; Uses: A, X, Y
LRUUPD:
    LDY #CMDCHN
    LDX LINDX
LRULP1:
    LDA a:LRUTBL,Y
    STX LRUTBL,Y
    CMP LINDX
    BEQ LRUEXT
    DEY
    BMI LRUINT
    TAX
    JMP LRULP1
LRUEXT:
    RTS

;; Makes the current channel's other buffer the active one, and waits for that buffer's job. A channel with one buffer
;; first gets a second, error 70 if none is free. The block the active buffer links to is then read into the second
;; buffer, so that it is ready, unless the buffer was last written (a file being written only swaps) or the file's
;; last block has no link. Relative files use this throughout.
;; In: LINDX = the channel
;; Out: A = the job's result code
;; Errors: error 70, NOCHNL, when no buffer is free for the second one.
;; Keeps: TRACK, SECTOR
DBLBUF:
    JSR LRUUPD
    JSR GETINA
    BNE DBL15
    JSR SETDRN
    JSR GETBUF
    BMI DBL30
    JSR PUTINA
    LDA TRACK
    PHA
    LDA SECTOR
    PHA
    LDA #1
    JSR DRDBYT
    STA SECTOR
    LDA #0
    JSR DRDBYT
    STA TRACK
    BEQ DBL10
    JSR TYPFIL
    BEQ DBL05
    JSR TSTWRT
    BNE DBL05
    JSR TGLBUF
    JMP DBL08

;; Relative, or reading: swaps the buffers and reads the linked block into the new active buffer.
DBL05:
    JSR TGLBUF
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
    JSR PUTINA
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

; Takes the byte the bus has received for the current secondary address. Bytes for secondary address 15 go into the
; command buffer, until it is full, and the last of them (EOIFLG clear) tells the main loop a command is waiting
; (CMDWAT). Other bytes go into the file: a sequential file's, a relative file's record or a direct channel's buffer.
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

;; The I command, in the command table: parses the drive number and initializes that drive, which ends the command.
;; -05 goes through PTCH74, which sets WPSW and SWAPFG first; -03 calls INITDR directly.
INTDRV:
    JSR SIMPRS
.if REVISION = 3
    JSR INITDR
.else
    JSR PTCH74
.endif
ID20:
    JMP ENDCMD

;; Gives the BAM its buffer if it has none, and seeks to the directory track, which reads the disk's ID into HEADER.
;; In 1571 mode the seek goes through PTCH24, which also probes the second side to decide MAXTRK. The no-buffer path
;; loads error 70 (NOCHNL) and enters the error routine at CMDER3 in -03 and at CMDER2 in -05, which adds the message.
;; Out: A = the job's result code
ITRIAL:
    JSR BAM2A
    TAY
    LDX BUF0,Y
    CPX #$FF
    BNE IT30
    PHA
    JSR GETBUF
    TAX
    BPL IT20
    LDA #NOCHNL
.if REVISION = 3
    JSR CMDER3
.else
    JSR CMDER2
.endif

;; The buffer, marked inactive, becomes the BAM's.
IT20:
    PLA
    TAY
    TXA
    ORA #$80
    STA a:BUF0,Y

;; The buffer becomes the job, with the header 18/0, and the seek is run.
IT30:
    TXA
    AND #$F
    STA JOBNUM
    LDX #0
    STX SECTOR
    LDX DIRTRK
    STX TRACK
    JSR SETH
    LDA #SEEK
    JMP PTCH24

;; Initializes the current drive: forgets its BAM images, closes its channels, seeks the directory track and keeps the
;; disk's ID, reads the BAM, notes its DOS version, and clears the drive's changed and not-ready flags. On a 1571 disk
;; in 1571 mode the read of the BAM also finds out whether the disk is double sided (PTCH23 in -03, PTCH73 in -05).
;; In: DRVNUM = the drive
;; Errors: any a job's error gives.
INITDR:
    JSR CLNBAM
    JSR CLDCHN
    JSR ITRIAL
    LDX DRVNUM
    LDA #0
    STA MDIRTY,X
    TXA
    ASL
    TAX
    LDA HEADER
    STA DSKID,X
    LDA HEADER+1
    STA DSKID+1,X
.if REVISION = 3
    JSR PTCH23
.else
    JSR PTCH73
.endif
    LDA JOBNUM
    ASL
    TAX
    LDA #2
    STA BUFTAB,X
    LDA (BUFTAB,X)
    LDX DRVNUM
    STA DSKVER,X
    LDA #0
    JMP PTCH51
    NOP

;; Same address as NFCALC: where PTCH51, which clears the drive's WPSW and NODRV flags, returns to.
RTCH51:

;; Counts the blocks the BAM shows free, leaving out the directory track's, into NDBL and NDBH for the drive; in 1571
;; mode on a double-sided disk PTCH40 adds the second side's count. The BAM-building routines jump here after they
;; build a BAM. RTCH51 is the same address, where PTCH51 returns.
;; In: DRVNUM = the drive
NFCALC:
    JSR SETBPT
    LDY #4
    LDA #0
    TAX

;; Each track's count.
NUMF1:
    CLC
    ADC (BMPNT),Y
    BCC NUMF2
    INX

;; Four bytes on; track 18's entry ($48) skipped.
NUMF2:
    INY
    INY
    INY
    INY
    CPY #$48
    BEQ NUMF2
    CPY #$90
    BNE NUMF1
    PHA
    TXA
    LDX DRVNUM
    STA NDBH,X
    PLA
    JMP PTCH40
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
    LDA #READ
    BNE STRTIT

;; Starts a write job on the active buffer. Its header is the caller's to set already. The buffer's pointer is zeroed
;; and, for a channel of a type below relative, the channel's block count goes up.
;; Out: X = the buffer
WRTBUF:
    LDA #WRITE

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
    JSR GETPRE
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
RD01:
    STA a:CHNRDY,Y
    LDA DATA
    RTS

;; The other buffer: its link, and a read of the block after into this one.
RD1:
    JSR DBLBUF
    LDA #0
    JSR SETPNT
    JSR GETBYT
    CMP #0
    BEQ RD4
    STA TRACK
    JSR GETBYT
    STA SECTOR
    JSR DBLBUF
    JSR SETDRN
    JSR SETHDR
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
    JSR SETDRN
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

;; Same as INCPTR (the same address).
INCPNT:
    STA TEMP
    JSR GETPNT
    CLC
    ADC TEMP
    STA BUFTAB,X
    STA DIRBUF
    RTS

;; Sets the current drive to the one the active buffer's last job was for.
;; Out: DRVNUM = the drive, X = the buffer
;; Uses: A
SETDRN:
    JSR GETACT
    TAX
    LDA LSTJOB,X
    AND #1
    STA DRVNUM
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
GETR52:
    ORA #$80

;; The secondary address's entry in LINTAB = the channel.
GETR55:
    STA LINTAB,X
GETBF:
    AND #$3F
    TAY
    LDA #$FF
    STA a:BUF0,Y
    STA a:BUF1,Y
    STA a:SS,Y
GETR3:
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

;; Frees a secondary address's channel, except for 15's, which is never freed: its entry is cleared, its status set
;; not ready, its buffers released and its place marked free in LINUSE.
;; In: SA = the secondary address
;; Uses: A, X, Y, LINDX
FRECHN:
    LDA SA
    CMP #$F
    BNE FRECO
    RTS

;; Releases the channel, whether it was a read or a write channel (FRERD and FREWRT are the same address).
FRECO:
FRERD:
FREWRT:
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
RELINX:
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
    JSR FREBUF

;; Returns.
REL3:
    RTS

;; Takes a free buffer, looking in the second byte of BUFUSE first, then the first, and stealing an inactive one
;; (STLBUF) when none is free. Once the buffer's last job is done its JOBS and LSTJOB entries are given DRVNUM, and
;; its pointer is set to 2.
;; In: DRVNUM = the drive
;; Out: A = the buffer's number, X = the same, negative (A = $FF) when there is none
;; Keeps: Y
GETBUF:
    TYA
    PHA
    LDY #1
    JSR FNDBUF
    BPL GBF1
    DEY
    JSR FNDBUF
    BPL GBF1
    JSR STLBUF
    TAX
    BMI GBF2

;; Waits for the buffer's job, then sets it up.
GBF1:
    LDA JOBS,X
    BMI GBF1
    LDA DRVNUM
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

;; Finds the first free buffer in a byte of BUFUSE and marks it used.
;; In: Y = 0 for buffers 0 to 7, 1 for buffers 8 to 15
;; Out: X = the buffer's number, negative when the byte has none free
;; Uses: A, Y
FNDBUF:
    LDX #7
FB1:
    LDA BUFUSE,Y
    AND BMASK,X
    BEQ FB2
    DEX
    BPL FB1
    RTS

;; Marks the bit found.
FB2:
    LDA BUFUSE,Y
    EOR BMASK,X
    STA BUFUSE,Y
    TXA
    DEY
    BMI FB3
    CLC
    ADC #8
FB3:
    TAX

;; Returns (FREIAC ends here when there is nothing to free).
FRI20:
    RTS

;; Frees the current channel's inactive buffer, if it has one, which empties its slot. Relative files use it.
;; In: LINDX = the channel
;; Uses: A, X, Y
FREIAC:
    LDX LINDX
    LDA BUF0,X
    BMI FRI10
    TXA
    CLC
    ADC #MXCHNS+1
    TAX
    LDA BUF0,X
    BPL FRI20
FRI10:
    CMP #$FF
    BEQ FRI20
    PHA
    LDA #$FF
    STA BUF0,X
    PLA

;; Marks a buffer free in BUFUSE, by rotating its 16 bits once round and clearing the buffer's on the way.
;; In: A = the buffer's number
;; Uses: A, X, Y
FREBUF:
    AND #$F
    TAY
    INY
    LDX #16
FREB1:
    ROR BUFUSE+1
    ROR BUFUSE
    DEY
    BNE FREB2
    CLC
FREB2:
    DEX
    BPL FREB1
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

;; Frees every channel, of secondary addresses 14 down to 0, whose active buffer's last job was for the current drive.
;; In: DRVNUM = the drive
;; Uses: A, X, Y, SA, LINDX
CLDCHN:
    LDA #14
    STA SA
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
    CMP DRVNUM
    BNE CLD2
    JSR FRECHN
CLD2:
    DEC SA
    BPL CLSD
    RTS

;; Takes an inactive buffer from a channel, trying the least recently used channels first (LRUTBL). Only a buffer
;; whose job finished without an error is taken; its slot is emptied. In -05 the check of the job's code goes through
;; PTCH54, which also accepts code 15 (no drive) as finished.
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

;; Its second buffer.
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

;; Waits for its job; one with an error is passed over (-03), or, in -05, passed to PTCH54.
STL40:
    LDA JOBS,X
    BMI STL40
.if REVISION = 3
    CMP #2
    BCC STL50
.else
    JMP PTCH54
    NOP
.endif

;; Where PTCH54 returns for a job that did not finish well: the search goes on.
RTCH54:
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
GET2:
    JSR TYPFIL
    CMP #4
    BCC SEQGET

;; A direct channel's next byte; after the last the pointer wraps. Only the direct type (7) gets here: a user channel
;; (type 3) takes SEQGET.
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

;; The byte at the pointer goes into CHNDAT, and the channel is marked ready, with EOI at LSTCHR (PUT and the block
;; commands enter here).
RNGET2:
    LDA (BUFTAB,X)
RNGET4:
    STA CHNDAT,Y
    LDA BUFTAB,X
    CMP LSTCHR,Y
    BNE RNGET3
    LDA #RNDEOI
    STA a:CHNRDY,Y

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
    LDA #READ
    BNE DRT

;; Writes the buffer of JOBNUM to TRACK and SECTOR, and waits for it.
;; In: JOBNUM = the job, TRACK = the block's track, SECTOR = its sector
DRTWRT:
    LDA #WRITE

;; Runs the job in A for DRVNUM, its header set, and waits (DRTRD and DRTWRT enter here).
;; In: A = the job command
DRT:
    ORA DRVNUM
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

;; Adds a block to the directory: allocates the next block, three sectors on from the last on track 18, links the
;; current one to it and writes it, then clears the buffer for the new block, whose link is 0 and $FF. Errors: error
;; 72, DSKFUL, when no block is free.
NXDRBK:
    JSR CURBLK
    LDA #1
    STA TEMP
    LDA SECINC
    PHA
    LDA #3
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

;; Loads the pointer of the buffer in A, not the active buffer's: DIRBUF gets its position and its page (GP1 is the
;; same address).
;; In: A = the buffer
SETDIR:

;; Same address as SETDIR.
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

;; Starts job X's command in CMD on the drive of that job's last job: sets the command's drive bit and falls into
;; SETJOB.
;; In: X = the job, CMD = the command
SETLJB:
    LDA LSTJOB,X
    AND #1
    ORA CMD

;; Starts a job: checks its header against the disk and queues its command. The header's track must be from 1 to below
;; MAXTRK (36 or 71, one past the last track, set by the disk in the 1571's drive), and, for a write, its sector below
;; the track's count and its disk must also be of this DOS's version, or none is read yet. CMD holds the header's
;; sector while it is checked.
;; In: A = the command, with its drive bit, X = the job
;; Out: JOBNUM = the job
;; Errors: error 66, BADTS, for a bad header; error 73, CBMV2, for a write to a disk of another version.
SETJOB:
    PHA
    STX JOBNUM
    TXA
    ASL
    TAX
    LDA HDRS+1,X
    STA CMD
    LDA HDRS,X
    BEQ TSERR
    CMP MAXTRK
    BCS TSERR
    TAX
    PLA
    PHA
    AND #$F0
    CMP #WRITE
    BNE SJB1
    PLA
    PHA
    LSR
    BCS SJB2
    LDA DSKVER
    BCC SJB3

;; A = drive 1's DSKVER.
SJB2:
    LDA DSKVER+1

;; A version of 0 (none read yet) passes; any other must be VERNUM.
SJB3:
    BEQ SJB4
    CMP VERNUM
    BNE VNERR

;; A write's sector must be below the track's sector count.
SJB4:
    TXA
    JSR MAXSEC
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

;; Checks TRACK, from 1 to below MAXTRK, and SECTOR, below the track's sector count, and returns if they are good.
;; In: TRACK = the block's track, SECTOR = its sector
;; Errors: error 66, BADTS.
TSCHK:
    LDA TRACK
    BEQ TSER1
    CMP MAXTRK
    BCS TSER1
    JSR MAXSEC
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

;; The tail of SETJOB, reached with the command on the stack: puts the command in CMD and for job JOBNUM in the job
;; queue and in its last-job entry, which starts the job.
;; In: JOBNUM = the job, the stack = the command
SJB1:
    LDX JOBNUM
    PLA
    STA CMD
    STA JOBS,X
    STA LSTJOB,X
    RTS

;; Reads the job's sector and waits, by running DOJOB with the read command.
;; In: JOBNUM = the job, TRACK = the block's track, SECTOR = its sector
DOREAD:
    LDA #READ
    BNE DOJOB

;; Writes the job's sector and waits: DOJOB with the write command.
;; In: JOBNUM = the job, TRACK = the block's track, SECTOR = its sector
DOWRIT:
    LDA #WRITE

;; Runs the job command in A, for the current drive and JOBNUM's job, and waits for it. It falls into WATJOB.
;; In: A = the command, without its drive bit, DRVNUM = the drive, JOBNUM = the job
;; Out: A = the job's result code
;; Errors: the job's error. Only the codes that are not retried (8, 11, 15) and the bump path return it instead when
;; bit 7 of JOBRTN asks.
DOJOB:
    ORA DRVNUM
    LDX JOBNUM

;; Runs command A, which already has its drive bit, for job X.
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
;; Errors: the job's error, as for DOJOB.
WATJOB:
    JSR TSTJOB
    BCS WATJOB
    PHA
    LDA #0
    STA JOBRTN
    PLA
    RTS

;; Tests job X once, recovering from its error if it has one.
;; In: X = the job
;; Out: carry = set while the job is still running, clear when it is done, A = the job's result code
;; Errors: the job's error, as for DOJOB.
TSTJOB:
    LDA JOBS,X
    BMI NOTYET
    CMP #2
    BCC OK
    CMP #8
    BEQ TJ10
    CMP #11
    BEQ TJ10
    CMP #$F
    BNE RECOV

;; Write protect (8), ID mismatch (11) and no drive (15) are not retried: returned if JOBRTN asks, else reported.
TJ10:
    BIT JOBRTN
    BMI OK
    JMP QUIT2

; Carry clear: done.
OK:
    CLC
    RTS

;; Carry set: still running.
NOTYET:
    SEC
    RTS

;; Error recovery: selects the job's drive and its LED mask, and retries the job REVCNT times.
RECOV:
    TYA
    PHA
    LDA DRVNUM
    PHA
    LDA LSTJOB,X
    AND #1
    STA DRVNUM
    TAY
    LDA LEDMSK,Y
    STA ERLED
    JSR DOREC
    CMP #2
    BCS REC01
    JMP REC95

;; Keeps the job's type, and turns a write into a sector seek (SECSEK) for the rest of the recovery, so nothing is
;; written while the head is off.
REC01:
    LDA LSTJOB,X
    AND #$F0
    PHA
    CMP #WRITE
    BNE REC0
    LDA DRVNUM
    ORA #SECSEK
    STA LSTJOB,X

;; Unless REVCNT bit 6 turns them off, retries with the head offset by each entry of OFFSET in turn.
REC0:
    BIT REVCNT
    BVS REC5
    LDA #0
    STA EPTR
    STA TOFF

;; Moves the head by the next offset (through PTCH12, which also keeps the offset in ADRSED), subtracts it from TOFF
;; (the negated total, for PTCH13 to undo), and retries; a 0 ends the table.
REC1:
    LDY EPTR
    LDA TOFF
    SEC
    SBC OFFSET,Y
    STA TOFF
    LDA OFFSET,Y
    JSR PTCH12
    INC EPTR
    JSR DOREC
    CMP #2
    BCC REC3
    LDY EPTR
    LDA OFFSET,Y
    BNE REC1

;; Moves the head back by the total offset (PTCH13).
REC3:
    LDA TOFF
    JSR PTCH13
    LDA JOBS,X
    CMP #2
    BCC REC9

;; REVCNT bit 7 clear: tries a bump.
REC5:
    BIT REVCNT
    BPL REC7

; Recovery failed: restores a write job in LSTJOB.
QUIT:
    PLA
    CMP #WRITE
    BNE QUIT2
    ORA DRVNUM
    STA LSTJOB,X

;; Reports the job's code as a DOS error through ERROR, which does not return.
QUIT2:
    LDA JOBS,X
    JSR ERROR

;; Returns the error if JOBRTN asks; else queues a bump on the drive.
REC7:
    PLA
    BIT JOBRTN
    BMI REC95
    PHA
    LDA #BUMP
    ORA DRVNUM
    STA JOBS,X

;; Waits for the bump, then retries the job through DOREC (up to REVCNT bits 0-5 times).
REC8:
    JSR STBCTL
    NOP
    JSR DOREC
    CMP #2
    BCS QUIT

;; The job, or its sector seek, worked: a write is put back and retried for real.
REC9:
    PLA
    CMP #WRITE
    BNE REC95
    ORA DRVNUM
    STA LSTJOB,X
    JSR DOREC
    CMP #2
    BCS QUIT2

;; Restores DRVNUM and Y; A = the job's code, carry clear.
REC95:
    PLA
    STA DRVNUM
    PLA
    TAY
    LDA JOBS,X
    CLC
    RTS

;; Moves the head by half-tracks, one MOVHED at a time: inward for a positive count, outward for a negative one.
;; In: A = the half-tracks, signed
;; Out: A = 0
HEDOFF:
    CMP #0
    BEQ HOF3
    BMI HOF2

;; One half-track inward (Y = 1).
HOF1:
    LDY #1
    JSR MOVHED
    SEC
    SBC #1
    BNE HOF1
    BEQ HOF3

;; One half-track outward (Y = $FF).
HOF2:
    LDY #$FF
    JSR MOVHED
    CLC
    ADC #1
    BNE HOF2
HOF3:
    RTS

;; Asks the controller for one half-track step, by putting it in the drive's PHASE entry for the end of the pass to
;; act on, and waits until the controller has taken it.
;; In: Y = 1 to step in, $FF to step out
;; Keeps: A
MOVHED:
    PHA
    TYA
    LDY DRVNUM
    STA PHASE,Y
MH10:
    CMP PHASE,Y
    BEQ MH10
    LDA #0
    STA PHASE,Y
    PLA
    RTS

;; Requeues the job's last command up to REVCNT bits 0 to 5 times, flashing the drive's LED on each try, until it
;; works, and leaves the LED on.
;; In: X = the job
;; Out: A = the job's result code
;; Uses: Y
DOREC:
    LDA REVCNT
    AND #$3F
    TAY

;; Toggles the LED and requeues the job.
DOREC1:
    LDA ERLED
    EOR LEDPRT
    STA LEDPRT
    LDA LSTJOB,X
    STA JOBS,X
DOREC2:
    JSR STBCTL
    NOP
    CMP #2
    BCC DOREC3
    DEY
    BNE DOREC1

;; Turns the LED back on and returns the code.
DOREC3:
    PHA
    LDA ERLED
    ORA LEDPRT
    STA LEDPRT
    PLA
    RTS

;; Sets the active buffer's job header to TRACK and SECTOR.
;; In: TRACK = the block's track, SECTOR = its sector
;; Out: X = twice the current drive
SETHDR:
    JSR GETACT

;; The same for buffer A. Leaves X = DRVNUM x 2.
;; In: A = the buffer
SETH:
    ASL
    TAY
    LDA TRACK
    STA a:HDRS,Y
    LDA SECTOR
    STA a:HDRS+1,Y
    LDA DRVNUM
    ASL
    TAX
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
    LDA FILDRV
    AND #1
    STA DRVNUM
    LDX JOBNUM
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

;; No deleted slot noted: the search goes on for one.
AF10:
    LDA #1
    STA DELIND
    JSR SEARCH
    BNE AF20

;; None: a new block, its first slot.
AF15:
    JSR NXDRBK
    LDA SECTOR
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
    LDA DRVNUM
    STA FILDRV
    RTS

; OPEN, for a secondary address other than 15: takes the name sent, looks it up in the directory and opens a channel
; for it, by the mode and type the name gives. "*" loads the last program, "$" the directory and "#" a direct channel;
; anything else is read, write, replace (with "@"), append or modify. The command ends through ENDCMD.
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
OP02:
    STA TRACK
    LDA PRGDRV
    STA DRVNUM
    STA FILDRV
    LDA #PRGTYP
    STA PATTYP
    LDA PRGSEC
    STA SECTOR
    JSR SETLDS
    JSR OPNRCH
    LDA #PRGTYP+PRGTYP
    ORA DRVNUM

;; Stores the file type in A, and ends the command.
;; In: A = the file type, with the drive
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
    LDA DRVNUM
    ORA #SEQTYP+SEQTYP
    JMP ENDRD

;; "#": a direct channel (the block command's).
OP041:
    CPX #'#'
    BNE OP042
    JMP OPNBLK

;; No program loaded yet: drive 0 initialized, and its first program.
OP0415:
    LDA #PRGTYP
    STA TYPFLG
    LDA #0
    STA DRVNUM
    STA LSTDRV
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
OP05:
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
    LDA #$40
    STA WBAM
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
OP77:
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
OP95:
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

;; Opens a write channel on the drive of the name, and adds its directory entry; it falls into the end of OPEN.
OPWRIT:
    LDA FILDRV
    AND #1
    STA DRVNUM
    JSR OPNWCH
    JSR ADDFIL

;; A load or save keeps the file's start (PRGTRK, PRGSEC, PRGDRV) for "*"; the command ends (OPEN enters here).
OPFIN:
    LDA SA
    CMP #2
    BCS OPF1
    JSR GETHDR
    LDA TRACK
    STA PRGTRK
    LDA DRVNUM
    STA PRGDRV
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
LD01:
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

;; The name is parsed into the file name tables, for both drives.
LD05:
    DEY
    DEY
    STY FILTBL
    JSR TC35
    JSR FS1SET
    JSR ALLDRS

;; The drives, the header, the first match, the listing.
LD10:
    JSR OPTSCH
    JSR NEWDIR
    JSR FFST
LD20:
    JSR STDIR
    JSR GETBYT
    LDX LINDX
    STA CHNDAT,X
    LDA DRVNUM
    STA LSTDRV
    ORA #4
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
    LDA #0
    STA WBAM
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

;; A relative file: its record written, its last side sector found, the block count worked out; a changed file closes
;; its entry.
CLSREL:
    JSR SCRUB
    JSR DBLBUF
    JSR SSEND
    LDX SSNUM
    STX T4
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
    LDA #DYFILE
    JSR TSTFLG
    BEQ CLSR1
    JSR CLSDIR

;; The channel is then freed.
CLSR1:
    JMP FRECHN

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
;; Errors: error 67, $67, when a replaced file has no new chain.
CLSDIR:
    LDX LINDX
    STX WLINDX
    LDA SA
    PHA
    LDA DSEC,X
    STA SECTOR
    LDA DIND,X
    STA INDEX
    LDA FILTYP,X
    AND #1
    STA DRVNUM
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
    LDA #SYSTS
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
    LDA #WRITE
    ORA DRVNUM
    JSR DOIT
    PLA
    STA SA
    JMP FNDWCH

;; Opens a read channel with one buffer on TRACK and SECTOR, of file type TYPE; the first block is read and its first
;; byte made ready. A relative file also gets read-write mode, its record size, its side sector read and its first
;; record.
;; In: TRACK = the first block's track, SECTOR = its sector, TYPE = the type, REC = the record size for a relative
;; file, SA = the secondary address
;; Errors: error 70, NOCHNL, when no channel or buffer is free.
OPNRCH:
    LDA #1
    JSR GETRCH
    JSR INITP
    LDA TYPE
    PHA
    ASL
    ORA DRVNUM
    STA FILTYP,X
    JSR STRRD
    LDX LINDX
    LDA TRACK
    BNE OR10
    LDA SECTOR
    STA LSTCHR,X

;; In the last block LSTCHR = the link's sector, the last byte's place.
OR10:
    PLA
    CMP #RELTYP
    BNE OR30
    LDY SA
    LDA LINTAB,Y
    ORA #$40
    STA LINTAB,Y
    LDA REC
    STA RS,X
    JSR GETBUF
    BPL OR20
    JMP GBERR

;; SS = the buffer; side sector read.
OR20:
    LDX LINDX
    STA SS,X
    LDY TRKSS
    STY TRACK
    LDY SECSS
    STY SECTOR
    JSR SETH
    JSR RDSS
    JSR WATJOB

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
;; count and last byte's place (through PTCH41, which does the clearing).
;; In: LINDX = the channel
;; Uses: A, X, Y
INITP:
    LDX LINDX
    LDA BUF0,X
    ASL
    BMI INITP_NO_FIRST_BUFFER
    TAY
    LDA #2
    STA a:BUFTAB,Y
INITP_NO_FIRST_BUFFER:
    LDA BUF1,X
    ORA #$80
    STA BUF1,X
    ASL
    BMI INITP_NO_SECOND_BUFFER
    TAY
    LDA #2
    STA a:BUFTAB,Y
INITP_NO_SECOND_BUFFER:
    LDA #0
    STA NBKL,X
    JMP PTCH41
    NOP

;; Opens a write channel with one buffer on the first free block, ready to listen. A relative file also gets its first
;; side sector, and its first block of empty records, written.
;; In: TYPE = the type, REC = the record size for a relative file, SA = the secondary address, DRVNUM = the drive
;; Errors: error 70, NOCHNL, when no channel or buffer is free; error 72, DSKFUL.
OPNWCH:
    JSR INTTS
    LDA #1
    JSR GETWCH
    JSR SETHDR
    JSR INITP
    LDX LINDX
    LDA TYPE
    PHA
    ASL
    ORA DRVNUM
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
    LDA LINTAB,Y
    AND #$3F
    ORA #$40
    STA LINTAB,Y
    LDA REC
    STA RS,X
    JSR GETBUF
    BPL OW20
    JMP GBERR

;; The side sector: its block, its header (link, last byte, number, record size, its own place), the first data block;
;; written; then empty records.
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

;; Puts a byte into the side sector's buffer at its pointer, through PUTB1. The code of the open routines holds it,
;; though the side sector routines are its users.
;; In: A = the byte
;; Out: zero = set when the pointer wrapped to 0
PUTSS:
    PHA
    LDX LINDX
    LDA SS,X
    JMP PUTB1

;; Sets or clears the flag bits in A in the channel's file type: carry set sets them, carry clear clears them. Nothing
;; calls it; it falls into SETFLG when carry is set.
;; In: A = the bits, carry = set to set them, clear to clear them
SCFLG:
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
    AND #$F0
    CMP #$90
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
TSTRTS:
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
