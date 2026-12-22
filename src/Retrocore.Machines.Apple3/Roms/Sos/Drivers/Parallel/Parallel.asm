;; SOS .PRINTER DRIVER 1.30 (PARALLEL)
;;
;; The SOS character device driver for a printer on Apple's Universal Parallel Interface Card (the UPIC) in a slot. It
;; only writes. SOS loads it from SOS.DRIVER and calls it through the entry point in its device information block,
;; <LP_MAIN>, with the request in SOS's driver parameters at $C0-$C9.
;;
;; A write (<LP_WRITE>) puts the caller's bytes in a ring buffer, <LOCBUF>, which holds 255. The consumer, <LP_INTR>,
;; empties it: it puts a byte on the card, strobes the printer, waits a moment for the printer to acknowledge it, and
;; goes on to the next, or leaves the rest to the acknowledge's interrupt, for which it is the handler too. The driver
;; starts it through <PRIME>, when the buffer is full and at the end of each write. <CSTATE> says what the consumer
;; waits for.
;;
;; Requests (see <LP_TBL>):
;;
;; - 1, write (<LP_WRITE>). A read (<LP_READ>) is refused as a bad operation.
;; - 2, status (<LP_STAT>): codes 0-3; 3 returns the printer's status and what is in the buffer.
;; - 3, control (<LP_CNTL>): code 0 waits for output to finish and sets the card up; 1 and 2 do nothing.
;; - 6, open (<LP_OPEN>), and 7, close (<LP_CLOSE>): claim the slot's interrupt and set the card up, or wait for
;;   output to finish and give the interrupt back.
;; - 8, initialize (<LP_INIT>): checks the slot's number.
;; - 4 and 5 are refused as bad requests.
;;
;; The driver has one device, .PRINTER (<IDBLK>), as the serial printer driver does, so a disk that has both renames
;; one. The card's slot and the configuration block, from <RDYMASK> to <TIMEOUT>, are what the System Configuration
;; Program can change. This source has slot 1, as on Apple's Pascal 1.1 disks; Apple's driver file for the program,
;; PARPRINT.DRIVER, has $FF, no slot, for it to set.
;;
;; Labels follow Apple's listing of the next release, "Apple /// Parallel Printer Port Driver 1.31 Source Code Listing"
;; (https://www.apple3.org/Documents/SourceCode/Apple%203%20Parallel%20Driver.pdf), and the comments are our own. This
;; source builds the driver on Apple's disks, release 1.30, which the listing's revision history dates 14 January 1983.
;; Release 1.31, of 17 March 1983, differs only in its number and in fixing <LP_WRITE>'s test for a carriage return,
;; which 1.30 gets wrong.
;;
;; Maintained by hand; SOS driver tests check it assembles byte-identically to Apple's .PRINTER 1.30.

.cpu Mos6502
.include <ascii.inc>

;; The device type in the device information block: a character device that writes.
DEVTYPE = $41

;; The device subtype in the device information block: a parallel printer.
SUBTYPE = $03

;; The manufacturer in the device information block: 1 for Apple.
APPLE = $01

;; The driver's release, 1.30, as SOS reports it.
RELEASE = $1300

;; Jumps to the routine a table gives for an index: the table holds each routine's address minus one, and the
;; jump is an RTS to the address it pushes.
;;
;; When the index is out of range the macro falls through to the code after it. A fourth argument of * leaves
;; out the RTS, so the code after the macro makes the jump.
;; Parameters:
;;   p1 = the index, loaded into A first when given
;;   p2 = the highest index, checked when given
;;   p3 = the table of addresses minus one
;;   p4 = * to leave the jump to the code that follows
;; Uses: A, Y
.macro SWITCH p1, p2, p3, p4, p5, p6
    .local M3579
    .ifnblank p1
    lda p1
    .endif
    .ifnblank p2
    cmp #<(p2+$01)
    bcs M3579
    .endif
    asl a
    tay
    lda p3+$01,y
    pha
    lda p3,y
    pha
    .if .not .xmatch({p4}, {*})
    rts
    .endif
M3579:
.endmacro

; ---------------------------------------------------------------------------------------------------------------------
; Comment record, and device information and configuration blocks
; ---------------------------------------------------------------------------------------------------------------------

;; The driver's comment record: $FFFF, the text's length and the text, which SOS.DRIVER keeps apart from the code.
DRIVER_COMMENT:
    .word $FFFF
    .word DRIVER_COMMENT_END - DRIVER_COMMENT - 4
    .byte "Parallel Printer Driver -- "
    .byte "Copyright (C) 1983 by Apple Computer Inc."
DRIVER_COMMENT_END:
    .logicalorg * - (DRIVER_COMMENT_END - DRIVER_COMMENT)

;; The device information block for .PRINTER: the link to the next device's block (none), the entry point, the
;; name's length and the name, the device number, slot (<SLOT>) and unit, the type and subtype, a reserved byte, the
;; block count (none for a character device), the manufacturer and the release. The configuration block's length, 5,
;; follows it.
IDBLK:
    .word $00
    .word LP_MAIN
    .byte $08
    .byte ".PRINTER       "
    .byte $80

;; The card's slot, 1-4.
;; See: <LP_INIT>, <LP_OPEN>
SLOT:
    .byte $01
    .byte $00
    .byte DEVTYPE
    .byte SUBTYPE
    .byte $00
    .word $00
    .word APPLE
    .word RELEASE
    .word $05

;; The bits of the card's input port, <READB>, that say whether the printer is ready. The listing gives the port's bits
;; as 7, power; 6, selected; 5, out of paper; 4, out of ribbon; and 3, check.
;; See: <RDYSTAT>
RDYMASK:
    .byte $60

;; What the bits <RDYMASK> chooses are when the printer is ready: selected, and not out of paper.
RDYSTAT:
    .byte $40

;; The printer's options. Bit 7: send each byte inverted, for a printer with inverted data lines; 6: the printer adds
;; a line feed to each carriage return, so <LP_WRITE> is to drop a line feed that follows one, which this release gets
;; wrong.
PROPTNS:
    .byte $00

;; The settings of the card's control register, <CTRLREG>, for the printer: the strobe's and the acknowledge's
;; polarity, and the strobe's width. Bits 7, 6 and 4 are ignored.
;; See: <CNTL00>
CTRLVAL:
    .byte $00

;; How long <LP_INTR> waits for the printer to acknowledge a byte before it leaves that to the interrupt: one less
;; than the times it looks. From $81 up it looks once.
TIMEOUT:
    .byte $64

; ---------------------------------------------------------------------------------------------------------------------
; SOS calls, errors and hardware
; ---------------------------------------------------------------------------------------------------------------------

.include "../../SosEntries.asm"

XREQCODE = $20                      ;; error: the request code is not one the driver takes
XCTLCODE = $21                      ;; error: the control or status code is not one the driver takes
XNOTOPEN = $23                      ;; error: the printer is not open
XNOTAVIL = $24                      ;; error: the printer is already open
XNORESRC = $25                      ;; error: the slot's interrupt belongs to another driver
XBADOP = $26                        ;; error: the operation is not one the device does

;; The bank register: which bank of memory is at $2000-$9FFF.
B_REG = $FFEF

;; The environment register. Bit 7 set runs the machine at 1 MHz, which the card needs for a strobe.
E_REG = $FFDF

;; The interrupt flags of the 6522 that has the slots' interrupts. Writing 2 clears the one for any slot.
ANYSLOT = $FFDD

; The card's registers, for slot 0: each is indexed by the slot times 16 (DEVOFF).
PORTA = $C080                       ;; the card's output port: the byte for the printer
PORTB = $C081                       ;; the card's other output port, which the driver does not use
READB = $C083                       ;; the card's input port: the printer's status, as <RDYMASK> describes
STROBE = $C082                      ;; writing here strobes the printer
DATARDY = $C085                     ;; writing here starts the card's other handshake, which the driver does not use
CLEAR = $C087                       ;; writing here turns off the strobe that a write to <PORTA> can make by itself

;; The card's status register. Bit 7: the printer has acknowledged a byte, since the last strobe; 6: the same for the
;; card's other handshake; 0: the acknowledge line as it is.
STATUS = $C084

;; The card's control register. Bit 7: interrupt when the printer acknowledges; 6: the same for the other handshake;
;; 5: the strobe's polarity; 4: the other handshake's; 3: the acknowledge's; 2-0: the strobe's width, 3 microseconds,
;; with 8 more for bit 2, 4 more for bit 1 and 2 less for bit 0.
CTRLREG = $C086

TRUE = $80                          ;; a flag that is on: bit 7 set
FALSE = $00                         ;; a flag that is off
ASC_LF = Ascii::LF                  ;; line feed
ASC_CR = Ascii::CR                  ;; carriage return
BITON7 = $80                        ;; bit 7 alone
BITOFF7 = $7F                       ;; every bit but 7

; ---------------------------------------------------------------------------------------------------------------------
; SOS's driver parameters
; ---------------------------------------------------------------------------------------------------------------------

;; Where SOS puts a request's parameters for its driver.
SOSINT = $C0

REQCODE = SOSINT+$00                ;; the request code
BUFFER = SOSINT+$02                 ;; write: the caller's buffer, an extended address
REQCNT = SOSINT+$04                 ;; write: the number of bytes
CTLSTAT = SOSINT+$02                ;; status and control: the code
CSLIST = SOSINT+$03                 ;; status and control: the caller's list, an extended address

; ---------------------------------------------------------------------------------------------------------------------
; The driver's variables
; ---------------------------------------------------------------------------------------------------------------------

;; Bit 7 set while the printer is open.
OPENFLG:
    .byte FALSE

;; Bit 7 set when the last byte written passed <LP_WRITE>'s test for a carriage return, while <PROPTNS> asks for one.
;; The test is wrong in this release.
CRFLAG:
    .byte FALSE

;; What each byte is exclusive-ORed with on its way out: $FF when <PROPTNS> asks for inverted data, or 0.
INVERT:
    .byte $00

;; The slot times 16, the index of the card's registers.
DEVOFF:
    .byte $00

;; What the card's control register was last given.
CTRLWRD:
    .byte $00

;; What the consumer, <LP_INTR>, waits for: <IDLE>, <WT_ACK> or <WT_RDY>.
CSTATE:
    .byte $00

IDLE = $00                          ;; the consumer waits for bytes to send
WT_ACK = $80                        ;; the consumer sent a byte, and waits for the printer to acknowledge it
WT_RDY = $C0                        ;; the consumer strobed a byte when the printer was not ready, and will again

;; The number of bytes in the buffer, up to 255.
BUFCNT:
    .byte $00

;; Where the next byte written goes in the buffer.
PRODPTR:
    .byte $00

;; Where the next byte to send is in the buffer.
CSMRPTR:
    .byte $00

;; The output ring buffer: a whole page long, so its indexes wrap by themselves, though it holds 255 bytes at most.
;; Apple's copyright is in it until output overwrites it.
LOCBUF:
    .byte "Copyright (C) 1983 by Apple Computer Inc."
    .res LOCBUF+$0100-*, $00

;; The address of <SIR_NUM>, for <ALLOCSIR> and <DEALCSIR>.
SIR_TBL:
    .word SIR_NUM

;; The interrupt resource the driver claims, the slot's: its number, $11-$14, which <LP_OPEN> sets; a byte SOS sets;
;; and its handler, <LP_INTR>, in the bank <INTR_BANK> holds.
SIR_NUM:
    .byte $00
    .byte $00
    .word LP_INTR

;; The bank the interrupt handler runs in, the bank the driver was loaded in.
INTR_BANK:
    .byte $00

;; The length of the resource's entry.
SIR_CNT = *-SIR_NUM

; ---------------------------------------------------------------------------------------------------------------------
; Requests
; ---------------------------------------------------------------------------------------------------------------------

;; The driver's entry point: carries out the request in <REQCODE>.
;; In: REQCODE = the request, with its parameters at <SOSINT>
;; Errors: XREQCODE = a request the driver does not take, XNOTOPEN = the printer is not open
;; See: <LP_TBL>
LP_MAIN:
    SWITCH REQCODE, $08, LP_TBL

;; Ends the request with <XREQCODE>.
BADREQ:
    lda #<XREQCODE
    jsr SYSERR

;; Ends the request with <XNOTOPEN>.
NOTOPEN:
    lda #<XNOTOPEN
    jsr SYSERR

;; Each request's routine, less one, by request code: read, write, status, control, two that are refused, open, close
;; and initialize.
LP_TBL:
    .word LP_READ-$01
    .word LP_WRITE-$01
    .word LP_STAT-$01
    .word LP_CNTL-$01
    .word BADREQ-$01
    .word BADREQ-$01
    .word LP_OPEN-$01
    .word LP_CLOSE-$01
    .word LP_INIT-$01

;; Initialize: checks that the slot is 1-4, when SOS starts.
;;
;; Apple's listing says that SOS marks the device inactive when it is not, but SOS 1.3 ignores the answer, so the
;; device can be opened all the same.
;; Out: carry = set when it is not
;; Uses: Y
LP_INIT:
    ldy a:SLOT
    dey
    cpy #$04
    rts

;; Open: claims the slot's interrupt and sets the card up.
;; Errors: XNOTAVIL = the printer is already open, XNORESRC = another driver has the slot's interrupt
;; Uses: A, X, Y
;; See: <CNTL00>
LP_OPEN:
    bit a:OPENFLG
    bpl @L010
    lda #<XNOTAVIL
    jsr SYSERR
@L010:
    lda a:SLOT
    ora #$10                        ; resource $11 is slot 1's interrupt
    sta a:SIR_NUM
    asl a                           ; the slot times 16: the $10 shifts out
    asl a
    asl a
    asl a
    sta a:DEVOFF
    lda B_REG
    and #$0F
    sta a:INTR_BANK
    lda #<SIR_CNT
    ldx a:SIR_TBL
    ldy a:SIR_TBL+$01
    jsr ALLOCSIR
    bcc @L020
    lda #<XNORESRC
    jsr SYSERR
@L020:
    lda #<IDLE
    sta a:CSTATE
    jsr CNTL00
    lda #<TRUE
    sta a:OPENFLG
    rts

;; Close: waits for output to finish, resets the card and gives the interrupt back.
;;
;; There is no limit to the wait, so a close with output still to finish waits until the printer takes it.
;; Errors: XNOTOPEN = the printer is not open
;; Uses: A, X, Y
;; See: <CNTL00>
LP_CLOSE:
    asl a:OPENFLG                   ; carry = whether it was open; it is closed now
    bcs @L010
    jmp NOTOPEN
@L010:
    jsr CNTL00
    lda #<SIR_CNT
    ldx a:SIR_TBL
    ldy a:SIR_TBL+$01
    jsr DEALCSIR
    rts

;; Read: refused, since the printer only writes.
;; Errors: XNOTOPEN = the printer is not open, XBADOP = the printer is open
LP_READ:
    bit a:OPENFLG
    bmi @L010
    jmp NOTOPEN
@L010:
    lda #<XBADOP
    jsr SYSERR

;; Write: puts the caller's bytes in the buffer and has them sent.
;;
;; When the buffer is full it runs the consumer (<PRIME>) until there is room, and it runs it once more at the end. The
;; count is inverted first, so that counting it up to zero ends the loop. The caller's pointer moves back by $80 pages
;; into the next bank when it passes page $FF.
;;
;; With the automatic line feed option (<PROPTNS>), a line feed after a carriage return should be dropped, since the
;; printer makes its own. Release 1.30 gets the test for the carriage return wrong: it compares the byte with what is
;; at $0D in the driver's zero page, not with the number $0D, so it remembers, and drops a line feed after, whatever
;; byte happens to be there. Release 1.31 compares it with the number.
;; In: BUFFER = the caller's buffer, REQCNT = the number of bytes
;; Errors: XNOTOPEN = the printer is not open
;; Uses: A, X, Y, BUFFER, REQCNT
LP_WRITE:
    bit a:OPENFLG
    bmi @L010
    jmp NOTOPEN
@L010:
    lda REQCNT
    eor #$FF
    sta REQCNT
    lda REQCNT+$01
    eor #$FF
    sta REQCNT+$01
@L020:
    inc REQCNT
    bne @L030
    inc REQCNT+$01
    beq @L090                       ; every byte is in the buffer
@L030:
    ldy #$00
    lda (BUFFER),y
    inc BUFFER
    bne @L040
    inc BUFFER+$01
    bne @L040
    ldx #$80
    stx BUFFER+$01
    inc $1401+BUFFER                ; the pointer's bank, in its X-byte
@L040:
    bit a:PROPTNS                   ; V = the automatic line feed option
    bvc @L060
    asl a:CRFLAG
    bcc @L050
    cmp #<ASC_LF
    beq @L020                       ; the printer has made this line feed
@L050:
    cmp ASC_CR                      ; the error: 1.31 has #ASC_CR
    bne @L060
    ror a:CRFLAG                    ; equal, so carry is set
@L060:
    ldx a:PRODPTR
    sta a:LOCBUF,x
@L070:
    ldx a:BUFCNT
    inx
    beq @L080                       ; 255 bytes: full
    inc a:PRODPTR
    inc a:BUFCNT
    jmp @L020
@L080:
    jsr PRIME
    jmp @L070
@L090:
    jsr PRIME
    rts

;; Runs the consumer, <LP_INTR>, and waits while a byte it strobed when the printer was not ready is still to go.
;;
;; That wait has no limit: when the consumer finds the printer off or out of paper, the write, close or reset that
;; called this does not return until the printer is ready again.
;; Out: CSTATE = <IDLE>, with the buffer empty, or <WT_ACK>
;; Uses: A, X, Y
PRIME:
    bit a:CSTATE                    ; V = waiting for the printer to be ready
    bvc @L020
@L010:
    ldy a:DEVOFF
    lda READB,y
    eor a:RDYSTAT
    and a:RDYMASK
    bne @L010
@L020:
    php
    sei
    jsr LP_INTR
    lda E_REG
    and #<BITOFF7                   ; back to 2 MHz: the consumer leaves the machine at 1 MHz
    sta E_REG
    plp
    bit a:CSTATE
    bvs @L010
    rts

; ---------------------------------------------------------------------------------------------------------------------
; The consumer, and the interrupt handler
; ---------------------------------------------------------------------------------------------------------------------

;; The consumer, and the handler of the card's interrupt: sends the bytes in the buffer until it is empty, or until the
;; printer is slow to acknowledge one or is not ready.
;;
;; It is called with interrupts off, turns them on while it works, with the card's own off, and ends with them off
;; again and the machine at 1 MHz. What it does first depends on <CSTATE>:
;;
;; - <IDLE>: sends the next byte.
;; - <WT_ACK>: sends the next byte if the printer has acknowledged the last; otherwise it goes on waiting.
;; - <WT_RDY>: strobes the last byte again if the printer is ready, since it was not when it was first strobed;
;;   otherwise it goes on waiting, and has the card interrupt only if the printer has not acknowledged yet.
;;
;; After a strobe it looks for the acknowledge as often as <TIMEOUT> says, then leaves it to the interrupt.
;; Uses: A, X, Y
;; See: <PRIME>
LP_INTR:
    lda E_REG
    ora #<BITON7                    ; 1 MHz, for the strobe
    sta E_REG
    ldy a:DEVOFF
    lda a:CTRLWRD
    and #<BITOFF7                   ; the card's interrupt off
    sta a:CTRLWRD
    sta CTRLREG,y
    lda #$02
    sta ANYSLOT
    cli
    bit a:CSTATE                    ; N = waiting, V = for the printer to be ready
    bpl @L020
    ldx STATUS,y                    ; N = acknowledged; V is still the state's
    bvc @L010
    lda READB,y
    eor a:RDYSTAT
    and a:RDYMASK
    beq @L030                       ; ready now: strobe the byte again
    txa
    eor #<BITON7                    ; the card's interrupt on, unless the printer has acknowledged
    ldx #<WT_RDY
    bne @L070                       ; always taken
@L010:
    bpl @L050
@L020:
    lda a:BUFCNT
    beq @L080
    ldx a:CSMRPTR
    lda a:LOCBUF,x
    eor a:INVERT
    sta PORTA,y
    dec a:BUFCNT
    inc a:CSMRPTR
@L030:
    sta STROBE,y
    ldx #<WT_RDY
    lda READB,y
    eor a:RDYSTAT
    and a:RDYMASK
    bne @L060
    ldx a:TIMEOUT
@L040:
    lda STATUS,y
    bmi @L020                       ; acknowledged: send the next
    dex
    bpl @L040
@L050:
    ldx #<WT_ACK
@L060:
    lda #<BITON7                    ; the card's interrupt on
@L070:
    sei
    stx a:CSTATE
    and #<BITON7
    ora a:CTRLWRD
    sta a:CTRLWRD
    sta CTRLREG,y
    rts
@L080:
    sei
    ldx #<IDLE
    stx a:CSTATE
    rts

; ---------------------------------------------------------------------------------------------------------------------
; Status and control
; ---------------------------------------------------------------------------------------------------------------------

;; Status: answers the status code in <CTLSTAT>.
;; In: CTLSTAT = the status code, CSLIST = the caller's list
;; Errors: XNOTOPEN = the printer is not open, XCTLCODE = a code above 3
;; Uses: A, X, Y
LP_STAT:
    bit a:OPENFLG
    bmi @L010
    jmp NOTOPEN
@L010:
    ldy #$00
    ldx CTLSTAT
    beq STAT00
    dex
    beq STAT01
    dex
    beq STAT02
    dex
    beq STAT03

;; Ends the request with <XCTLCODE>.
BADCTL:
    lda #<XCTLCODE
    jsr SYSERR

;; Status code 0: does nothing.
STAT00:
    rts

;; Status code 1, the status table: returns a zero byte.
;; In: Y = 0, CSLIST = the list
;; Uses: A
STAT01:
    tya
    sta (CSLIST),y
    rts

;; Status code 2, the newline mode: returns a zero byte, since the driver has none.
;; In: Y = 0, CSLIST = the list
;; Uses: A
STAT02:
    tya
    sta (CSLIST),y
    rts

;; Status code 3, which this driver adds: returns five bytes.
;;
;; The first is the card's input port with each bit 0 where it is as when the printer is ready, <RDYSTAT>'s. The
;; next two are the buffer's size, 255, and the last two the number of bytes in it.
;; In: Y = 0, CSLIST = the list
;; Uses: A, X, Y
STAT03:
    ldx a:DEVOFF
    lda READB,x
    eor a:RDYSTAT
    sta (CSLIST),y
    iny
    lda #$FF
    sta (CSLIST),y
    jsr @L010                       ; the size's high byte
    iny
    lda a:BUFCNT
    sta (CSLIST),y                  ; and falls into the count's
@L010:
    iny
    lda #$00
    sta (CSLIST),y
    rts

;; Control: carries out the control code in <CTLSTAT>.
;; In: CTLSTAT = the control code
;; Errors: XNOTOPEN = the printer is not open, XCTLCODE = a code above 2
;; Uses: A, X, Y
LP_CNTL:
    bit a:OPENFLG
    bmi @L010
    jmp NOTOPEN
@L010:
    ldx CTLSTAT
    beq CNTL00
    dex
    beq CNTL01
    dex
    beq CNTL02
    jmp BADCTL

;; Control code 0: waits for output to finish, then empties the buffer and sets the card up from the configuration
;; block, with its interrupts off.
;; Uses: A, X, Y
;; See: <PROPTNS>, <CTRLVAL>
CNTL00:
    bit a:CSTATE
    bpl @L020
@L010:
    jsr PRIME
    bit a:CSTATE
    bmi @L010
@L020:
    lda #$00
    sta a:BUFCNT
    sta a:PRODPTR
    sta a:CSMRPTR
    sta a:CRFLAG
    bit a:PROPTNS                   ; N = invert the data
    bpl @L030
    lda #$FF
@L030:
    sta a:INVERT
    php
    sei
    ldy a:DEVOFF
    lda a:CTRLVAL
    and #$2F
    sta a:CTRLWRD
    sta CTRLREG,y
    sta CLEAR,y
    plp
    rts

;; Control code 1: does nothing.
CNTL01:
    rts

;; Control code 2: does nothing.
CNTL02:
    rts
