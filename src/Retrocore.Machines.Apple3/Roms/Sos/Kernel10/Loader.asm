; SOSLDR of SOS 1.0, the loader: the first part of SOS.KERNEL, which the boot loader reads into memory from $1E00 up
; and starts at its first instruction, <SOSLDR>. It puts the global page and the kernel in place, initializes the
; kernel, shows the welcome screen, reads SOS.INTERP and SOS.DRIVER from .D1, relocates the drivers and links them into
; one chain, initializes them, and jumps to the interpreter.
;
; It is about four fifths the size of later releases' loader (SosLdr.asm), and stays in the system bank throughout:
;
; - The drivers go below the interpreter in the system bank only, the first module highest.
; - The driver file is walked from its first module to its last.
; - It only links the drivers' DIBs; the device manager builds its device table from the chain (<DMGR_INIT>).
; - It checks neither the boot ROM's revision nor the number of devices.
;
; There is no listing of SOS 1.0. Names follow Apple's SOS 1.3 listing for what both have; the rest are our own.
; SosLdrC.asm describes the files' formats.

;; SOS.KERNEL's label, which the boot loader checks.
K_FILE:
    .byte "SOS KRNL"

;; The kernel file's header count: the bytes from <K_DRIVES> up to <LDR_ADR>.
K_HDR_CNT:
    .word LDR_ADR-K_DRIVES

;; The number of built-in floppy drives to configure while SOS.INTERP and SOS.DRIVER load: 1, only .D1.
;; See: <LINK_INIT>
K_DRIVES:
    .byte $01

;; Reserved flags; 0.
K_FLAGS:
    .byte $00

;; The interpreter's pathname, as a length byte and the name, in a 64-byte field.
;;
;; The bytes after the name fill the rest of the field, and nothing reads them. In SOS 1.0 they are zeros and stray
;; values.
;; See: <D_PATH>, <PATH>
I_PATH:
    .byte $0E
    .byte ".D1/SOS.INTERP"
    .byte $00, $00, $00, $39, $01, $00, $00, $00, $00, $00, $00, $00, $19, $00, $00, $00
    .byte $00, $00, $39, $19, $01, $00, $00, $00, $00, $00, $00, $01, $01, $00, $00, $00
    .byte $00, $00, $00, $01, $01, $00, $51, $00, $00, $00, $00, $11, $00, $1A, $00, $00
    .byte $00

;; The driver file's pathname, as a length byte and the name, in a 64-byte field as <I_PATH>.
D_PATH:
    .byte $0E
    .byte ".D1/SOS.DRIVER"
    .byte $00, $01, $19, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $09, $00, $00, $00, $00, $00, $11, $00, $78, $00, $01, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $19, $15, $00, $00, $00, $00, $00
    .byte $00

;; The loader's own address-and-count header: an unused address of 0, then the loader's length.
;;
;; <SOSLDR1> starts its walk through the kernel file here; <ADVANCE> skips the loader by its count to reach the
;; global page's header.
LDR_ADR:
    .word $0000

;; The loader's length, from the byte after this word, <SOSLDR>, to <LDREND>.
LDR_CNT:
    .word LDREND-LDR_CNT-2

;; The loader's entry point, where the boot loader jumps.
;; See: <SOSLDR1>
SOSLDR:
    jmp SOSLDR1

;; The label SOS.INTERP must start with.
I_LABEL:
    .byte "SOS NTRP"

;; The label SOS.DRIVER must start with.
D_LABEL:
    .byte "SOS DRVR"

; ---------------------------------------------------------------------------------------------------------------------
; Hardware, and the files as they are in memory.
; ---------------------------------------------------------------------------------------------------------------------

Z_REG = $FFD0                       ;; the zero-page register: which page the 6502's zero page is
E_REG = $FFDF                       ;; the environment register (speed, I/O, screen, reset, write protect, stack, ROM)
B_REG = $FFEF                       ;; the bank register: which RAM bank shows at $2000-$9FFF
BELL = $C040                        ;; beeps when read
I_FILE = $26F8                      ;; where SOS.INTERP is read to: the end of the loader, in the system bank
I_HDR_CNT = $2700                   ;; SOS.INTERP's header count
D_FILE = $2400                      ;; where SOS.DRIVER is read to, in bank 0 ($8F:2400)
D_HDR_CNT = $2408                   ;; SOS.DRIVER's header count
D_CHRSET = $241C                    ;; SOS.DRIVER's character set, 1K
D_KYBD = $282C                      ;; SOS.DRIVER's keyboard table, 256 bytes
EMSGADR = $7A8                      ;; the screen line ERROR uses, the 16th of the text page

; ---------------------------------------------------------------------------------------------------------------------
; The loader's zero-page locations, in the caller's zero page. A name ending in _P is a 3-byte pointer: the address
; here, and its X byte at the same place in CXPAGE. <SET_XBYTES> sets those of the ones that point into the driver
; file.
; ---------------------------------------------------------------------------------------------------------------------

