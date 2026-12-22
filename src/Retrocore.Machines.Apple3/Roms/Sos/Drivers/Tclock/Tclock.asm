;; SOS .TCLOCK DRIVER 1.30
;;
;; Apple's SOS character device driver for a Thunderclock Plus, Thunderware's clock card, in a slot. SOS loads it from
;; SOS.DRIVER and calls it through the entry point in its device information block, <TC_MAIN>, with the request in SOS's
;; driver parameters at $C0-$C9.
;;
;; The time is a line of text, 12 bytes with its carriage return:
;;
;;     MMDDWHHMMSS
;;
;; - the month, 01-12, and the day of the month;
;; - the day of the week, 1-7 with 1 for Sunday, one more than the clock chip has;
;; - the hour, 00-23, the minute and the second.
;;
;; A read (<TC_READ>) returns one such line after another, however many bytes each call asks for, and reads the clock at
;; the start of each. A write (<TC_WRITE>) of the same line sets the clock. The card doesn't keep the year.
;;
;; Requests (see <TC_TBL>):
;;
;; - 0, read, and 1, write.
;; - 2, status (<TC_STAT>), and 3, control (<TC_CNTL>): codes 0-2, which are SOS's: reset, the newline mode with its
;;   length first, and the newline mode.
;; - 6, open (<TC_OPEN>), and 7, close (<TC_CLOSE>): claim the slot and give it back.
;; - 8, initialize (<TC_INIT>): checks the slot's number.
;; - 4 and 5 are refused as bad requests.
;;
;; The clock is an NEC uPD1990C chip that shifts its 40 bits in and out one at a time, through the card's one register,
;; <CREG>. The Thunderclock Plus User's Guide lists the register's bits, some of the chip's commands and a program that
;; reads the chip the same way (appendix E).
;;
;; The slot is what the System Configuration Program can change. This source has $FF, no slot, as Apple's driver file
;; for that program, TCLOCK.DRIVER, does, for it to set.
;;
;; No listing of Apple's is known, so the names are ours, after the ones in Apple's other drivers.
;;
;; Maintained by hand; SOS driver tests check it assembles byte-identically to Apple's .TCLOCK 1.30.

.cpu Mos6502
.include <ascii.inc>

;; The device type in the device information block: a character device that reads and writes.
DEVTYPE = $7F

;; The device subtype in the device information block.
SUBTYPE = $01

;; The manufacturer in the device information block.
MAKER = $7FFF

;; The driver's release, 1.30, as SOS reports it.
RELEASE = $1300

;; Jumps to the routine a table gives for an index: the table holds each routine's address minus one, and the
;; jump is an RTS to the address it pushes.
;;
;; When the index is out of range the macro falls through to the code after it.
;; Parameters:
;;   index = where the index is
;;   last = the highest index
;;   table = the table of addresses minus one
;; Uses: A, Y
.macro SWITCH index, last, table
    .local OUTSIDE
    lda index
    cmp #<(last+$01)
    bcs OUTSIDE
    asl a
    tay
    lda table+$01,y
    pha
    lda table,y
    pha
    rts
OUTSIDE:
.endmacro

;; Slows the machine to 1 MHz, as the clock chip needs.
;; Uses: A
.macro ONEMEG
    php
    sei
    lda E_REG
    ora #<BITON7
    sta E_REG
    plp
.endmacro

;; Returns the machine to 2 MHz.
;; Uses: A
.macro TWOMEG
    php
    sei
    lda E_REG
    and #<BITOFF7
    sta E_REG
    plp
.endmacro

; ---------------------------------------------------------------------------------------------------------------------
; Comment record and device information block
; ---------------------------------------------------------------------------------------------------------------------

;; The driver's comment record: $FFFF, the text's length and the text, which SOS.DRIVER keeps apart from the code.
DRIVER_COMMENT:
    .word $FFFF
    .word DRIVER_COMMENT_END - DRIVER_COMMENT - 4
    .byte "Thunderclock Driver -- "
    .byte "Copyright (C) 1983 by Apple Computer Inc."
