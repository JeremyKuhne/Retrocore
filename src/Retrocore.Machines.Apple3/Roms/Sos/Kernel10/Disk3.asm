; DISK3 of SOS 1.0: the driver for the Disk III drives .D1-.D4, built into the kernel. .D1 is the Apple III's built-in
; drive and .D2-.D4 are up to three external drives on its daisy chain.
;
; Unlike later releases' (Disk3.asm), which has its own sector routines, it leaves the work to the boot ROM's block
; routine, BLOCKIO, and only selects the drive, checks the request and reports errors. The ROM knows of one external
; drive; this driver keeps the head positions of three.
;
; Names follow Apple's SOS 1.3 listing for what both have and BootRom.asm for the ROM's; the rest are our own.

ZZORG:

; ---------------------------------------------------------------------------------------------------------------------
; Disk III controller soft switches. The built-in drive has a motor select of its own; the external drives share two
; select lines, ext1 and ext2, and each unit is one combination of them:
;
;   .D2 = ext1 off, ext2 on;  .D3 = ext1 on, ext2 off;  .D4 = both on.
; ---------------------------------------------------------------------------------------------------------------------

MS_INT = $C0D4                      ;; selects the built-in drive's motor
MD_INT = $C0D5                      ;; deselects the built-in drive's motor
MS_EXT1 = $C0D3                     ;; turns the external drives' first select line on
MS_EXT2 = $C0D1                     ;; turns the external drives' second select line on
MD_EXT1 = $C0D2                     ;; turns the external drives' first select line off
MD_EXT2 = $C0D0                     ;; turns the external drives' second select line off
IS_INT = $C0EA                      ;; connects the controller's data lines to the built-in drive
IS_EXT = $C0EB                      ;; connects the controller's data lines to the external drives
NOSCROLL = $C0D8                    ;; turns smooth scrolling off; reading it is enough
MOTOROFF = $C088                    ;; starts the motors' turn-off delay, indexed by the slot times 16
MOTORON = $C089                     ;; powers the selected motor
Q6L = $C08C                         ;; Q6 off: with Q7 off, reads the data latch
Q6H = $C08D                         ;; Q6 on: with Q7 off, senses write protection
Q7L = $C08E                         ;; Q7 off: the read side
E_REG = $FFDF                       ;; the environment register: bit 7 = 1 MHz, bit 4 = NMI and RESET on, bit 0 = ROM on
E_IER = $FFEE                       ;; the system VIA's interrupt enable register (bit 7: 1 enables, 0 disables)

; ---------------------------------------------------------------------------------------------------------------------
; The boot ROM's disk routines and the page-zero locations they use, by the names they have there but for INTTRK and
; EXTTRK; UNIT and TEMP are the driver's own. The driver runs with the kernel's zero page, so these are in page $18.
; ---------------------------------------------------------------------------------------------------------------------

REGRWTS = $F000                     ;; reads or writes a sector, or only seeks
CHKDRV = $F12B                      ;; zero = set if no motor is turning
BLOCKIO = $F479                     ;; reads or writes the block in A and X
UNIT = $80                          ;; the driver's own: the unit selected last
IBSLOT = $81                        ;; the controller's slot times 16, $60
IBDRVN = $82                        ;; the drive: 0 for the built-in drive, 1 for an external one
IBTRK = $83                         ;; the track to seek
IBBUFP = $85                        ;; the buffer's address (two bytes)
IBCMD = $87                         ;; the command: 0 to seek only, 1 to read, 2 to write
IBSTAT = $88                        ;; the result: 0, or an error code at least $80
INTTRK = $91                        ;; the built-in drive's last half-track, one of the ROM's DRVOTRK entries
EXTTRK = $92                        ;; the external drive's last half-track
BUF = $9B                           ;; the ROM's copy of the buffer's address, whose extension byte the driver sets
TEMP = $DF                          ;; <SPINUP>'s copy of X

