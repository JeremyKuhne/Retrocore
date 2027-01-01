;; DRAGONDOS 1.0 ($C000-$DFFF): THE DRAGON'S DISK OPERATING SYSTEM
;;
;; DragonDOS is the 8K ROM of Dragon Data's disk controller cartridge, which BASIC's cold start finds at <DOSBAS>
;; and starts. It adds disk files to BASIC with commands of its own: DSKINIT, DIR, DRIVE, SAVE, LOAD, RUN, CHAIN,
;; MERGE, COPY, BACKUP, KILL, RENAME, PROTECT, VERIFY, CREATE, FREAD, FLREAD, FWRITE, SREAD, SWRITE and BOOT, and
;; the functions LOF, LOC, FREE and, for a file's name, EOF. It also adds AUTO, BEEP, ERROR GOTO, SWAP and WAIT,
;; and the functions ERL, ERR, HIMEM and FRE$. <DSKCON> drives the disk controller, and programs can call it
;; through <DCNVEC> and the file routines through <DOSVEC>.
;;
;; <DKINIT> copies its command tables into <COMVEC>, after BASIC's, and points the RAM hooks <RVEC0> to <RVEC18> at its
;; own routines. BASIC's PRINT and INPUT then write and read its files, with 1 in <DEVNUM>. Its RAM, from $0600, and
;; its disks' layout are in DragonDosEquates.asm, and the BASIC routines it calls are in DragonBasicEntries.asm, at
;; addresses every Dragon's ROM shares, but for the 200-E's sign-on.
;;
;; A file is a run of bytes, found by its position with 24 bits. Its directory entry has the extents of sectors it is
;; in. Everything but a whole sector moves through four buffers, the one used longest ago giving way (<NEWBUF>), and
;; what changed is written when the motors stop (<DOSIRQ>) or a file is closed (<CLSFIL>).
;;
;; The commands are those of Dragon Data's Introduction to Dragon DOS (1983). It has no listing or list of names, so the
;; labels are our own, but for those of Disk Extended Color BASIC's routines that do the same, such as <DSKCON>. The
;; comments are our own.
;;
;; <SUPERDOS> 1 builds SuperDOS E7T instead, which is DragonDOS 1.0 for Tandy's disk controller, as on the Dragon 64
;; that Tano made. Its commands, files and disks are the same. It halts the processor for each byte of a sector as Disk
;; Extended Color BASIC does, corrects many of DragonDOS's mistakes, takes drive 0 for drive 1, but not in a file's
;; name or BACKUP, and pauses DIR when the screen is full.
;;
;; Maintained by hand. DragonRomSourceTests check that it assembles byte-identically to the ROMs.

.cpu M6809

.ifndef SUPERDOS
SUPERDOS = 0                        ;; 0 for DragonDOS 1.0, 1 for SuperDOS E7T
.endif

.include <ascii.inc>

; DragonDOS runs on every Dragon alike, so which one BASIC's equates are for does not matter.
DRAGON = 32
RAM64K = 0
SPANISH = 0

.include "../ColorBasicEquates.asm"
.include "../ExtendedBasicEquates.asm"
.include "DragonBasicEquates.asm"
.include "DragonBasicEntries.asm"
.include "DragonDosEquates.asm"

; What the controller is told to do.
FDC_SEEK = $10                      ;; move the head to the track in the data register
FDC_ADDRESS = $C0                   ;; read the next sector's address
FDC_STOP = $D0                      ;; stop
FDC_FORMAT = $F4                    ;; write a track
.if SUPERDOS
FDC_READ = $80                      ;; read a sector
FDC_WRITE = $A0                     ;; write a sector
.else
FDC_READ = $88                      ;; read a sector
FDC_WRITE = $A8                     ;; write a sector
.endif

; <BACKUP>'s 16 bytes on the stack: seven for the source disk, seven for the destination, and two more.
BAKDRV = 0                          ;; a disk's drive
BAKTRC = 1                          ;; its next track
BAKSCT = 2                          ;; its next sector
BAKMSG = 3                          ;; the message that asks for it, less one
BAKADR = 5                          ;; where its next sector's data is
BAKLEN = 7                          ;; the bytes for each disk
BAKSPT = 14                         ;; the sectors on a track, both sides
BAKPGS = 15                         ;; the buffer's length in pages

.org $C000

DOSBAS:
    .byte "DK"                      ; BASIC's cold start looks for these to find this ROM

;; Starts DragonDOS: BASIC's cold start jumps here, at <DOSBAS>+2, when it finds this ROM.
DKCOLD:
    BRA DKINIT

;; Where DSKCON is, for programs to call it through: JSR [DCNVEC].
DCNVEC:
    .dbyt DSKCON

;; Where DSKCON's arguments are: <DCOPC> and the five bytes after it.
DSKVAR:
    .dbyt DCOPC

;; Where the file and disk routines are, for programs.
DOSVEC:
    .dbyt PRSNAM
    .dbyt OPNFIL
    .dbyt CREFIL
    .dbyt FILLEN
    .dbyt CLSDRV
    .dbyt CLSFIL
    .dbyt REDFIL
    .dbyt WRTFIL
    .dbyt FRECNT
    .dbyt DELFIL
.if SUPERDOS
    .dbyt SETPRT
    .dbyt RENFIL
.else
    .dbyt PROTEC                    ; a mistake for SETPRT: this runs the PROTECT command
    .dbyt RENAME                    ; and for RENFIL
.endif
    .dbyt GETDIR
    .dbyt GETSEC
    .dbyt DIRSYN
    .dbyt REDLSN
    .dbyt WRTLSN

;; Starts DragonDOS: clears its RAM, moves the graphics pages past it, adds its commands and hooks to BASIC, and
;; signs on. In DragonDOS, a ROM at <ROMEXT> that starts with "EI" starts instead of the sign-on.
DKINIT:
    LDX #DSKRST
    TFR X,Y                         ; as many bytes
DKINIT_CLEAR:
    CLR ,X+
    LEAY -1,Y
    BNE DKINIT_CLEAR
    TFR X,D                         ; X = $0C00: the first graphics page
    TFR A,B
    ADDB #$18
    STB TXTTAB                      ; the program starts four pages up, past them
    JSR GRINIT_PAGES
    LDA BEGGRP
    ADDA #$06                       ; one page of PMODE 0
    STA ENDGRP
    LDX #RAMIMG
DKINIT_COPY:
    LDB ,X+                         ; the count
    BEQ DKINIT_COPIED
    LDU ,X++                        ; where to
    JSR MOVEXU
    BRA DKINIT_COPY
DKINIT_COPIED:
.if SUPERDOS
    CLR DRGRAM                      ; no drive, and the motors off
.else
    LDB #%00100000                  ; let INTRQ raise NMI
    STB DRGRAM
.endif
    COM VERFLG                      ; VERIFY ON
    LDX #DOSUSR
    STX USRADR
    LDU #FCERR
    LDB #$0A
DKINIT_USR:
    STU ,X++
    DECB
    BNE DKINIT_USR
    INC DEFDRV                      ; drive 1
    BSR DOSRST
    LDX #RVEC0
    LDY #HOOKS
    LDD #HOOKS_COUNT<<8|$7E         ; $7E is JMP
DKINIT_HOOK:
    STB ,X+
    LDU ,Y++
    STU ,X++
    DECA
    BNE DKINIT_HOOK
.if SUPERDOS = 0
    LDX #'E'<<8|'I'                 ; is there a second ROM?
    CMPX ROMEXT
    LBEQ ROMEXT+2
.endif
    LDX #DOSWRM
    STX RSTVEC
.if SUPERDOS = 0
    LDA #$55
    STA RSTFLG
.endif
    ANDCC #$AF                      ; let interrupts in
    LDX #SIGNON-1
    JSR STROUT1
.if SUPERDOS = 0
    INC DCDRV                       ; drive 1
    LDX #$8000                      ; about three quarters of a second, to read the sign-on
DKINIT_WAIT:
    CLRA
DKINIT_WAIT_MORE:
    MUL
    LEAX -1,X
    BNE DKINIT_WAIT_MORE
.endif
    JSR RESTOR
.if SUPERDOS = 0
    JSR CLRSCN
.endif
    LDX #DOSSGN-1
    JSR STROUT1
.if SUPERDOS
    JSR RSTSET                      ; now RESET comes to <DOSWRM>
.endif
    JMP OKPRMT

;; Puts the disks back to their state at power on: stops the controller, and forgets the drives' directories, the
;; open files and what is in the buffers. What was not written yet is lost.
DOSRST:
    LDA #FDC_STOP
    STA FDCREG
.if SUPERDOS
    LDX #DRVVAL+1
    LDD ZERO
    STD ,X
    STD 2,X
.else
    LDX #DRVVAL                     ; a mistake for +1: drive 4's stays, and USR9's address loses its low byte
    CLR ,X
    CLR 1,X
    CLR 2,X
    CLR 3,X
.endif
    LDX #DRVTAB+DRVOPN
    CLR ,X
    CLR DRVLEN,X
    CLR 2*DRVLEN,X
    CLR 3*DRVLEN,X
    CLR DSKBSY
    LDX #DIRCHG+1
DOSRST_CLEAR:
    CLR ,X+
    CMPX #FCBEND
    BNE DOSRST_CLEAR
    LDB #$04
    LDX #BUFTAB
    LDU #SECBUF
DOSRST_BUFFER:
    CLR BUFSTA,X
    STB BUFAGE,X
    STU BUFADR,X
    LEAU 256,U
    LEAX BUFLEN,X
    DECB
    BNE DOSRST_BUFFER
    RTS
.if SUPERDOS

    .byte "* "                      ; not used

;; Keeps the motors on, and waits about half a second for them to come up to speed if they were off.
;;
;; In:   A = the field sync interrupts to keep them on for
;; Out:  MOTCNT = A
SPIN_UP:
    LDB MOTCNT
    STA MOTCNT
    TSTB
    BNE SPIN_UP_RETURN
    LDX #$D800                      ; 442,368 cycles
SPIN_UP_WAIT:
    LEAX -1,X
    BNE SPIN_UP_WAIT
SPIN_UP_RETURN:
    RTS

    .byte "          "              ; not used
.endif

;; Reads the address of the next sector to pass the head, six bytes. Nothing here uses it.
RDADDR:
    LDB #$06
    .byte $8C                       ; CMPX #: skips the LDB below

;; Writes a track, formatting it. See: <DSKTRY>
WRTTRK:
    LDB #$05
    .byte $8C                       ; CMPX #: skips the LDB below

;; Writes a sector without checking it. See: <DSKTRY>
WRTSCT:
    LDB #$04
    .byte $8C                       ; CMPX #: skips the LDB below

;; Writes a sector, then checks that it can be read if VERIFY is on or it is the directory's. See: <DSKTRY>
WRTCHK:
    LDB #$03
    .byte $8C                       ; CMPX #: skips the LDB below

;; Reads a sector. See: <DSKTRY>
REDSCT:
    LDB #$02
;; Does an operation at <DCTRK>, moving the head there, and tries again when it fails: as it is, then by way of
;; track 0, then by way of the next track. A drive that is not ready gets one more round of tries, and a write protected
;; directory's track is tried at its copy's track instead.
;;
;; In:   B = the operation, as <DCOPC>, DCDRV, DCTRK, DSEC, DCBPT = its arguments
;; Out:  B = 0, zero set and carry clear when it worked, else the error's code and carry set
DSKTRY:
    PSHS A
    LEAS -2,S
    CLR DSKRST
DSKTRY_ROUND:
    LDA #$03                        ; the tries
    STD ,S
DSKTRY_AGAIN:
    BSR SEEK                        ; move the head
    BCS DSKTRY_ERROR
    LDB 1,S
    STB DCOPC
.if SUPERDOS
    BSR DSKCON
.else
    JSR DSKCON
.endif
    BCC DSKTRY_DONE
DSKTRY_ERROR:
    CMPB #DERR_WP
    BEQ DSKTRY_PROTECTED
    DEC ,S
    BEQ DSKTRY_FAILED
    LDB ,S
    LSRB
    BCC DSKTRY_RESTORE              ; the first try failed: go by track 0
    INC DCTRK                       ; the second: go by the next track
    BSR SEEK
    DEC DCTRK
    BRA DSKTRY_AGAIN
DSKTRY_RESTORE:
    LDA DCTRK
    BSR RESTOR
    STA DCTRK
    BRA DSKTRY_AGAIN
DSKTRY_FAILED:
    CMPB #DERR_NR
    BNE DSKTRY_FAIL
    TST DSKRST
    BNE DSKTRY_FAIL
    COM DSKRST
    BRA DSKTRY_RESTART
DSKTRY_PROTECTED:
    LDA DCTRK
    CMPA #DIRTRK
    BNE DSKTRY_FAIL
    LDA #BAKTRK
    STA DCTRK
DSKTRY_RESTART:
    LDB 1,S
    BRA DSKTRY_ROUND
DSKTRY_FAIL:
    ORCC #$01
    .byte $21                       ; BRN: skips the CLRB below
DSKTRY_DONE:
    CLRB
DSKTRY_EXIT:
    LEAS 2,S
    PULS A,PC

;; Checks that the sector at <DSEC> can be read. See: <DSKCON>
CHKSCT:
    LDB #$07
    .byte $8C                       ; CMPX #: skips the LDB below

;; Moves the head to <DCTRK>. See: <DSKCON>
SEEK:
    LDB #$01
    .byte $8C                       ; CMPX #: skips the LDB below

;; Moves the head to track 0, and makes <DCTRK> 0. See: <DSKCON>
RESTOR:
    LDB #$00
;; Does the disk operation in B. See: <DSKCON>
DSKOP:
    STB DCOPC

;; Does the disk operation in <DCOPC>, with interrupts off, trying it three times: programs call it through
;; <DCNVEC>. Sectors move a byte at a time. DragonDOS waits for each with SYNC, which the controller's DRQ ends as
;; FIRQ; SuperDOS has <DSKREG> halt the processor until DRQ.
;;
;; When the controller ends the operation its NMI comes to <DOSNMI>, which returns here with the status. A write
;; with <WRTCHK_OP>'s status mask reads the sector back if VERIFY is on, or always on the directory's tracks.
;;
;; In:   DCOPC = the operation, DCDRV, DCTRK, DSEC, DCBPT = its arguments
;; Out:  B = 0 and carry clear when it worked, else the error's code and carry set, DCSTA = the status
DSKCON:
    PSHS CC,A,DP,X,Y,U
    ORCC #$50
    ROR ,S                          ; the carry's place in the saved flags, for now
    CLR DCSTA
    LDA DCOPC
    CMPA #$07
    BLS DSKCON_DRIVE
    BRA DSKCON_OPERATION
DSKCON_DRIVE:
    JSR SELDRV
    BCC DSKCON_START
    LDB #$FD                        ; a drive there is not
    .byte $8C                       ; CMPX #: skips the LDB below
DSKCON_OPERATION:
    LDB #$FC                        ; an operation there is not
DSKCON_REFUSE:
    ORCC #$01
    ROL ,S                          ; return with the carry set
    STB DCSTA
.if SUPERDOS
    JMP DSKCON_DONE
.else
    LBRA DSKCON_DONE
.endif
DSKCON_START:
.if SUPERDOS
    LDX #PIA0+1                     ; keep the PIAs' controls, and turn their interrupts off
DSKCON_PIA:
    LDA ,X
    PSHS A
    ANDA #$FC
    STA ,X++
    LDA ,X
    PSHS A
    ANDA #$FC
    STA ,X
    LEAX PIA1-PIA0-2,X              ; the other PIA's
    CMPX #PIA1+3
    BCS DSKCON_PIA
.else
    LDX #PIA0+1                     ; keep the PIAs' controls, and turn their interrupts off
    LDB #$34
    LDU #SAVPIA
    EXG U,PC                        ; it returns with TFR U,PC, leaving what it saved on the stack
    LDU #SAVPIA                     ; PIA 1's too
    EXG U,PC
    NOP
    LDB #$37                        ; but let CART, the controller's DRQ, raise FIRQ
    STB PIA1+3
.endif
    LDA #$03                        ; the tries
    PSHS A
    LDA DSEC
.if SUPERDOS
    LDB DRGRAM
    CMPA #SIDSEC
    BLS DSKCON_SIDE1
    SUBA #SIDSEC                    ; the second side's
    ORB #%01000000
    BRA DSKCON_SIDE
DSKCON_SIDE1:
    ANDB #%10111111
DSKCON_SIDE:
    STB DRGRAM
    STB DSKREG
    NOP
.else
    CMPA #SIDSEC
    BLS DSKCON_SECTOR
    SUBA #SIDSEC                    ; the second side's
    LDB #$02
    ORB SIDSEL
    STB SIDSEL
DSKCON_SECTOR:
.endif
    STA FDCREG+2
.if SUPERDOS
    STA SECWNT
.endif
DSKCON_TRY:
    LDY ZERO                        ; the longest wait
    LDX DCBPT
    LDB DCOPC
    LSLB
.if SUPERDOS
    LDU #DSKOPS
    LDA SECWNT
    CMPA FDCREG+2                   ; did the controller take the sector's number?
    BNE DSKCON_SIDE1                ; no: again, but B is no longer the latch's value, a mistake
.endif
    LDA #FDCDP
    TFR A,DP
.if SUPERDOS = 0
    LDU #DSKOPS
.endif
    JSR [B,U]
    STA DCSTA
    BCC DSKCON_STATUS
    BRA DSKCON_TRIED                ; no answer
DSKCON_STATUS:
    ANDA STAMSK
    STA DCSTA
    BEQ DSKCON_WORKED
    LDA DCOPC
    CMPA #$07
    BEQ DSKCON_ERROR                ; a sector that cannot be read is not tried again
    DEC ,S
    BNE DSKCON_TRY
DSKCON_ERROR:
    ORCC #$01
    BRA DSKCON_TRIED
DSKCON_WORKED:
    TST STAMSK
    BPL DSKCON_TRIED
    LDA DCTRK
    CMPA #DIRTRK
    BEQ DSKCON_CHECK
    CMPA #BAKTRK
    BEQ DSKCON_CHECK
    TST VERFLG
    ANDCC #$FE
    BPL DSKCON_TRIED                ; VERIFY OFF
DSKCON_CHECK:
    LBSR CHKSCT
DSKCON_TRIED:
    LEAS 1,S
    ROL 4,S                         ; the carry, into the flags saved below the PIAs' controls
    LDX #DR0TRK
    LDB DCDRV
    ABX
    LDA FDCREG+1
    CMPA DCTRK
    BEQ DSKCON_TRACK
    LDB STAMSK
    CMPB #$19                       ; restoring or seeking?
    BNE DSKCON_TRACK
    LDB #$FF                        ; the head is on the wrong track
    STB DCSTA
    ROR 4,S
    ORCC #$01
    ROL 4,S
DSKCON_TRACK:
    STA ,X
.if SUPERDOS
    LDX #PIA1+3                     ; put the PIAs' controls back
DSKCON_RESTORE:
    PULS A
    STA ,X
    PULS A
    STA ,--X
    LEAX -(PIA1-PIA0-2),X
    CMPX #PIA0+1
    BHI DSKCON_RESTORE
.else
    LDU #RSTPIA
DSKCON_RESTORE:
    EXG U,PC
    LDU #RSTPIA_PIA                 ; PIA 0's
    EXG U,PC
    BRN DSKCON_RESTORE              ; never branches
.endif
    CLR SIDSEL
DSKCON_DONE:
    CLRB
    PULS CC,A,DP,X,Y,U
.if SUPERDOS
    BCC DSKCON_RETURN
.else
    BCS DSKERR
DSKCON_RETURN:
    RTS
.endif

;; Turns <DCSTA> into an error's code: the highest of the controller's bits that <STAMSK> left picks one, from ?WP ERROR
;; for bit 6 to ?LD ERROR for bit 2. Bit 7, not ready, which only the mask of a checked write leaves, gives ?? ERROR.
;;
;; Out:  B = the code, carry set
DSKERR:
    LDB DCSTA
    BEQ DSKCON_RETURN
    BPL DSKERR_STATUS
    CMPB #$FC
    BNE DSKERR_DRIVE
    LDB #DERR_PR
    BRA DSKERR_RETURN
DSKERR_DRIVE:
    CMPB #$FD
    BNE DSKERR_TIMEOUT
    LDB #ERR_DN
    BRA DSKERR_RETURN
DSKERR_TIMEOUT:
    CMPB #$FE
    BNE DSKERR_TRACK
    LDB #DERR_NR
    BRA DSKERR_RETURN
DSKERR_TRACK:
    CMPB #$FF
    BNE DSKERR_UNKNOWN
    LDB #DERR_SK
    BRA DSKERR_RETURN
DSKERR_STATUS:
    TFR B,A
    LDB #DERR_SK
    ROLA                            ; past bit 7, clear here
DSKERR_BIT:
    ADDB #$02
    ROLA
    TSTA
    BCS DSKERR_RETURN
    BNE DSKERR_BIT
DSKERR_UNKNOWN:
    LDB #DERR_UK
DSKERR_RETURN:
    ORCC #$01
.if SUPERDOS
DSKCON_RETURN:
.endif
    RTS

;; Selects <DCDRV>, turns the motors on, and tells the controller which track the drive's head is on.
;;
;; Out:  carry = set for a drive but 1 to 4, except 0 in SuperDOS, which makes it 1
SELDRV:
    LDA #FDC_STOP
    STA FDCREG
    LDA DCDRV
.if SUPERDOS
    BMI SELDRV_BAD
    BEQ SELDRV_ZERO                 ; drive 0 is drive 1
.else
    BEQ SELDRV_BAD
.endif
    DECA
    CMPA #$03
    BLS SELDRV_LATCH
SELDRV_BAD:
    ORCC #$01
;; Returns: the hooks DragonDOS does not use point here.
DOSRTS:
    RTS
.if SUPERDOS
SELDRV_ZERO:
    INC DCDRV
.endif
SELDRV_LATCH:
.if SUPERDOS
    LEAX DRVBIT,PCR
    LDA A,X
    ORA #%00101000                  ; double density, with INTRQ to NMI, and the motors on
.else
    ORA #%00100100                  ; the motors on, and INTRQ to NMI
.endif
    PSHS A
    LDA DRGRAM