DRIVER_COMMENT_END:
    .logicalorg * - (DRIVER_COMMENT_END - DRIVER_COMMENT)

;; The device information block for .TCLOCK: the link to the next device's block (none), the entry point, the name's
;; length and the name, the flag byte, slot (<SLOT>) and unit, the type and subtype, a reserved byte, the block
;; count (none for a character device), the manufacturer and the release. The configuration block's length, 0, follows
;; it.
IDBLK:
    .word $00
    .word TC_MAIN
    .byte $07
    .byte ".TCLOCK        "
    .byte $80

;; The card's slot, 1-4; $FF, no slot, until the System Configuration Program sets it.
;; See: <TC_INIT>
SLOT:
    .byte $FF
    .byte $00
    .byte DEVTYPE
    .byte SUBTYPE
    .byte $00
    .word $00
    .word MAKER
    .word RELEASE
    .word $00

; ---------------------------------------------------------------------------------------------------------------------
; SOS calls, errors and hardware
; ---------------------------------------------------------------------------------------------------------------------

.include "../../SosEntries.asm"

XREQCODE = $20                      ;; error: the request code is not one the driver takes
XCTLCODE = $21                      ;; error: the control or status code is not one the driver takes
XCTLPARM = $22                      ;; error: the control or status list is the wrong length
XNOTOPEN = $23                      ;; error: the clock is not open
XNOTAVIL = $24                      ;; error: the clock is already open
XNORESRC = $25                      ;; error: the slot belongs to another driver

;; The environment register. Bit 7 set runs the machine at 1 MHz.
E_REG = $FFDF

;; The card's register, for slot 0: it is indexed by the slot times 16 (<DEVOFF>). Written, it drives the clock chip:
;; bit 0, the data; 1, the shift clock; 2, the strobe that gives it the command; 3-5, the command. Bit 6, which the
;; driver leaves off, turns the card's interrupts on. Read, bit 7 is the chip's data.
;; See: <CLKCMD>, <CLKNIB>
CREG = $C080

CLOCK = $02                         ;; <CREG>: the shift clock
STROBE = $04                        ;; <CREG>: the command strobe
CMDBITS = $38                       ;; <CREG>: the command
C_HOLD = $00                        ;; command: hold the shift register
C_SHIFT = $08                       ;; command: let the clock shift the register
C_SET = $10                         ;; command: set the time from the shift register
C_READ = $18                        ;; command: copy the time to the shift register
C_64HZ = $20                        ;; command: 64 timing pulses a second, which only the card's interrupts use

;; The bits the driver adds to a digit to make its ASCII code.
DIGIT = $30

TRUE = $80                          ;; a flag that is on: bit 7 set
FALSE = $00                         ;; a flag that is off
ASC_CR = Ascii::CR                  ;; carriage return
BITON7 = $80                        ;; bit 7 alone
BITOFF7 = $7F                       ;; every bit but 7

; ---------------------------------------------------------------------------------------------------------------------
; SOS's driver parameters, and the driver's zero page
; ---------------------------------------------------------------------------------------------------------------------

;; Where SOS puts a request's parameters for its driver.
SOSINT = $C0

REQCODE = SOSINT+$00                ;; the request code
BUFFER = SOSINT+$02                 ;; read and write: the caller's buffer, an extended address
REQCNT = SOSINT+$04                 ;; read and write: the number of bytes
CTLSTAT = SOSINT+$02                ;; status and control: the code
CSLIST = SOSINT+$03                 ;; status and control: the caller's list, an extended address
BREAD = SOSINT+$08                  ;; read: where the caller wants the number of bytes read, an extended address

COUNT = $D0                         ;; read and write: the bytes done so far, two bytes
SHIFT = $D2                         ;; <CLKNIB>: the four bits going out, and those coming in
SAVEX = $D3                         ;; <CLKNIB>: the caller's X

;; The clock's ten digits as the chip holds them, four bits each, the last to shift first: the month, 1-12 in one
;; digit; the day of the week, 0-6 from Sunday; the day of the month; the hour; the minute; and the second.
;; See: <GETTIME>, <SETTIME>
NIBBLES = $D4