SRC_P = $00                         ;; where <MOVE> copies from; for a driver module, its code field
DST_P = $02                         ;; where <MOVE> copies to; for a driver module, the address it will run at
CNT = $04                           ;; the number of bytes <MOVE> copies
SRC_START = $06                     ;; the first address <MOVE> copies from, where it ends (2 bytes)
CODE_P = $08                        ;; the word <RELOC> is adjusting
REL_END = $0A                       ;; the relocation field's count word, where <RELOC> stops (3 bytes, X byte unused)
REL_P = $0C                         ;; the relocation entry <RELOC> is reading
K_BASE = $10                        ;; where the kernel starts ($C000); the interpreter must end below it
I_BASE_P = $12                      ;; the interpreter's address and entry point
D_BASE = $14                        ;; the lowest driver module's address
WORK_P = $18                        ;; the header <ADVANCE> is at in the kernel or interpreter file
DWORK_P = $1A                       ;; the count word <DADVANCE> is at in the driver file
LINK_P = $1C                        ;; the last DIB linked so far
RDBUF_P = $1E                       ;; where the file being read goes
FIRST_ADIB = $20                    ;; a driver module's first active DIB: in the file, then where it will run
PREV_ADIB_P = $22                   ;; the last active DIB <FLAGS> found, whose link it sets
DIB_P = $24                         ;; the DIB <FLAGS> is looking at
PG_ALIGN = $26                      ;; the bytes of a page-aligned module that come before the start of a page
ALIGNFLG = $28                      ;; $80 when an active DIB asks for page alignment, 0 when none does
DIB_FLAGS = $14                     ;; a DIB's flags byte: bit 7 set when active, bit 6 set to page-align the module
DIB_DCB = $20                       ;; a DIB's DCB length word; the DCB itself follows it

;; Processes the kernel, interpreter and driver files, and starts the interpreter: the loader's main work.
;;
;; In order, it:
;; - sets the environment, and clears the caller's and SOS's zero and extend pages;
;; - copies the boot ROM's disk locations ($0380-$039F) to $80 in SOS's and the caller's zero pages;
;; - moves the global page to $1900 and the kernel to $C000, and sets <SYSBANK> and <MEMSIZE> from the bank the file
;;   was loaded in;
;; - sets up .D1, initializes the kernel (<INIT_KRNL>), shows the welcome screen, and claims all of the free memory but
;;   4 pages, so that the file buffers go in those;
;; - reads SOS.INTERP in below $A000 in the system bank, checks its label and size, and moves its code into place;
;; - reads SOS.DRIVER into bank 0, moves its character set to $0C00 and keyboard table to $1700, and sets up the
;;   built-in drives it asks for;
;; - relocates each active driver module, moves it below the one before, the first below the interpreter, and links it;
;; - initializes the kernel and all devices again, claims memory segments for the kernel, interpreter and drivers,
;;   sets the prefix to .D1, clears the screen, and jumps to the interpreter's first byte.
;;
;; Any failure shows a message and stops (<ERROR>). The label check on SOS.DRIVER counts down X, not Y, so it only
;; ever compares the label's last letter.
;; Uses:  A, X, Y, the loader's zero-page locations
;; See:   <MOVE>, <FLAGS>, <RELOC>, <LINK>
SOSLDR1:
    lda #$30                        ; screen and reset enabled; 2 MHz, no I/O, RAM writable, alternate stack, no ROM
    sta E_REG
    ldx #$FB                        ; leave room, as later loaders do for the console driver's initialization
    txs
    lda #>CZPAGE
    sta Z_REG
    lda #$00
    tax
LDR005:
    sta SXPAGE,x
    sta CXPAGE,x
    sta SZPAGE,x
    sta CZPAGE,x
    dex
    bne LDR005
    ldx #$1F
LDR010:
    lda $0380,x
    sta SZPAGE+$80,x
    sta CZPAGE+$80,x
    dex
    bpl LDR010
    lda #<LDR_ADR                   ; the global page: skip the loader to the next header
    sta WORK_P
    lda #>LDR_ADR
    sta WORK_P+1
    jsr ADVANCE
    jsr MOVE
    jsr ADVANCE                     ; the kernel
    lda DST_P
    sta K_BASE
    lda DST_P+1
    sta K_BASE+1
    jsr MOVE
    lda B_REG                       ; the boot loader put the file in the highest bank
    and #$0F
    sta SYSBANK
    asl a                           ; memory size in 16K units: two for each bank below it, and 64K more
    clc
    adc #$04
    sta MEMSIZE
    lda K_DRIVES
    jsr LINK_INIT
    jsr INIT_KRNL
    jsr WELCOME
    brk                             ; ask for more pages than there are, which returns the most there are
    .byte FINDSEG
    .word SEGMENT1
    sec
    lda SEGPGCNT                    ; all but 4 pages of it: the file buffer goes there
    sbc #$04
    sta SEGPGCNT
    lda SEGPGCNT+1
    sbc #$00
    sta SEGPGCNT+1
    brk
    .byte FINDSEG
    .word SEGMENT1
    ldy #$3F                        ; open SOS.INTERP
LDR030:
    lda I_PATH,y
    sta PATH,y
    dey
    bpl LDR030
    brk
    .byte OPEN
    .word OPEN_PARMS
    beq LDR040
    ldx #ERR1X
    ldy #ERR1L
    jmp ERROR
LDR040:
    lda OPEN_REF
    sta READ_REF
    sta CLOSE_REF
    lda #<I_FILE                    ; read it, up to $9FFF
    sta RDBUF_P
    lda #>I_FILE
    sta RDBUF_P+1
    brk
    .byte READ
    .word READ_PARMS
    beq LDR050
    ldx #ERR0X
    ldy #ERR0L
    jmp ERROR
LDR050:
    brk
    .byte CLOSE
    .word CLOSE_PARMS
    ldy #$07                        ; check the label
LDR051:
    lda (RDBUF_P),y
    cmp I_LABEL,y
    bne LDR052
    dey
    bpl LDR051
    bmi LDR053
LDR052:
    ldx #ERR2X
    ldy #ERR2L
    jmp ERROR
LDR053:
    lda #<(I_HDR_CNT-2)             ; ADVANCE adds 4 more, skipping the label's last 2 bytes and the header count
    sta WORK_P
    lda #>(I_HDR_CNT-2)
    sta WORK_P+1
    jsr ADVANCE
    lda DST_P
    sta I_BASE_P
    lda DST_P+1
    sta I_BASE_P+1
    jsr MOVE
    ldx CNT                         ; the interpreter's last byte must be below the kernel
    bne LDR060
    dec CNT+1