.if SUPERDOS
    ANDA #%11111000
.else
    ANDA #$FC
.endif
    ORA ,S+
    STA DSKREG
    STA DRGRAM
    LDX #DR0TRK
    LDA DCDRV
    LDA A,X
    STA FDCREG+1
    LDA #$D2                        ; 210 fields: 4.2 seconds, or 3.5 on a Tano
.if SUPERDOS
    JSR SPIN_UP
.else
    STA MOTCNT
.endif
    CLRB
    RTS

;; Restores the head to track 0. <DSKCON> calls each operation through <DSKOPS> with the direct page at $FF00.
;;
;; In:   X = the buffer, Y = 0, the count for waiting
;; Out:  A = the controller's status and carry clear, or $FE and carry set when it did not answer
RESTOR_OP:
    CLRA
    STA >DCTRK
    BRA SEEK_OP_COMMAND

;; Moves the head to <DCTRK>, unless it is there. See: <RESTOR_OP>
SEEK_OP:
    LDA >DCTRK
    CMPA FDCREG+1&$FF
    BNE SEEK_OP_GO
    CLRA                            ; there: no errors
    STA STAMSK
    TFR A,DP
    RTS
SEEK_OP_GO:
    STA FDCREG+3&$FF
    LDA #FDC_SEEK
SEEK_OP_COMMAND:
    LDB #$19                        ; seek error, CRC error or busy
    STB STAMSK
    LDX #STPRAT
    LDB >DCDRV
    ORA B,X
    STA FDCREG&$FF
SEEK_OP_WAIT:
    MUL                             ; wait for <DOSNMI>, which does not come back here
    MUL
    LEAY -1,Y
    BNE SEEK_OP_WAIT
    BRA DSKOP_TIMEOUT

.if SUPERDOS
;; Reads a sector's address. See: <RESTOR_OP>
RDADDR_OP:
    LDB #FDC_ADDRESS
    .byte $8C                       ; CMPX #: skips the LDB below

;; Reads a sector. See: <RESTOR_OP>
REDSCT_OP:
    LDB #FDC_READ
    ORB SIDSEL
    LDA #$3F                        ; every bit but not ready and write protected
    STA STAMSK
    BSR HALTED
    STB FDCREG&$FF
    LDB #$02
REDSCT_OP_WAIT:
    BITB FDCREG&$FF                 ; the first byte?
    BNE REDSCT_OP_BYTE
    LEAY -1,Y
    BNE REDSCT_OP_WAIT              ; no answer goes on below, a mistake, and waits for good
REDSCT_OP_BYTE:
    LDB FDCREG+3&$FF
    STB ,X+
    STA DSKREG&$FF                  ; halts the processor until the next byte, or <DOSNMI>
    BRA REDSCT_OP_BYTE

;; Reads a sector without keeping it, but for its first two bytes, which go in <FP0EXP> for <BOOT>. See:
;; <RESTOR_OP>
CHKSCT_OP:
    LDX #FP0EXP
    LDA #$3F
    STA STAMSK
    BSR HALTED
    LDB #FDC_READ
    ORB SIDSEL
    STB FDCREG&$FF
CHKSCT_OP_WAIT:
    LDB #$02
    BITB FDCREG&$FF
    BNE CHKSCT_OP_READ
    LEAY -1,Y
    BNE CHKSCT_OP_WAIT
;; Stops an operation the controller has not ended. See: <RESTOR_OP>
DSKOP_TIMEOUT:
    LDA #FDC_STOP
    STA FDCREG&$FF
    CLRA
    TFR A,DP
    LDA #$FE
    ORCC #$01
    RTS
CHKSCT_OP_READ:
    LDB FDCREG+3&$FF
    STB ,X+
    STA DSKREG&$FF
    LDB FDCREG+3&$FF
    STB ,X
    STA DSKREG&$FF
CHKSCT_OP_BYTE:
    LDB FDCREG+3&$FF
    STA DSKREG&$FF
    BRA CHKSCT_OP_BYTE

;; Gives the value for <DSKREG> that halts the processor until the controller has or wants a byte.
;;
;; Out:  A = <DRGRAM> with bit 7 set
HALTED:
    LDA DRGRAM
    ORA #%10000000
    RTS
.else
;; Reads a sector's address. See: <RESTOR_OP>
RDADDR_OP:
    LDA #FDC_ADDRESS
    .byte $8C                       ; CMPX #: skips the LDA below

;; Reads a sector. See: <RESTOR_OP>
REDSCT_OP:
    LDA #FDC_READ
    LDB #$3F                        ; every bit but not ready and write protected
    STB STAMSK
    LDB #$05                        ; a longer wait for the first byte
    ORA SIDSEL
    STA FDCREG&$FF
REDSCT_OP_WAIT:
    LDA PIA1+3&$FF                  ; bit 7: a request
    BMI REDSCT_OP_READ
    LEAY -1,Y
    BNE REDSCT_OP_WAIT
    LDA PIA1+2&$FF
    BMI REDSCT_OP_BYTE              ; the display is in a graphics mode
    DECB
    BNE REDSCT_OP_WAIT
    BRA DSKOP_TIMEOUT
REDSCT_OP_BYTE:
    SYNC                            ; wait for a byte, or for <DOSNMI>
REDSCT_OP_READ:
    LDA FDCREG+3&$FF
    LDB PIA1+2&$FF                  ; ends the request
    STA ,X+
    BRA REDSCT_OP_BYTE

;; Reads a sector without keeping it, but for its first two bytes, which go in <FP0EXP> for <BOOT>. See:
;; <RESTOR_OP>
CHKSCT_OP:
    LDX #FP0EXP
    LDA #$3F
    STA STAMSK
    LDB #$05
    LDA #FDC_READ
    ORA SIDSEL
    STA FDCREG&$FF
CHKSCT_OP_WAIT:
    LDA PIA1+3&$FF
    BMI CHKSCT_OP_READ
    LEAY -1,Y
    BNE CHKSCT_OP_WAIT
    LDA PIA1+2&$FF
    BMI CHKSCT_OP_READ
    DECB
    BNE CHKSCT_OP_WAIT
;; Stops an operation the controller has not ended. See: <RESTOR_OP>
DSKOP_TIMEOUT:
    LDA #FDC_STOP
    STA FDCREG&$FF
    CLRA
    TFR A,DP
    LDA #$FE
    ORCC #$01
    RTS
CHKSCT_OP_READ:
    LDA FDCREG+3&$FF
    TST PIA1+2&$FF
    STA ,X+
    SYNC
    LDA FDCREG+3&$FF
    TST PIA1+2&$FF
    STA ,X
CHKSCT_OP_BYTE:
    SYNC
    LDA FDCREG+3&$FF
    TST PIA1+2&$FF
    BRA CHKSCT_OP_BYTE
.endif

;; Writes a sector. See: <RESTOR_OP>
WRTSCT_OP:
    LDA #$5F
    .byte $8C                       ; CMPX #: skips the LDA below

;; Writes a sector, with bit 7 of the status mask set, which has <DSKCON> check it. See: <RESTOR_OP>
WRTCHK_OP:
    LDA #$DF
WRTSCT_OP_GO:
    STA STAMSK
    BSR PRECMP
.if SUPERDOS
    BSR HALTED
    LDB #FDC_WRITE
    ORB SIDSEL
    STB FDCREG&$FF
    LDB #$02
WRTSCT_OP_WAIT:
    BITB FDCREG&$FF                 ; is the first byte wanted?
    BNE WRTSCT_OP_BYTE
    LEAY -1,Y
    BNE WRTSCT_OP_WAIT
    BRA DSKOP_TIMEOUT
WRTSCT_OP_BYTE:
    LDB ,X+
    STB FDCREG+3&$FF
    STA DSKREG&$FF                  ; halts the processor until the next, or <DOSNMI>
    BRA WRTSCT_OP_BYTE
.else
    LDA #FDC_WRITE
    ORA SIDSEL
    STA FDCREG&$FF
    LDA ,X+
WRTSCT_OP_WAIT:
    LDB PIA1+3&$FF
    BMI WRTSCT_OP_WRITE
    LEAY -1,Y
    BNE WRTSCT_OP_WAIT
    BRA DSKOP_TIMEOUT
WRTSCT_OP_BYTE:
    LDA ,X+
    SYNC
WRTSCT_OP_WRITE:
    STA FDCREG+3&$FF
    LDA PIA1+2&$FF                  ; ends the request
    BRA WRTSCT_OP_BYTE
.endif

;; Writes a track. The buffer has groups of three bytes: a count, a byte to write that many times, 0 for 256, and a
;; byte to write once. See: <RESTOR_OP>
WRTTRK_OP:
    LDA #$47
    STA STAMSK
    BSR PRECMP
.if SUPERDOS
    BSR HALTED
    LDB #FDC_FORMAT
    ORB SIDSEL
    STB FDCREG&$FF
    STA DSKREG&$FF
WRTTRK_OP_GROUP:
    LDD ,X++
WRTTRK_OP_BYTE:
    STB FDCREG+3&$FF                ; bit 7 of the latch still halts the processor until the next is wanted
    DECA
    BNE WRTTRK_OP_BYTE
    LDB ,X+
    STB FDCREG+3&$FF
    BRA WRTTRK_OP_GROUP
.else
    LDA #FDC_FORMAT
    ORA SIDSEL
    STA FDCREG&$FF
WRTTRK_OP_GROUP:
    LDD ,X++
WRTTRK_OP_BYTE:
    SYNC
    STB FDCREG+3&$FF
    CMPA PIA1+2&$FF                 ; ends the request
    DECA
    BNE WRTTRK_OP_BYTE
    LDA ,X+
    SYNC
    STA FDCREG+3&$FF
    CMPA PIA1+2&$FF
    BRA WRTTRK_OP_GROUP
.endif

;; Sets write precompensation past track 16. In SuperDOS it lasts only until an operation puts `HALTED`'s value, which
;; doesn't have it, in the latch: after a sector's first byte, or before a track's.
PRECMP:
    LDA FDCREG+1&$FF
    CMPA #$10
    BLS PRECMP_OFF
    LDA DRGRAM
    ORA #$10
    BRA PRECMP_SET
PRECMP_OFF:
    LDA DRGRAM
    ANDA #$EF
PRECMP_SET:
.if SUPERDOS
    STA DSKREG
.else
    STA DSKREG&$FF
.endif
    RTS

;; Runs DSKINIT [drive[,sides[,tracks]]]: formats a disk, 1 side and 40 tracks unless told, reads each sector back,
;; and writes an empty directory on tracks 20 and 16.
;;
;; In DragonDOS a disk with one side and 80 tracks gets a map with only its first 40 tracks free, as <MAKMAP> goes by
;; the sides.
;;
;; Errors: ?FC ERROR for zero sides or tracks, ?PR ERROR for others but 1 or 2 sides or 40 or 80 tracks, ?DN ERROR for a
;;       drive <GETDRV> doesn't take
DSKINI:
    BEQ DSKINI_DEFAULT
    JSR GETDRV
    STB DCDRV
    JSR GETOPT
    BEQ DSKINI_SIDE
    DECB
    CMPB #$01
    BHI DSKINI_PR
    STB RECFLG                      ; 0 or 1
    JSR GETOPT
    BEQ DSKINI_TRACKS
    CMPB #40
    BEQ DSKINI_GO
    NEG RECFLG                      ; 80 tracks: $FF for two sides, but 0 is still 0
    CMPB #80
    BEQ DSKINI_GO
DSKINI_PR:
    JMP PRERR
DSKINI_DEFAULT:
    LDB DEFDRV
    STB DCDRV
DSKINI_SIDE:
    CLR RECFLG
DSKINI_TRACKS:
    LDB #$28
DSKINI_GO:
    STB BUFPOS
    JSR CLSDSK
    LBNE DSKINI_ERROR
    LDX #SECBUF
    STX DCBPT
    JSR RESTOR
.if SUPERDOS
    BNE DSKINI_ERROR
.else
    LBNE DSKINI_ERROR
.endif
    LDA #$01
    STA DSEC
    JSR CHKSCT
    CMPB #DERR_NR                   ; a disk not formatted yet gives other errors
    BEQ DSKINI_ERROR
DSKINI_TRACK:
    CLR RECLFT
    CLR DSEC                        ; side 1
    JSR MAKTRK
    JSR WRTTRK
    BCS DSKINI_ERROR
    TST RECFLG
    BEQ DSKINI_NEXT
    LDA #$01
    STA RECLFT
    NEGA                            ; more than <SIDSEC>: side 2
    STA DSEC
    JSR MAKTRK
    JSR WRTTRK
    BCS DSKINI_ERROR
DSKINI_NEXT:
    INC DCTRK
    LDA DCTRK
    CMPA BUFPOS
    BCS DSKINI_TRACK
    JSR RESTOR
    BCS DSKINI_ERROR
DSKINI_CHECK:
    JSR SEEK
    BCS DSKINI_ERROR
    CLRA
    JSR CHKTRK
    INC DCTRK
    LDA DCTRK
    CMPA BUFPOS
    BCS DSKINI_CHECK
    LDX DCBPT
    LDD ZERO
DSKINI_CLEAR:
    STD ,X++
    CMPX #SECBUF+$300               ; three buffers of zeros
    BNE DSKINI_CLEAR
    LDA #$01
    STA DSEC
    LDA #DIRTRK
    BSR DSKINI_MAP
    DEC DSEC                        ; <SECBUF> and sector 1 again, for the copy
    DEC DCBPT
    LDA #BAKTRK
    BSR DSKINI_WRITE
    BRA DSKINI_ENTRIES

;; Makes the free sector map in <SECBUF> and the buffer after it, and writes it as sectors 1 and 2 of a track.
;;
;; In:   A = the track
DSKINI_MAP:
    PSHS A
    BSR MAKMAP
    PULS A
DSKINI_WRITE:
    STA DCTRK
    JSR WRTCHK
    BCS DSKINI_ERROR
    INC DSEC
    INC DCBPT
    JSR WRTCHK
    BCS DSKINI_ERROR
    RTS
DSKINI_ERROR:
    JMP DOSERR
DSKINI_ENTRIES:
    INC DCBPT
    LDX DCBPT
    LDD #(ATRDEL|ATREND|ATRCON)<<8|DIRPER
DSKINI_ENTRY:
    STA ,X
    LEAX DIRLEN,X
    DECB
    BNE DSKINI_ENTRY
    BSR DSKINI_SECTORS              ; the copy's
    LDA #DIRTRK
    STA DCTRK
;; Writes the directory entries' sectors, 3 to 18, on <DCTRK>, all alike.
DSKINI_SECTORS:
    LDD #16<<8|3
    STB DSEC
DSKINI_SECTOR:
    JSR WRTCHK
    BCS DSKINI_ERROR
    INC DSEC
    DECA
    BNE DSKINI_SECTOR
    JMP DOSRST

;; Makes a free sector map in <SECBUF> and the buffer after it: every sector free but the first
;; 18 of tracks 20 and 16, which on a disk with two sides leaves their second side free.
MAKMAP:
    STA DCTRK
    LDA #SIDSEC
    LDB #$5A                        ; 720 bits, 40 tracks of one side
    TST RECFLG
    BEQ MAKMAP_DISK
    LSLB                            ; two sides: twice both
    LSLA
MAKMAP_DISK:
    STA SECBUF+MAPTRK+1
    COMA
    STA SECBUF+MAPTRK+3
    LDA BUFPOS
    STA SECBUF+MAPTRK
.if SUPERDOS
    TST RECFLG
    BNE DSKINI_COMPLEMENT
    CMPA #80
    BNE DSKINI_COMPLEMENT
    ASLB                            ; one side of 80 tracks has the sectors of two sides of 40
DSKINI_COMPLEMENT:
.endif
    COMA
    STA SECBUF+MAPTRK+2
    LDX DCBPT
    LDU #SECBUF+$100
    LDA #$FF
MAKMAP_FREE:
    STA ,X+
    DECB
    BNE MAKMAP_FREE
    LDD #BAKTRK*SIDSEC/8<<8|DIRTRK*SIDSEC/8  ; the tracks' places in the map
    TST RECFLG
    BEQ MAKMAP_USED
    BPL MAKMAP_TWO
    LDD #MAPSEC/8<<8|$FF            ; 80 tracks: the second sector's free too
MAKMAP_FREE_MORE:
    STB ,U+
    DECA
    BNE MAKMAP_FREE_MORE
MAKMAP_TWO:
    LDD #BAKTRK*SIDSEC/4<<8|DIRTRK*SIDSEC/4
MAKMAP_USED:
    LDU ZERO
    PSHS A
    BSR MAKMAP_TRACK
    PULS B
MAKMAP_TRACK:
    LDX DCBPT
    ABX
    LDA #$FC                        ; 16 sectors, and 2 more
    STU ,X++
    STA ,X
    RTS

;; Checks that each sector of <DCTRK> can be read, on both sides if there are two.
CHKTRK:
    CLR DSEC
    TST RECFLG
    BEQ CHKTRK_SIDE
    BSR CHKTRK_SIDE
CHKTRK_SIDE:
    LDA #SIDSEC
CHKTRK_SECTOR:
    INC DSEC
    JSR CHKSCT
    LBCS DSKINI_ERROR
    DECA
    BNE CHKTRK_SECTOR
CHKTRK_DONE:
    RTS

;; Makes the image of a track to format, for <WRTTRK_OP>, at <DCBPT>: 18 sectors in the order of <SECORD>.
;;
;; In:   DCTRK = the track, RECLFT = the side, 0 or 1
MAKTRK:
    LDU DCBPT
    LDX #TRKIMG
    LDY #SECORD
    LDB #TRKIMG_SECTOR-TRKIMG
    BSR MAKTRK_COPY
MAKTRK_SECTOR:
    LDX #TRKIMG_SECTOR
    LDB #TRKIMG_DATA-TRKIMG_SECTOR
    BSR MAKTRK_COPY
    LDA #$01                        ; each byte of the address once
    LDB DCTRK
    STD ,U++                        ; the track
    LDB RECLFT
    STB ,U+                         ; the side
    LDB ,Y+
    STD ,U++                        ; the sector
    STA ,U+                         ; 1: 256 bytes
    LDB #TRKIMG_END-TRKIMG_DATA
    BSR MAKTRK_COPY
    TST ,Y
    BNE MAKTRK_SECTOR
    LDB #$03                        ; the gap up to the index hole
MAKTRK_COPY:
    JMP MOVEXU

;; Reads a comma and a number from 1 to 255, if the statement goes on.
;;
;; Out:  B = the number and zero clear, or zero set at the statement's end
GETOPT:
    JSR GETCCH
    BEQ CHKTRK_DONE
    JSR SYNCOM
    JMP GETNZB

;; Runs BACKUP [drive[ TO drive[,sides[,tracks]]]]: copies a disk sector by sector, with as much memory as is free
;; at a time, asking for the disks in turn when both are in one drive.
;;
;; U points at 16 bytes on the stack: for each disk its drive, track, sector, message and buffer, laid out from
;; <BAKDRV>, then the sectors on a track and the pages of buffer.
;;
;; Errors: ?OM ERROR with less than a page free, ?FC ERROR for zero sides or tracks, ?SN ERROR for others but
;;       1 or 2 sides or 40 or 80 tracks
BACKUP:
    LEAS -16,S
    TFR S,U
    TFR U,D
    SUBD #$0040                     ; the stack's room
    SUBD ARYEND
    LBMI OMERR
    CMPA #$01
    LBLT OMERR
    STA BAKPGS,U
    LDA #SIDSEC
    STA BAKSPT,U
    LDD ARYEND
    STD BAKADR,U
    STD BAKLEN+BAKADR,U
    LDD #MSGSRC-1
    STD BAKMSG,U
    LDD #MSGDST-1
    STD BAKLEN+BAKMSG,U
    LDD #1                          ; track 0, sector 1
    STD BAKTRC,U
    STD BAKLEN+BAKTRC,U
    LDA DEFDRV
    STA ,U
    STA BAKLEN+BAKDRV,U
    LDY #40*SIDSEC
    JSR GETCCH
    BEQ BACKUP_START
    JSR GETNZB
    CMPB #$04
    LBHI DNERR_DOS
    STB ,U
    STB BAKLEN+BAKDRV,U
    JSR GETCCH
    BEQ BACKUP_START
    CMPA #TK_TO
    BNE BACKUP_SN
    JSR GETNCH
    JSR GETNZB
    CMPB #$04
    LBHI DNERR_DOS
    STB BAKLEN+BAKDRV,U
    BSR GETOPT
    BEQ BACKUP_START
    CMPB #$02
    BEQ BACKUP_TWO
    CMPB #$01
    BEQ BACKUP_TRACKS
BACKUP_SN:
    JMP SNERR
BACKUP_TWO:
    TFR Y,D
    LEAY D,Y
    LSL BAKSPT,U
BACKUP_TRACKS:
    JSR GETOPT
    BEQ BACKUP_START
    CMPB #80
    BEQ BACKUP_EIGHTY
    CMPB #40
    BEQ BACKUP_START
    BRA BACKUP_SN
BACKUP_EIGHTY:
    TFR Y,D
    LEAY D,Y
BACKUP_START:
    CLRA                            ; no sectors in the buffer
BACKUP_SOURCE:
    LEAY 1,Y
    LEAX ,U
    BSR BAKASK
BACKUP_SECTOR:
    LEAY -1,Y
    BNE BACKUP_READ
    BSR BAKFLS
    LEAS 16,U
BACKUP_DONE:
    RTS
BACKUP_READ:
    CMPA BAKPGS,U
    BNE BACKUP_READ_ONE
    BSR BAKFLS
    PSHS A,B
    LDD ARYEND                      ; start the buffer again
    STD BAKLEN+BAKADR,U
    STD BAKADR,U
    PULS A,B
    BRA BACKUP_SOURCE
BACKUP_READ_ONE:
    LDB #$02
    BSR BAKXFR
    INCA
    BRA BACKUP_SECTOR

;; Writes the sectors BACKUP has read to the other disk.
;;
;; In:   A = how many, U = BACKUP's 16 bytes
;; Out:  A = 0
BAKFLS:
    TSTA
    BEQ BACKUP_DONE
    LEAX BAKLEN,U
    BSR BAKASK
    LDB #$03