; ---------------------------------------------------------------------------------------------------------------------
; The driver's variables
; ---------------------------------------------------------------------------------------------------------------------

;; The address of <SIR_NUM>, for <ALLOCSIR> and <DEALCSIR>.
SIR_TBL:
    .word SIR_NUM

;; The resource the driver claims, the slot: its number, $11-$14, which <TC_INIT> sets; a byte SOS sets; and the
;; address and bank of its interrupt handler, none, since the driver doesn't use the card's interrupts.
SIR_NUM:
    .byte $10
    .byte $00
    .word $00
    .byte $00

;; The length of the resource's entry.
SIR_CNT = *-SIR_NUM

;; Bit 7 set while the clock is open.
OPENFLG:
    .byte FALSE

;; The slot times 16, the index of <CREG>.
DEVOFF:
    .byte $00

;; Where the next byte read comes from in <RDLINE>; 0 to read the clock first.
RDINDEX:
    .byte $00

;; The time read, as text with its carriage return.
RDLINE:
    .res $0C, $00

;; The number of bytes in <RDLINE>.
LINESIZE = *-RDLINE

;; How many digits <WRLINE> has.
WRINDEX:
    .byte $00

;; The time written, as text without its carriage return.
WRLINE:
    .res $0B, $00

;; The number of bytes in <WRLINE>.
DIGITS = *-WRLINE

;; Bit 7 set when a read ends after the newline character, <NEWLINE>.
NLFLAG:
    .byte FALSE

;; The newline character.
NEWLINE:
    .byte ASC_CR

; ---------------------------------------------------------------------------------------------------------------------
; Requests
; ---------------------------------------------------------------------------------------------------------------------

;; The driver's entry point: carries out the request in <REQCODE>.
;; In: REQCODE = the request, with its parameters at <SOSINT>
;; Errors: XREQCODE = a request the driver does not take, XNOTOPEN = the clock is not open
;; See: <TC_TBL>
TC_MAIN:
    SWITCH REQCODE, $08, TC_TBL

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
TC_TBL:
    .word TC_READ-$01
    .word TC_WRITE-$01
    .word TC_STAT-$01
    .word TC_CNTL-$01
    .word BADREQ-$01
    .word BADREQ-$01
    .word TC_OPEN-$01
    .word TC_CLOSE-$01
    .word TC_INIT-$01

;; Initialize: checks that the slot is 1-4, when SOS starts, and works out what depends on it.
;;
;; SOS 1.3 ignores the answer, so without a slot the device can be opened all the same.
;; Out: carry = set when it is not
;; Uses: A
TC_INIT:
    sec
    lda a:SLOT
    beq @L010
    cmp #$05
    bcs @L010
    ora #$10                        ; resource $11 is slot 1's
    sta a:SIR_NUM
    lda a:SLOT
    asl a                           ; the slot times 16
    asl a
    asl a
    asl a
    sta a:DEVOFF
    lda #<FALSE
    sta a:OPENFLG
    clc
@L010:
    rts

;; Open: claims the slot and resets the driver.
;;
;; It returns with the machine at 1 MHz.
;; Errors: XNOTAVIL = the clock is already open, XNORESRC = another driver has the slot
;; Uses: A, X, Y
;; See: <CNTL00>
TC_OPEN:
    bit a:OPENFLG
    bpl @L020
    lda #<XNOTAVIL
    jsr SYSERR
@L010:
    lda #<XNORESRC
    jsr SYSERR
@L020:
    lda #<SIR_CNT
    ldx a:SIR_TBL
    ldy a:SIR_TBL+$01
    jsr ALLOCSIR
    bcs @L010
    ONEMEG
    lda #<C_64HZ
    jsr CLKCMD
    jsr CNTL00
    lda #<TRUE
    sta a:OPENFLG
    rts

;; Close: gives the slot back.
;; Errors: XNOTOPEN = the clock is not open
;; Uses: A, X, Y
TC_CLOSE:
    asl a:OPENFLG                   ; carry = whether it was open; it is closed now
    bcs @L010
    jmp NOTOPEN