LDR060:
    dex
    clc
    txa
    adc DST_P
    tax
    lda CNT+1
    adc DST_P+1
    cpx K_BASE
    sbc K_BASE+1
    bcc LDR070
    ldx #ERR3X
    ldy #ERR3L
    jmp ERROR
LDR070:
    lda #$8F                        ; SOS.DRIVER goes in bank 0
    jsr SET_XBYTES
    ldy #$3F                        ; open SOS.DRIVER
LDR080:
    lda D_PATH,y
    sta PATH,y
    dey
    bpl LDR080
    brk
    .byte OPEN
    .word DOPEN_PARMS
    beq LDR090
    ldx #ERR4X
    ldy #ERR4L
    jmp ERROR
LDR090:
    lda DOPEN_REF
    sta DREAD_REF
    sta DCLOSE_REF
    lda #<D_FILE
    sta RDBUF_P
    lda #>D_FILE
    sta RDBUF_P+1
    brk
    .byte READ
    .word DREAD_PARMS
    beq LDR100
    ldx #ERR0X
    ldy #ERR0L
    jmp ERROR
LDR100:
    brk
    .byte CLOSE
    .word DCLOSE_PARMS
    ldy #$07                        ; check the label
LDR101:
    lda (RDBUF_P),y
    cmp D_LABEL,y
    bne LDR102
    dex                             ; should be DEY: this compares the label's last letter over again
    bpl LDR101
    bmi LDR103
LDR102:
    ldx #ERR5X
    ldy #ERR5L
    jmp ERROR
LDR103:
    lda #<D_CHRSET                  ; the character set, to $0C00
    sta SRC_P
    lda #>D_CHRSET
    sta SRC_P+1
    lda #<($C00)
    sta DST_P
    lda #>($C00)
    sta DST_P+1
    lda #<($400)
    sta CNT
    lda #>($400)
    sta CNT+1
    jsr MOVE
    lda #<D_KYBD                    ; the keyboard table, to $1700
    sta SRC_P
    lda #>D_KYBD
    sta SRC_P+1
    lda #<($1700)
    sta DST_P
    lda #>($1700)
    sta DST_P+1
    lda #<($100)
    sta CNT
    lda #>($100)
    sta CNT+1
    jsr MOVE
    ldy #$0A                        ; the built-in drives the driver file asks for
    lda (RDBUF_P),y
    jsr LINK_INIT
    lda #<DIB1                      ; the drivers' DIBs go after the built-in drives'
    sta LINK_P
    lda #>DIB1
    sta LINK_P+1
    jsr LINK_DRIVES
    lda #<D_HDR_CNT                 ; skip the header to the first module's title count
    sta DWORK_P
    lda #>D_HDR_CNT
    sta DWORK_P+1
    jsr DADD
    lda #$00                        ; drivers go below the interpreter's page
    sta DST_P
    lda I_BASE_P+1
    sta DST_P+1
NEXTDRIVER:
    jsr DADVANCE
    bcs LDR140                      ; no modules left
    jsr FLAGS
    bcs NEXTDRIVER                  ; skip a module whose DIBs are all inactive
    jsr RELOC
    lda DST_P                       ; the module must stay above the loader
    cmp #<LDREND
    lda DST_P+1
    sbc #>LDREND
    bcc LDR120
    jsr MOVE
    jsr LINK
    jmp NEXTDRIVER
LDR120:
    ldx #ERR6X
    ldy #ERR6L
    jmp ERROR
LDR140:
    lda DST_P
    sta D_BASE
    lda DST_P+1
    sta D_BASE+1
    jsr INIT_KRNL                   ; again, now initializing every device
    jsr ALLOC_SEG
    brk
    .byte SETPREFIX
    .word PREFX_PARMS
    lda #$00                        ; plain pointers again
    jsr SET_XBYTES
    lda E_REG                       ; keep reset enable, turn write protect on and the screen off
    and #$10
    ora #$08
    sta E_REG
    cli
    lda #>($400)                    ; clear both text pages, $0400-$0BFF, to spaces
    sta SRC_P+1
    sta DST_P+1
    lda #<($400)
    sta SRC_P
    lda #<($480)
    sta DST_P
    lda #$A0
    ldx #$08
CLEAR0:
    ldy #$77                        ; the 120 bytes of each half page that show; the 8 after them are not screen
CLEAR1:
    sta (SRC_P),y
    sta (DST_P),y
    dey
    bpl CLEAR1
    inc SRC_P+1
    inc DST_P+1
    dex
    bne CLEAR0
WAIT:
    inc SRC_P                       ; 65,536 passes, long enough for the character set to finish loading
    bne WAIT
    inx
    bne WAIT
    jmp (I_BASE_P)                  ; start the interpreter

;; Sets the X bytes of the loader's pointers into the driver file.
;; In:    A = the X byte: $8F for bank 0, or 0 for plain addresses
;; Keeps: A, X, Y
SET_XBYTES:
    sta CXPAGE+SRC_P+1
    sta CXPAGE+FIRST_ADIB+1
    sta CXPAGE+PREV_ADIB_P+1
    sta CXPAGE+DIB_P+1
    sta CXPAGE+PG_ALIGN+1
    sta CXPAGE+CODE_P+1
    sta CXPAGE+REL_END+1
    sta CXPAGE+REL_P+1
    sta CXPAGE+DWORK_P+1
    sta CXPAGE+RDBUF_P+1
    rts