BAKFLS_SECTOR:
    BSR BAKXFR
    DECA
    BNE BAKFLS_SECTOR
BAKFLS_DONE:
    RTS

;; Reads or writes BACKUP's next sector, and moves on to the one after it. When a read fails, DragonDOS writes the
;; sectors before it first.
;;
;; In:   B = <DSKTRY>'s operation, X = the disk's part of BACKUP's 16 bytes, U = those bytes
BAKXFR:
    PSHS A,B
    LDA ,X
    STA DCDRV
    LDD 5,X
    STD DCBPT
    LDD 1,X
    STD DCTRK
    LDB 1,S
    JSR DSKTRY
    BCC BAKXFR_NEXT
    STB SAVERR
    LDA 1,S
    CMPA #$02
.if SUPERDOS
    BRA BAKXFR_ERROR                ; so what follows is not used
.else
    BNE BAKXFR_ERROR
.endif
    PULS A,B,X
    JSR BAKFLS
BAKXFR_ERROR:
    LDB SAVERR
    JMP DOSERR
BAKXFR_NEXT:
    INC 2,X
    LDA 2,X
    CMPA BAKSPT,U
    BLS BAKXFR_PAGE
    LDA #$01
    STA 2,X
    INC 1,X
BAKXFR_PAGE:
    INC 5,X
    PULS A,B,PC

;; Asks for BACKUP's source or destination disk and waits for a key, when they share a drive.
;;
;; In:   X = the disk's part of BACKUP's 16 bytes, U = those bytes
BAKASK:
    LDB ,U
    CMPB 7,U
    BNE BAKFLS_DONE
    PSHS A,X,Y,U
    JSR CLRSCN
    LDX 1,S
    LDX 3,X
    JSR STROUT1
    LDX #MSGKEY-1
    JSR STROUT1
    JSR INCHR
    JSR CLRSCN
    PULS A,X,Y,U,PC

;; Reads a number from 1 to 255.
;;
;; Out:  B = the number, zero clear
;; Keeps: Y, U
;; Errors: ?FC ERROR for zero
GETNZB:
    PSHS Y,U
    JSR GETBYT
    TSTB
    BNE GETNZB_DONE
    JMP FCERR
GETNZB_DONE:
    PULS Y,U,PC

;; Runs a DragonDOS command, for <GONE_DISPATCH>, or hands its token to the cartridge after this one's table.
;;
;; In:   A = the token
DOSCMD:
    CMPA #$FF
    LBEQ SNERR
    SUBA #DOS_FSTCMD
    BPL DOSCMD_OURS
DOSCMD_SN:
    JMP SNERR
DOSCMD_OURS:
    CMPA #DOS_CMDS
    BCC DOSCMD_NEXT
    LDX #DCMDSP
    JMP GONE_DISPATCH
DOSCMD_NEXT:
    JMP [COMVEC+23]

;; Runs a DragonDOS function, or hands its token to the next table.
;;
;; In:   B = the token's place in BASIC's functions, times two
DOSFUN:
    SUBB #(DOS_FSTFUN-$80)*2
    BPL DOSFUN_OURS
    BRA DOSCMD_SN
DOSFUN_OURS:
    CMPB #DOS_FUNS*2
    BCC DOSFUN_NEXT
    LDX #DFNDSP
    JSR [B,X]
    JMP CKNUM                       ; none gives a string
DOSFUN_NEXT:
    JMP [COMVEC+28]

;; Writes each buffer that has changed to its disk, and empties the buffers.
FLUSHB:
    LDX #BUFTAB
FLUSHB_BUFFER:
    JSR PUTBUF
    BNE DOSERR
    CLR 2,X
    LEAX 7,X
    CMPX #BUFEND
    BCS FLUSHB_BUFFER
GETDRV_DONE:
    RTS

;; Reads a drive's number.
;;
;; Out:  B = the drive, 1 to 4
;; Errors: ?DN ERROR for any other, but SuperDOS makes 0 drive 1
GETDRV:
    JSR GETBYT
    TSTB
.if SUPERDOS
    BMI DNERR_DOS
    BNE GETDRV_CHECK
    INCB                            ; drive 0 is drive 1
GETDRV_CHECK:
.else
    BEQ DNERR_DOS
.endif
    CMPB #$04
    BLS GETDRV_DONE
;; Raises ?DN ERROR.
DNERR_DOS:
    LDB #ERR_DN
    .byte $8C                       ; CMPX #: skips the LDB below

;; Raises ?PR ERROR: a parameter is wrong.
PRERR:
    LDB #DERR_PR
;; Handles every error, DragonDOS's own and BASIC's, which come by the <RVEC17> hook: notes its code and line, and
;; goes to ERROR GOTO's line when there is one and a program is running, or prints it. SuperDOS goes to the line without
;; starting a new one on the screen, and with the cassette's motor and the sound as they are.
;;
;; In:   B = the error's code
DOSERR:
    STB ERRCOD
    LDX CURLIN
    STX ERRLIN
    JSR RSTSTK
    CLR DSKBSY
.if SUPERDOS = 0
    JSR MOTORSTOP
    JSR SNDOFF
.endif
    CLR DEVNUM
.if SUPERDOS = 0
    JSR PRNTCR
.endif
    TST ERRFLG
    BPL DOSERR_SHOW
    LDX CURLIN
    LEAX 1,X
    BNE DOSERR_GOTO
DOSERR_SHOW:
.if SUPERDOS
    JSR PRNTCR
    JSR MOTORSTOP
    JSR SNDOFF
.endif
    JSR OUTQST
    LDX #ERRTAB
    LDB ERRCOD
    BPL DOSERR_PRINT
    LDX #DERRTAB-$80                ; the codes start at $80
DOSERR_PRINT:
    JMP ERROR_SHOW
DOSERR_GOTO:
    LDX #GONE_NEWSTT
    PSHS X
    LDD ERRDST
    STD BINVAL
    JMP GOTO_START

;; RESET's warm start: resets the disks and stops AUTO, then goes on to BASIC's.
DOSWRM:
    NOP                             ; <WARMCK> looks for a NOP
    CLRA
    TFR A,DP
    JSR DOSRST
    CLR STAMSK
    CLR MOTCNT
    CLR AUTFLG
    LDA #$35                        ; let the field sync interrupt through
    STA PIA0+3
    JMP BAWMST

;; The controller's NMI, at the end of an operation: drops what the interrupt saved, and returns to <DSKCON> from
;; the operation that was waiting.
;;
;; Out:  A = the controller's status, carry clear
DOSNMI:
    LDA FDCREG&$FF                  ; ends the interrupt
    CLRB
    TFR B,DP
    LEAS 12,S
    TSTA
DOSNMI_RETURN:
    RTS
.if SUPERDOS
;; Inherit:
DOSIRQ:
    CLRA
    TFR A,DP
.endif

;; The field sync interrupt: turns the motors off once <MOTCNT> runs out, after writing the buffers that changed,
;; then goes on to BASIC's handler.
.if SUPERDOS = 0
DOSIRQ:
.endif
    TST DSKBSY
    BNE DOSIRQ_BASIC
    LDA MOTCNT
    BEQ DOSIRQ_BASIC
    DECA
    STA MOTCNT
    BNE DOSIRQ_BASIC
    BSR DIRSYN
    BNE DOSIRQ_ERROR
    LDA DRGRAM
.if SUPERDOS
    ANDA #$F0
    STA DRGRAM
.else
    ANDA #$FB                       ; the motors
.endif
    STA DSKREG
.if SUPERDOS = 0
    STA DRGRAM
.endif
DOSIRQ_BASIC:
    JMP XIRQSV
DOSIRQ_ERROR:
    JMP DOSERR

;; Checks that a page of memory is free besides 256 bytes for the stack, and raises ?OM ERROR when it is not. Nothing
;; calls it: <COPY> has the same check of its own.
CHKROM:
    TFR S,D
    SUBD #$0100
    SUBD ARYEND
    BMI CHKROM_OM
    CLRB
    TSTA
    BNE DOSNMI_RETURN
CHKROM_OM:
    JMP OMERR

;; Writes the buffers to their disks, then copies the directory sectors that changed from track 20 to track 16, up to
;; four at a time in the buffers.
;;
;; A sector changed on two drives is copied on the first only, as that clears every drive's bit. In DragonDOS an error
;; returns without dropping the eight bytes on the stack, so the return goes astray. The eight are the drive's bit, the
;; caller's drive, the count of sectors read, the sector looked at, and the numbers of the sectors read.
;;
;; Out:  B = 0 and zero set, or an error's code
DIRSYN:
    JSR FLUSHB
    LEAS -8,S
    LEAU ,S
    LEAY 4,U
    LDX #SECBUF
    STX DCBPT
    CLR 2,U
    LDB DCDRV
    STB 1,U
    LDB #$01                        ; drive 1
    STB ,U
    CLR DCDRV
    LDX #DIRCHG
DIRSYN_DRIVE:
    LDB #SIDSEC
    STB 3,U
    INC DCDRV
DIRSYN_SECTOR:
    LDB 3,U
    LDA B,X
    BITA ,U
    BEQ DIRSYN_NEXT
    COMA                            ; A AND NOT A: no drive's
    ANDA B,X
    STA B,X
    INC 2,U
    STB DSEC
    STB ,Y+
    LDB #DIRTRK
    STB DCTRK
    JSR REDSCT
.if SUPERDOS
    BNE DIRSYN_EXIT
.else
    BNE DOSNMI_RETURN
.endif
    INC DCBPT
    LDB 2,U
    CMPB #$04
    BCS DIRSYN_NEXT
    BSR DIRSYN_WRITE
DIRSYN_NEXT:
    DEC 3,U
    BNE DIRSYN_SECTOR
    TST 2,U
    BEQ DIRSYN_NEXT_DRIVE
    BSR DIRSYN_WRITE
DIRSYN_NEXT_DRIVE:
    LSL ,U
    LDA ,U
    CMPA #$08
    BLS DIRSYN_DRIVE
    LDA 1,U
    STA DCDRV
.if SUPERDOS
    CLRB
DIRSYN_EXIT:
.endif
    LEAS 8,U
.if SUPERDOS = 0
    CLRB
.endif
    RTS

;; Writes the sectors <DIRSYN> has read to track 16.
DIRSYN_WRITE:
    LDA #BAKTRK
    STA DCTRK
DIRSYN_WRITE_ONE:
    DEC DCBPT
    LEAY -1,Y
    LDA ,Y
    STA DSEC
    JSR WRTCHK
    BEQ DIRSYN_WRITE_NEXT
.if SUPERDOS
    LEAS 8,U
.else
    LEAS 2,S
.endif
    RTS
DIRSYN_WRITE_NEXT:
    DEC 2,U
    BNE DIRSYN_WRITE_ONE
DIRSYN_RETURN:
    RTS

;; FIRQ: reads PIA 1's controls, which leaves the request's flag set, and returns. In DragonDOS the controller's DRQ
;; comes here when no operation waits for it.
DOSFRQ:
    TST PIA1+1
    TST PIA1+3
    RTI

;; Reads a file's name and finds the file. See: <PRSNAM>, <OPNFIL>
OPNNAM:
    BSR PRSNAM
.if SUPERDOS
    BNE PRSNAM_RETURN
.else
    BNE DIRSYN_RETURN
.endif
    JMP OPNFIL

;; Reads a file's name, [drive:]name[.extension] or name[.extension][:drive], into <NAMBUF>.
;;
;; The name has letters, which lower case is made upper, digits and hyphens. A slash does for the dot. A ninth
;; character ends the name, with what follows it.
;;
;; In:   X = the name, B = its length, Y = the extension to use if there is none
;; Out:  B = 0 and zero set, or ?FS ERROR's code
;; Errors: ?DN ERROR for a drive but 1 to 4; SuperDOS gives ?LS ERROR's code instead
PRSNAM:
    LDA DEFDRV
    STA NAMDRV
    CLR SCNCNT
    LDU #NAMBUF
    LDA #$07
PRSNAM_CLEAR:
    CLR A,U
    DECA
    BPL PRSNAM_CLEAR
    LDA 2,Y
    STA NAMEXT+2
    LDA 1,Y
    STA NAMEXT+1
    LDA ,Y
    STA NAMEXT
    CMPB #$0E                       ; 1:NAME5678.EXT
    BHI PRSNAM_FS
.if SUPERDOS
    TSTB
    BEQ PRSNAM_FS                   ; no name
.endif
    CMPB #$03
    BCS PRSNAM_CHAR
    SUBB #$02
    LDA B,X                         ; the last but one
    CMPA #':'
    BNE PRSNAM_FIRST
    INCB
    LDA B,X
    INCB
    BRA PRSNAM_DRIVE
PRSNAM_FIRST:
    ADDB #$02
    LDA 1,X
    CMPA #':'
    BNE PRSNAM_CHAR
    LDA ,X++
PRSNAM_DRIVE:
    SUBA #'0'
.if SUPERDOS
    BLS PRSNAM_DN
.else
    LBLS DNERR_DOS
.endif
    CMPA #$04
.if SUPERDOS
    BLS PRSNAM_DRIVE_GOOD
PRSNAM_DN:
    LDB #ERR_LS                     ; a mistake for <ERR_DN>, 40: this is 28
    RTS
PRSNAM_DRIVE_GOOD:
.else
    LBHI DNERR_DOS
.endif
    STA NAMDRV
    SUBB #$02
PRSNAM_CHAR:
    LDA ,X+
    DECB
    BMI PRSNAM_DONE
    CMPA #'/'
    BEQ PRSNAM_DOT
    CMPA #'.'
    BNE PRSNAM_LETTER
PRSNAM_DOT:
    CMPU #NAMBUF
    BEQ PRSNAM_FS                   ; no name
    TST SCNCNT
    BEQ PRSNAM_EXTENSION
PRSNAM_FS:
    LDB #DERR_FS
.if SUPERDOS
PRSNAM_RETURN:
.endif
    RTS
PRSNAM_EXTENSION:
    INC SCNCNT
    LDU #NAMEXT
    CLR ,U
    CLR 1,U
    CLR 2,U
    BRA PRSNAM_CHAR
PRSNAM_LETTER:
    CMPA #'A'
    BCS PRSNAM_DIGIT
    CMPA #'Z'
    BLS PRSNAM_STORE
    SUBA #$20
    CMPA #'A'
    BCS PRSNAM_FS
    CMPA #'Z'
    BLS PRSNAM_STORE
    BRA PRSNAM_FS
PRSNAM_DIGIT:
    CMPA #'-'
    BEQ PRSNAM_STORE
    CMPA #'0'
    BCS PRSNAM_FS
    CMPA #'9'
    BHI PRSNAM_FS
PRSNAM_STORE:
    STA ,U+
    CMPU #NAMDRV
    BNE PRSNAM_FULL
    TSTB                            ; the extension is full: is that all?
    BNE PRSNAM_FS
    BRA PRSNAM_DONE
PRSNAM_FULL:
    CMPU #NAMEXT
    BNE PRSNAM_CHAR
    LDA ,X+
    DECB
    BMI PRSNAM_DONE
    CMPA #'.'
    BEQ PRSNAM_DOT
    CMPA #'/'
    BEQ PRSNAM_DOT
PRSNAM_DONE:
    CLRB
    RTS

;; Opens the file named in <NAMBUF>: finds its file control block, or fills a free one from its directory entry. A
;; file that is not on the disk gets one too, with $80 in <FCBATR>.
;;
;; The drive's count of open files goes up in the next drive's descriptor, which for drive 4 is the high byte of the
;; first buffer's address in <BUFTAB>, so that buffer moves up a page.
;;
;; Out:  A = the file control block's number, X = its <FCBPOS>, B = 0 and zero set, or ?NE ERROR's code when the
;;       file is not on the disk, or another error's
OPNFIL:
    LDX #FCBTAB
    CLR CURFCB
    LDD NAMBUF
OPNFIL_OPEN:
    CMPD ,X
    BNE OPNFIL_OPEN_NEXT
    LDU #NAMBUF+2
    LEAY 2,X
    LDB #FCBPOS-2                   ; the rest of the name, and the drive
OPNFIL_OPEN_CHAR:
    LDA ,U+
    CMPA ,Y+
    BNE OPNFIL_OPEN_OTHER
    DECB
    BNE OPNFIL_OPEN_CHAR
.if SUPERDOS
    JMP OPNFIL_DONE
.else
    LBRA OPNFIL_DONE
.endif
OPNFIL_OPEN_OTHER:
    LDD NAMBUF
OPNFIL_OPEN_NEXT:
    LEAX FCBLEN,X
    INC CURFCB
    CMPX #FCBEND
    BCS OPNFIL_OPEN
    CLR CURFCB
    LDX #FCBTAB
OPNFIL_FREE:
    TST ,X
    BEQ OPNFIL_NEW
    LEAX FCBLEN,X
    INC CURFCB
    CMPX #FCBEND
    BCS OPNFIL_FREE
    LDB #DERR_TF
OPNFIL_RETURN:
    RTS
OPNFIL_NEW:
    LDB #FCBPOS
    TFR X,Y
    LDU #NAMBUF
OPNFIL_NAME:
    LDA ,U+
    STA ,Y+
    DECB
    BNE OPNFIL_NAME
    STA DCDRV                       ; the last was the drive
    LDU #DRVTAB
    LDB #DRVLEN
    MUL
    LEAU D,U
    INC DRVOPN,U                    ; the next drive's
    LDB #FCBLEN-FCBPOS
OPNFIL_CLEAR:
    CLR ,Y+
    DECB
    BNE OPNFIL_CLEAR
    LDA #$80
    STA FCBATR,X
    CLR SCNNUM
    JSR DRVINF
    BNE OPNFIL_RETURN
    LDY ,X
    LEAY 2,Y                        ; past the map
    LDA #$10
    STA SCNCNT
OPNFIL_SECTOR:
    STY SCNSEC
    JSR GETSEC
    BNE OPNFIL_RETURN
    LDX BUFADR,X
    LEAU DIRPER*DIRLEN,X
    STU SCNEND
OPNFIL_ENTRY:
    LDA ,X
    BITA #ATRDEL|ATRCON
    BNE OPNFIL_NEXT
    LDD NAMBUF
    CMPD DIRNAM,X
    BNE OPNFIL_NEXT
    LDU #NAMBUF+2
    LEAY DIRNAM+2,X
    LDB #$09
OPNFIL_CHAR:
    LDA ,U+
    CMPA ,Y+
    BNE OPNFIL_NEXT
    DECB
    BNE OPNFIL_CHAR
    BRA OPNFIL_FOUND
OPNFIL_NEXT:
    LDA ,X
    BITA #ATREND
    BNE OPNFIL_MISSING
    INC SCNNUM
    LEAX DIRLEN,X
    CMPX SCNEND
    BCS OPNFIL_ENTRY
    LDY SCNSEC
    LEAY 1,Y
    DEC SCNCNT
    BNE OPNFIL_SECTOR
OPNFIL_MISSING:
    JSR FCBADR
OPNFIL_DONE:
    CLRB
    TST FCBATR,X
    BPL OPNFIL_RESULT
    LDB #DERR_NE
OPNFIL_RESULT:
    LEAX FCBPOS,X
    LDA CURFCB
    TSTB
    RTS
OPNFIL_FOUND:
    PSHS X
    JSR FCBADR
    PULS Y
    LDA SCNNUM
    STA FCBDIR,X
    LDA ,Y
    STA FCBATR,X
    LDD DIREXT,Y
    STD FCBST1,X
    LDA DIREXT+2,Y
    STA FCBCT1,X
    STA FCBLS2+1,X                  ; the second extent starts after the first
    CLR FCBLS2,X
    CLR FCBLS1,X
    CLR FCBLS1+1,X
    LDD DIREXT+3,Y
    STD FCBST2,X
    LDA DIREXT+5,Y
    STA FCBCT2,X
    LDD #$FFFF
    STD FCBSIZ,X
    STA FCBSIZ+2,X
    BRA OPNFIL_DONE

;; Reads from a file, and adds the count to its read position, wherever the read starts. See: <RDWFIL>
REDFIL:
    CLR IOMODE
    STA CURFCB
    BRA RDWFIL

;; Writes over part of a file. See: <RDWFIL>
RDWFIL_WRITE:
    LDA #$01
    .byte $8C                       ; CMPX #: skips the LDA below

;; Checks that the whole sectors of part of a file can be read, passing over one only partly in it. See: <RDWFIL>
RDWFIL_CHECK:
    LDA #$FF
    STA IOMODE
;; Moves bytes between a file's sectors and memory. A whole sector goes straight there, and part of one goes through a
;; buffer, which is written once its last byte is, or later.
;;
;; In:   CURFCB = the file, IOMODE = what to do, U and B = the position, the sector and the byte in it, Y = the
;;       count of bytes, X = the memory
;; Out:  B = 0 and zero set, or an error's code
RDWFIL:
    STY IOCNT
    LBEQ RDWFIL_DONE
    STU IOSEC
    STB IOPOS
    PSHS X
    JSR FCBADR
    LDA FCBDRV,X
    STA DCDRV
    TST IOMODE
    BNE RDWFIL_START
    LDD IOCNT
    ADDD FCBPOS+1,X
    BCC RDWFIL_POSITION
    INC FCBPOS,X
RDWFIL_POSITION:
    STD FCBPOS+1,X
RDWFIL_START:
    PULS X
    LDB IOPOS
RDWFIL_SECTOR:
    CLRA
    NEGB                            ; what is left of the sector
    BNE RDWFIL_COUNT
    INCA                            ; all of it
RDWFIL_COUNT:
    CMPD IOCNT
    BLS RDWFIL_FIND
    LDD IOCNT
RDWFIL_FIND:
    PSHS A,B,X
    LDU IOSEC
    JSR SECLSN
    BNE DROP4
    TFR D,Y                         ; the disk's sector
    LDA FCBATR,X
    BITA #ATRPRT
    BEQ RDWFIL_MOVE
    TST IOMODE
    BEQ RDWFIL_MOVE
    LDB #DERR_PT
;; Drops four bytes from the stack and returns.
DROP4:
    LEAS 4,S
    RTS
RDWFIL_MOVE:
    LDX 2,S
    TST 1,S
    BNE RDWFIL_PART                 ; part of a sector
    TST IOMODE
    BEQ RDWFIL_READ
    BPL RDWFIL_WRITE_ONE
    JSR CHKLSN
    BRA RDWFIL_MOVED
