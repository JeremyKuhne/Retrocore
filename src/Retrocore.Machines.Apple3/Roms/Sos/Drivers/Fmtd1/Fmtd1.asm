;; SOS .FMTD1 DRIVER 1.30, 1.10 AND 1.00: THE DISK /// FORMATTER
;;
;; Formats a disk in one of the Disk /// drives, .D1-.D4, through four devices, .FMTD1-.FMTD4, one DIB each. A
;; program asks for a format with D_CONTROL code $FE, the control list holding the address of a 256-byte sector
;; image. The driver selects the drive, saves the boot ROM's zero page and extension bytes, then writes and verifies
;; all 35 tracks with the ROM's disk routines: sixteen sectors of the image on each, volume 1, with the gaps between
;; sectors tuned until sector 0 comes round right after sector 15 (<WT16>).
;;
;; Requests:
;;
;; - D_CONTROL $FE formats the drive; D_CONTROL 0 (reset) does nothing. A format fails with XWPROT for a
;;   write-protected disk, XIOERR for a disk that won't verify, and XDEVSPEC+3 or XDEVSPEC+4 ($33, $34) for a drive
;;   that spins too slowly or too fast (1.30).
;; - D_STATUS $FE answers $FFFF: the driver has no preference for where the volume's bitmap starts.
;; - D_INIT does nothing; D_READ, D_WRITE, D_OPEN and D_CLOSE return XBADOP.
;;
;; The DIBs have device type <DEVTYPE>, subtype $01, version <RELEASE>, 280 blocks, and no configuration block. The
;; first DIB is page-aligned and comes first; the other three come last. After the first DIB, four bytes set the
;; formatter's limits (<DCB_MINSYNC>). The comment record "(C) Apple Computer, 1983.  Disk /// Formatter Driver."
;; leads the source.
;;
;; One source builds three releases of the driver. By default it builds 1.30, from the System Utilities disk. With
;; <VERSION> set to 110 it builds 1.10, from SOS 1.1's System Utilities, and with 100, 1.00, from SOS 1.0's. Those two
;; are the same code: 1.00 has another <DEVTYPE>, and marks .FMTD3 and .FMTD4 inactive. They differ from 1.30 in these
;; ways:
;;
;; - They have no comment record and no limits after the first DIB; the limits are in the code (<MAXSECTRETRY>).
;; - They run with either of two boot ROMs, which have the disk routines at different addresses: <FMTSTARTUP> finds out
;;   which one the machine has, and fails with XDEVSPEC for any other. 1.30 calls the later ROM's directly.
;; - They start with gaps of 40 self-sync nibbles, and shrink them by two at a time down to 16 and by one below that.
;;   Gaps under 5 fail with XIOERR, and there is no check for gaps that are too large.
;; - <WT16> doesn't limit how often it rewrites a track that won't verify.
;; - A control request 0 returns XCTLCODE.
;;
;; Labels follow Apple's listing, "Apple /// Disk /// Floppy Disk Formatter Driver 1.30 Source Code Listing", and the
;; comments are our own. Labels inside routines are named after the routine (<FMTCTRL_020>). The listing's source
;; files are included in its order: FmtData.asm, FmtRead.asm, FmtWrAddr.asm, FmtFormat.asm and FmtWTrack.asm.
;;
;; Maintained by hand; SOS driver tests check it assembles byte-identically to Apple's .FMTD1 1.30, 1.10
;; and 1.00.

.cpu Mos6502

;; Picks the release: 130, the default, 110 or 100.
.ifndef VERSION
VERSION = 130
.endif

;; The device type: a formatter. Release 1.00 has $E0.
.if VERSION >= 110
DEVTYPE = $11
.else
DEVTYPE = $E0
.endif

;; The subtype: for the Disk ///.
SUBTYPE = $01

;; The manufacturer: Apple.
APPLE = $01

;; The driver's release as SOS reports it, in BCD: $1300 for 1.30, $1100 for 1.10, $1000 for 1.00.
.if VERSION >= 130
RELEASE = $1300
.elseif VERSION >= 110
RELEASE = $1100
.else
RELEASE = $1000
.endif

;; The blocks on a formatted disk.
DEVBLKS = 280

.if VERSION >= 130
;; The times <WT16> rewrites a track that won't verify before giving up.
MAXTRKRETRY = 3

;; The address fields read while looking for a sector; twice as many while looking for sector 15.
MAXSECTRETRY = 16

;; The usual count of self-sync nibbles in the gaps between sectors, for a drive at the right speed.
GOODSYNC = 22

;; How far over <GOODSYNC> the gaps may grow before the drive is too slow.
DELTAS = 3

;; How far under <GOODSYNC> the gaps may shrink before the drive is too fast.
DELTAF = 3

;; The fewest self-sync nibbles in a gap: fewer means the drive is too fast.
MINSYNC = GOODSYNC-DELTAF