; ---------------------------------------------------------------------------------------------------------------------
; The request's parameters, which the device manager passes to every driver at $C0 in the kernel's zero page.
; ---------------------------------------------------------------------------------------------------------------------

D_COMMAND = $C0                     ;; the request: 0 read, 1 write, 2 status, 8 init, 9 repeat
D_UNITNUM = $C1                     ;; the unit: 0-3 for .D1-.D4, from the DIB
D_BUFL = $C2                        ;; the caller's buffer, an extended address (extension byte in SXPAGE)
D_BUFH = $C3                        ;; the buffer address's high byte
D_STATCODE = D_BUFL                 ;; for status: the status code, which must be 0
D_STATBUF = D_BUFH                  ;; for status: the pointer to the status list
D_BYTES = $C4                       ;; the byte count, which must be a whole number of blocks
D_BLOCK = $C6                       ;; the first block
D_BYTRD = $C8                       ;; for read: where to return the count of bytes read

; The driver's own error codes, which follow the ROM's ($80-$83, in IBSTAT); <ERROR> turns both into SOS's.
ERCOUNT = $90                       ;; the byte count is not whole blocks
ERBLOCK = $91                       ;; the block is past the disk's end
ERSWITCH = $92                      ;; the disk was switched
    .byte $00                       ; between the modules of SOS 1.0


;; The device information block for .D1, the built-in drive, and the head of the list of the driver's DIBs.
;;
;; Each DIB holds: the next DIB's address (0 ends the list), the driver's entry point (<MAIN>), the name's length
;; and the name in 15 bytes, the flag byte ($80 here: active), the slot (0: none), the unit number (0-3), the device
;; type $E1 (bit 7 set: a block device) and subtype 1 with a spare byte, the size in blocks (280: 35 tracks of 8
;; blocks), the manufacturer (1: Apple) and the version ($1000: 1.0). The bytes after each name are whatever was in
;; memory when Apple built SOS.KERNEL.
;; See: <DIB2>, <DIB3>, <DIB4>
DIB1:
    .word DIB2
    .word MAIN
    .byte 3
    .byte ".D1"
    .byte $8C, $A0, $A0, $89, $A0, $A0, $A0, $A0, $E0, $A9, $A9, $A0
    .byte $80
    .byte 0
    .byte 0
    .byte $E1, 1, 0
    .word 280
    .word 1
    .word $1000

;; The device information block for .D2, the first external drive; laid out as <DIB1>.
;; See: <DIB1>
DIB2:
    .word DIB3
    .word MAIN
    .byte 3
    .byte ".D2"
    .byte $9E, $D8, $A0, $A0, $A0, $A0, $83, $85, $A7, $A0, $A0, $A0
    .byte $80
    .byte 0
    .byte 1
    .byte $E1, 1, 0
    .word 280
    .word 1
    .word $1000

;; The device information block for .D3, the second external drive; laid out as <DIB1>.
;; See: <DIB1>
DIB3:
    .word DIB4
    .word MAIN
    .byte 3
    .byte ".D3"
    .byte $A0, $A0, $E5, $A0, $87, $D8, $A0, $A0, $A0, $A0, $97, $8A
    .byte $80
    .byte 0
    .byte 2
    .byte $E1, 1, 0
    .word 280
    .word 1
    .word $1000

;; The device information block for .D4, the third external drive and the last in the list; laid out as <DIB1>.
;; See: <DIB1>
DIB4:
    .word 0
    .word MAIN
    .byte 3
    .byte ".D4"
    .byte $A0, $A0, $A0, $A0, $CA, $A2, $A0, $A0, $C3, $A0, $A0, $A9
    .byte $80
    .byte 0
    .byte 3
    .byte $E1, 1, 0
    .word 280
    .word 1
    .word $1000