RDWFIL_READ:
    JSR REDLSN
    BRA RDWFIL_MOVED
RDWFIL_WRITE_ONE:
    JSR WRTLSN
RDWFIL_MOVED:
    BNE DROP4
    INC 2,S                         ; the address, up a page
    LDX IOSEC
    LEAX 1,X
    STX IOSEC
    DEC IOCNT
    LDD IOCNT                       ; is there more?
    PULS A,B,X
    BNE RDWFIL_SECTOR
    RTS
RDWFIL_PART:
    TST IOMODE
    BMI RDWFIL_NEXT
    JSR GETSEC
    BNE DROP4
    STX IOBUF
    LDY 2,S
    LDB IOPOS
    TST IOMODE
    BEQ RDWFIL_GET
    LDA #$FF
    STA BUFSTA,X
    LDX BUFADR,X
    ABX
.if SUPERDOS = 0
    TFR X,D
    DECB
    BCC RDWFIL_PUT                  ; always, as nothing since <GETSEC> cleared the carry changes it
.endif
RDWFIL_PUT:
    LDB 1,S
RDWFIL_PUT_BYTE:
    LDA ,Y+
    STA ,X+
    DECB
    BNE RDWFIL_PUT_BYTE
    TFR X,D
    TSTB
    BNE RDWFIL_NEXT                 ; not to the sector's end
    LDX IOBUF
    PSHS Y
    JSR PUTBUF
    PULS Y
    BNE DROP4
    BRA RDWFIL_NEXT
RDWFIL_GET:
    LDX BUFADR,X
    ABX
    LDB 1,S
RDWFIL_GET_BYTE:
    LDA ,X+
    STA ,Y+
    DECB
    BNE RDWFIL_GET_BYTE
RDWFIL_NEXT:
    LDX IOSEC
    LEAX 1,X
    STX IOSEC
    TFR Y,X
    LDD IOCNT
    SUBD ,S++
    STD IOCNT
    LEAS 2,S
    BEQ RDWFIL_DONE
    CLR IOPOS
    CLRB
    JMP RDWFIL_SECTOR
RDWFIL_DONE:
    CLRB
    RTS

;; Finds the disk sector that a sector of a file is in, by the two extents in its file control block, or by finding
;; the extent it is in and putting that and the next there.
;;
;; In:   CURFCB = the file, U = the file's sector, from 0
;; Out:  D = the disk's sector and zero set, or B = an error's code
SECLSN:
    JSR FCBADR
SECLSN_FIRST:
    TFR U,D
    SUBD FCBLS1,X
    BCS SECLSN_SECOND
    TSTA
    BNE SECLSN_SECOND
    CMPB FCBCT1,X
    BCC SECLSN_SECOND
    ADDD FCBST1,X
    BRA SECLSN_FOUND
SECLSN_SECOND:
    TFR U,D
    SUBD FCBLS2,X
    BCS SECLSN_FIND
    TSTA
    BNE SECLSN_FIND
    CMPB FCBCT2,X
    BCC SECLSN_FIND
    ADDD FCBST2,X
SECLSN_FOUND:
    ORCC #$04
    RTS
SECLSN_FIND:
    PSHS U
    BSR FNDEXT
    BNE SECLSN_RETURN
    LDD EXTSEC
    CMPD EXTWNT
    BHI SECLSN_EXTENT
    LDB #DERR_PE
SECLSN_RETURN:
    PULS U,PC
SECLSN_EXTENT:
    SUBB 2,Y                        ; the extent's first sector
    SBCA #$00
    STD FCBLS1,X
    LDA 2,Y
    STA FCBCT1,X
    LDD ,Y
    STD FCBST1,X
    TFR Y,D
    PSHS U
    SUBD ,S++
    PULS U
    CMPB #DIRLEN-2*EXTLEN           ; is another after it in the entry?
    BCC SECLSN_AGAIN
    LDA 5,Y
    STA FCBCT2,X
    LDD 3,Y
    STD FCBST2,X
    LDD EXTSEC
    STD FCBLS2,X
SECLSN_AGAIN:
    BRA SECLSN_FIRST

;; Finds the extent that a sector of a file is in, going through its directory entries.
;;
;; In:   CURFCB = the file, X = its file control block, U = the file's sector
;; Out:  Y = the extent, or past the last the entry's last place for one, EXTSEC = the file's sectors up to its end,
;;       EXTDIR = the directory entry's number, U = where it is, B = 0 and zero set, or an error's code
FNDEXT:
    PSHS X
    CLR EXTSEC+1
    CLR EXTSEC
    STU EXTWNT
    LDB FCBDIR,X
    STB EXTDIR
    JSR GETDIR
    BNE DROP2
    TFR X,U
    PULS X
    LEAY DIREXT,U
    LDB #$04
FNDEXT_ENTRY:
    LDA ,U
    ANDA #ATRMOR
    BEQ FNDEXT_EXTENTS
    LDA DIRCNT,U                    ; the next entry
FNDEXT_EXTENTS:
    PSHS A,B
FNDEXT_EXTENT:
    LDD EXTSEC
    ADDB 2,Y
    ADCA #$00
    STD EXTSEC
    CMPD EXTWNT
    BHI FNDEXT_DONE
    LEAY EXTLEN,Y
    DEC 1,S
    BNE FNDEXT_EXTENT
    LDB ,S
    BEQ FNDEXT_LAST                 ; no more entries
    LEAS 2,S
    STB EXTDIR
    PSHS X
    JSR GETDIR
    TFR X,U
    PULS X
.if SUPERDOS
    BNE FNDEXT_RETURN
.else
    BEQ FNDEXT_CONTINUED
    RTS
.endif
FNDEXT_CONTINUED:
    LEAY DIRCNX,U
    LDB #$07
    BRA FNDEXT_ENTRY
FNDEXT_LAST:
    LEAY -EXTLEN,Y
FNDEXT_DONE:
    CLRB
;; Drops two bytes from the stack and returns.
DROP2:
    LEAS 2,S
.if SUPERDOS
FNDEXT_RETURN:
.endif
    RTS

;; Writes to a file, making it when there is none and longer when what is written goes past its end, and checks what
;; it wrote if VERIFY is on.
;;
;; In:   A = the file control block's number, X = where from, U = the count of bytes, Y and B = the position, which
;;       may be no further than the file's end
;; Out:  B = 0 and zero set, or an error's code
WRTFIL:
    STA CURFCB
    STX WRTADR
    STU WRTCNT
    STY WRTPOS
    STB WRTPOS+2
    JSR FCBADR
    LDB FCBDRV,X
    STB DCDRV
WRTFIL_LENGTH:
    JSR FILLEN
    BEQ WRTFIL_CHECK
    CMPB #DERR_FF
    BEQ WRTFIL_CREATE
WRTFIL_RETURN:
    RTS
WRTFIL_CREATE:
    LDA CURFCB
    JSR CREFIL
.if SUPERDOS
    BNE FNDEXT_RETURN
.else
    BNE WRTFIL_RETURN
.endif
    BRA WRTFIL_LENGTH
WRTFIL_CHECK:
    CMPU WRTPOS
    BHI WRTFIL_EXTEND
    BCS WRTFIL_PE
    CMPA WRTPOS+2
    BCC WRTFIL_EXTEND
WRTFIL_PE:
    LDB #DERR_PE
WRTFIL_EXIT:
    RTS
WRTFIL_EXTEND:
    PSHS A
    LDD WRTCNT                      ; where the write ends
    ADDB WRTPOS+2
    ADCA WRTPOS+1
    PSHS B
    TFR A,B
    LDA WRTPOS
    ADCA #$00
    PSHS U
    SUBD ,S++                       ; less the file's end
    TFR B,A
    PULS B
    BHI WRTFIL_LONGER
    BCS WRTFIL_WRITE
    SUBB ,S
    BCC WRTFIL_GROW
    BRA WRTFIL_WRITE
WRTFIL_LONGER:
    SUBB ,S
    SBCA #$00
WRTFIL_GROW:
    BSR EXTFIL
    BNE WRTFIL_ERROR
WRTFIL_WRITE:
    LEAS 1,S
    LDB WRTPOS+2
    LDX WRTADR
    LDY WRTCNT
    LDU WRTPOS
    JSR RDWFIL_WRITE
    BNE WRTFIL_EXIT
    TST VERFLG
    BEQ WRTFIL_EXIT
    LDB WRTPOS+2
    LDX WRTADR
    LDY WRTCNT
    LDU WRTPOS
.if SUPERDOS
    JMP RDWFIL_CHECK
.else
    LBRA RDWFIL_CHECK
.endif
WRTFIL_ERROR:
    LEAS 1,S
    RTS

;; Makes a file longer: takes sectors from those set aside for its drive, or sets more aside, and adds them to its
;; last extent or in new ones.
;;
;; Its 12 bytes on the stack are the sectors wanted, the extent, the directory entry, the sector after the extent,
;; the drive's descriptor, and the bytes to add.
;;
;; In:   CURFCB = the file, D = the bytes to add
;; Out:  B = 0 and zero set, or an error's code
EXTFIL:
    LEAS -12,S
    STD ,S
    STD 10,S
    LDA #$01
    STA DSKBSY
    JSR DRVINF
    LBNE EXTFIL_RETURN
    STX 8,S
    JSR FCBADR
    LDB FCBLST,X
    JSR GETDIR
    LBNE EXTFIL_RETURN
    STX 4,S
    LDU DIRBUF
    LDA #$FF                        ; the directory entry will change
    STA BUFSTA,U
    CLRA
    LDB DIRCNT,X
    BNE EXTFIL_COUNT
    INCA
EXTFIL_COUNT:
    ADDD ,S
    TSTB
    BNE EXTFIL_SECTORS
    DECA
EXTFIL_SECTORS:
    STD ,S
    TSTA
    LBEQ EXTFIL_LENGTH              ; the last sector has room
    LDB #$04
    LEAY DIREXT,X
    LDA ,X
    BITA #ATRCON
    BEQ EXTFIL_FIRST
    LEAY DIRCNX,X
    LDB #$07
EXTFIL_FIRST:
    TST 2,Y
    BNE EXTFIL_LAST
    LDD #$FFFF                      ; no extent yet
    STD 6,S
    LEAY -EXTLEN,Y
    STY 2,S
    LDX 8,S
    TST DRVRSV,X
    LBNE EXTFIL_NEW
    BRA EXTFIL_ALLOCATE
EXTFIL_LAST:
    TST 2,Y
    BEQ EXTFIL_FOUND
    LEAY EXTLEN,Y
    DECB
    BNE EXTFIL_LAST
EXTFIL_FOUND:
    LEAY -EXTLEN,Y
    LDD ,Y
    ADDB 2,Y
    ADCA #$00
    STD 6,S
    STY 2,S
    LDX 8,S
    TST DRVRSV,X
    BEQ EXTFIL_ALLOCATE
    LDD 6,S
    SUBD DRVRST,X
    BEQ EXTFIL_TAKE                 ; those set aside follow it
    JSR ALCSEC
    BEQ EXTFIL_SWAP
    CMPB #DERR_DF
    BNE EXTFIL_RETURN
    BRA EXTFIL_NEW                  ; no more free: use those set aside, but X, by mistake, is not the drive's
EXTFIL_SWAP:
    LDX 8,S
    PSHS A,U
    LDB DRVRSV,X                    ; give back those set aside
    LDX DRVRST,X
    JSR FRESEC
    PULS A,U
    BNE EXTFIL_RETURN
    BRA EXTFIL_RESERVE
EXTFIL_ALLOCATE:
    JSR ALCSEC
    BNE EXTFIL_RETURN
EXTFIL_RESERVE:
    LDX 8,S
    STU DRVRST,X
    STA DRVRSV,X
    CMPU 6,S
    BNE EXTFIL_NEW
EXTFIL_TAKE:
    LDA ,S
    CMPA DRVRSV,X
    BCS EXTFIL_ADD
    LDA DRVRSV,X
EXTFIL_ADD:
    LDY 2,S
    PSHS A
    ADDA 2,Y
    BCC EXTFIL_ADDED
    PULS A
    BRA EXTFIL_NEW                  ; an extent has at most 255 sectors
EXTFIL_ADDED:
    STA 2,Y
    LDA DRVRSV,X
    SUBA ,S
    STA DRVRSV,X
    LDD DRVRST,X
    ADDB ,S
    ADCA #$00
    STD DRVRST,X
    LDA 1,S
    SUBA ,S+
    STA ,S
    BNE EXTFIL_ALLOCATE
EXTFIL_LENGTH:
    LDX 4,S
    TFR X,U
    JSR FCBADR
    LDD 10,S
    ADDD FCBSIZ+1,X
    BCC EXTFIL_SIZE
    INC FCBSIZ,X
EXTFIL_SIZE:
    STD FCBSIZ+1,X
    STB DIRCNT,U
    CLRB
EXTFIL_RETURN:
    LEAS 12,S
    CLR DSKBSY
    TSTB
    RTS
EXTFIL_NEW:
    LDD 2,S
    TFR D,Y
    SUBD 4,S
    CMPB #DIRLEN-2*EXTLEN
    BCC EXTFIL_ENTRY
    LEAY EXTLEN,Y
    STY 2,S
EXTFIL_START:
    LDD DRVRST,X
    STD ,Y
    BRA EXTFIL_TAKE
EXTFIL_ENTRY:
    LDA #$01                        ; from the second entry on
    JSR FNDDIR
    BNE EXTFIL_RETURN
    LDY 4,S
    STA DIRCNT,Y
    LDB ,Y
    ORB #ATRMOR
    STB ,Y
    LDB #$FF
    STB BUFSTA,X
    LDB #ATRCON
    STB ,U
    STU 4,S
    JSR FCBADR
    STA FCBLST,X
    LEAY DIRLEN,U
    LDB #DIRLEN-1
EXTFIL_CLEAR:
    CLR ,-Y
    DECB
    BNE EXTFIL_CLEAR
    STY 2,S
    LDX 8,S
    BRA EXTFIL_START

;; Takes a run of free sectors off a drive's map, up to 255: from the one asked for if it is free; else near the
;; directory, from a track below it whose neighbor is free too, or one above it; else the longest run of whole free
;; bytes on one of the map's sectors; else the last free sectors of the first byte that has any, even one.
;;
;; Its nine bytes on the stack are the last free sector found, the map's buffer, the map sectors it has read, the best
;; sector and its run so far, and the run being counted.
;;
;; In:   8,S = the sector asked for on entry, or $FFFF for none
;; Out:  U = the first sector, A = how many, B = 0 and zero set, or an error's code
;; Errors: gives ?DF ERROR's code when none is free
ALCSEC:
    STS ALCSTK
    LEAS -9,S
    CLR 4,S
    JSR DRVINF
    LBNE ALCSEC_RETURN
    LDY ,X
    LDU 17,S                        ; the caller's 6,S
    STU 5,S
    LEAX 1,U
    BEQ ALCSEC_BELOW
    BSR ALCSEC_FREE
    BNE ALCSEC_GOT
    CMPU #MAPSEC
    BCS ALCSEC_BELOW
    LDU #MAPSEC-SIDSEC
    BRA ALCSEC_ABOVE_TRACK
ALCSEC_BELOW:
    LEAU ,Y
ALCSEC_BELOW_NONE:
    LDA #$FF
    STA ,S
ALCSEC_BELOW_TRACK:
    LEAU -SIDSEC,U
    STU -2,S                        ; is it below track 0?
    BMI ALCSEC_ABOVE
    BSR ALCSEC_FREE
    BEQ ALCSEC_BELOW_NONE
    TST ,S
    BPL ALCSEC_GOT
    STU ,S
    BRA ALCSEC_BELOW_TRACK
ALCSEC_ABOVE:
    LDU ,S
    STU -2,S
    BPL ALCSEC_GOT
    LEAU ,Y
ALCSEC_ABOVE_TRACK:
    LEAU SIDSEC,U
    CMPU #2*MAPSEC
    BHI ALCSEC_ANY
    BSR ALCSEC_FREE
    BEQ ALCSEC_ABOVE_TRACK
ALCSEC_GOT:
.if SUPERDOS
    JMP ALCSEC_TAKE
.else
    LBRA ALCSEC_TAKE
.endif
ALCSEC_FREE:
.if SUPERDOS
    JMP ALCBIT
.else
    LBRA ALCBIT
.endif
ALCSEC_ANY:
    LDA #$FF
    STA 7,S
    LDA 4,S
ALCSEC_MAP:
    LDU ZERO
    LSRA
    BCS ALCSEC_MAP_READ
    LDU #MAPSEC
ALCSEC_MAP_READ:
    BSR ALCSEC_FREE
    LDB #MAPSEC/8
ALCSEC_BYTE:
    LDA ,X+
    BNE ALCSEC_RUNS
    LEAU 8,U
    DECB
    BNE ALCSEC_BYTE
    BRA ALCSEC_BEST
ALCSEC_RUNS:
    CLRB
    STB 8,S                         ; no whole byte free yet
    PSHS U
ALCSEC_RUN:
    INCB
    LDA ,X+
    INCA
    BEQ ALCSEC_RUN
    CMPB 10,S
    BLS ALCSEC_RUN_END
    STB 10,S
    STU ,S
ALCSEC_RUN_END:
    LEAX -1,X
    LDA #$08
    MUL
    LEAU D,U
ALCSEC_RUN_NEXT:
    CLRB
    LDA ,X+
    BNE ALCSEC_RUN
    LEAU 8,U
    TFR X,D
    CMPB #MAPSEC/8
    BCS ALCSEC_RUN_NEXT
    PULS U
    BSR ALCBIT
    LEAU 8,U
    LDA ,X
    LDB 8,S
    CMPB #$01
    BHI ALCSEC_BACK                 ; a run, which the end of the byte before it may add to
ALCSEC_BIT:
    LEAU -1,U
    LSLA
    BCC ALCSEC_BIT
ALCSEC_BACK:
    LSLA
    BCC ALCSEC_BEST
    LEAU -1,U
    BRA ALCSEC_BACK
ALCSEC_BEST:
    CMPB #$02
    BCC ALCSEC_TAKE
    CMPB 7,S
    BHI ALCSEC_TAKE
    LDA 7,S
    INCA
    BNE ALCSEC_LAST                 ; both map sectors are searched
    STB 7,S
    STU 5,S
    LDA 4,S
    EORA #$03                       ; the other one
    BRA ALCSEC_MAP
ALCSEC_LAST:
    LDU 5,S
    BSR ALCBIT
    BNE ALCSEC_TAKE
    LDB #DERR_DF
    BRA ALCSEC_RETURN
ALCSEC_TAKE:
    BSR ALCBIT
    CLRB
ALCSEC_TAKE_ONE:
    INCB
    BEQ ALCSEC_FULL                 ; 255
    PSHS A
    COMA
    ANDA ,X
    STA ,X
    PULS A
    LSLA
    BCC ALCSEC_TAKE_NEXT
    LDA #$01
    LEAX 1,X
ALCSEC_TAKE_NEXT:
    BITA ,X
    BNE ALCSEC_TAKE_ONE
    TFR B,A
    .byte $8C                       ; CMPX #: skips the LDA below
ALCSEC_FULL:
    LDA #$FF
    LDX 2,S
    LDB #$FF                        ; the map has changed
    STB BUFSTA,X
    CLRB
ALCSEC_RETURN:
    LDS ALCSTK
    TSTB
    RTS

;; Finds a sector's bit on the map, for <ALCSEC>, and reads that part of the map if it is not the last read.
;;
;; In:   Y = the directory's first sector, U = the sector, <ALCSEC>'s bytes from 2,S
;; Out:  X = the map's byte, A = the bit, zero clear when the sector is free
ALCBIT:
    PSHS Y,U
    LDA #$01
    CMPU #MAPSEC
    BCS ALCBIT_SECTOR
    LEAY 1,Y
    LEAU -MAPSEC,U
    LSLA
ALCBIT_SECTOR:
    PSHS U
    BITA 12,S
    BNE ALCBIT_BIT
    STA 12,S
    JSR GETSEC
    BNE ALCSEC_RETURN
    STX 10,S
    LDA #$FF
    STA BUFSTA,X
ALCBIT_BIT:
    LDX 10,S
    LDX BUFADR,X
    PULS A,B
    LSRA                            ; eight sectors a byte
    RORB
    LSRA
    RORB
    LSRA
    RORB
    LDA 3,S
    ANDA #$07
    LDU #PIXMASK2+7                 ; the table's last, $01, for sector 0's bit
    NEGA
    LDA A,U
    ABX
    BITA ,X
    PULS Y,U,PC

;; Finds a file's length.
;;
;; In:   A = the file control block's number
;; Out:  U and A = the length, B = 0 and zero set, or ?FF ERROR's code
FILLEN:
    STA CURFCB
    BSR FCBADR
    TST FCBATR,X
    BPL FILLEN_FIND
    LDB #DERR_FF
FILLEN_RETURN:
    RTS
FILLEN_FIND:
    LDA FCBSIZ+2,X
    LDU FCBSIZ,X
    LEAY 1,U                        ; is it known? U is $FFFF if not, and so past every extent
    BNE FILLEN_DONE
    JSR FNDEXT
    BNE FILLEN_RETURN
    LDB EXTDIR
    STB FCBLST,X
FILLEN_COUNT:
    LDA DIRCNT,U
    STA FCBSIZ+2,X
    LDU EXTSEC
    TSTA
    BEQ FILLEN_KEEP
    LEAU -1,U                       ; the last sector is not a whole one
FILLEN_KEEP:
    STU FCBSIZ,X
FILLEN_DONE:
    CLRB
FILLEN_EXIT:
    RTS

;; Finds a file control block.
;;
;; In:   CURFCB = its number
;; Out:  X = where it is
;; Keeps: D
FCBADR:
    PSHS A,B
    LDA CURFCB
    LDB #FCBLEN
    MUL
    TFR D,X
    LEAX FCBTAB,X
    PULS A,B,PC

;; Closes the files on a drive.
;;
;; In:   DCDRV = the drive
;; Out:  B = 0 and zero set, or an error's code
CLSDRV:
.if SUPERDOS
    LDA #FCBCNT-1
.else
    LDA #FCBCNT                     ; one more than the last there is
.endif
    STA CURFCB