;; Copies a block of memory from <SRC_P> to <DST_P>, its last byte first. The pointers' X bytes select extended
;; addressing.
;;
;; <CNT> can be 0.
;; In:    SRC_P = the source, DST_P = the destination, CNT = the number of bytes
;; Out:   SRC_P and DST_P as they were
;; Uses:  A, Y, SRC_START
;; Keeps: X, CNT
MOVE:
    lda CNT+1
    bne MOVE010
    lda CNT
    bne MOVE010
    rts
MOVE010:
    lda SRC_P
    sta SRC_START
    lda SRC_P+1
    sta SRC_START+1
    clc
    lda SRC_P
    adc CNT
    sta SRC_P
    lda SRC_P+1
    adc CNT+1
    sta SRC_P+1
    clc
    lda DST_P
    adc CNT
    sta DST_P
    lda DST_P+1
    adc CNT+1
    sta DST_P+1
    ldy #$00
MOVE020:
    lda SRC_P
    bne MOVE030
    dec SRC_P+1
MOVE030:
    dec SRC_P
    lda DST_P
    bne MOVE040
    dec DST_P+1
MOVE040:
    dec DST_P
    lda (SRC_P),y
    sta (DST_P),y
    lda SRC_START+1
    cmp SRC_P+1
    bcc MOVE020
    lda SRC_START
    cmp SRC_P
    bcc MOVE020
    rts

;; Links the built-in Disk III driver's DIBs (.D1-.D4) for the given number of drives.
;;
;; DIB1 links to DIB2, DIB2 to DIB3 and DIB3 to DIB4, and the chain is cut after the last drive. A count of 0 counts
;; as 1, and more than 4 as 4. The kernel file's count comes first, so only .D1 is there while the interpreter and
;; drivers load, then the driver file's.
;; In:    A = the number of drives
;; Out:   A = 0, Y = the number of drives
;; Keeps: X
LINK_INIT:
    tay
    lda #<DIB2
    sta DIB1
    lda #>DIB2
    sta DIB1+1
    lda #<DIB3
    sta DIB2
    lda #>DIB3
    sta DIB2+1
    lda #<DIB4
    sta DIB3
    lda #>DIB4
    sta DIB3+1
    lda #$00
    cpy #$02
    bcc STDR020
    beq STDR030
    cpy #$04
    bcc STDR040
STDR010:
    sta DIB4
    sta DIB4+1
    rts
STDR020:
    sta DIB1
    sta DIB1+1
    rts
STDR030:
    sta DIB2
    sta DIB2+1
    rts
STDR040:
    sta DIB3
    sta DIB3+1
    rts

;; Initializes the kernel's managers, and the devices in the DIB chain.
;;
;; It switches I/O and the primary stack in and SOS's zero page, calls each manager's initialization, and switches
;; back to the caller's zero page and the alternate stack. If the block file manager's second initialization fails,
;; the loader stops with I/O ERROR.
;; Uses:  A, X, Y
;; See:   <INT_INIT>, <EVQ_INIT>, <BFM_INIT2>, <DMGR_INIT>, <CFMGR_INIT>, <MMGR_INIT>, <BMGR_INIT>, <BFM_INIT>,
;;        <JOY_INIT>
INIT_KRNL:
    lda E_REG
    ora #$44                        ; I/O and the primary stack
    sta E_REG
    lda #>SZPAGE
    sta Z_REG
    jsr INT_INIT
    jsr EVQ_INIT
    jsr BFM_INIT2
    bcs INITK_ERR
    jsr DMGR_INIT
    jsr CFMGR_INIT
    jsr MMGR_INIT
    jsr BMGR_INIT
    jsr BFM_INIT
    jsr JOY_INIT
    lda E_REG
    and #$BB                        ; no I/O, the alternate stack
    sta E_REG
    lda #>CZPAGE
    sta Z_REG
    rts
INITK_ERR:
    ldx #ERR0X
    ldy #ERR0L
    jmp ERROR

;; Steps to the next piece of the kernel or interpreter file, and sets up a <MOVE> of it.
;;
;; Each piece has a header of its run address and its length, then its bytes. From one header, this skips the piece
;; to the next header, and points <SRC_P> at that piece's bytes.
;; In:    WORK_P = a piece's 4-byte header
;; Out:   WORK_P = the next piece's header, SRC_P = that piece's bytes, DST_P = its run address, CNT = its length
;; Uses:  A, X, Y
;; See:   <MOVE>
ADVANCE:
    clc
    ldy #$02
    lda WORK_P
    adc (WORK_P),y
    tax
    iny
    lda WORK_P+1
    adc (WORK_P),y
    sta WORK_P+1
    stx WORK_P
    clc
    lda WORK_P
    adc #$04
    sta WORK_P
    lda WORK_P+1
    adc #$00
    sta WORK_P+1
    clc
    lda WORK_P
    adc #$04
    sta SRC_P
    lda WORK_P+1
    adc #$00
    sta SRC_P+1
    ldy #$00
    lda (WORK_P),y
    sta DST_P
    iny
    lda (WORK_P),y
    sta DST_P+1
    iny
    lda (WORK_P),y
    sta CNT
    iny
    lda (WORK_P),y
    sta CNT+1
    rts

;; Steps to the next driver module, and sets up its relocation and move.
;;
;; Each module is three fields, a title, the code and the relocations, each with its length in the word before it,
;; and $FFFF ends the file.
;; In:    DWORK_P = a module's title count, or the closing $FFFF, DST_P = the address of the module before
;; Out:   carry = set when no modules are left; otherwise SRC_P = the code field, CNT = its length, DST_P = the
;;        address its length below the one before, REL_END = the relocation field's count word, DWORK_P = the next
;;        module
;; Uses:  A, X, Y
;; See:   <DADD>, <FLAGS>, <RELOC>
DADVANCE:
    ldy #$00
    lda #$FF
    cmp (DWORK_P),y
    bne DADV010
    iny
    cmp (DWORK_P),y
    bne DADV010
    sec
    rts