;; The Disk III driver's entry point for every request to .D1-.D4, named in each of its DIBs.
;;
;; Read and write need a byte count that is a whole number of 512-byte blocks, and blocks below 280, which it checks
;; as it reaches each. Status takes only code 0 (<STATUS>). Init is <INIT>, and repeat reads or writes one block again
;; (<REPEAT>). Any other request is refused. A read's count is returned at the start, and set to 0 for an error.
;;
;; The boot ROM's BLOCKIO moves each block, at 1 MHz. The first one goes through <FIRSTIO>, which finds out whether
;; there is a drive and whether its disk was switched.
;; In: D_COMMAND, D_UNITNUM, D_BUFL/D_BUFH, D_BYTES, D_BLOCK, D_BYTRD = the request
;; Out: carry = clear on success; an error leaves through SYSERR with its code
;; Uses: A, X, Y, the ROM's disk page-zero locations
;; Errors: XREQCODE, XBADOP, XCTLCODE, XBLKNUM, XBYTECNT, XNODRIVE, XDISKSW, XIOERROR, XNOWRITE
;; See: <DIB1>, <ERROR>, <SELECT>
MAIN:
    lda E_REG
    sta ESAVE
    lda D_BUFL
    sta IBBUFP
    lda D_BUFH
    ldy SXPAGE+D_BUFH
    jsr FIXBUF
    sta IBBUFP+1
    sty SXPAGE+BUF+1
    ldy D_COMMAND
    cpy #$09                        ; 9: repeat
    beq GOREPEAT
    cpy #$00                        ; 0: read
    beq READREQ
    cpy #$01                        ; 1: write
    beq WRITEREQ
    cpy #$02                        ; 2: status
    beq GOSTAT
    cpy #$04                        ; 3: control
    bcc BADOP
    cpy #$06                        ; 4 and 5: no request to a driver
    bcc BADCMD
    cpy #$08                        ; 6 and 7: open and close
    bcc BADOP
    cpy #$09
    bpl BADCMD
    jmp INIT                        ; 8: init
GOREPEAT:
    jmp REPEAT
BADOP:
    lda #XBADOP                     ; a request code this driver does not do
    jmp ERR020
BADCMD:
    lda #XREQCODE                   ; a request code beyond any driver's
    jmp ERR020
GOSTAT:
    jmp STATUS
READREQ:
    lda #$01
    bne IOSETUP
WRITEREQ:
    lda #$02
IOSETUP:
    sta IBCMD
    sta LASTCMD
    cmp #$02                        ; carry set to write
    ldy #$00
    lda D_BYTES
    bcs RW010
    sta (D_BYTRD),y                 ; a read returns the count it was given
RW010:
    bne RW030                       ; the count must be a multiple of 512
    lda D_BYTES+1
    bcs RW020
    iny
    sta (D_BYTRD),y
RW020:
    lsr a
    bcc RW050
RW030:
    lda #ERCOUNT
IOERR:
    pha                             ; a failed read returns a count of 0
    ldy IBCMD
    dey
    bne RW040
    lda #$00
    sta (D_BYTRD),y
    iny
    sta (D_BYTRD),y
RW040:
    pla
    jmp ERROR
RW050:
    sta BLKCOUNT
    beq IORET                       ; a count of 0 succeeds at once
    jsr SELECT
    lda D_BLOCK
    sta BLKTEMP
    ldx D_BLOCK+1
    stx BLKTEMP+1
    beq RW070
    cpx #$01
    bne RW060
    cmp #280-256
    bcc RW070
RW060:
    lda #ERBLOCK
    bne IOERR
RW070:
    jsr FIRSTIO
    lda IBSTAT
    bcs IOERR
RW080:
    inc BLKTEMP                     ; the next block
    bne RW090
    inc BLKTEMP+1
RW090:
    dec BLKCOUNT
    beq IODONE
    inc IBBUFP+1
    inc IBBUFP+1
    lda IBBUFP+1
    ldy SXPAGE+BUF+1
    jsr FIXBUF
    sty SXPAGE+BUF+1
    sta IBBUFP+1
    lda BLKTEMP
    ldx BLKTEMP+1
    beq RW100
    cmp #280-256
    bcs RW060