CLSDRV_FILE:
    BSR FCBADR
    LDA FCBDRV,X
    CMPA DCDRV
    BNE CLSDRV_NEXT
    BSR CLSFIL_CURRENT
.if SUPERDOS
    BNE FILLEN_RETURN
.else
    BNE FILLEN_EXIT
.endif
CLSDRV_NEXT:
    DEC CURFCB
    BPL CLSDRV_FILE
CLSDRV_DONE:
    CLRB
    RTS

;; Closes a file, if it is open: gives back the sectors set aside for its drive, writes the buffers, and forgets the
;; drive's directory, when it has no other file open.
;;
;; <OPNFIL> counts a drive's files in the next one's descriptor, so for drive 1 that is always, and for the others when
;; the count of the drive before's files, which each close here takes one from, is or comes to 0.
;;
;; In:   A = the file control block's number
;; Out:  B = 0 and zero set, or an error's code
CLSFIL:
    STA CURFCB
CLSFIL_CURRENT:
    BSR FCBADR
    TST ,X
    BEQ CLSDRV_DONE
    LDA DCDRV
    PSHS A
    LDA FCBDRV,X
    STA DCDRV
    CLR ,X
    JSR DRVINF
    BNE CLSFIL_RETURN
    TST DRVOPN,X
    BEQ CLSFIL_LAST
    DEC DRVOPN,X
    BEQ CLSFIL_LAST
    CLRB
    BRA CLSFIL_RETURN
CLSFIL_LAST:
    LDB DRVRSV,X
    BEQ CLSFIL_WRITE
    PSHS X
    LDX DRVRST,X
    JSR FRESEC
    PULS X
    BNE CLSFIL_RETURN
    CLR DRVRSV,X
CLSFIL_WRITE:
    JSR DIRSYN
    LDU #DRVVAL
    LDA DCDRV
    CLR A,U
CLSFIL_RETURN:
    PULS A
    STA DCDRV
    TSTB
CLSFIL_EXIT:
    RTS

;; Makes a file for a file control block. When there is one of the name already it becomes the name's BAK, and the BAK
;; before it is deleted.
;;
;; DragonDOS's check for a file that is not on the disk looks <FCBPOS> bytes too far, at an extent: with no file of the
;; name its BAK is deleted all the same, and a file whose second extent's sector has bit 7 set gives ?FE ERROR.
;;
;; In:   A = the file control block's number
;; Out:  CURFCB = the new file's file control block's number, B = 0 and zero set, or an error's code
CREFIL:
    STA CRENUM
    JSR FCBADR
    STX CREFCB
    LDB #FCBPOS
    LDU #NAMBUF
CREFIL_NAME:
    LDA ,X+
    STA ,U+
    DECB
    BNE CREFIL_NAME
    LDD -4,U                        ; the extension
    STD CREEXT
    LDA -2,U
    STA CREEXT+2
    LDD #'B'<<8|'A'
    STD -4,U
    LDA #'K'
    STA -2,U
.if SUPERDOS
    TST FCBATR-FCBPOS,X
.else
    TST FCBATR,X                    ; X is past the name by now: FCBST2+1
.endif
    BMI CREFIL_NEW
    JSR OPNFIL
    CMPB #DERR_NE
    BEQ CREFIL_RENAME
    TSTB
    BNE CLSFIL_EXIT
.if SUPERDOS
    BSR DELFIL
.else
    JSR DELFIL
.endif
    BNE CLSFIL_EXIT
CREFIL_RENAME:
.if SUPERDOS
    JSR CLSFIL_CURRENT              ; the BAK's, deleted or not there
    NOP
    LDA CRENUM
.endif
    TST [CREFCB]                    ; is the name's file open?
    BEQ CREFIL_NEW
.if SUPERDOS = 0
    LDA CRENUM
.endif
    JSR RENFIL
    BEQ CREFIL_CLOSE
    CMPB #DERR_FF
    BNE CLSFIL_EXIT
CREFIL_CLOSE:
    LDA CRENUM
    JSR CLSFIL
    BNE CLSFIL_EXIT
CREFIL_NEW:
    LDD CREEXT
    STD NAMEXT
    LDA CREEXT+2
    STA NAMEXT+2
    JSR OPNFIL
    BEQ CREFIL_CHECK
    CMPB #DERR_NE
    BNE CLSFIL_EXIT
CREFIL_CHECK:
    STA CURFCB
    JSR FCBADR
    TST FCBATR,X
    BMI CREFIL_ENTRY
    LDB #DERR_FE
CREFIL_RETURN:
    RTS
CREFIL_ENTRY:
    CLRA                            ; from the first entry on
    JSR FNDDIR
    BNE CREFIL_RETURN
    JSR FCBADR
    STA FCBDIR,X
    STA FCBLST,X
    LDB #FCBCT2
CREFIL_CLEAR:
    CLR B,X
    DECB
    CMPB #FCBPOS
    BCC CREFIL_CLEAR
    LDB #DIRLEN-1
CREFIL_CLEAR_ENTRY:
    CLR B,U
    DECB
    BPL CREFIL_CLEAR_ENTRY
    LEAU DIRNAM,U
    LDB #FCBDRV
CREFIL_ENTRY_NAME:
    LDA ,X+
    STA ,U+
    DECB
    BNE CREFIL_ENTRY_NAME
    CLRB
CREFIL_EXIT:
    RTS

;; Deletes a file: marks its directory entries deleted, and frees its sectors.
;;
;; In:   A = the file control block's number
;; Out:  B = 0 and zero set, or an error's code
;; Errors: gives ?PT ERROR's code for a protected file and ?FF ERROR's when there is none
DELFIL:
    JSR CHKFIL
.if SUPERDOS
    BNE CREFIL_RETURN
.else
    BNE CREFIL_EXIT
.endif
    PSHS X
    LDB FCBDIR,X
    JSR GETDRW
    BNE DELFIL_RETURN
    TFR X,U
    PULS X
    LEAY DIREXT,U
    LDB #$04
DELFIL_ENTRY:
    LDA ,U
    ANDA #ATRMOR
    BEQ DELFIL_EXTENTS
    LDA DIRCNT,U
DELFIL_EXTENTS:
    PSHS A,B
    LDB #ATRDEL|ATRCON
    STB ,U
    PSHS X
DELFIL_EXTENT:
    LDX ,Y++
    LDB ,Y+
    BEQ DELFIL_NEXT
    PSHS Y
    BSR FRESEC
    PULS Y
    LBNE DROP4
DELFIL_NEXT:
    DEC 3,S
    BNE DELFIL_EXTENT
    PULS X
    LDB ,S                          ; the next entry
    BEQ DELFIL_DONE
    LEAS 2,S
    PSHS X
    JSR GETDRW
    TFR X,U
    PULS X
.if SUPERDOS
    BNE CREFIL_RETURN
.else
    BNE CREFIL_EXIT
.endif
    LEAY DIRCNX,U
    LDB #$07
    BRA DELFIL_ENTRY
DELFIL_DONE:
    CLRB
DELFIL_RETURN:
    CLR DSKBSY
    LEAS 2,S
    TSTB
    RTS

;; Puts sectors back on a drive's map.
;;
;; In:   DCDRV = the drive, X = the first sector, B = how many
;; Out:  B = 0 and zero set, or an error's code
FRESEC:
    CLRA
    PSHS A                          ; the count past the end of the map's sector
    PSHS A,B,X                      ; 0,S = the count, 2,S = the sector
    JSR DRVINF
    BNE FRESEC_ERROR
    LDY ,X
    LDD 2,S
    SUBD #MAPSEC
    BCS FRESEC_COUNT
.if SUPERDOS
    LEAY 1,Y
.else
    LEAY -1,Y                       ; a mistake for 1,Y: the bits go to the sector before the map
.endif
    STD 2,S
    ADDD ,S
    SUBD #MAPSEC
    BCC FRESEC_IV
FRESEC_COUNT:
    LDD 2,S
    ADDD ,S
    SUBD #MAPSEC
    BCS FRESEC_MAP
    STB 4,S
    NEGB
    ADDB 1,S
    STB 1,S
FRESEC_MAP:
    JSR GETSEC
    BNE FRESEC_ERROR
    LDA #$FF
    STA BUFSTA,X
    LDD 2,S
    LSRA                            ; the byte in D, and the bit in the high bits at 0,S
    RORB
    ROR ,S
    LSRA
    RORB
    ROR ,S
    LSRA
    RORB
    ROR ,S
    LDX BUFADR,X
    ABX
    LDB #$01
    LDA ,S
    BEQ FRESEC_BITS
FRESEC_BIT:
    LSLB
    SUBA #$20
    BNE FRESEC_BIT
FRESEC_BITS:
    STB ,S
    LDB 1,S
FRESEC_SECTOR:
    LDA ,S
    ORA ,X
    STA ,X
    DECB
    BEQ FRESEC_NEXT
    LSL ,S
    BCC FRESEC_SECTOR
    LDA #$01
    STA ,S
    LEAX 1,X
FRESEC_BYTES:
    CMPB #$10
    BCS FRESEC_SECTOR
    LDA #$FF
    STA ,X+
    STA ,X+
    SUBB #$10
    BNE FRESEC_BYTES
FRESEC_NEXT:
    LDX #MAPSEC
    LEAS 4,S
    LDB ,S+
.if SUPERDOS
    BEQ FRESEC_RETURN
    JMP FRESEC
.else
    BNE FRESEC_AGAIN
    RTS
FRESEC_AGAIN:
    LBRA FRESEC
.endif
FRESEC_IV:
    LDB #DERR_IV
FRESEC_ERROR:
    LEAS 5,S
FRESEC_RETURN:
    RTS

;; Protects a file, or stops protecting it.
;;
;; In:   A = the file control block's number, B = 1 to protect it or 0
;; Out:  B = 0 and zero set, or an error's code
SETPRT:
    STA CURFCB
    JSR FCBADR
    LDA FCBATR,X
    BMI CHKFIL_FF
    TSTB
    BEQ SETPRT_OFF
    ORA #ATRPRT
    .byte $8C                       ; CMPX #: skips the ANDA below
SETPRT_OFF:
    ANDA #$FF^ATRPRT
    STA FCBATR,X
    LDB FCBDIR,X
    JSR GETDRW
    BNE FRESEC_RETURN
    STA DIRATR,X
    CLRB
SETPRT_RETURN:
    RTS

;; Checks that a file is on the disk and not protected.
;;
;; In:   A = the file control block's number
;; Out:  X = the file control block, B unchanged and zero set, or an error's code
CHKFIL:
    STA CURFCB
    JSR FCBADR
    LDA FCBATR,X
    BMI CHKFIL_FF
    BITA #ATRPRT
.if SUPERDOS
    BEQ RENFIL_RETURN
.else
    BEQ SETPRT_RETURN
.endif
    LDB #DERR_PT
    RTS
CHKFIL_FF:
    LDB #DERR_FF
CHKFIL_RETURN:
    RTS

;; Gives a file the name in <NAMBUF>, in its directory entry and its file control block.
;;
;; In:   A = the file control block's number
;; Out:  B = 0 and zero set, or an error's code
RENFIL:
.if SUPERDOS
    BSR CHKFIL
    BNE RENFIL_RETURN
.else
    JSR CHKFIL
    BNE CHKFIL_RETURN
.endif
    LDB #FCBDRV
    LDU #NAMBUF
RENFIL_NAME:
    LDA ,U+
    STA ,X+
    DECB
    BNE RENFIL_NAME
    LEAX -FCBDRV,X
    LDB FCBDIR,X
    JSR GETDRW
.if SUPERDOS
    BNE RENFIL_RETURN
.else
    BNE CHKFIL_RETURN
.endif
    LDU #NAMBUF
    LDB #FCBDRV
    LEAX DIRNAM,X
RENFIL_ENTRY:
    LDA ,U+
    STA ,X+
    DECB
    BNE RENFIL_ENTRY
    CLR DSKBSY
    CLRB
RENFIL_RETURN:
    RTS

;; Finds a directory entry that is not in use, and marks its buffer changed.
;;
;; DragonDOS's count is also the flag to leave the first entry, a mistake: when it is 128 or more at a sector's start,
;; it is negated, an entry is passed over and the number is wrong. SuperDOS has the flag in <CRENUM>.
;;
;; In:   A = the entry to start at, 0 or 1
;; Out:  A = its number, U = where it is, X = its buffer's descriptor, B = 0 and zero set, or an error's code
;; Errors: gives ?FD ERROR's code when the directory is full
FNDDIR:
.if SUPERDOS
    CLRB
    STD CRENUM                      ; the flag, and no entries counted in <SCNFLG>
    BSR DRVINF
.else
    NEGA
    STA SCNFLG
    JSR DRVINF
.endif
    BNE RENFIL_RETURN
    LDX ,X
    PSHS X
    LEAX 2,X                        ; past the map
FNDDIR_SECTOR:
    STX DIRSEC
    TFR X,Y
    JSR GETSEC
    BNE FNDDIR_RETURN
    LDU BUFADR,X
    LDB #DIRPER
.if SUPERDOS
    TST CRENUM
    BEQ FNDDIR_ENTRY
    CLR CRENUM
    BRA FNDDIR_PASS
.else
    TST SCNFLG
    BPL FNDDIR_ENTRY
    NEG SCNFLG                      ; 1: leave the first entry
    BRA FNDDIR_NEXT
.endif
FNDDIR_ENTRY:
    LDA ,U
    BMI FNDDIR_FOUND
.if SUPERDOS
FNDDIR_PASS:
.endif
    INC SCNFLG
FNDDIR_NEXT:
    LEAU DIRLEN,U
    DECB
    BNE FNDDIR_ENTRY
.if SUPERDOS
    JSR FREBUF
.else
    LDX DIRSEC
.endif
    LEAX 1,X
    TFR X,D
    SUBD ,S
    CMPB #SIDSEC
    BCS FNDDIR_SECTOR
    LEAS 2,S
    LDB #DERR_FD
    RTS
FNDDIR_FOUND:
    LDA #$FF
    STA BUFSTA,X
    LDA SCNFLG
    CLRB
FNDDIR_RETURN:
    LEAS 2,S
    RTS

;; Counts a drive's free sectors.
;;
;; In:   DCDRV = the drive
;; Out:  X = how many, B = 0 and zero set, or an error's code
FRECNT:
    BSR DRVINF
    BNE FRECNT_RETURN
    LDY ,X
    LDX ZERO
    BSR FRECNT_MAP
    BNE FRECNT_RETURN
    LEAY 1,Y
    BSR FRECNT_MAP
    BNE FRECNT_RETURN
    CLRB
FRECNT_RETURN:
    RTS

;; Counts the free sectors on one sector of a map.
;;
;; In:   Y = the map's sector, X = the count so far
FRECNT_MAP:
    PSHS X
    JSR GETSEC
    BNE FNDDIR_RETURN
    LDU BUFADR,X
    PULS X
    LDB #MAPSEC/8
FRECNT_BYTE:
    LDA ,U+
FRECNT_BIT:
    LSRA
    BCC FRECNT_NEXT
    LEAX 1,X
FRECNT_NEXT:
    TSTA
    BNE FRECNT_BIT
    DECB
    BNE FRECNT_BYTE
    RTS

;; Finds a drive's descriptor, and reads its disk's directory for the disk's size if that is not known yet.
;;
;; In:   DCDRV = the drive
;; Out:  X = the descriptor, B = 0 and zero set, or an error's code
;; Errors: gives ?IV ERROR's code when the disk is not DragonDOS's
DRVINF:
    LDX #DRVTAB
    LDU #DRVVAL
    LDB #DRVLEN
    LDA DCDRV
    LEAU A,U
    DECA
    MUL
    LEAX D,X
    TST ,U
    BNE DRVINF_DONE
    LDY #DIRSC1                     ; with one side's sectors, which finds the same track on two
    LDA #SIDSEC
    STA DRVSEC-DRVVAL,U
.if SUPERDOS
    TST DRVTRK-DRVVAL,U
    BNE DRVINF_READ
    JSR RESTOR                      ; the drive's first use: the head may be anywhere
    BCC DRVINF_READ
    RTS
DRVINF_READ:
.endif
    PSHS X
    JSR GETSEC
.if SUPERDOS
    BNE FNDDIR_RETURN
    CLR BUFSTA,X                    ; the buffer is free again
.else
    LBNE DROP2
.endif
    LDX BUFADR,X
    LDD MAPTRK+2,X
    COMA
    COMB
    CMPD MAPTRK,X                   ; are they each other's complement?
    PULS X
    BNE DRVINF_IV
    STB DRVSEC-DRVVAL,U
    STA DRVTRK-DRVVAL,U
    DEC ,U
    CMPB #SIDSEC
    BEQ DRVINF_SIDES
    CLRB
DRVINF_SIDES:
    PSHS B
    CLR DRVRSV,X
    LDD #DIRSC1
    TST ,S+
    BNE DRVINF_DIRECTORY
    LSLB                            ; two sides
    ROLA
DRVINF_DIRECTORY:
    STD ,X
DRVINF_DONE:
    CLRB
    RTS
DRVINF_IV:
    LDB #DERR_IV
DRVINF_RETURN:
    RTS

;; Reads a directory entry.
;;
;; DragonDOS's division is signed, a mistake: from entry 128 on it takes the first sector, and X is far past the buffer.
;;
;; In:   DCDRV = the drive, B = the entry's number
;; Out:  X = where it is, DIRBUF = its buffer's descriptor, B = 0 and zero set, or an error's code
GETDIR:
    LDA #$FF
GETDIR_SECTOR:
    INCA
    SUBB #DIRPER
.if SUPERDOS
    BCC GETDIR_SECTOR
.else
    BGE GETDIR_SECTOR
.endif
    ADDB #DIRPER
    PSHS A,B                        ; the sector, and the entry in it
    BSR DRVINF
    LBNE DROP2
    LDD ,X
    ADDD #2                         ; past the map
    ADDB ,S+
    ADCA #$00
    STD DIRSEC
    TFR D,Y
.if SUPERDOS
    BSR GETSEC
.else
    JSR GETSEC
.endif
    PULS A
.if SUPERDOS
    BNE GETDIR_RETURN
.else
    BNE DRVINF_RETURN
.endif
    TFR X,U
    LDB #DIRLEN
    MUL
    STX DIRBUF
    LDX BUFADR,X
    LEAX D,X
    CLRB
.if SUPERDOS
GETDIR_RETURN:
.endif
    RTS

;; Reads a directory entry to change it: its buffer is marked changed.
;;
;; In:   DCDRV = the drive, B = the entry's number
;; Out:  A and B as they were, X = where the entry is and zero set, or B = an error's code
GETDRW:
    PSHS A,B
    BSR GETDIR
    LBNE DROP2
    LDY DIRBUF
    LDA #$FE
    STA BUFSTA,Y
    CLRB
    PULS A,B,PC

;; Finds a sector's buffer.
;;
;; In:   DCDRV = the drive, Y = the sector
;; Out:  X = the buffer's descriptor with zero set, or B = $FF with zero clear and U = an empty buffer's, or 0
FNDBUF:
    LDX #BUFTAB
    LDU ZERO
    LDB #BUFCNT
FNDBUF_BUFFER:
    LDA BUFSTA,X
    BEQ FNDBUF_EMPTY
    CMPA #BUFRSV
    BEQ FNDBUF_NEXT
    CMPY ,X
    BNE FNDBUF_OTHER
    LDA DCDRV
    CMPA BUFDRV,X
    BNE FNDBUF_OTHER
    BSR USEBUF
    CLRB
    RTS
FNDBUF_OTHER:
    TST BUFSTA,X
    BNE FNDBUF_NEXT
FNDBUF_EMPTY:
    TFR X,U
FNDBUF_NEXT:
    LEAX BUFLEN,X
    DECB
    BNE FNDBUF_BUFFER
    LDB #$FF
FNDBUF_RETURN:
    RTS

;; Reads a sector into a buffer, unless one has it.
;;
;; In:   DCDRV = the drive, Y = the sector
;; Out:  X = the buffer's descriptor, B = 0 and zero set, or an error's code
GETSEC:
    PSHS U
.if SUPERDOS
    BSR FNDBUF
.else
    JSR FNDBUF
.endif
    LBEQ DROP2
    LEAX ,U
    PULS U
    BNE GETSEC_READ
    BSR NEWBUF
.if SUPERDOS
    BNE GETSEC_RETURN
.else
    BNE FNDBUF_RETURN
.endif
GETSEC_READ:
    CLR BUFSTA,X
    STY ,X
    LDA DCDRV
    STA BUFDRV,X
    PSHS X
    LDX BUFADR,X
    JSR REDLSN
    PULS X
.if SUPERDOS
    BNE GETSEC_RETURN
.else
    BNE FNDBUF_RETURN
.endif
    LDA #$01
    STA BUFSTA,X
    CLRB
.if SUPERDOS
GETSEC_RETURN:
.endif
    RTS

;; Takes the buffer used longest ago, writing it to its disk first if it has changed.
;;
;; When the write fails DragonDOS drops only four of the six bytes it saved, a mistake, so it returns to the address in
;; U. SuperDOS returns the error.
;;
;; Out:  X = its descriptor and zero set, or in SuperDOS B = an error's code
NEWBUF:
    PSHS A,B,Y,U
NEWBUF_FIND:
    LDX #BUFTAB
    LDB #BUFCNT
NEWBUF_AGE:
    LDA BUFAGE,X
    CMPA #$01
    BEQ NEWBUF_OLDEST
    LEAX BUFLEN,X
    DECB
    BNE NEWBUF_AGE
NEWBUF_OLDEST:
    BSR USEBUF
    LDA BUFSTA,X
    CMPA #BUFRSV
    BEQ NEWBUF_FIND
    INCA
    BNE NEWBUF_WRITE
    DEC BUFSTA,X                    ; $FF: it was made the newest, so leave it this once
    BRA NEWBUF_FIND
NEWBUF_WRITE:
    BSR PUTBUF
.if SUPERDOS
    BEQ NEWBUF_DONE
    STB 1,S                         ; the error, for the B saved
NEWBUF_DONE:
.else
    LBNE DROP4
.endif
    PULS A,B,Y,U,PC

;; Makes a buffer the last used.
;;
;; In:   X = its descriptor
USEBUF:
    LDB #BUFCNT
    LDA BUFAGE,X
    LDU #BUFTAB