@L010:
    lda #<SIR_CNT
    ldx a:SIR_TBL
    ldy a:SIR_TBL+$01
    jsr DEALCSIR
    rts

; ---------------------------------------------------------------------------------------------------------------------
; The clock chip
; ---------------------------------------------------------------------------------------------------------------------

;; Gives the clock chip a command: puts it on the chip's command inputs and pulses the strobe.
;;
;; The strobe is up for more than the 40 microseconds the chip needs when the machine runs at 1 MHz.
;; In: A = the command
;; Uses: A, Y
CLKCMD:
    ldy a:DEVOFF
    and #<CMDBITS
    sta CREG,y
    ora #<STROBE
    sta CREG,y
    jsr DELAY
    eor #<STROBE
    sta CREG,y
    rts

;; Takes 42 cycles, 48 with the call.
;; Keeps: A, X, Y
DELAY:
    jsr @L010
@L010:
    jsr @L020
@L020:
    rts

;; Shifts four bits through the clock chip's register, the lowest first, and returns the four that come out.
;;
;; <CLKCMD> has given the chip <C_SHIFT> before.
;; In: A = the four bits to send, in bits 0-3
;; Out: A = the four bits received
;; Uses: Y, SHIFT, SAVEX
;; Keeps: X
CLKNIB:
    sta SHIFT
    stx SAVEX
    ldx #$04
    ldy a:DEVOFF
@L010:
    lda CREG,y
    asl a                           ; carry = the chip's bit
    lda SHIFT
    and #$01
    ror SHIFT                       ; the chip's bit in at the top
    sta CREG,y
    ora #<CLOCK
    sta CREG,y
    eor #<CLOCK
    sta CREG,y
    dex
    bne @L010
    ldx SAVEX
    lda SHIFT
    lsr a
    lsr a
    lsr a
    lsr a
    rts

;; Reads the clock into <RDLINE>.
;;
;; Each call of <CLKNIB> sends the digit the call before it returned, and the first sends 8. What goes in doesn't
;; matter: <C_READ> copies the time to the chip's register again next time.
;; Uses: A, X, Y, NIBBLES, SHIFT, SAVEX
GETTIME:
    ONEMEG
    lda #<C_READ
    jsr CLKCMD
    lda #<C_SHIFT
    jsr CLKCMD
    ldx #$09
@L010:
    jsr CLKNIB
    sta NIBBLES,x
    dex
    bpl @L010
    lda #<C_HOLD
    jsr CLKCMD
    TWOMEG
    lda #DIGIT
    sta a:RDLINE
    lda NIBBLES
    cmp #$0A
    bcc @L020
    inc a:RDLINE                    ; month 10-12
    sbc #$0A
@L020:
    ora #DIGIT
    sta a:RDLINE+$01
    lda NIBBLES+$02
    ora #DIGIT
    sta a:RDLINE+$02
    lda NIBBLES+$03
    ora #DIGIT
    sta a:RDLINE+$03
    lda NIBBLES+$01
    ora #DIGIT
    sta a:RDLINE+$04
    inc a:RDLINE+$04                ; 1 for Sunday
    ldx #$05
@L030:
    lda NIBBLES+$04,x
    ora #DIGIT
    sta a:RDLINE+$05,x
    dex
    bpl @L030
    lda #<ASC_CR
    sta a:RDLINE+$0B
    rts

;; Sets the clock from <WRLINE>.
;;
;; It doesn't check the numbers. <CLKNIB> sends only the low four bits of each digit, so most need no conversion.
;; Uses: A, X, Y, NIBBLES, SHIFT, SAVEX
SETTIME:
    ldx #$05
@L010:
    lda a:WRLINE+$05,x
    sta NIBBLES+$04,x
    dex
    bpl @L010
    ldx a:WRLINE+$04
    dex                             ; 0 for Sunday
    stx NIBBLES+$01
    lda a:WRLINE+$02
    sta NIBBLES+$02
    lda a:WRLINE+$03
    sta NIBBLES+$03
    lda a:WRLINE
    cmp #'1'                        ; carry = month 10-12
    lda a:WRLINE+$01
    and #$0F
    bcc @L020
    adc #$09                        ; and carry: 10