RW100:
    jsr NEXTIO
    bcs IOERR
    bcc RW080
IODONE:
    jsr RESTENV
    ldy UNIT
    beq IORET
    lda EXTTRK                      ; keep an external drive's head position
    sta EXTSEL,y
IORET:
    clc
    rts

;; Selects the request's drive, and deselects the other kind when its motor has stopped.
;;
;; The built-in drive and an external one can both be turning. Before one kind starts, the other's data lines are
;; watched; if its motor has stopped by itself, its select line is let go. When the driver has lost the controller's
;; slot it first waits a while for the motors to stop.
;; In: D_UNITNUM = the drive
;; Out: IBDRVN = 0 or 1, UNIT = the drive, EXTTRK = an external drive's head position
;; Uses: A, X, Y, INTSEL, EXTSEL
;; See: <MAIN>, <STATUS>
SELECT:
    jsr SETENV
    lda D_UNITNUM
    ldx IBSLOT
    cpx #$60
    bne SEL010
    cmp #$01                        ; carry set for an external drive
    bcs SEL110
    bit EXTSEL                      ; is an external drive selected?
    bpl SEL050
    bit IS_EXT
    jsr MOTORCHK
    beq SEL040
    bne SEL050
SEL010:
    lda #$20
    sta BLKCOUNT                    ; up to 32 looks
SEL020:
    jsr MOTORCHK
    beq SEL040
SEL030:
    dey
    bne SEL030
    dec BLKCOUNT
    bne SEL020
SEL040:
    lda #$00
    sta EXTSEL
    lda MD_EXT2                     ; no external drive
    lda MD_EXT1
SEL050:
    lda D_UNITNUM
    tay
    beq SEL060
    lda EXTSEL,y
    sta EXTTRK
    lda #$01
SEL060:
    sta IBDRVN
    ldx #$60
    stx IBSLOT
    tya
    sta UNIT
    beq SEL090
    bit MD_EXT2                     ; the unit's two bits set the two select lines
    lsr a
    bcc SEL070
    bit MS_EXT2
SEL070:
    bit MD_EXT1
    lsr a
    bcc SEL080
    bit MS_EXT1
SEL080:
    bit IS_EXT
    sec
    ror EXTSEL
    bne SEL100                      ; always
SEL090:
    lda MS_INT
    bit IS_INT
    sec
    ror INTSEL
SEL100:
    rts
SEL110:
    bit INTSEL                      ; is the built-in drive selected?
    bpl SEL050
    bit IS_INT
    jsr MOTORCHK
    bne SEL050
    lda #$00
    sta INTSEL
    lda MD_INT
    jmp SEL050

;; Tells whether the motor of the drive whose data lines are connected is turning, with the boot ROM's CHKDRV.
;; In: X = the slot times 16
;; Out: zero = set if no motor is turning
;; Uses: A, Y, ETEMP
;; See: <SELECT>
MOTORCHK:
    lda E_REG
    sta ETEMP
    ora #$80                        ; 1 MHz
    sta E_REG
    lda Q7L,x                       ; read mode
    jsr CHKDRV
    php
    lda ETEMP
    sta E_REG
    plp
    rts

;; Reads or writes a request's first block, after checking for the drive.
;;
;; A seek to the last track used, which usually moves nothing, tells whether the drive's motor turns. When it does not,
;; a seek to another track is tried: if that starts it, the disk was switched, and if not there is no drive.
;; In: A = the block, low byte, X = its high byte, LASTCMD = 1 to read or 2 to write
;; Out: carry = set for an error, IBSTAT = the error code
;; Uses: A, X, Y, IBCMD, IBTRK
;; See: <NEXTIO>, <MAIN>
FIRSTIO:
    pha
    txa
    pha
    lda #$00                        ; seek only, to the last track
    sta IBCMD
    jsr REGRWTS
    bcc FIRST020
    lda IBSTAT
    cmp #$80                        ; no drive?
    bne FIRST010
    lda IBTRK                       ; try another track
    and #$0F
    eor #$01
    sta IBTRK
    jsr REGRWTS
    lda IBSTAT
    bcs FIRST010
    lda #ERSWITCH                   ; that worked: a disk was switched in