USEBUF_BUFFER:
    CMPA BUFAGE,U
    BHI USEBUF_NEXT
    DEC BUFAGE,U
USEBUF_NEXT:
    LEAU BUFLEN,U
    DECB
    BNE USEBUF_BUFFER
    LDA #BUFCNT
    STA BUFAGE,X
    RTS

;; Writes a buffer to its disk, if it has changed.
;;
;; A sector on the directory's track sets its bit in <DIRCHG>, which has no room for those of the second side, 19 to 36,
;; a mistake: their bits go in the first file control block.
;;
;; In:   X = its descriptor
;; Out:  B = 0 and zero set, or an error's code
PUTBUF:
    TST BUFSTA,X
    BMI PUTBUF_CHANGED
    CLRB
    RTS
PUTBUF_CHANGED:
    LDA DCDRV
    PSHS A
    PSHS X
    LDA #$FF
    STA DSKBSY
    CLR BUFSTA,X
    LDA BUFDRV,X
    STA DCDRV
    LDY ,X
    LDX BUFADR,X
.if SUPERDOS
    BSR WRTLSN
.else
    JSR WRTLSN
.endif
    PULS X
    BNE PUTBUF_RETURN
    LDA DCTRK
    CMPA #DIRTRK
    BNE PUTBUF_WRITTEN
    LDU #PIXMASK2+8                 ; past the table's end, $01: less the drive's number is its bit
    LDA DCDRV
    NEGA
    LDA A,U
    LDU #DIRCHG
    LDB DSEC
    ORA B,U
    STA B,U
PUTBUF_WRITTEN:
    LDA #$01
    STA BUFSTA,X
    CLRB
PUTBUF_RETURN:
    PULS A
    STA DCDRV
    CLR DSKBSY
    TSTB
    RTS

;; Writes a sector by its number on the disk, without checking it.
;;
;; In:   DCDRV = the drive, Y = the sector, X = the data
;; Out:  X = the data, B = 0 and zero set, or an error's code
WRTLSN:
    BSR LSNTRK
    JSR WRTSCT
WRTLSN_RETURN:
    LDX DCBPT
    TSTB
    RTS

;; Checks that a sector can be read, by its number on the disk. It does not move the head, a mistake, so after a write
;; over several tracks it reads the sectors of the last. See: <WRTLSN>
CHKLSN:
    BSR LSNTRK
    JSR CHKSCT
    BRA WRTLSN_RETURN

;; Reads a sector by its number on the disk. See: <WRTLSN>
REDLSN:
    BSR LSNTRK
    JSR REDSCT
    BRA WRTLSN_RETURN

;; Works out the track and sector of a sector's number, for <DSKTRY>.
;;
;; In:   DCDRV = the drive, Y = the sector's number, X = the data
;; Out:  DCTRK, DSEC, DCBPT
LSNTRK:
    STX DCBPT
    LDX #DRVSEC
    LDB DCDRV
    LDB B,X
    CLRA
    PSHS A,B
    CLR ,-S                         ; the track, and one more
    TFR Y,D
LSNTRK_TRACK:
    INC ,S
    SUBD 1,S
    BPL LSNTRK_TRACK
    ADDB 2,S
    LDA ,S
    DECA
    INCB
    LEAS 3,S
    STD DCTRK
    RTS

;; Runs COPY name TO name, by way of the free memory.
;;
;; Its seven bytes on the stack are the two files' control blocks, the bytes to read at a time and the position after
;; them.
;;
;; Errors: ?OM ERROR with less than a page free, besides one for the stack
COPY:
    JSR CLSDRV
    BNE COPY_ERROR
    LEAS -7,S
    TFR S,D
    SUBD #$0100
    SUBD ARYEND
    LBMI OMERR
    CLRB                            ; whole pages
    TSTA
    LBEQ OMERR
    STD 2,S
    JSR OPNANY
    BNE COPY_ERROR
    STA ,S
    JSR FILLEN
    BNE COPY_ERROR
    JSR GETCCH
    CMPA #TK_TO
    LBNE SNERR
    JSR GETNCH
    JSR OPNANY
    BEQ COPY_FILE
    CMPB #DERR_NE
.if SUPERDOS
    BNE COPY_ERROR
.else
    BEQ COPY_FILE
COPY_ERROR:
    JMP DOSERR
.endif
COPY_FILE:
    STA 1,S
    JSR CREFIL
.if SUPERDOS
    BEQ COPY_PART
COPY_ERROR:
    JMP DOSERR
.else
    BNE COPY_ERROR
.endif
COPY_PART:
    LDA ,S
    STA CURFCB
    JSR FCBADR
    LDD FCBPOS,X
    CMPD FCBSIZ,X
    BCS COPY_MORE
    LDA FCBPOS+2,X
    CMPA FCBSIZ+2,X
    BEQ COPY_DONE                   ; all read
COPY_MORE:
    LDU FCBPOS,X
    LDA FCBPOS+2,X
    STA 6,S
    STU 4,S
    LDD 2,S
    ADDD 5,S
    STD 5,S
    BCC COPY_END
    INC 4,S
COPY_END:
    LDA 4,S
    SUBA FCBSIZ,X
    BCS COPY_READ
    LDD 5,S
    SUBD FCBSIZ+1,X
    BLS COPY_READ
    LDD FCBSIZ+1,X                  ; only up to the file's end
    SUBD FCBPOS+1,X
    STD 2,S
COPY_READ:
    LDA ,S
    LDU FCBPOS,X
    LDB FCBPOS+2,X
    LDY 2,S
    LDX ARYEND
    JSR REDFIL
    BNE COPY_ERROR
    LDA 1,S
    STA CURFCB
    JSR FCBADR
    LDY FCBSIZ,X                    ; after what is there
    LDB FCBSIZ+2,X
    LDU 2,S
    LDX ARYEND
    JSR WRTFIL
    BNE COPY_ERROR
    BRA COPY_PART
COPY_DONE:
    JSR CLSDRV
.if SUPERDOS
    BNE COPY_ERROR
.else
    LBNE COPY_ERROR
.endif
    LEAS 7,S
    RTS

;; Runs MERGE name: loads a BASIC program after the one in memory, then moves its lines into that one, each in place
;; of any with its number.
MERGE:
    JSR OPNBAS
.if SUPERDOS
    BNE COPY_ERROR
    BSR REDHDR
    BNE COPY_ERROR
.else
    BNE LODERR
    JSR REDHDR
    BNE LODERR
.endif
    CMPA #$01
    BNE LODFM
    LDU VARTAB
    LDY TXTTAB
    PSHS Y,U
    LEAU 1,U                        ; past the program's end
    STU TXTTAB
    JSR LODBAS
    PULS X,U
    STU VARTAB
    STX TXTTAB
    LEAU 1,U
MERGE_LINE:
    LDD ,U++
    BEQ MERGE_DONE
    LDD ,U++
    STD LINHDR
    STD BINVAL
    CLRB
    LDX #LINBUF
MERGE_CHAR:
    INCB
    LDA ,U+
    STA ,X+
    BNE MERGE_CHAR
    ADDB #$04                       ; the link and the line's number
    STB TMPLOC
    PSHS U
    BSR PUTLIN
    PULS U
    BRA MERGE_LINE
MERGE_DONE:
    CLR RUNFLG
.if SUPERDOS
    JMP LOAD_BASIC_END
.else
    LBRA LOAD_BASIC_END
.endif
LODFM:
.if SUPERDOS
    JMP FMERR
.else
    LDB #ERR_FM
LODERR:
    JMP DOSERR
.endif

;; Puts a line in the program, in place of the one with its number if there is one.
;;
;; In:   LINHDR = the line, BINVAL = its number, TMPLOC = its length
PUTLIN:
    JSR FINDLN
    BCS PUTLIN_INSERT
    LDD V47
    SUBD ,X
    ADDD VARTAB
    STD VARTAB
    LDU ,X
PUTLIN_DELETE:
    LDA ,U+
    STA ,X+
    CMPX VARTAB
    BNE PUTLIN_DELETE
PUTLIN_INSERT:
    LDD VARTAB
    STD V43
    ADDB TMPLOC
    ADCA #$00
    STD V41
    JSR MOVEUP
    LDU #LINHDR-2
PUTLIN_COPY:
    LDA ,U+
    STA ,X+
    CMPX V45
    BNE PUTLIN_COPY
    LDX V41
    STX VARTAB
    JMP LINKLN

;; Reads the header of the file just opened.
;;
;; Out:  A = its type, 1 BASIC or 2 machine language, X = the header, B = 0 and zero set, or an error's code
;; Errors: ?FM ERROR when it has no header
REDHDR:
    LDX #NAMBUF
    LDY #HDRLEN
    LDU ZERO
    CLRB
    LDA CURFCB
    JSR REDFIL
.if SUPERDOS
    BNE REDHDR_RETURN
.else
    BEQ REDHDR_CHECK
    RTS
.endif
REDHDR_CHECK:
    LDA #$55
    LDX #NAMBUF
    CMPA ,X
    BNE LODFM
    COMA
    CMPA HDREND,X
    BNE LODFM
    LDA HDRTYP,X
    CLRB
.if SUPERDOS
REDHDR_RETURN:
.endif
    RTS

;; RUN's hook: turns ERROR GOTO off, forgets the last error, and loads and runs a disk file when a name in quotes
;; follows.
RUNDSK:
    CLR ERRFLG
    CLR ERRCOD
    CLR ERRLIN
    CLR ERRLIN+1
    CMPA #'"'
    BEQ RUNDSK_FILE
    TSTA
    RTS
RUNDSK_FILE:
    LEAS 2,S
    LDB #$01
    .byte $21                       ; BRN: skips the CLRB below

;; Runs LOAD name[,address]: loads a BASIC program, or a machine language file at its own address or the one given.
LOAD:
    CLRB
;; Loads a file, and runs it if B is not zero.
LOADFL:
    STB RUNFLG
    JSR OPNBAS
    BNE LODERR
.if SUPERDOS
    BSR REDHDR
    BEQ LOADFL_TYPE
LODERR:
    JMP DOSERR
LOADFL_TYPE:
.else
    JSR REDHDR
    LBNE LODERR
.endif
    CMPA #$01
    BNE LODBIN
    BSR LODBAS
LOAD_BASIC_END:
    CLR DSKBSY
    LDX TXTTAB
    JSR SETPTR
    LDX MEMSIZ
    STX STRTAB
    LDX VARTAB
    STX ARYTAB
    STX ARYEND
LOAD_END:
    JSR RESTORE
    JSR RSTSTK
    TST RUNFLG
    BEQ LOAD_PROMPT
    JMP NEWSTT
LOAD_PROMPT:
    CLRA
    JMP OKPRMT

;; Reads a BASIC program in where the program starts, which <TXTTAB> says, and links its lines.
;;
;; In:   X = its header
;; Out:  VARTAB = its end, ARYEND = the end of what was read
;; Errors: ?OM ERROR when there is no room
LODBAS:
    LDD HDRSIZ,X
    TFR D,Y
    ADDD TXTTAB
    STD ARYEND
    LDB #$40                        ; and 128 bytes of stack
    JSR GETSTK
LODBAS_READ:
    LDA CURFCB
.if SUPERDOS
    LDB #HDRLEN
    LDX TXTTAB
    LDU ZERO
.else
    LDU ZERO
    LDB #HDRLEN
    LDX TXTTAB
.endif
    JSR REDFIL
.if SUPERDOS
    BNE LODERR
.else
    LBNE DOSERR
.endif
    JSR LINKLN
    LEAX 2,X
    STX VARTAB
LODBAS_RETURN:
    RTS
LODBIN:
    CMPA #$02
    LBNE LODFM
    LDU HDREXC,X
    STU EXECJP
    JSR GETCCH
    BEQ LODBIN_READ
    PSHS X
    BSR COMADR
    TFR X,U
    PULS X
    LDD HDREXC,X                    ; move the address to run as well
    SUBD HDRLOD,X
    STU HDRLOD,X
    ADDD HDRLOD,X
    STD EXECJP
LODBIN_READ:
    LDY HDRSIZ,X
    LDA CURFCB
    LDB #HDRLEN
    LDU ZERO
    LDX HDRLOD,X
    JSR REDFIL
.if SUPERDOS
    BNE SAVE_ERROR
.else
    LBNE DOSERR
.endif
    TST RUNFLG
.if SUPERDOS
    BEQ SAVNEW_RETURN
.else
    BEQ LODBAS_RETURN
.endif
    JMP [EXECJP]

;; Runs SAVE name, for the BASIC program, or SAVE name,start,end,run, for the machine language from start up to end,
;; which DragonDOS leaves out and SuperDOS saves too.
;;
;; Errors: ?PR ERROR when end is before start, ?FC ERROR when end is 32K or more past start
SAVE:
    JSR FRMEVL
    JSR CKSTR
    JSR GETCCH
    BEQ SAVE_BASIC
    LDY #EXTBIN
    BSR SAVNEW
    BSR COMADR
    STX NAMBUF+2
    BSR COMADR
    TFR X,D
    CMPX NAMBUF+2
    LBCS PRERR
    SUBD NAMBUF+2
    LBMI FCERR
.if SUPERDOS
    ADDD #1
.endif
    STD NAMBUF+4
    BSR COMADR
    STX NAMBUF+6
    LDB #$02
    BRA SAVE_FILE

;; Makes the file to save, with the name in <FPA0>'s string and the extension at Y.
SAVNEW:
    JSR OPNSTR
    BEQ SAVNEW_CREATE
    CMPB #DERR_NE
.if SUPERDOS
    BEQ SAVNEW_CREATE
SAVE_ERROR:
    JMP DOSERR
.else
    BNE SAVE_ERROR
.endif
SAVNEW_CREATE:
    JSR CREFIL
    BNE SAVE_ERROR
.if SUPERDOS
SAVNEW_RETURN:
.endif
    RTS

;; Reads a comma and an address.
;;
;; Out:  X = the address
COMADR:
    JSR SYNCOM
    JMP GETADR
SAVE_BASIC:
    LDY #EXTBAS
    BSR SAVNEW
    LDX TXTTAB
    STX NAMBUF+2
    LDD VARTAB
    SUBD TXTTAB
    STD NAMBUF+4
    LDX #FCERR                      ; there is nothing to run
    STX NAMBUF+6
    LDB #$01
SAVE_FILE:
    LDX #NAMBUF
    LDA #$55
    STA ,X
    COMA
    STA HDREND,X
    STB HDRTYP,X
    LDA CURFCB
    CLRB
    LDY ZERO
    LDU #HDRLEN
    JSR WRTFIL
.if SUPERDOS
    BNE SAVE_ERROR
.else
    BEQ SAVE_DATA
SAVE_ERROR:
    JMP DOSERR
.endif
SAVE_DATA:
    LDA CURFCB
    LDB #HDRLEN
    LDX NAMBUF+2
    LDU NAMBUF+4
    LDY ZERO
    JSR WRTFIL
    BNE SAVE_ERROR
    CLR DSKBSY
    RTS

;; Runs CHAIN name[,line]: loads a BASIC program and runs it, from a line if one is given, with the variables of the
;; one before.
;;
;; DragonDOS leaves <STRTAB> at the top of string space, so the program's first new strings go over the old ones' text
;; unless it uses FRE$ first, as the manual says to. SuperDOS does not clear the variables on the way, so <STRTAB> stays
;; below the old strings.
CHAIN:
.if SUPERDOS
    BSR KEPSTR
.endif
    JSR OPNBAS
.if SUPERDOS
    BNE SAVE_ERROR
.else
    LBNE OPNERR
.endif
    JSR REDHDR
.if SUPERDOS
    BNE SAVE_ERROR
.else
    LBNE DOSERR
.endif
    CMPA #$01
    LBNE LODFM
.if SUPERDOS
    JSR GETCCH
    BEQ CHAIN_START
    JSR SYNCOM
    JSR LINGET
    BSR CHAIN_LOAD
    LDD BINVAL
    JSR GOTO_START
    BRA CHAIN_RUN
CHAIN_START:
    BSR CHAIN_LOAD
    LDU TXTTAB
    LEAU -1,U
    STU CHARAD
CHAIN_RUN:
    JMP LOAD_END

;; Moves the variables to where the new program will end, and reads it in.
CHAIN_LOAD:
    LDD NAMBUF+HDRSIZ
    TFR D,Y
.else
    JSR KEPSTR
    LDD HDRSIZ,X
    STD NAMBUF+6
.endif
    ADDD TXTTAB
    SUBD VARTAB
    PSHS A,B                        ; how far the variables move
    ADDD ARYEND
    STD ARYEND
    LDB #$40                        ; and 128 bytes of stack
.if SUPERDOS
    STB RUNFLG                      ; not zero: <LOAD_END> runs it
.endif
    JSR GETSTK
    LDD ,S
    BPL CHAIN_UP
    LDX VARTAB
    LEAU D,X
CHAIN_DOWN:
    LDA ,X+
    STA ,U+
    CMPU ARYEND
    BLS CHAIN_DOWN
    BRA CHAIN_MOVED
CHAIN_UP:
    LDX ARYEND
    LEAX 1,X
    LEAU D,X
CHAIN_UP_BYTE:
    LDA ,-X
    STA ,-U
    CMPX VARTAB
    BCC CHAIN_UP_BYTE
CHAIN_MOVED:
    LDD ,S
    ADDD VARTAB
    STD VARTAB
    PULS A,B
    ADDD ARYTAB
    STD ARYTAB
.if SUPERDOS
    JMP LODBAS_READ

;; Copies each string that a variable has in the program to the string space, as CHAIN is about to load over it.
KEPSTR:
.else
    LDU ARYEND
    LDY ARYTAB
    JSR GETCCH
    BEQ CHAIN_START
    LDB #','
    JSR SYNCHR
    JSR LINGET
    JSR CLRHOOK                     ; clears the variables, whose ends U and Y still have
    STU ARYEND
    STY ARYTAB
    LDY NAMBUF+6
    JSR LODBAS_READ
    LDD BINVAL
    JSR GOTO_START
    BRA CHAIN_RUN
CHAIN_START:
    JSR CLRVAR
    STU ARYEND
    STY ARYTAB
    LDY NAMBUF+6
    JSR LODBAS_READ
CHAIN_RUN:
    LDB #$01
    STB RUNFLG
    JMP LOAD_END

;; Copies each string that a variable has in the program to the string space, as CHAIN is about to load over it.
;;
;; Keeps: X, CHARAD
KEPSTR:
    LDU CHARAD
    PSHS X,U
.endif
    LDX VARTAB
    LEAX 2,X
KEPSTR_VARIABLE:
    CMPX ARYTAB
    BCC KEPSTR_ARRAYS
    TST -1,X
    BPL KEPSTR_NEXT                 ; not a string
    BSR KEPONE
KEPSTR_NEXT:
    LEAX 7,X
    BRA KEPSTR_VARIABLE
KEPSTR_ARRAYS:
    LDU ARYTAB
KEPSTR_ARRAY:
    CMPU ARYEND
    BCC KEPSTR_DONE
    LDD 2,U
    LEAX D,U
    PSHS X
    TST 1,U
    BPL KEPSTR_NEXT_ARRAY
    LDB 4,U
    CLRA
    LSLB                            ; two bytes for each dimension
    LEAX D,U
    LEAX 5,X
KEPSTR_ELEMENT:
.if SUPERDOS
    BSR KEPONE
.else
    JSR KEPONE
.endif
    LEAX 5,X
    CMPX ,S
    BCS KEPSTR_ELEMENT
KEPSTR_NEXT_ARRAY:
    PULS U
    BRA KEPSTR_ARRAY
KEPSTR_DONE:
.if SUPERDOS
    JMP GARBAG
.else
    JSR GARBAG
    PULS X,U
    STU CHARAD
    RTS
.endif

;; Copies one string to the string space, unless it is empty. Its check for one that is there already compares the
;; descriptor's address instead of the text's, a mistake, so a variable's string is copied again.
;;
;; In:   X = its descriptor
KEPONE:
    PSHS X,U
    CMPX FRETOP
    BCC KEPONE_DONE
    LDB ,X
    BEQ KEPONE_DONE
    JSR GETSPA
    TFR X,U
    LDY ,S
    LDX 2,Y
    STU 2,Y
    JSR MOVEXU
KEPONE_DONE:
    PULS X,U,PC

;; Reads a file's name from the statement and finds the file, with DAT for a name without an extension. See: <OPNSTR>
OPNDAT:
    LDY #EXTDAT
    BRA OPNEXP

;; Reads a file's name from the statement and finds the file, with BAS for a name without an extension. See: <OPNSTR>
OPNBAS:
    LDY #EXTBAS
    BRA OPNEXP

;; Reads a file's name from the statement and finds the file; a name without an extension has none. See: <OPNSTR>
OPNANY:
    LDY #EXTNON
OPNEXP:
    PSHS Y
    JSR FRMEVL
    JSR CKSTR
    PULS Y
;; Finds the file that the string in <FPA0> names, and lets go of the string.
;;
;; In:   Y = the extension for a name without one
;; Out:  A = the file control block's number, X = the string's text, B = 0 and zero set, or an error's code
OPNSTR:
    LDX FPA0+2
    PSHS X
    LDB ,X
    LDX 2,X
    JSR OPNNAM
    PULS X
    PSHS A,B
    JSR FRETMP
    PULS A,B
    TSTB
    RTS
.if SUPERDOS = 0
OPNERR:
    JMP DOSERR
.endif

;; <CLSONE>'s hook: closes every disk file. BASIC closes a device's file through it, so CLOSE closes them all whatever
;; drive it names, and so do RUN and the cassette commands.
CLSDSK:
.if SUPERDOS
    LDA #FCBCNT-1
.else
    LDA #FCBCNT                     ; one more than the last there is
.endif
    STA CURFCB
CLSDSK_FILE:
    JSR CLSFIL_CURRENT
    BNE CLSERR
    DEC CURFCB
    BPL CLSDSK_FILE
CLSDSK_DONE:
    CLR DSKBSY
.if SUPERDOS
    .byte $8C                       ; CMPX #: skips the two bytes below, DragonDOS's RTS and the next
    RTS
    .byte $FD