@L020:
    sta NIBBLES
    ONEMEG
    lda #<C_SHIFT
    jsr CLKCMD
    ldx #$09
@L030:
    lda NIBBLES,x
    jsr CLKNIB
    dex
    bpl @L030
    lda #<C_SET
    jsr CLKCMD
    lda #<C_HOLD
    jsr CLKCMD
    TWOMEG
    rts

; ---------------------------------------------------------------------------------------------------------------------
; Read and write
; ---------------------------------------------------------------------------------------------------------------------

;; Read: returns the time as text, a line of 12 bytes after another.
;;
;; A call goes on from where the last one stopped, so a program can read a line a byte at a time. The clock is read when
;; a line starts. The caller's pointer moves back by $80 pages into the next bank when it passes page $FF. With the
;; newline mode on (<NLFLAG>) the read ends after the newline character.
;; In: BUFFER = the caller's buffer, REQCNT = the number of bytes, BREAD = where to put the number read
;; Errors: XNOTOPEN = the clock is not open
;; Uses: A, X, Y, BUFFER, COUNT
TC_READ:
    bit a:OPENFLG
    bmi @L010
    jmp NOTOPEN
@L010:
    lda #$00
    sta COUNT
    sta COUNT+$01
@L020:
    lda COUNT
    cmp REQCNT
    lda COUNT+$01
    sbc REQCNT+$01
    bcs @L070                       ; every byte asked for
    ldx a:RDINDEX
    bne @L030
    jsr GETTIME
    ldx #$00
@L030:
    lda a:RDLINE,x
    ldy #$00
    sta (BUFFER),y
    inx
    cpx #LINESIZE
    bcc @L040
    ldx #$00
@L040:
    stx a:RDINDEX
    inc COUNT
    bne @L050
    inc COUNT+$01
@L050:
    inc BUFFER
    bne @L060
    inc BUFFER+$01
    bne @L060
    ldy #$80
    sty BUFFER+$01
    inc $1401+BUFFER                ; the pointer's bank, in its X-byte
@L060:
    bit a:NLFLAG
    bpl @L020
    cmp a:NEWLINE
    bne @L020
@L070:
    ldy #$00
    lda COUNT
    sta (BREAD),y
    iny
    lda COUNT+$01
    sta (BREAD),y
    rts

;; Write: collects a line of digits, and sets the clock at its carriage return.
;;
;; The line can come in several calls. A carriage return right after 11 digits sets the clock; after fewer it does
;; nothing, and without an error. A byte that isn't a digit, or a twelfth digit, makes the line start again after it.
;; In: BUFFER = the caller's buffer, REQCNT = the number of bytes
;; Errors: XNOTOPEN = the clock is not open
;; Uses: A, X, Y, BUFFER, COUNT
;; See: <SETTIME>
TC_WRITE:
    bit a:OPENFLG
    bmi @L010
    jmp NOTOPEN
@L010:
    lda #$00
    sta COUNT
    sta COUNT+$01
@L020:
    lda COUNT
    cmp REQCNT
    lda COUNT+$01
    sbc REQCNT+$01
    bcs @L070
    ldy #$00
    lda (BUFFER),y
    cmp #<ASC_CR
    bne @L030
    ldx a:WRINDEX
    cpx #DIGITS
    bne @L040
    jsr SETTIME
    jmp @L040
@L030:
    cmp #'0'
    bcc @L040
    cmp #'9'+$01
    bcs @L040
    ldx a:WRINDEX
    cpx #DIGITS
    bcs @L040
    sta a:WRLINE,x
    inx
    bne @L050                       ; always taken
@L040:
    ldx #$00
@L050:
    stx a:WRINDEX
    inc COUNT
    bne @L060
    inc COUNT+$01