FIRST010:
    sta IBSTAT
    sec
FIRST020:
    lda LASTCMD
    sta IBCMD
    pla
    tax
    pla
    bcc NEXTIO
    rts

;; Reads or writes a block with the boot ROM's BLOCKIO.
;; In: A = the block, low byte, X = its high byte, IBCMD = 1 to read or 2 to write, IBBUFP = the buffer
;; Out: carry = set for an error, A = IBSTAT = the error code
;; Uses: X, Y
;; See: <FIRSTIO>
NEXTIO:
    jmp BLOCKIO

;; Moves a buffer address to the next bank pair when it could run past its own pair's end.
;;
;; An address of $8200 or above through a bank pair (extension byte $80-$8E) is the same memory as one $8000 lower in
;; the next bank pair. Extension byte $8F, which maps memory differently, is left alone.
;; In: A = the address's high byte, Y = its extension byte
;; Out: A, Y = the same memory's, carry = clear
;; Keeps: X
;; See: <MAIN>
FIXBUF:
    cmp #$82
    bcc FIXB010
    cpy #$80
    bcc FIXB010
    cpy #$8F
    bcs FIXB010
    and #$7F
    iny
FIXB010:
    clc
    rts

;; Sets the environment for the boot ROM's disk routines: the ROM on, NMI and RESET locked out, smooth scrolling off,
;; and no vertical-blanking interrupts.
;; Out: ESAVE, VBLSAVE = what <RESTENV> puts back
;; Uses: A
;; Keeps: X, Y
SETENV:
    lda E_IER
    and #$18
    sta E_IER
    ora #$80                        ; the value that turns them back on
    sta VBLSAVE
    bit NOSCROLL
    lda E_REG
    sta ESAVE
    and #$EF
    ora #$03
SETE010:
    sta E_REG
    rts

;; Puts back what <SETENV> changed, but with the boot ROM off.
;; Uses: A
;; Keeps: X, Y
RESTENV:
    lda VBLSAVE
    sta E_IER
    lda ESAVE
    and #$FE
    bne SETE010                     ; always

;; Does the repeat request: reads or writes one block, as the last read or write did, on the drive still selected.
;; In: D_BLOCK = the block, D_BUFL/D_BUFH = the buffer, LASTCMD = 1 to read or 2 to write
;; Out: carry = clear on success
;; Uses: A, X, Y
;; See: <MAIN>, <ERROR>
REPEAT:
    jsr SETENV
    ldy LASTCMD
    sty IBCMD
    lda D_BLOCK
    ldx D_BLOCK+1
    jsr BLOCKIO
    php
    jsr RESTENV
    lda IBSTAT
    plp
    bcs ERROR
    rts

;; Does status request 0: reports whether the disk is write-protected.
;;
;; It stores $02 in the first byte of the caller's status list for a write-protected disk, or 0. Any other status code
;; is refused.
;; In: D_STATCODE = the status code, D_STATBUF = the status list's address, D_UNITNUM = the drive
;; Out: carry = clear
;; Errors: XCTLCODE (returned through <SYSERR>)
;; See: <MAIN>, <SPINUP>
STATUS:
    lda D_STATCODE
    cmp #$00
    bne BADSTAT
    jsr SELECT
    lda E_REG
    pha
    ora #$80                        ; 1 MHz
    sta E_REG
    ldx IBSLOT
    jsr SPINUP
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    nop
    ldy #$00
    lda Q6H,x                       ; sense write protection
    lda Q7L,x
    asl a                           ; carry = the write-protect bit
    lda Q6L,x                       ; back to read mode
    lda MOTOROFF,x
    pla
    sta E_REG
    tya
    rol a                           ; carry into bit 1: $02 when protected
    rol a
    sta (D_STATBUF),y
    jsr RESTENV
    clc
    rts