DADV010:
    jsr DADD                        ; to the code's count word
    ldy #$00
    lda (DWORK_P),y
    sta CNT
    iny
    lda (DWORK_P),y
    sta CNT+1
    clc
    lda DWORK_P
    adc #$02
    sta SRC_P
    lda DWORK_P+1
    adc #$00
    sta SRC_P+1
    jsr DADD                        ; to the relocations' count word
    lda DWORK_P
    sta REL_END
    lda DWORK_P+1
    sta REL_END+1
    sec                             ; the module goes just below the last one
    lda DST_P
    sbc CNT
    sta DST_P
    lda DST_P+1
    sbc CNT+1
    sta DST_P+1
    jsr DADD                        ; to the next module
    clc
    rts

;; Steps over one field of the driver file, to the count word after it.
;; In:    DWORK_P = a count word, holding the length of the field after it
;; Out:   DWORK_P = the count word after that field
;; Uses:  A, X, Y
DADD:
    clc
    ldy #$00
    lda (DWORK_P),y
    adc DWORK_P
    tax
    iny
    lda (DWORK_P),y
    adc DWORK_P+1
    sta DWORK_P+1
    stx DWORK_P
    clc
    lda DWORK_P
    adc #$02
    sta DWORK_P
    lda DWORK_P+1
    adc #$00
    sta DWORK_P+1
    rts

;; Finds a driver module's active DIBs, chains them together, and settles the module's address.
;;
;; Inactive DIBs are left out of the chain: each active DIB's link becomes the offset (from the code field's start) of
;; the next active one. When an inactive DIB follows, the last active one's link becomes the ones' complement of the
;; module's address, which relocation turns into $FFFF, or up to $220 less when the module is then moved down for page
;; alignment. <LINK> takes $FE00 or more as the end, so it misses one that is more than $1FF less.
;;
;; When an active DIB asks for page alignment, the address is moved down so that $22 plus the DCB's length into the
;; module (the end of its first DIB and DCB) is the start of a page. Only the low byte of the DCB's length counts.
;; In:    SRC_P = the module's code field, which starts with its first DIB, DST_P = the address below the last module,
;;        CNT = its length
;; Out:   carry = set when every DIB is inactive, and DST_P is then the last module's again, DST_P = the module's
;;        address, FIRST_ADIB = where its first active DIB will be
;; Uses:  A, X, Y, DIB_P, PREV_ADIB_P, PG_ALIGN, ALIGNFLG
;; See:   <NEXT_DIB>, <LINK>
FLAGS:
    lda #$00
    sta ALIGNFLG
    sec
FLAG010:
    jsr NEXT_DIB                    ; find the first active DIB
    bvc FLAG015
    bcc FLAG010
    clc                             ; none: give the module's space back
    lda DST_P
    adc CNT
    sta DST_P
    lda DST_P+1
    adc CNT+1
    sta DST_P+1
    sec
    rts
FLAG015:
    ldx DIB_P
    ldy DIB_P+1
    stx FIRST_ADIB
    sty FIRST_ADIB+1
    stx PREV_ADIB_P
    sty PREV_ADIB_P+1
    bcs FLAG100
FLAG020:
    jsr NEXT_DIB
    ldy #$00
    bvc FLAG025
    lda DST_P                       ; inactive: the last active DIB ends the chain, for now
    eor #$FF
    sta (PREV_ADIB_P),y
    iny
    lda DST_P+1
    eor #$FF
    sta (PREV_ADIB_P),y
    bcc FLAG020
    bcs FLAG100
FLAG025:
    sec                             ; active: the last active DIB links to this one
    lda DIB_P
    sbc SRC_P
    sta (PREV_ADIB_P),y
    iny
    lda DIB_P+1
    tax
    sbc SRC_P+1
    sta (PREV_ADIB_P),y
    stx PREV_ADIB_P+1
    lda DIB_P
    sta PREV_ADIB_P
    lda (DIB_P),y
    bne FLAG030
    dey
    lda (DIB_P),y
    beq FLAG100
FLAG030:
    clc
    bcc FLAG020
FLAG100:
    lda ALIGNFLG
    beq FLAG120
    lda #$00                        ; down to a page start, less the bytes before the one in the module
    sta DST_P
    sta PG_ALIGN+1
    clc
    ldy #DIB_DCB
    lda (SRC_P),y
    adc #DIB_DCB+2
    sta PG_ALIGN
    bcc FLAG110
    inc PG_ALIGN+1
FLAG110:
    sec
    lda DST_P
    sbc PG_ALIGN
    sta DST_P
    lda DST_P+1
    sbc PG_ALIGN+1
    sta DST_P+1
FLAG120:
    sec                             ; the first active DIB's address, where the module will run
    lda FIRST_ADIB
    sbc SRC_P
    tax
    lda FIRST_ADIB+1
    sbc SRC_P+1
    tay
    clc
    txa
    adc DST_P
    sta FIRST_ADIB
    tya
    adc DST_P+1
    sta FIRST_ADIB+1
    clc
    rts

;; Steps to a driver module's first or next DIB, and reads its flags.
;;
;; A DIB's link, in the file, is the next DIB's offset from the code field's start, or 0 after the last.
;; In:    carry = set for the first DIB, SRC_P = the code field, DIB_P = the previous DIB (when carry is clear)
;; Out:   DIB_P = the DIB, overflow = set when it is inactive, carry = set when it is the last,
;;        ALIGNFLG = $80 when it is active and asks for page alignment
;; Uses:  A, X, Y
;; See:   <FLAGS>
NEXT_DIB:
    bcs NXTD010
    ldy #$00
    lda (DIB_P),y
    adc SRC_P
    tax
    iny
    lda (DIB_P),y
    adc SRC_P+1
    bcc NXTD015