;; Forgets what disks are in the drives, so that each one's next use works out its disk's size again. A sector still in
;; a buffer isn't read again.
FORGET:
    CLRA
    CLRB
    STD DRVVAL+1
    STD DRVVAL+3
    RTS

;; Forgets what disks are in the drives, and clears the screen, for DIR.
DIR_CLEAR:
    BSR FORGET
    JMP CLRSCN
CLSDSK_END:
.else
CLSDSK_RETURN:
    RTS

;; Closes one drive's files, for CLOSE, from <SETDEV>'s hook. No hook points here, and the address it looks for is
;; <SETDEV>'s own, not CLOSE's.
CLSNUM:
    BLE CLSDSK_RETURN
    LDX ,S
    CMPX #SETDEV_HOOKED
    BNE CLSDSK_RETURN
    LEAS 2,S
    STB DCDRV
    JSR CLSDRV
.endif
    BEQ CLSDSK_DONE
CLSERR:
    JMP DOSERR
.if SUPERDOS

;; Closes the file in use, at the end of KILL, PROTECT and RENAME.
CLSCUR:
    JSR CLSFIL_CURRENT
    BRA CLSDSK_END
.else

;; <LINEIN>'s hook: closes every disk file, then prints AUTO's next line number if there is one.
LINDSK:
    BSR CLSDSK
    JMP AUTLIN
.endif

;; Runs CREATE name[,length]: makes a data file, of zero bytes unless told, with whatever its sectors had.
CREATE:
.if SUPERDOS
    BSR OPNDAT
.else
    JSR OPNDAT
.endif
    BEQ CREATE_FILE
    CMPB #DERR_FE
    BEQ CREATE_FILE
    CMPB #DERR_NE
    BNE CLSERR
CREATE_FILE:
    LDA CURFCB
    JSR CREFIL
    BNE CLSERR
    JSR GETCCH
    BEQ CREATE_DONE
    JSR SYNCOM
    JSR FRMEVL
    JSR GETPOS
CREATE_LONG:
    TST FPA0+1                      ; <EXTFIL> takes no more than $FF00 at a time
    BEQ CREATE_REST
    LDD #$FF00
    BSR CREATE_EXTEND
    LDD FPA0+2
    SUBD #$FF00
    STD FPA0+2
    BCC CREATE_LONG
    DEC FPA0+1
    BNE CREATE_LONG
CREATE_REST:
    LDD FPA0+2
    BEQ CLSDSK_RETURN
    CMPD #$FF00
    BLS CREATE_EXTEND
    SUBD #$FF00
    BSR CREATE_EXTEND
    LDD #$FF00
CREATE_EXTEND:
    JSR EXTFIL
    BNE CLSERR
.if SUPERDOS
CLSDSK_RETURN:
.endif
CREATE_DONE:
    RTS

;; Runs KILL name: deletes a file.
KILL:
    JSR OPNANY
    BNE KILL_ERROR
    JSR DELFIL
.if SUPERDOS
KILL_CLOSE:                         ; PROTECT and RENAME end here too
    BEQ CLSCUR
.else
    BEQ CLSDSK_DONE
.endif
KILL_ERROR:
    JMP DOSERR

;; Runs PROTECT ON name or PROTECT OFF name. With neither it protects the file, but takes the name's first character
;; for the word.
PROTEC:
    TSTA
    BPL PROTEC_ON
    CMPA #TK_OFF
    BEQ PROTEC_OFF
    CMPA #TK_ON
    LBNE SNERR
PROTEC_ON:
    BSR PROTEC_NAME
    LDB #$01
PROTEC_SET:
    JSR SETPRT
.if SUPERDOS
    BRA KILL_CLOSE
.else
    BNE KILL_ERROR
    RTS
.endif
PROTEC_NAME:
    JSR GETNCH
    JSR OPNANY
    BNE RENAME_ERROR
    RTS
PROTEC_OFF:
    BSR PROTEC_NAME
    CLRB
    BRA PROTEC_SET

;; Runs RENAME name TO name.
RENAME:
    JSR OPNANY
    BNE RENAME_ERROR
    PSHS A
    LDB #TK_TO
    JSR SYNCHR
    JSR OPNANY
    BEQ RENAME_FE
    CMPB #DERR_NE
    BNE RENAME_ERROR
    PULS A
    JSR RENFIL
.if SUPERDOS
    BRA KILL_CLOSE
.else
    BNE RENAME_ERROR
    RTS
.endif
RENAME_FE:
    LDB #DERR_FE
RENAME_ERROR:
    JMP DOSERR

;; Runs FLREAD name[,FROM position][,FOR length];variable: reads a string that a comma or a colon does not end.
FLREAD:
    BSR REDSET
    LDA #$FF
    STA LINFLG
    JSR REDITM
    BSR REDEND
    JMP LINEINPUT_VARIABLE

;; Reads FREAD's and FLREAD's name and options, and the file's next bytes into <LINBUF>.
REDSET:
    JSR OPNDAT
    BNE REDEND_ERROR
.if SUPERDOS
    BSR FILOPT
.else
    JSR FILOPT
.endif
    JSR FCBADR
    TST SCNFLG
    BEQ REDSET_READ
    LDU RECPOS
    LDB RECPOS+2
    STU FCBPOS,X
    STB FCBPOS+2,X
REDSET_READ:
    JSR REDBLK
    LDX #LINBUF
    CLR ,X
.if SUPERDOS
    JMP GETNCH
.else
    JSR GETNCH
    RTS
.endif

;; Runs FREAD name[,FROM position][,FOR length];variables: reads values from a file, as INPUT does from the keyboard.
FREAD:
    BSR REDSET
    CLR LINFLG
    JSR INPRD
;; Ends FREAD and FLREAD: moves the file's read position back over what was read and not used, and to the end of FOR's
;; length.
REDEND:
    JSR FCBADR
    LDB REDCNT
    BEQ REDEND_LENGTH
    CLR SAVERR
    LDD FCBPOS+1,X
    SUBD SAVERR
    STD FCBPOS+1,X
    BCC REDEND_LENGTH
    DEC FCBPOS,X
REDEND_LENGTH:
    TST RECFLG
    BEQ REDEND_DONE
    LDB RECLFT
    BEQ REDEND_DONE
    CLRA
    ADDD FCBPOS+1,X
    STD FCBPOS+1,X
    BCC REDEND_DONE
    INC FCBPOS,X
REDEND_DONE:
    CLR DEVNUM
REDEND_RETURN:
    RTS
REDEND_ERROR:
    JMP DOSERR

;; Reads the options of FREAD, FLREAD and FWRITE: FROM a position, with the file's end otherwise, and FOR a length.
;;
;; Out:  RECPOS = the position, SCNFLG = nonzero when FROM gave it, RECLFT = the length and RECFLG nonzero with FOR,
;;       DEVNUM = 1, the hooks' sign that a disk file is in use
;; Errors: ?FF ERROR when there is no file, ?ID ERROR in direct mode
FILOPT:
    JSR NODIRECT
    LDA CURFCB
    JSR FILLEN
    BNE REDEND_ERROR
    STU RECPOS
    STA RECPOS+2
    CLR RECFLG
    CLR SCNFLG
    LDA #$01
    STA DEVNUM
FILOPT_NEXT:
    JSR GETCCH
    CMPA #';'
.if SUPERDOS
    BEQ GETPOS_RETURN
.else
    BEQ REDEND_RETURN
.endif
    JSR SYNCOM
    CMPA #TK_FROM
    BNE FILOPT_FOR
    JSR GETNCH
    JSR FRMEVL
    BSR GETPOS
    STU RECPOS
    STA RECPOS+2
    LDA #$FF
    STA SCNFLG
    BRA FILOPT_NEXT
FILOPT_FOR:
    CMPA #TK_FOR
    BNE FILOPT_SN
    JSR GETNCH
    JSR GETNZB
    STB RECLFT
    LDB #$FF
    STB RECFLG
    BRA FILOPT_NEXT
FILOPT_SN:
    JMP SNERR
FILOPT_FC:
    JMP FCERR
FILOPT_TM:
    JMP TMERR

;; Makes the number in FPA0 a position or a length, up to 24 bits, and leaves it in <FPA0>+1 too.
;;
;; Out:  U = the number's high 16 bits, A = its low 8
;; Errors: ?FC ERROR when it is negative, ?TM ERROR for a string
GETPOS:
    TST FP0SGN
    BMI FILOPT_FC
    TST VALTYP
    BNE FILOPT_TM
    LDA #$A0                        ; the exponent of a number with its binary point after 32 bits
    SUBA FP0EXP
    BEQ GETPOS_DONE
GETPOS_BIT:
    LSR FPA0
    ROR FPA0+1
    ROR FPA0+2
    ROR FPA0+3
    DECA
    BNE GETPOS_BIT
GETPOS_DONE:
    LDU FPA0+1
    LDA FPA0+3
.if SUPERDOS
GETPOS_RETURN:
.endif
    RTS
.if SUPERDOS = 0
WRTERR:
    JMP DOSERR
.endif

;; Runs FWRITE name[,FROM position][,FOR length];values: writes values to a file as PRINT shows them, with spaces up to
;; FOR's length. PRINT does the work, and <PUTDSK> takes its characters.
FWRITE:
    JSR OPNDAT
    BEQ FWRITE_FILE
    CMPB #DERR_NE
    BNE WRTERR
    JSR CREFIL
    BNE WRTERR
FWRITE_FILE:
    JSR FILOPT
    JSR NEWBUF
    BNE WRTERR
    STX WRTBUF
    LDA #BUFRSV
    STA BUFSTA,X
    CLR BUFPOS
    JSR GETNCH
    JSR PRINT
    TST RECFLG
    BEQ FWRITE_END
    LDB RECLFT
    BEQ FWRITE_END
    LDA #' '
FWRITE_SPACE:
    BSR PUTDSK_CHAR
    DECB
    BNE FWRITE_SPACE
FWRITE_END:
    TST BUFPOS
    BEQ FWRITE_DONE
    LDX WRTBUF
    LDX BUFADR,X
    CLRA
    LDB BUFPOS
    TFR D,U
    LDA CURFCB
    LDY RECPOS
    LDB RECPOS+2
    JSR WRTFIL
    BNE WRTERR
FWRITE_DONE:
    LDX WRTBUF
    CLR BUFSTA,X
DEVDSK_RETURN:
    RTS

;; <SETDEV>'s hook: lets devices 1 to 4, the drives, pass, for CLOSE.
DEVDSK:
    BLE DEVDSK_RETURN
    CMPB #$04
    BHI DEVDSK_DN
    PULS X,PC                       ; back to who called <SETDEV>

;; <OPEN>'s hook: BASIC's OPEN for the screen, the cassette or the printer. A drive gives ?DN ERROR, as files need no
;; opening.
OPNDSK:
    LEAS 2,S
    JSR FRMEVL
    JSR FIRSTC
    PSHS B
    JSR COMDEV
    TSTB
    LBLE OPEN_NAME
DEVDSK_DN:
.if SUPERDOS
    LDB #ERR_DN
WRTERR:
    JMP DOSERR
.else
    JMP DNERR
.endif

;; <PUTCHR>'s hook: adds a character to FWRITE's buffer, and writes the buffer when it is full.
;;
;; In:   A = the character
PUTDSK:
    TST DEVNUM
    BLE DEVDSK_RETURN
    LEAS 2,S
PUTDSK_CHAR:
    PSHS A,B,X,Y,U
    LDB RECFLG
    BEQ PUTDSK_STORE
    LDB RECLFT
    BEQ PUTDSK_DONE                 ; past FOR's length
PUTDSK_STORE:
    LDX WRTBUF
    LDX BUFADR,X
    LDB BUFPOS
    ABX
    STA ,X
    DEC RECLFT
    INC BUFPOS
    BNE PUTDSK_DONE
    LDA CURFCB
    LDX WRTBUF
    LDX BUFADR,X
    LDU #$0100
    LDY RECPOS
    LDB RECPOS+2
    JSR WRTFIL
    BEQ PUTDSK_NEXT
    JMP DOSERR
PUTDSK_NEXT:
    LDD RECPOS+1
    ADDD #$0100
    BCC PUTDSK_POSITION
    INC RECPOS
PUTDSK_POSITION:
    STD RECPOS+1
PUTDSK_DONE:
    PULS A,B,X,Y,U,PC

;; <INPRD>'s hook, when INPUT's line has no more values: reads FREAD's next item instead of asking for a line.
INPDSK:
    TST DEVNUM
.if SUPERDOS
    BLE REDITM_RETURN
.else
    BLE DEVDSK_RETURN
.endif
    LDX #INPRD_ITEM
    STX ,S
;; Ends FREAD's next item in <LINBUF> with a zero, reading more of the file when it goes past what was read. A comma, a
;; colon, or the end of a line, of FOR's length or of 255 characters ends it; for FLREAD a comma and a colon do not.
;;
;; At the end of FOR's length the zero replaces the last character, a mistake, so the item comes one short.
;;
;; Out:  X = the item, less one
REDITM:
    LDA RECFLG
    BEQ REDITM_START
    LDA RECLFT
    BEQ REDITM_END
REDITM_START:
    LDX #LINBUF+1
    LDB BUFPOS
    STB SAVERR
    ABX
    LDB REDCNT
    STB RUNFLG
    CLRB
    STB -1,X                        ; no comma before it
    STB ENDFLG                      ; the end of the file is not in <LINBUF> yet
REDITM_CHAR:
    DEC RECLFT
    DEC REDCNT
    INC BUFPOS
    LDA ,X+
    BEQ REDITM_END
    CMPA #Ascii::CR
    BEQ REDITM_END
    TST LINFLG
    BNE REDITM_KEEP
    CMPA #','
    BEQ REDITM_END
    CMPA #':'
    BEQ REDITM_END
REDITM_KEEP:
    LDA RECFLG
    BEQ REDITM_COUNT
    LDA RECLFT
    BEQ REDITM_END
REDITM_COUNT:
    INCB
    CMPB #$FF
    BEQ REDITM_FULL
    LDA REDCNT
    BNE REDITM_CHAR
    LDB ENDFLG
    BNE REDITM_FULL
    BSR REDMOR
    CLRB
    BRA REDITM_CHAR
REDITM_FULL:
    LEAX 1,X
REDITM_END:
    LDB SAVERR
    CLR -1,X
    LDX #LINBUF
    ABX
.if SUPERDOS
REDITM_RETURN:
.endif
    RTS

;; Reads the file again from the start of FREAD's item, as the item goes past what was read.
REDMOR:
    JSR FCBADR
    CLRA
    LDB RUNFLG
.if SUPERDOS = 0
    NOP
.endif
    PSHS A,B
    LDD FCBPOS+1,X
    SUBD ,S++
    STD FCBPOS+1,X
    BCC REDBLK
    DEC FCBPOS,X
;; Reads up to 255 bytes of FREAD's file into <LINBUF>.
REDBLK:
    PSHS Y,U
    LDU #255
    BSR REDLEN
    LDU #LINBUF+1
    CLR D,U
    LDA CURFCB
    LDB FCBPOS+2,X
    LDX FCBPOS,X
    EXG X,U
    JSR REDFIL
    BNE REDBLK_ERROR
    LDX #LINBUF+1
    CLR -1,X
    PULS Y,U,PC
.if SUPERDOS = 0
REDBLK_PE:
    LDB #DERR_PE
REDBLK_ERROR:
    JMP DOSERR
.endif

;; Works out how many bytes FREAD can read: as many as it asks for, or up to the file's end.
;;
;; In:   X = the file control block, U = the bytes asked for
;; Out:  D and Y = the bytes to read, REDCNT = the same
;; Errors: ?PE ERROR at the file's end
REDLEN:
    PSHS U
    LDD FCBPOS+1,X
    ADDD ,S
    PSHS A,B
    LDA FCBPOS,X
    ADCA #$00
    SUBA FCBSIZ,X
    PULS A,B
    BCS REDLEN_DONE
    BHI REDBLK_PE
    SUBD FCBSIZ+1,X
    BLS REDLEN_DONE
    LDD FCBSIZ+1,X
    SUBD FCBPOS+1,X
    BEQ REDBLK_PE
    STD ,S
    COM ENDFLG                      ; the end of the file is in <LINBUF>
REDLEN_DONE:
    LDD ,S
    STB REDCNT
    STB RUNFLG
    CLR SAVERR
    CLR BUFPOS
    PULS Y,PC
.if SUPERDOS
REDBLK_PE:
    LDB #DERR_PE
REDBLK_ERROR:
    JMP DOSERR
.endif

;; Runs DIR [drive]: lists the drive's files with their lengths, a P in reverse after a protected one, and the bytes
;; free.
DIR:
    BEQ DIR_DEFAULT
    JSR GETDRV
    BRA DIR_DRIVE
DIR_DEFAULT:
    LDB DEFDRV
DIR_DRIVE:
    STB DCDRV
    CLR ,-S                         ; the entry's number
.if SUPERDOS
    JSR DIR_CLEAR
.endif
    CLRB
DIR_ENTRY:
    JSR ISCNTC
    JSR GETDIR
.if SUPERDOS
    BNE REDBLK_ERROR
.else
    LBNE DOSERR
.endif
    LDA ,X
    BITA #ATREND
    BNE DIR_END
    BITA #ATRDEL|ATRCON
    BNE DIR_NEXT
    LEAX DIRNAM,X
    LDB #$08
    BSR PRTNAM
.if SUPERDOS
    LDB #$04                        ; the dot, and three characters after it
    LDA #'.'
    BSR PRTNAM_CHAR
.else
    LDA #'.'
    JSR PUTCHR
    LDB #$03
    BSR PRTNAM
.endif
    LDA -12,X
    BITA #ATRPRT
    BEQ DIR_NOT_PROTECTED
    LDA #'p'                        ; lower case shows in reverse
    .byte $8C                       ; CMPX #: skips the LDA below
DIR_NOT_PROTECTED:
    LDA #' '
    JSR PUTCHR
    JSR OUTSPC
    LDU #$FFFF                      ; past every extent
    LDX #FCBTAB
    LDB ,S
    STB FCBDIR,X                    ; the first file control block's
    JSR FNDEXT
.if SUPERDOS
    BNE REDBLK_ERROR
.else
    LBNE DOSERR
.endif
    JSR FILLEN_COUNT
    BSR PRTLEN
.if SUPERDOS
    LDD CURPOS
    CMPD #VIDRAM+13*32
    BLS DIR_CR
    PSHS A,B,X,Y,U                  ; the screen is full
    LDX #MSGMORE-1
    JSR STROUT1
    JSR ISCNTC_PAUSE                ; wait for a key
    JSR CLRSCN
    PULS A,B,X,Y,U
    .byte $86                       ; LDA #: skips the JSR below, with the SUBA that its address makes
DIR_CR:
.endif
    JSR PRNTCR
DIR_NEXT:
    INC ,S
    LDB ,S
.if SUPERDOS
    CMPB #16*DIRPER
.else
    CMPB #16*DIRPER+20              ; 180, past the directory's 160 entries
.endif
    BCS DIR_ENTRY
DIR_END:
    PULS A
    JSR FRECNT
    CLRA                            ; sectors of 256 bytes
    TFR X,U
    BSR PRTLEN
    LDX #MSGFRE-1
    JMP STROUT1

;; Prints B characters of a name from X, with spaces for zeros.
PRTNAM:
    LDA ,X+
    BNE PRTNAM_CHAR
    LDA #$20
PRTNAM_CHAR:
    JSR PUTCHR
    DECB
    BNE PRTNAM
    RTS

;; Prints the number in U and A, without the space <FOUT> puts before it.
PRTLEN:
.if SUPERDOS
    JSR SETPOS
    JMP LINPRT_FOUT

;; <LINEIN>'s hook: when BASIC reads a line for the direct-mode loop, closes every disk file, then prints AUTO's next
;; line number if there is one. DragonDOS does so for a program's INPUT too.
LINDSK:
    PSHS A,B,X,U
    LDX #MAINLP_LINE
    CMPX 8,S                        ; who called <LINEIN>?
    BNE LINDSK_RETURN
    JSR CLSDSK
    BRA AUTLIN_SAVED
LINDSK_RETURN:
    PULS A,B,X,U,PC
.else
    STU FPA0+1
    STA FPA0+3
    CLR FP0SGN
    CLR FPA0
    CLR FPSBYT
    LDA #$A0                        ; the binary point after 32 bits
    STA FP0EXP
    JSR NORMAL
    JSR FOUT
    JMP STROUT1
.endif

;; What DIR prints after the count of free bytes.
MSGFRE:
.if SUPERDOS
    .byte " BYTES FREE", Ascii::CR, 0
    .res 3, 0                       ; not used
.else
    .byte " FREE BYTES", Ascii::CR, Ascii::CR, 0
.endif

;; Runs AUTO [line[,increment]]: numbers the lines typed, from 100 in tens unless told, or from 10 in SuperDOS, until
;; one is empty.
;;
;; Errors: ?FC ERROR in a program
AUTO:
.if SUPERDOS
    LDX CURLIN
    LEAX 1,X
    LBNE FCERR
    LDX #10
    TFR X,D
    PSHS A,B,X
.else
    LDD CURLIN
    CMPD #$FFFF
    BEQ AUTO_DIRECT
    JMP FCERR
AUTO_DIRECT:
    LDD #100
    PSHS A,B
    LDB #10
    PSHS A,B
.endif
    JSR GETCCH
    BEQ AUTO_START
    JSR GETADR
    LDD FPA0+2
    STD 2,S
    JSR GETCCH
    BEQ AUTO_START
    JSR SYNCOM
    JSR GETADR
    LDD FPA0+2
    BEQ AUTO_SN
    STD ,S
    JSR GETCCH
    BEQ AUTO_START
AUTO_SN:
    JMP SNERR
AUTO_START:
    ORCC #$50                       ; <NEWSTT> lets interrupts in again
    LDD ,S++
    STD AUTINC
    LDD ,S++
    SUBD AUTINC
    STD AUTNUM
    LDA #$FF
    STA AUTFLG
    RTS

;; Prints AUTO's next line number, if it is on, and puts it at the start of the line being typed; then goes on in
;; <LINEIN>, unless ENTER or BREAK is typed first, which ends AUTO.
AUTLIN:
    PSHS A,B,X,U
.if SUPERDOS
AUTLIN_SAVED:
.endif
    TST AUTFLG
    BNE AUTLIN_NEXT