BADSTAT:
    lda #XCTLCODE
    jsr SYSERR

;; Does the init request: clears the ROM's disk locations and the driver's table, keeping the built-in drive's head
;; position, which the loader took over from the boot ROM.
;; Out: carry = clear
;; Uses: A, X, Y
;; See: <MAIN>
INIT:
    ldx #$04
    ldy INTTRK
INIT010:
    lda #$00
    sta IBDRVN,x
    sta IBCMD,x
    sta EXTTRK-4,x
    sta INTSEL,x
    dex
    bpl INIT010
    lda #$60
    sta IBSLOT
    sty INTTRK
    clc
    rts

;; Ends a failed request: restores the environment and returns SOS's code for the ROM's or the driver's own.
;;
;; A request code the driver doesn't do comes in at ERR020 with no <SETENV> before it, so <RESTENV> puts back the
;; vertical-blanking interrupts of the last request.
;; In: A = the error code, $80-$83 or $90-$92
;; See: <ERRTBL>, <SYSERR>
ERROR:
    cmp #ERCOUNT
    tay
    bcc ERR010
    lda ERRTBL2-ERCOUNT,y
    bcs ERR020
ERR010:
    lda ERRTBL-$80,y
ERR020:
    pha
    jsr RESTENV
    pla
    jsr SYSERR

;; SOS's error codes for the boot ROM's $80-$83: no drive, write-protected, sector not found, read error.
;; See: <ERROR>
ERRTBL:
    .byte <XNODRIVE, <XNOWRITE, <XIOERROR, <XIOERROR

;; SOS's error codes for the driver's own, from <ERCOUNT> up.
;; See: <ERROR>
ERRTBL2:
    .byte <XBYTECNT, <XBLKNUM, <XDISKSW

;; The system VIA's vertical-blanking interrupt enable bits, saved while the driver has them off.
;;
;; The initial contents of this and the driver's other variables are whatever was in memory when Apple built
;; SOS.KERNEL.
;; See: <SETENV>
VBLSAVE:
    .res 1, $8D

;; The last read or write request, as the ROM's command: 1 to read, 2 to write. A repeat request does it again.
;; See: <REPEAT>
LASTCMD:
    .res 1, $A0

;; The block being read or written.
BLKTEMP:
    .byte $A0, $A4

;; The blocks left to read or write; also <SELECT>'s count as it waits for the motors to stop.
BLKCOUNT:
    .res 1, $8A

;; Bit 7 set when the built-in drive is selected.
;; See: <SELECT>
INTSEL:
    .res 1, $D9

;; Bit 7 set when an external drive is selected; then, for each unit 1-3, the half-track its head is on.
;; See: <SELECT>, <EXTTRK>
EXTSEL:
    .byte $A5, $A0, $A0, $A0

;; The environment register as <SETENV> found it.
ESAVE:
    .res 1, $A5

;; The environment register, saved by <MOTORCHK>.
ETEMP:
    .res 1, $A0
    .byte $00

;; Starts the selected motor, and if none was turning waits about 0.2 seconds for the disk to turn.
;; In: X = the slot times 16, at 1 MHz
;; Uses: A, Y, TEMP
;; Keeps: X
;; See: <STATUS>
SPINUP:
    jsr CHKDRV
    php
    lda MOTORON,x
    plp
    bne SPIN030
    stx TEMP
    ldy #$D0
SPIN010:
    ldx #$C7
SPIN020:
    dex
    bne SPIN020
    dey
    bne SPIN010
    ldx TEMP
SPIN030:
    rts
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00 ; zeros up to the next module
ZZEND:
ZZLEN = ZZEND-ZZORG
    .assert ZZLEN == LENDISK3, "SOSORG gives the module another length"
