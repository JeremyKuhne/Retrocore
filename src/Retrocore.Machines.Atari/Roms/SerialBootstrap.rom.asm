; retrocore: style=strict
;; THE 850 INTERFACE MODULE'S BOOTSTRAP
;;
;; Our own program, written from the documents, for no dump of the module's ROM is at hand: what the 850 sends when the
;; computer boots from it, posing as disk drive 1, or when a program such as DOS 2.0S's AUTORUN.SYS asks for it. Both
;; load it at $0500 and call <Start>, as the boot header lets them.
;;
;; It has the module send the handler for R1: to R4:, SerialHandler.rom.asm, to the bottom of free memory, moves the
;; addresses in it to where it is, and puts it in the chain of programs SYSTEM RESET initializes (850 Technical Manual,
;; section 3, "How the Interface Module Interacts With the System"). The caller then jumps through <DOSINI>, which
;; starts the handler. The emulator writes the size of what the module sends into <Length>.

.rom Retrocore.Machines.Atari.SerialBootstrap, $0500, $100
.cpu Mos6502
.export Length, HandlerSize

.include "OsEquates.asm"
.include "OsEntries.asm"
.include "Interface850/Equates.asm"

;; The disk sectors the bootstrap takes.
SECTORS = 2

;; The seconds to wait for the handler.
TIMEOUT = 10

;; The address being moved, in CIO's own zero page, which is free between its calls (2 bytes).
Target = ICBALZ

;; The place in the table of addresses (2 bytes).
Table = ICPTLZ

    ; The boot header (OS User's Manual, chapter 10): no flags, the sectors, the load address, and DOSINI.
    .byte 0
    .byte SECTORS
    .word $0500
    .word Nothing

;; Loads the handler and links it in.
;; Out: carry = set when the module doesn't send it
.proc Start
    ; The handler goes to the bottom of free memory.
    lda #PORTS_DEVICE
    sta DDEVIC
    lda #1
    sta DUNIT
    lda #ModuleCommand::DOWNLOAD
    sta DCOMND
    lda #DATA_IN
    sta DSTATS
    lda MEMLO
    sta DBUFLO
    lda MEMLO + 1
    sta DBUFHI
    lda #TIMEOUT
    sta DTIMLO
    lda Length
    sta DBYTLO
    lda Length + 1
    sta DBYTHI
    lda #0
    sta DAUX1
    sta DAUX2
    jsr SIOV
    tya
    bpl Received
    sec
    rts
    Received:

    ; The table of addresses follows the handler.
    clc
    lda MEMLO
    adc HandlerSize
    sta Table
    lda MEMLO + 1
    adc HandlerSize + 1
    sta Table + 1

    ; Each byte of the table is a distance from the last address, the first from the byte before the handler, and 0
    ; ends it.
    lda MEMLO
    sta Target
    lda MEMLO + 1
    sta Target + 1
    lda Target
    bne DecrementLow
    dec Target + 1
    DecrementLow:
    dec Target

    NextAddress:
    ldy #0
    lda (Table),y
    beq Moved
    inc Table
    bne Advance
    inc Table + 1
    Advance:
    clc
    adc Target
    sta Target
    bcc Relocate
    inc Target + 1

    ; The address counts from the handler's start, until now.
    Relocate:
    clc
    lda (Target),y
    adc MEMLO
    sta (Target),y
    iny
    lda (Target),y
    adc MEMLO + 1
    sta (Target),y
    jmp NextAddress

    ; The handler initializes what DOSINI had before it, which is this program's own when it is the disk that boots.
    Moved:
    lda MEMLO
    sta Target
    lda MEMLO + 1
    sta Target + 1
    lda DOSINI
    cmp #<Nothing
    bne Chain
    lda DOSINI + 1
    cmp #>Nothing
    beq SetInitialize
    Chain:
    ldy #PREVIOUS_OFFSET
    lda DOSINI
    sta (Target),y
    iny
    lda DOSINI + 1
    sta (Target),y

    SetInitialize:
    ldy #INITIALIZE_OFFSET
    lda (Target),y
    sta DOSINI
    iny
    lda (Target),y
    sta DOSINI + 1
    clc
    ; Falls into Nothing.
.endproc

;; Does nothing: the boot header's <DOSINI>, until the handler has its own.
.proc Nothing
    rts
.endproc

;; The bytes the module sends: the handler and the table of addresses after it.
Length:
    .word 0

;; The handler's bytes, which the table of addresses follows.
HandlerSize:
    .word 0