NXTD010:
    ldx SRC_P
    lda SRC_P+1
NXTD015:
    stx DIB_P
    sta DIB_P+1
NXTD020:
    ldy #DIB_FLAGS
    lda (DIB_P),y
    bmi NXTD030
    bit NXTD999                     ; an RTS ($60) has bit 6 set: this sets overflow for inactive
    bvs NXTD040
NXTD030:
    clv
    and #$40
    beq NXTD040
    lda #$80
    sta ALIGNFLG
NXTD040:
    ldy #$00
    lda (DIB_P),y
    bne NXTD998
    iny
    lda (DIB_P),y
    bne NXTD998
    sec
    rts
NXTD998:
    clc
NXTD999:
    rts

;; Follows the built-in drives' chain to its last DIB, so that the first driver is linked after it.
;; In:    LINK_P = the first DIB
;; Out:   LINK_P = the last DIB
;; Uses:  A, X, Y
;; See:   <LINK>
LINK_DRIVES:
    jmp LINK010

;; Links a driver module that has just been moved into place to the DIBs before it.
;;
;; The chain's last DIB (<LINK_P>) gets the address of this module's first active DIB. Then the chain is followed from
;; there to a link of 0, or to one of $FE00 or more, which <FLAGS> left to mark the end and which is set to 0.
;; In:    LINK_P = the last DIB linked so far, FIRST_ADIB = the module's first active DIB
;; Out:   LINK_P = the module's last active DIB
;; Uses:  A, X, Y
LINK:
    ldy #$00
    lda FIRST_ADIB
    sta (LINK_P),y
    iny
    lda FIRST_ADIB+1
    sta (LINK_P),y
    lda FIRST_ADIB
    sta LINK_P
    lda FIRST_ADIB+1
    sta LINK_P+1
LINK010:
    ldy #$01
    lda (LINK_P),y
    beq LINK020
    cmp #$FE
    bcc LINK030
    lda #$00
    sta (LINK_P),y
    dey
    sta (LINK_P),y
    bcs LINK100
LINK020:
    dey
    lda (LINK_P),y
    beq LINK100
LINK030:
    ldy #$01
    lda (LINK_P),y
    tax
    dey
    lda (LINK_P),y
    sta LINK_P
    stx LINK_P+1
    jmp LINK010
LINK100:
    rts

;; Relocates a driver module's code for the address it will run at.
;;
;; A module is assembled to run at 0. Its relocation field is a list of 2-byte offsets into the code field, each
;; of a word that holds an address; this adds the module's address to each such word, working from the field's end.
;; In:    SRC_P = the code field, REL_END = the relocation field's count word, DWORK_P = the count word after the field,
;;        DST_P = the address the module will run at
;; Uses:  A, Y, REL_P, CODE_P
;; Keeps: X
;; See:   <DADVANCE>
RELOC:
    lda DWORK_P
    sta REL_P
    lda DWORK_P+1
    sta REL_P+1
REL_LOOP:
    sec
    lda REL_P
    sbc #$02
    sta REL_P
    lda REL_P+1
    sbc #$00
    sta REL_P+1
    lda REL_END
    cmp REL_P
    lda REL_END+1
    sbc REL_P+1
    bcs REL_EXIT
    ldy #$00
    clc
    lda SRC_P
    adc (REL_P),y
    sta CODE_P
    iny
    lda SRC_P+1
    adc (REL_P),y
    sta CODE_P+1
    ldy #$00
    clc
    lda (CODE_P),y
    adc DST_P
    sta (CODE_P),y
    iny
    lda (CODE_P),y
    adc DST_P+1
    sta (CODE_P),y
    jmp REL_LOOP
REL_EXIT:
    rts

;; Claims memory segments for SOS's low memory, the kernel, the interpreter and the drivers, so the memory manager
;; won't give them out.
;;
;; The first segment (ID 0) is $0000-$1DFF, bank $F to the memory manager. The kernel's (ID 1), the interpreter's
;; (ID 2) and the drivers' (ID 3) each run from their first page up to the page before the segment above; pages from
;; $A0 up are bank $10 to the memory manager, and the system bank's pages below that.
;; In:    K_BASE = the kernel's address, I_BASE_P = the interpreter's address, D_BASE = the lowest driver's, SYSBANK
;; Uses:  A, X, SEGBASE, SEGLIM, SEGID
;; See:   <RSEG>
ALLOC_SEG:
    jsr REQ_SEGMENT
    lda #$10
    sta SEGBASE
    sta SEGLIM
    lda #$00                        ; so the kernel's limit is page $FF
    sta SEGBASE+1
    ldx K_BASE+1
    jsr RSEG
    ldx I_BASE_P+1
    jsr RSEG
    ldx D_BASE+1
    jsr RSEG
    rts

;; Makes the REQUEST_SEG call with the parameters at <SEGMENT>.
;; Out:   A = the error code
REQ_SEGMENT:
    brk
    .byte REQSEG
    .word SEGMENT
    rts

;; Claims the segment from a base page up to the page below the last segment claimed, with the next ID.
;;
;; A range that crosses $A000 is claimed as two segments: $A0 up in bank $10, then the base up to $9F in the system
;; bank.
;; In:    X = the base page, SEGBASE = the base's and limit's bank, SEGBASE+1 = the last segment's base page
;; Out:   SEGBASE+1 = the base page, for the next call
;; Uses:  A, X, SEGLIM, SEGID
;; Keeps: Y
;; See:   <ALLOC_SEG>
RSEG:
    inc SEGID
    lda SEGBASE+1
    sta SEGLIM+1
    dec SEGLIM+1
    stx SEGBASE+1
    cpx #$A0
    bcs RSEG010
    lda SEGLIM+1
    cmp #$A0
    bcc RSEG010
    txa
    pha
    ldx #$A0
    stx SEGBASE+1
    jsr REQ_SEGMENT
    pla
    sta SEGBASE+1
    lda #$9F
    sta SEGLIM+1
    lda SYSBANK
    sta SEGBASE
    sta SEGLIM