AUTLIN_OFF:
    PULS A,B,X,U,PC
AUTLIN_NEXT:
    LDD AUTNUM
    ADDD AUTINC
    CMPD #$F9FF
    BHI AUTLIN_OFF
    STD ,S
    JSR LINPRT
    LDA #' '
    JSR PUTCHR
    LDU #STRBUF+3
    LDD ,S
    STD AUTNUM
    LDX #LINBUF+1
.if SUPERDOS
    CLRB
.else
    LDB #$00
.endif
AUTLIN_DIGIT:
    LDA ,U+
    BEQ AUTLIN_SPACE
    STA ,X+
    INCB
    BRA AUTLIN_DIGIT
AUTLIN_SPACE:
    LDA #' '
    STA ,X+
    INCB
AUTLIN_KEY:
    JSR INCHR
    CMPA #Ascii::CR
    BEQ AUTLIN_END
    CMPA #$03
    BNE AUTLIN_CHAR
AUTLIN_END:
    CLR AUTFLG
    LDA #Ascii::CR
    JSR PUTCHR
    LEAS 8,S                        ; and <LINEIN>'s call of its hook
    CLR CLSTSN
    LDX #LINBUF+1
    LDA #Ascii::CR                  ; an empty line
    LDB #$01
    JMP LINEIN_READ
AUTLIN_CHAR:
    CMPA #' '
    BCS AUTLIN_KEY
    CMPA #$7B
    BCC AUTLIN_KEY
    LEAS 8,S
    CLR CLSTSN
    JMP LINEIN_READ

;; Sounds one beep: eight zeros, as the cassette would have them.
BLEEP:
    CLRA
    LDX #$0008
BLEEP_BYTE:
    JSR SNDBYTE
    LEAX -1,X
    BNE BLEEP_BYTE
BLEEP_RETURN:
    RTS

;; Runs BEEP [count]: beeps, once unless told.
BEEP:
    BEQ BEEP_ONCE
    JSR GETNZB
    .byte $8C                       ; CMPX #: skips the LDB below
BEEP_ONCE:
    LDB #$01
BEEP_COUNT:
    PSHS B
    CLRB                            ; the DAC
    JSR AUDIO_SELECT
BEEP_NEXT:
.if SUPERDOS
    BSR BLEEP
.else
    JSR BLEEP
.endif
    JSR ISCNTC
    DEC ,S
    BEQ BEEP_DONE
    LDY #$6000
BEEP_WAIT:
    LEAY -1,Y
    BEQ BEEP_NEXT
    BRA BEEP_WAIT
BEEP_DONE:
    PULS B,PC

;; Runs WAIT n: waits for n milliseconds, or until BREAK.
WAIT:
.if SUPERDOS
    BEQ WAIT_RETURN
.else
    BEQ BLEEP_RETURN
.endif
    JSR GETADR
    LDX FPA0+2
WAIT_ONE:
    JSR ISCNTC
    LDB #$A0                        ; 800 cycles, and what <ISCNTC> takes
WAIT_LOOP:
    DECB
    BNE WAIT_LOOP
    LEAX -1,X
    BNE WAIT_ONE
.if SUPERDOS
WAIT_RETURN:
.endif
    RTS

;; Runs SWAP variable,variable: exchanges two variables' values.
;;
;; Errors: ?TM ERROR for a string and a number
SWAP:
    JSR PTRGET
    LDX VARPTR
    LDA VALTYP
    PSHS A,X
    JSR SYNCOM
    JSR PTRGET
    PULS A,Y
    CMPA VALTYP
    LBNE TMERR
    LDU VARPTR
    LDX #$0005
SWAP_BYTE:
    LDA ,U
    LDB ,Y
    STB ,U+
    STA ,Y+
    LEAX -1,X
    BNE SWAP_BYTE
    RTS
BOOT_BT:
    LDB #DERR_BT
BOOT_ERROR:
.if SUPERDOS
    TST RSTFLG                      ; to no effect
    NOP
    LBRA DOSERR

;; Makes RESET come to <DOSWRM>, once the sign-on shows: until then BASIC starts from cold.
RSTSET:
    LDA #$55
    STA RSTFLG
    RTS
.else
    JMP DOSERR
.endif

;; Runs BOOT [drive]: loads sectors 3 to 18 of track 0 at <BOOTAD> and starts the system they have.
;;
;; Errors: ?BT ERROR when they do not start with "OS"
BOOT:
    BEQ BOOT_DEFAULT
    JSR GETDRV
    BRA BOOT_DRIVE
BOOT_DEFAULT:
    LDB DEFDRV
BOOT_DRIVE:
    LDA #$03
    STA DSEC
    STB DCDRV
.if SUPERDOS
    JSR RESTOR
.else
    LBSR RESTOR
.endif
    BCS BOOT_ERROR
.if SUPERDOS
    JSR CHKSCT
.else
    LBSR CHKSCT
.endif
    BCS BOOT_ERROR
    LDD #'O'<<8|'S'
    CMPD FP0EXP                     ; <CHKSCT_OP> leaves the sector's first bytes here
    BNE BOOT_BT
    LDD #BOOTAD
    STD DCBPT
BOOT_SECTOR:
    JSR REDSCT
    BCS BOOT_ERROR
    INC DCBPT
    INC DSEC
    LDA DSEC
    CMPA #SIDSEC
    BLS BOOT_SECTOR
    JMP BOOTAD+2

;; Runs DRIVE n: sets the drive that a command without one uses.
;;
;; DragonDOS skips the character after the number, so in a program it takes a colon more: `DRIVE 2:` at the end of a
;; line, or `DRIVE 2::` before another statement.
DRIVE:
    BEQ DRIVE_SN
    JSR GETDRV
    STB DEFDRV
.if SUPERDOS
    RTS
.else
    JMP GETNCH
.endif
DRIVE_SN:
    JMP SNERR

;; Runs ERROR GOTO line: sends errors to a line, or stops doing so for line 0.
ERRGTO:
    CMPA #TK_GO
    BNE DRIVE_SN
    JSR GETNCH
    CMPA #TK_TO
    BNE DRIVE_SN
    JSR GETNCH
    JSR LINGET
    LDX BINVAL
    CMPX #$F9FF
    LBHI FCERR
    STX ERRDST
    BEQ ERRGTO_OFF
    LDA #$FF
    STA ERRFLG
    RTS
ERRGTO_OFF:
    CLR ERRFLG
    RTS

;; Reads a comma and a string variable.
;;
;; Out:  X = its descriptor
GETSTV:
    JSR SYNCOM
    JSR PTRGET
    JMP CKSTR

;; Runs SREAD drive,track,sector,variable,variable: reads a sector's two halves into string variables.
SREAD:
.if SUPERDOS
    JSR GETSCT
.else
    LBSR GETSCT
.endif
    BSR GETSTV
    PSHS X
    BSR GETSTV
    PSHS X
    LDB #$FF                        ; the interrupt handler must leave the buffer alone
    STB DSKBSY
    JSR NEWBUF
    BNE SREAD_ERROR
    CLR BUFSTA,X
    LDX BUFADR,X
    STX DCBPT
    JSR REDSCT
    STB SAVERR
    LDU DCBPT
    LEAU 128,U
    PULS X
    BSR SETSTR
    LDU DCBPT
    PULS X
    BSR SETSTR
    CLR DSKBSY
    LDB SAVERR
    BNE SREAD_ERROR
    RTS
SREAD_ERROR:
    JMP DOSERR

;; Copies 128 bytes to a string variable.
;;
;; In:   U = the bytes, X = the variable's descriptor
SETSTR:
    PSHS X,U
    LDB #$80
    JSR STRSPA
    LEAU ,X
    PULS X
    STB ,X
    STU 2,X
    PULS X
    JMP MOVEXU

;; Runs SWRITE drive,track,sector,string,string: writes a sector from two strings, with zeros after each up to 128
;; bytes.
;;
;; A string of more than 128 goes into the next half, or past the sector's end.
SWRITE:
    BSR GETSCT
    BSR COMEXP
    JSR CKSTR
    LDX FPA0+2
    PSHS X
    BSR COMEXP
    JSR FRESTR
    PSHS B,X
    LDB #$FF
    STB DSKBSY
    JSR NEWBUF
    BNE SREAD_ERROR
    CLR BUFSTA,X
    LDX BUFADR,X
    STX DCBPT
    CLRB
SWRITE_CLEAR:
    CLR ,X+
    DECB
    BNE SWRITE_CLEAR
    PULS B,X
    LDU DCBPT
    LEAU 128,U
    TSTB
    BEQ SWRITE_FIRST
    JSR MOVEXU
SWRITE_FIRST:
    PULS X
    JSR FRETMP
    LDU DCBPT
    TSTB
    BEQ SWRITE_WRITE
    JSR MOVEXU
SWRITE_WRITE:
    JSR WRTCHK
.if SUPERDOS
    BCS SREAD_ERROR
.else
    LBCS DOSERR
.endif
    CLR DSKBSY
    RTS

;; Reads a comma and an expression.
COMEXP:
    JSR SYNCOM
    JMP FRMEVL

;; Reads SREAD's and SWRITE's drive, track and sector.
;;
;; Errors: ?FC ERROR for a track past 79
GETSCT:
    BNE GETSCT_DRIVE
    JMP SNERR
GETSCT_DRIVE:
    JSR GETDRV
    STB DCDRV
    JSR COMBYT
    CMPB #79
    BHI GETSCT_FC
    STB DCTRK
    JSR COMBYT
    STB DSEC
GETSCT_RETURN:
    RTS
GETSCT_FC:
    JMP FCERR

;; Runs VERIFY ON or VERIFY OFF. VERIFY alone is ON, but skips a character.
VERIFY:
    BEQ VERIFY_SET
    CMPA #TK_OFF
    BNE VERIFY_ON
    CLRB
    BRA VERIFY_STORE
VERIFY_ON:
    CMPA #TK_ON
    BEQ VERIFY_SET
    JMP SNERR
VERIFY_SET:
    LDB #$FF
VERIFY_STORE:
    STB VERFLG
    JMP GETNCH

;; EOF's hook: for a string, a file's name, gives 1 when its read position is at its end, else 0. The manual has them
;; the other way round.
EOFDSK:
    TST VALTYP
    BEQ GETSCT_RETURN
    CLR VALTYP
    LEAS 2,S
    LDY #EXTDAT
    JSR OPNSTR
    BNE FUNERR
    JSR FILLEN
    BNE FUNERR
    JSR FCBADR
    CMPU FCBPOS,X
    BHI EOFDSK_MORE
    CMPA FCBPOS+2,X
    BLS EOFDSK_END
EOFDSK_MORE:
    CLRA
    .byte $8C                       ; CMPX #: skips the LDA below
EOFDSK_END:
    LDA #$01
    LDU ZERO
    BRA GIVPOS
FUNERR:
    JMP DOSERR

;; Runs the LOC function: a file's read position.
LOC:
    JSR OPNDAT
    BNE FUNERR
    JSR FCBADR
    LDU FCBPOS,X
    LDA FCBPOS+2,X
    BRA GIVPOS

;; Runs the LOF function: a file's length.
LOF:
    JSR OPNDAT
    BNE FUNERR
    JSR FILLEN
    BNE FUNERR
;; Returns a number of up to 24 bits as a function's result.
;;
;; In:   U = the number's high 16 bits, A = its low 8
GIVPOS:
    CLR VALTYP
.if SUPERDOS
SETPOS:
    CLRB
    STU FPA0+1
    STD FPA0+3                      ; and <FP0SGN>: positive
.else
    STA FPA0+3
    STU FPA0+1
    CLR FPA0
.endif
    CLR FPSBYT
    LDA #$A0                        ; the binary point after 32 bits
.if SUPERDOS
    STD FP0EXP                      ; and <FPA0>
.else
    STA FP0EXP
.endif
    JMP NORMAL

;; Runs the FREE function: the free bytes on a drive.
FREE:
    JSR GETCCH
    BEQ FREE_DEFAULT
    JSR GETDRV
    BRA FREE_DRIVE
FREE_DEFAULT:
    LDB DEFDRV
FREE_DRIVE:
    STB DCDRV
    JSR FRECNT
    BNE FUNERR
    TFR X,U
    CLRA
    BRA GIVPOS

;; Runs the ERL function: the line of the last error. One past 32767 comes out negative.
ERL:
    LDD ERRLIN
;; Returns D as a function's result. See: <GIVABF>
GIVWRD:
    JMP GIVABF

;; Runs the ERR function: the code of the last error.
ERR:
    CLRA
    LDB ERRCOD
    BRA GIVWRD

;; Runs the HIMEM function: the end of BASIC's memory, which CLEAR sets.
HIMEM:
    LDD MEMSIZ
    BRA GIVWRD

;; Runs the FRE$ function: the free bytes of string space, once it is collected.
FRESTR_DOS:
    JSR GARBAG
    LDD STRTAB
    SUBD FRETOP
    BRA GIVWRD

;; <DSKCON>'s operations, by <DCOPC>.
DSKOPS:
    .dbyt RESTOR_OP, SEEK_OP, REDSCT_OP, WRTCHK_OP, WRTSCT_OP, WRTTRK_OP, RDADDR_OP, CHKSCT_OP

;; The order of the sectors on a formatted track: every other one, so that there is time between them.
SECORD:
    .byte 1, 10, 2, 11, 3, 12, 4, 13, 5, 14, 6, 15, 7, 16, 8, 17, 9, 18
    .byte 0                         ; the end

;; A track to format, in the groups of <WRTTRK_OP>: a count, a byte to write that many times, and a byte to write once.
;; To the controller $F6 is a C2 mark's byte, $F5 an A1 mark's, and $F7 the two check bytes.
TRKIMG:
    .byte 53, $4E, $4E              ; the gap after the index hole
    .byte 8, 0, 0
    .byte 3, $F6, $FC               ; the index mark
    .byte 31, $4E, $4E
;; A sector's address, up to its track, side, sector and size, which <MAKTRK> puts in.
TRKIMG_SECTOR:
    .byte 7, 0, 0
    .byte 3, $F5, $FE               ; the address mark
;; The rest of a sector: the address's check bytes, the data and the gap after it.
TRKIMG_DATA:
    .byte 1, $F7, $4E
    .byte 20, $4E, $4E
    .byte 11, 0, 0
    .byte 3, $F5, $FB               ; the data mark
    .byte 0, $E5, $F7               ; 256 bytes of $E5, and the check bytes
    .byte 23, $4E, $4E
;; The gap at the track's end, which the index hole cuts short.
TRKIMG_END:
    .byte 0, $4E, $4E

;; What the cold start copies to RAM: a count, an address and the bytes for each block, then a zero.
RAMIMG:
    .byte 9
    .dbyt NMIVEC
    JMP DOSNMI
    JMP DOSIRQ
    JMP DOSFRQ
    .byte 4
    .dbyt STPRAT+1
    .byte 2, 2, 2, 2                ; the drives' step rates: 20 ms
    .byte 30
    .dbyt COMVEC+10
    .byte DOS_CMDS                  ; DragonDOS's command table, after BASIC's
    .dbyt DCMWRD, DOSCMD
    .byte DOS_FUNS
    .dbyt DFNWRD, DOSFUN
    .byte 0                         ; the next: no commands
    .dbyt 0, SNERR
    .byte 0
    .dbyt 0, SNERR
    .byte 0                         ; and one that ends the tables
    .dbyt 0, 0
    .byte 0
    .dbyt 0, 0
    .byte 0

;; DragonDOS's commands' routines, in the order of <DCMWRD>.
DCMDSP:
    .dbyt AUTO
    .dbyt BACKUP
    .dbyt BEEP
    .dbyt BOOT
    .dbyt CHAIN
    .dbyt COPY
    .dbyt CREATE
    .dbyt DIR
    .dbyt DRIVE
    .dbyt DSKINI
    .dbyt FREAD
    .dbyt FWRITE
    .dbyt ERRGTO
    .dbyt KILL
    .dbyt LOAD
    .dbyt MERGE
    .dbyt PROTEC
    .dbyt WAIT
    .dbyt RENAME
    .dbyt SAVE
    .dbyt SREAD
    .dbyt SWRITE
    .dbyt VERIFY
    .dbyt SNERR                     ; FROM, which starts no statement
    .dbyt FLREAD
    .dbyt SWAP

;; DragonDOS's functions' routines, in the order of <DFNWRD>.
DFNDSP:
    .dbyt LOF, FREE, ERL, ERR, HIMEM, LOC, FRESTR_DOS

;; Where the cold start points the RAM hooks <RVEC0> to <RVEC18>: <DOSRTS> for the ones DragonDOS does not use.
HOOKS:
    .dbyt OPNDSK                    ; <RVEC0>, <OPEN>
    .dbyt DEVDSK                    ; <RVEC1>, <SETDEV>
    .dbyt DOSRTS
    .dbyt PUTDSK                    ; <RVEC3>, <PUTCHR>
    .dbyt DOSRTS
    .dbyt DOSRTS
    .dbyt DOSRTS
    .dbyt DOSRTS
    .dbyt CLSDSK                    ; <RVEC8>, <CLSONE>
    .dbyt DOSRTS
    .dbyt INPDSK                    ; <RVEC10>, <INPRD>
    .dbyt DOSRTS
    .dbyt LINDSK                    ; <RVEC12>, <LINEIN>
    .dbyt DOSRTS
    .dbyt EOFDSK                    ; <RVEC14>, <EOF>
    .dbyt DOSRTS
    .dbyt DOSRTS
    .dbyt DOSERR                    ; <RVEC17>, <ERROR>
    .dbyt RUNDSK                    ; <RVEC18>, <RUN>
HOOKS_COUNT = (*-HOOKS)/2

;; DragonDOS's functions' words, each with bit 7 set in its last letter.
DFNWRD:
    KEYWORD "LOF"
    KEYWORD "FREE"
    KEYWORD "ERL"
    KEYWORD "ERR"
    KEYWORD "HIMEM"
    KEYWORD "LOC"
    KEYWORD "FRE$"

;; DragonDOS's commands' words, each with bit 7 set in its last letter.
DCMWRD:
    KEYWORD "AUTO"
    KEYWORD "BACKUP"
    KEYWORD "BEEP"
    KEYWORD "BOOT"
    KEYWORD "CHAIN"
    KEYWORD "COPY"
    KEYWORD "CREATE"
    KEYWORD "DIR"
    KEYWORD "DRIVE"
    KEYWORD "DSKINIT"
    KEYWORD "FREAD"
    KEYWORD "FWRITE"
    KEYWORD "ERROR"
    KEYWORD "KILL"
    KEYWORD "LOAD"
    KEYWORD "MERGE"
    KEYWORD "PROTECT"
    KEYWORD "WAIT"
    KEYWORD "RENAME"
    KEYWORD "SAVE"
    KEYWORD "SREAD"
    KEYWORD "SWRITE"
    KEYWORD "VERIFY"
    KEYWORD "FROM"
    KEYWORD "FLREAD"
    KEYWORD "SWAP"

;; What BACKUP asks for when both disks are in one drive.
MSGSRC:
.if SUPERDOS
    .byte "INSERT SOURCE    ", Ascii::CR, 0
.else
    .byte "INSERT SOURCE", Ascii::CR, 0
.endif
MSGDST:
.if SUPERDOS
    .byte "INSERT DESTINATION     ", Ascii::CR, 0
.else
    .byte "INSERT DESTINATION", Ascii::CR, 0
.endif
MSGKEY:
.if SUPERDOS
    .byte "PRESS ANY KEY        ", Ascii::CR, 0
.else
    .byte "PRESS ANY KEY", Ascii::CR, 0
.endif

;; The extensions for a name without one: a BASIC program's.
EXTBAS:
    .byte "BAS"
;; A data file's.
EXTDAT:
    .byte "DAT"
;; A machine language file's.
EXTBIN:
    .byte "BIN"
;; None.
EXTNON:
    .byte "   "

;; The two-letter names of DragonDOS's errors, in the order of their codes from $80.
DERRTAB:
    .byte "NR", "SK", "WP", "RT", "RF", "CC", "LD", "BT", "IV", "FD"
    .byte "DF", "FS", "PT", "PE", "FF", "FE", "NE", "TF", "PR", "??"

;; The sign-on.
DOSSGN:
.if SUPERDOS
    .byte "SUPERDOS E7T", Ascii::CR, 0
    .res 1, 0                       ; not used

;; What DIR shows when the screen is full.
MSGMORE:
    .byte "   MORE:", 0
    .byte 0, "    "                 ; not used

;; The bit in <DSKREG> that selects each drive. Drive 4 has drive 3's, as the fourth bit that Tandy's controller has
;; for drives selects the second side here.
DRVBIT:
    .byte %00000001, %00000010, %00000100, %00000100

;; Frees a buffer that has nothing to write back, for <FNDDIR>, which is done with its sector.
;;
;; In:   X = its descriptor
;; Out:  X = <DIRSEC>
FREBUF:
    LDA BUFSTA,X
    DECA                            ; 1: the sector as it is on the disk
    BNE FREBUF_DONE
    STA BUFSTA,X
FREBUF_DONE:
    LDX DIRSEC
    RTS

    .byte $61, $34                  ; not used
.else
    .byte "DRAGONDOS 1.0", Ascii::CR, Ascii::CR, 0
    .res 7, 0

;; Leaves a PIA's control registers on the stack, and stores B in both.
;;
;; <DSKCON> comes here with EXG U,PC, so U is where to go back to and the stack is its own.
;;
;; In:   X = the PIA's first control register, B = the value, U = the return address
;; Out:  X = PIA 1's first control register
SAVPIA:
    LDA ,X
    PSHS A
    STB ,X++
    LDA ,X
    PSHS A
    STB ,X
    LDX #PIA1+1
    TFR U,PC

;; Puts back the PIAs' control registers from the stack: PIA 1's from here, and PIA 0's from <RSTPIA_PIA>, which goes
;; on where <DSKCON> calls it. See: <SAVPIA>
RSTPIA:
    LDX #PIA1+5
RSTPIA_PIA:
    PULS A
    STA ,--X
    PULS A
    STA ,--X
    LDX #PIA0+5
    TFR U,PC

; The rest of the ROM is empty.
    .res DOSBAS+$2000-*, 0
.endif