;; The most self-sync nibbles in a gap: this many or more means the drive is too slow.
MAXSYNC = GOODSYNC+DELTAS
.else
;; The address fields read while looking for a sector, and the reads that can fail in a track's verify. After a verify
;; that failed, 256 are read while looking for sector 15.
MAXSECTRETRY = 48

;; The self-sync nibbles <WT16> starts with in the gaps between sectors, and shrinks.
FIRSTSYNC = 40

;; The gap down to which <WT16> shrinks by two nibbles at a time, and by one below it.
GOODSYNC = 16

;; The fewest self-sync nibbles in a gap: with fewer, the format gives up.
MINSYNC = 5
.endif

;; Performs an N-way branch on a switch index, through a table of addresses less one.
;;
;; It loads the index (when given), checks it against the bounds (when given; carry set and falling through when
;; it is larger), then pushes the table entry and returns to it. With `*` as the fourth parameter it pushes the
;; address but falls through instead.
;; Parameters: index = the index's location, or blank for A, bounds = the largest index, or blank for no check,
;;   table = the table of addresses less one, low byte first, stay = `*` to fall through
.macro SWITCH index, bounds, table, stay
    .local M010
    .ifnblank index
    lda index
    .endif
    .ifnblank bounds
    cmp #<(bounds+$01)
    bcs M010
    .endif
    asl a
    tay
    lda table+$01,y
    pha
    lda table,y
    pha
    .if .not .xmatch({stay}, {*})
    rts
    .endif
M010:
.endmacro

; ---------------------------------------------------------------------------------------------------------------------
; SOS: the kernel's call, error codes and the request block.
; ---------------------------------------------------------------------------------------------------------------------

.include "../../SosEntries.asm"

XCTLCODE = $21                          ;; the control or status code is invalid
XCTLPARM = $22                          ;; the control or status parameter is invalid
XNOTOPEN = $23                          ;; the device is not open
XNOTAVAIL = $24                         ;; the device is not available
XBADOP = $26                            ;; the operation is invalid
XIOERR = $27                            ;; an I/O error: the disk won't format
XWPROT = $2B                            ;; the disk is write-protected
;; The first of the driver's own errors: +3 too slow, +4 too fast. Before 1.30 it is the only one, for an unknown boot
;; ROM.
XDEVSPEC = $30

TRUE = $80                              ;; a true flag
FALSE = $00                             ;; a false flag

;; The request block SOS passes to a driver, in zero page.
SOSINT = $C0

REQCODE = SOSINT+$00                    ;; the request code
UNITNUM = SOSINT+$01                    ;; the unit: 0-3 for .FMTD1-.FMTD4
CTLSTAT = SOSINT+$02                    ;; status/control: the code
CSLIST = SOSINT+$03                     ;; status/control: the list's address, with its extension byte at $1400+CSLIST+1

; ---------------------------------------------------------------------------------------------------------------------
; The comment record and the first DIB.
; ---------------------------------------------------------------------------------------------------------------------

.if VERSION >= 130
;; The comment record SOS.DRIVER keeps apart from the code: $FFFF, the text's length, the text.
DRIVER_COMMENT:
    .word $FFFF
    .word DRIVER_COMMENT_END - DRIVER_COMMENT - 4
    .byte "(C) Apple Computer, 1983.  "
    .byte "Disk /// Formatter Driver."
DRIVER_COMMENT_END:
    .logicalorg * - (DRIVER_COMMENT_END - DRIVER_COMMENT)
.endif

;; .FMTD1's device information block, first so that the driver is page-aligned.
DIBD1:
    .word DIBD2                         ; the next DIB
    .word FMTMAIN                       ; the entry point
    .byte 6                             ; the name's length
    .byte ".FMTD1         "
    .byte $C0                           ; active, page-aligned
    .byte $00, $00                      ; slot and unit
    .byte DEVTYPE
    .byte SUBTYPE
    .byte $00
    .word DEVBLKS
    .word APPLE
    .word RELEASE
    .word $00                           ; no configuration block

.if VERSION >= 130
;; The fewest self-sync nibbles in a gap before the drive is too fast (<MINSYNC>).
DCB_MINSYNC:
    .byte MINSYNC

;; The self-sync nibbles in a gap at which the drive is too slow (<MAXSYNC>).
DCB_MAXSYNC:
    .byte MAXSYNC

;; The times a track is rewritten before giving up (<MAXTRKRETRY>).
DCB_TRKRETRY:
    .byte MAXTRKRETRY

;; The address fields read while looking for a sector (<MAXSECTRETRY>).
DCB_SECTRETRY:
    .byte MAXSECTRETRY
.endif

    .include "FmtData.asm"
    .include "FmtRead.asm"
    .include "FmtWrAddr.asm"
    .include "FmtFormat.asm"
    .include "FmtWTrack.asm"

; ---------------------------------------------------------------------------------------------------------------------
; The requests.
; ---------------------------------------------------------------------------------------------------------------------

;; The driver's entry point: goes to the request's routine.
;; In: REQCODE = the request
;; See: <REQSTSW>
FMTMAIN:
    SWITCH REQCODE, 8, REQSTSW