RSEG010:
    jsr REQ_SEGMENT
    rts

;; <ERROR>'s copy of the message's length, which counts down.
ETEMP:
    .byte $00

;; Shows an error message and stops SOS; only Control-Reset gets out.
;;
;; The message is centered on the screen's 16th line (<EMSGADR>), in inverse, as its characters have bit 7 clear.
;; It switches I/O and the ROM in, beeps, and loops.
;; In:    X = the message's ERRnX value (its last character's index in <ERR>), Y = its ERRnL length
ERROR:
    sty ETEMP
    sec
    lda #40                         ; Y = the column after the message: (40 - length) / 2 + length
    sbc ETEMP
    lsr a
    clc
    adc ETEMP
    tay
PRNT010:
    lda ERR,x
    sta EMSGADR-1,y
    dex
    dey
    dec ETEMP
    bne PRNT010
    lda #$73                        ; I/O, screen, reset and the ROM
    sta E_REG
    lda BELL
ERROR010:
    jmp *

; ---------------------------------------------------------------------------------------------------------------------
; The loader's SOS calls: each is a BRK followed by the call number and the address of its parameter list.
; ---------------------------------------------------------------------------------------------------------------------

OPEN = $C8                          ;; the OPEN call
READ = $CA                          ;; the READ call
CLOSE = $CC                         ;; the CLOSE call
FINDSEG = $41                       ;; the FIND_SEG call
REQSEG = $40                        ;; the REQUEST_SEG call
SETPREFIX = $C6                     ;; the SET_PREFIX call
GETTIME = $63                       ;; the GET_TIME call

;; OPEN's parameters for SOS.INTERP: 4 of them, the pathname <PATH>, the reference number returned, and no option list.
OPEN_PARMS:
    .byte $04
    .word PATH

;; The reference number OPEN returns, which READ and CLOSE use.
OPEN_REF:
    .byte $00
    .word $0000
    .byte $00

;; READ's parameters for SOS.INTERP: 4 of them, which read the whole file to <I_FILE>.
READ_PARMS:
    .byte $04

;; The file to read, from <OPEN_REF>.
READ_REF:
    .byte $00
    .word RDBUF_P
    .word $A000-I_FILE              ; bytes to read: up to the end of the bank
    .word $0000                     ; bytes read, returned

;; CLOSE's parameters for SOS.INTERP: 1 of them, the file to close.
CLOSE_PARMS:
    .byte $01

;; The file to close, from <OPEN_REF>.
CLOSE_REF:
    .byte $00

;; OPEN's parameters for SOS.DRIVER, as <OPEN_PARMS>.
DOPEN_PARMS:
    .byte $04
    .word PATH

;; The reference number OPEN returns for SOS.DRIVER.
DOPEN_REF:
    .byte $00
    .word $0000
    .byte $00

;; READ's parameters for SOS.DRIVER, which read the whole file to <D_FILE>.
DREAD_PARMS:
    .byte $04

;; The file to read, from <DOPEN_REF>.
DREAD_REF:
    .byte $00
    .word RDBUF_P
    .word $A000-D_FILE              ; bytes to read: up to the end of the bank
    .word $0000                     ; bytes read, returned

;; CLOSE's parameters for SOS.DRIVER.
DCLOSE_PARMS:
    .byte $01

;; The file to close, from <DOPEN_REF>.
DCLOSE_REF:
    .byte $00

;; The pathname of the file to open, which the loader copies from <I_PATH> or <D_PATH>.
;;
;; Its initial contents are stray values; the loader sets it at run time.
PATH:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $01, $00, $00, $00, $00, $11
    .byte $00, $00, $00, $00, $00, $09, $00, $00, $59, $00, $0D, $00, $53, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $1D, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $01, $00, $00, $00, $00

;; FIND_SEG's parameters, for claiming the free memory: 6 of them, search mode 2 (across banks) and segment ID 0.
SEGMENT1:
    .byte $06, $02, $00

;; The pages wanted, $FFFF at first, then all but 4 of those there are.
SEGPGCNT:
    .word $FFFF
    .byte $02, $00, $00, $00, $00   ; the base, limit and segment number, returned

;; REQUEST_SEG's parameters: 4 of them, the base, the limit, the segment ID and the segment number returned.
SEGMENT:
    .byte $04

;; The segment's first bank and page; at first bank $F, page 0, for SOS's low memory.
SEGBASE:
    .byte $0F, $00

;; The segment's last bank and page; at first bank $F, page $1D.
SEGLIM:
    .byte $0F, $1D

;; The segment's ID, counted up from 0 by <RSEG>, then the segment number returned.
SEGID:
    .byte $00, $00

;; SET_PREFIX's parameters: 1 of them, the prefix.
PREFX_PARMS:
    .byte $01
    .word PREFX_PATH

;; The prefix the interpreter starts with: the boot volume, .D1.
PREFX_PATH:
    .byte $03
    .byte ".D1"

;; The loader's error messages, one after another.
;;
;; For each message ERRn, ERRnL is its length and ERRnX the index of its last character from ERR, the values
;; <ERROR> takes.
ERR:
ERR0:
    .byte "I/O ERROR"
ERR0L = * - ERR0
ERR0X = * - ERR-1
ERR1:
    .byte "FILE 'SOS.INTERP' NOT FOUND"
ERR1L = * - ERR1
ERR1X = * - ERR-1
ERR2:
    .byte "INVALID INTERPRETER FILE"