@L060:
    inc BUFFER
    bne @L020
    inc BUFFER+$01
    bne @L020
    ldy #$80
    sty BUFFER+$01
    inc $1401+BUFFER                ; the pointer's bank, in its X-byte
    bne @L020                       ; always taken
@L070:
    rts

; ---------------------------------------------------------------------------------------------------------------------
; Status and control
; ---------------------------------------------------------------------------------------------------------------------

;; Status: answers the status code in <CTLSTAT>.
;; In: CTLSTAT = the status code, CSLIST = the caller's list
;; Errors:
;;   XNOTOPEN = the clock is not open
;;   XCTLCODE = a code above 2
;;   XCTLPARM = code 1's list has room for less than 2 bytes
;; Uses: A, X, Y
;; See: <STATTBL>
TC_STAT:
    bit a:OPENFLG
    bmi @L010
    jmp NOTOPEN
@L010:
    SWITCH CTLSTAT, $02, STATTBL

;; Ends the request with <XCTLCODE>.
BADCTL:
    lda #<XCTLCODE
    jsr SYSERR

;; Each status code's routine, less one.
STATTBL:
    .word STAT00-$01
    .word STAT01-$01
    .word STAT02-$01

;; Status code 0: does nothing.
STAT00:
    rts

;; Status code 1, the settings a program can save and give back with control code 1: their length, 2, and the two bytes
;; of the newline mode.
;; In: CSLIST = the list, whose first byte is the room it has after that byte
;; Errors: XCTLPARM = the room is less than 2 bytes
;; Uses: A, Y
;; See: <CNTL01>
STAT01:
    ldy #$00
    lda (CSLIST),y
    cmp #$02
    bcs @L010
    lda #<XCTLPARM
    jsr SYSERR
@L010:
    lda #$02
    sta (CSLIST),y
    tay
@L020:
    lda a:NLFLAG-$01,y
    sta (CSLIST),y
    dey
    bne @L020
    rts

;; Status code 2, the newline mode: returns <NLFLAG> and <NEWLINE>.
;; In: CSLIST = the list
;; Uses: A, Y
STAT02:
    ldy #$00
    lda a:NLFLAG
    sta (CSLIST),y
    iny
    lda a:NEWLINE
    sta (CSLIST),y
    rts

;; Control: carries out the control code in <CTLSTAT>.
;; In: CTLSTAT = the control code, CSLIST = the caller's list
;; Errors:
;;   XNOTOPEN = the clock is not open
;;   XCTLCODE = a code above 2
;;   XCTLPARM = code 1's list has a length other than 2
;; Uses: A, X, Y
;; See: <CNTLTBL>
TC_CNTL:
    bit a:OPENFLG
    bmi @L010
    jmp NOTOPEN
@L010:
    SWITCH CTLSTAT, $02, CNTLTBL
    jmp BADCTL

;; Each control code's routine, less one.
CNTLTBL:
    .word CNTL00-$01
    .word CNTL01-$01
    .word CNTL02-$01

;; Control code 0, reset: turns the newline mode off and starts both lines again. It leaves the newline character.
;; Uses: A
CNTL00:
    lda #$00
    sta a:NLFLAG
    sta a:RDINDEX
    sta a:WRINDEX
    rts

;; Control code 1: gives back the settings status code 1 returned.
;; In: CSLIST = the list: its length, 2, and the two bytes of the newline mode
;; Errors: XCTLPARM = the length is not 2
;; Uses: A, Y
;; See: <STAT01>
CNTL01:
    ldy #$00
    lda (CSLIST),y
    cmp #$02
    beq @L010
    lda #<XCTLPARM
    jsr SYSERR
@L010:
    tay
@L020:
    lda (CSLIST),y
    dey
    sta a:NLFLAG,y
    bne @L020
    rts

;; Control code 2: sets the newline mode, from a byte whose bit 7 turns it on and the newline character.
;; In: CSLIST = the list
;; Uses: A, Y
CNTL02:
    ldy #$00
    lda (CSLIST),y
    and #<BITON7
    sta a:NLFLAG
    iny
    lda (CSLIST),y
    sta a:NEWLINE
    rts