;; Fails the request: the formatter doesn't do it.
BADREQ:
    lda #XBADOP
    jsr SYSERR

;; The request routines' addresses less one, by request code.
REQSTSW:
    .word BADREQ-1                      ; 0: read
    .word BADREQ-1                      ; 1: write
    .word FMTSTATUS-1                   ; 2: status
    .word FMTCTRL-1                     ; 3: control
    .word BADREQ-1                      ; 4
    .word BADREQ-1                      ; 5
    .word BADREQ-1                      ; 6: open
    .word BADREQ-1                      ; 7: close
    .word FMTINIT-1                     ; 8: initialize

;; Answers a control request: code 0 (reset) does nothing (before 1.30 it is an error), and code $FE formats the unit's
;; drive.
;; In: CTLSTAT = the control code, UNITNUM = the unit, CSLIST = the address of the 256-byte sector image
;; Errors: XCTLCODE = another code, XWPROT = write-protected, XIOERR = the disk won't format,
;;   XDEVSPEC+3 = the drive is too slow, XDEVSPEC+4 = the drive is too fast (1.30), XDEVSPEC = an unknown boot ROM
;;   (before 1.30)
;; Uses: A, X, Y
;; See: <DSKFORM>
FMTCTRL:
    lda CTLSTAT
    .if VERSION >= 130
    cmp #$00
    bne FMTCTRL_005
    rts                                 ; reset: nothing to do
FMTCTRL_005:
    .endif
    cmp #$FE
    beq FMTCTRL_020
    lda #XCTLCODE
FMTCTRL_010:
    jsr SYSERR
FMTCTRL_020:
    jsr FMTSTARTUP
    cmp #$00
    bne FMTCTRL_010
    lda CSLIST                          ; the sector image's address, and its extension byte
    sta a:USERBUF
    lda CSLIST+$01
    sta a:USERBUF+$01
    lda $1400+CSLIST+$01
    sta a:USERBUF+$02
    ldx UNITNUM
    inx                                 ; the drive, 1-4
    jsr DSKFORM
    cmp #$00
    bne FMTCTRL_030
    rts
FMTCTRL_030:
    cmp #$02
    bne FMTCTRL_040
    lda #XWPROT
    jsr SYSERR
FMTCTRL_040:
    .if VERSION >= 130
    cmp #$01
    bne FMTCTRL_050
    .endif
    lda #XIOERR
    jsr SYSERR
    .if VERSION >= 130
FMTCTRL_050:
    clc
    adc #XDEVSPEC                       ; 3, too slow, or 4, too fast
    jsr SYSERR
    .endif

;; Fails a control request: the drive is invalid. Nothing branches here.
BADDRIVE:
    lda #XCTLPARM
    jsr SYSERR

;; Answers a status request: code $FE answers $FFFF, no preference for where the volume's bitmap starts.
;; In: CTLSTAT = the status code, CSLIST = where to put the answer
;; Errors: XCTLCODE = another code
;; Uses: A, Y
FMTSTATUS:
    lda CTLSTAT
    cmp #$FE
    beq FMTSTATUS_010
    lda #XCTLCODE
    jsr SYSERR
FMTSTATUS_010:
    ldy #$00
    lda #$FF
    sta (CSLIST),y
    iny
    sta (CSLIST),y
    rts

;; Initializes the driver at boot: there is nothing to do.
;; Out: carry = clear
FMTINIT:
    clc
    rts

; ---------------------------------------------------------------------------------------------------------------------
; The other DIBs, last so that they don't move the code.
; ---------------------------------------------------------------------------------------------------------------------

;; .FMTD2's device information block.
DIBD2:
    .word DIBD3                         ; the next DIB
    .word FMTMAIN
    .byte 6
    .byte ".FMTD2         "
    .byte $80                           ; active
    .byte $00, $01                      ; slot and unit
    .byte DEVTYPE
    .byte SUBTYPE
    .byte $00
    .word DEVBLKS
    .word APPLE
    .word RELEASE
    .word $00                           ; no configuration block

;; .FMTD3's device information block.
DIBD3:
    .word DIBD4                         ; the next DIB
    .word FMTMAIN
    .byte 6
    .byte ".FMTD3         "
    .if VERSION >= 110
    .byte $80                           ; active
    .else
    .byte $00                           ; not active
    .endif
    .byte $00, $02                      ; slot and unit
    .byte DEVTYPE
    .byte SUBTYPE
    .byte $00
    .word DEVBLKS
    .word APPLE
    .word RELEASE
    .word $00                           ; no configuration block

;; .FMTD4's device information block, the last.
DIBD4:
    .word $00                           ; no next DIB
    .word FMTMAIN
    .byte 6
    .byte ".FMTD4         "
    .if VERSION >= 110
    .byte $80                           ; active
    .else
    .byte $00                           ; not active
    .endif
    .byte $00, $03                      ; slot and unit
    .byte DEVTYPE
    .byte SUBTYPE
    .byte $00
    .word DEVBLKS
    .word APPLE
    .word RELEASE
    .word $00                           ; no configuration block