ERR2L = * - ERR2
ERR2X = * - ERR-1
ERR3:
    .byte "INCOMPATIBLE INTERPRETER"
ERR3L = * - ERR3
ERR3X = * - ERR-1
ERR4:
    .byte "FILE 'SOS.DRIVER' NOT FOUND"
ERR4L = * - ERR4
ERR4X = * - ERR-1
ERR5:
    .byte "INVALID DRIVER FILE"
    .byte $16                       ; a stray byte, which the message shows too
ERR5L = * - ERR5
ERR5X = * - ERR-1
ERR6:
    .byte "DRIVER FILE TOO LARGE"
ERR6L = * - ERR6
ERR6X = * - ERR-1

;; Shows the welcome screen: "APPLE ///", the SOS version, the date and time, and Apple's copyright.
;;
;; Each line is centered. When GET_TIME gives no weekday, which means there is no clock, the date and time line shows
;; as the unfilled template <DMSG>; later releases leave the line out.
;; Uses:  A, X, Y, WTEMP, DMSG, DATETIME
;; See:   <AMSG>, <SOSVER>, <DMSG>, <CMSG>
WELCOME:
    ldy #AMSGL
WAM010:
    lda AMSG-1,y
    sta AMSGADR-1,y
    dey
    bne WAM010
    clc                             ; X = the column after the version: (40 + length) / 2
    lda #40
    adc #<SOSVERL
    lsr a
    tax
    ldy #<SOSVERL
WSM010:
    lda SOSVER-1,y
    ora #$80
    sta SMSGADR-1,x
    dex
    dey
    bne WSM010
    brk
    .byte GETTIME
    .word DTPARMS
    lda DATETIME+8                  ; the weekday, 1 for Sunday; 0 when there is no clock
    and #$0F
    beq WDM040
    sta WTEMP
    asl a
    adc WTEMP
    tax
    ldy #$03
WDM010:
    lda DAYNAME-1,x
    sta DMSG-1,y
    dex
    dey
    bne WDM010
    lda DATETIME+7                  ; the day of the month
    ldx DATETIME+6
    sta DMSG+6
    stx DMSG+5
    lda DATETIME+5                  ; the month, 1-12, from its two digits
    and #$0F
    ldx DATETIME+4
    cpx #$31
    bcc WDM020
    adc #$09                        ; carry is set: adds 10
WDM020:
    sta WTEMP
    asl a
    adc WTEMP
    tax
    ldy #$03
WDM030:
    lda MONNAME-1,x
    sta DMSG+7,y
    dex
    dey
    bne WDM030
    lda DATETIME+3                  ; the year's last two digits
    ldx DATETIME+2
    sta DMSG+13
    stx DMSG+12
    lda DATETIME+10                 ; the hour
    ldx DATETIME+9
    sta DMSG+17
    stx DMSG+16
    lda DATETIME+12                 ; the minute
    ldx DATETIME+11
    sta DMSG+20
    stx DMSG+19
WDM040:
    ldy #DMSGL
WDM050:
    lda DMSG-1,y
    ora #$80
    sta DMSGADR-1,y
    dey
    bne WDM050
    ldy #CMSGL
WCM010:
    lda CMSG-1,y
    sta CMSGADR-1,y
    dey
    bne WCM010
    rts

;; <WELCOME>'s work byte, for multiplying by 3.
WTEMP:
    .byte $00

;; "APPLE ///", the welcome screen's first line.
AMSG:
    .hiascii "APPLE ///"
AMSGL = * - AMSG
AMSGADR = (((40-AMSGL)/2)+$4A8)     ;; centered on the 10th line
SMSGADR = $5A8                      ;; the version's line, the 12th; WELCOME centers the version on it

;; The date and time line, a template WELCOME fills in from GET_TIME.
DMSG:
    .byte "DAY, DD-MON-YY  HH:MM"
DMSGL = * - DMSG
DMSGADR = (((40-DMSGL)/2)+$6A8)     ;; centered on the 14th line

;; GET_TIME's parameters: 1 of them, where to put the date and time.
DTPARMS:
    .byte $01
    .word DATETIME

;; The date and time GET_TIME returns, as 18 ASCII digits: year, month, day, weekday, hour, minute, second and
;; milliseconds. The initial text only names the fields.
DATETIME:
    .byte "YYYYMMDDWHHMMSSMMM"

;; The weekdays' three-letter names, Sunday first.
DAYNAME:
    .byte "SUNMONTUEWEDTHUFRISAT"

;; The months' three-letter names, January first.
MONNAME:
    .byte "JANFEBMARAPRMAYJUN"
    .byte "JULAUGSEPOCTNOVDEC"

;; Apple's copyright line, at the bottom of the welcome screen.
CMSG:
    .hiascii "(C) COPYRIGHT 1980 APPLE COMPUTER INC."
CMSGL = * - CMSG
CMSGADR = (((40-CMSGL)/2)+$7D0)     ;; centered on the 24th line, the last

; The rest of the loader's space is padding; its bytes are stray values, and nothing reads them.
    .byte $00, $00, $00, $49, $00, $0A, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $59, $11, $00, $01, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $01, $00, $00, $00, $00, $00, $4D, $00, $00, $55, $00
    .byte $00, $09, $00, $00, $00, $39, $00, $00, $00, $09, $00, $00, $00, $00, $00, $11
    .byte $00, $00, $00, $00, $39, $00, $09, $01, $00, $00, $00, $00, $00, $01, $00, $00
    .byte $00, $00, $00, $00, $00, $11, $49, $00, $00, $00, $00, $00, $00, $11, $00, $3A
    .byte $00, $00, $00, $00, $00, $08, $00, $00
LDREND:
    .assert * - K_FILE == LENLODR, "SOSORG gives the module another length"
