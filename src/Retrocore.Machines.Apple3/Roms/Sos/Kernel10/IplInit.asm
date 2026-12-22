
; ---------------------------------------------------------------------------------------------------------------------
; SOS 1.0's initialization of the interrupt system, which IPL includes at its end. Later releases have it in Init.asm,
; whose names these are.
; ---------------------------------------------------------------------------------------------------------------------

TRUE = $80                          ;; a true flag: bit 7 set
D_DDRB = $FFD2                      ;; the D 6522's port B direction register
D_DDRA = $FFD3                      ;; the D 6522's port A direction register
D_ACR = $FFDB                       ;; the D 6522's auxiliary control register
D_PCR = $FFDC                       ;; the D 6522's peripheral control register
E_DDRB = $FFE2                      ;; the E 6522's port B direction register
E_DDRA = $FFE3                      ;; the E 6522's port A direction register
E_ACR = $FFEB                       ;; the E 6522's auxiliary control register
E_PCR = $FFEC                       ;; the E 6522's peripheral control register

;; Sets up the interrupt system: masks interrupts, sets up the 6522s and the ACIA, and clears the SIR table.
;;
;; The 6522s' interrupts are all disabled except the D 6522's CA1. The E 6522's port B (the sound port) is set to
;; $FF, and graphics scrolling, character set loading, ENSEL and ENSIO are switched off or to input. SIR $0A is
;; marked taken so no driver can claim it. The RAM vectors at $FFFA-$FFFF (NMI, reset, IRQ) and the JMPs at
;; $FFCA-$FFCF are pointed at SOS's handlers.
;; Out:   interrupt = set (masked)
;; Uses:  A, X, Y
;; See:   <NMI_RCVR>, <IRQ_RCVR>, <COLDSTRT>, <SIRTABLE>
INT_INIT:
    sei
    ldx Z_REG
    lda #$00
    sta Z_REG
    lda #ZPGSTART
    sta $FF
    stx Z_REG
    lda E_REG
    pha
    ora #BITON6                     ; I/O
    sta E_REG
    sta ACIASTAT
    lda #$FF
    sta D_DDRB
    sta D_DDRA
    lda #$00
    sta D_ACR
    lda #$76
    sta D_PCR
    lda #$7F
    sta D_IFR
    sta D_IER
    lda #$82
    sta D_IER
    lda #$3F
    sta E_DDRB
    lda #$0F
    sta E_DDRA
    lda #$00
    sta E_ACR
    lda #$62                        ; the clock interrupts on its falling edge
    sta E_PCR
    lda #$7F
    sta E_IFR
    sta E_IER
    lda #$FF
    sta E_IORB
    bit a:$C0D8                     ; no graphics scrolling
    bit a:$C0DA                     ; no character set loading
    bit a:$C0DC                     ; ENSEL off
    bit a:$C0DE                     ; ENSIO for input
    pla
    sta E_REG
    lda #FALSE
    sta NMIFLAG
    ldy #SIRTBLSIZ-1
INTI010:
    sta SIRTABLE,y
    dey
    bpl INTI010
    lda #TRUE
    sta SIRTABLE+$0A
    ldx #$05
INTI020:
    lda RAMVECT,x
    sta a:$FFFA,x
    lda RAMJMPS,x
    sta a:$FFCA,x
    dex
    bpl INTI020
    rts

;; The NMI, reset and IRQ vectors <INT_INIT> copies to $FFFA-$FFFF.
RAMVECT:
    .word NMI_RCVR
    .word COLDSTRT
    .word IRQ_RCVR

;; The JMPs to the NMI and IRQ handlers that <INT_INIT> copies to $FFCA-$FFCF.
RAMJMPS:
    jmp NMI_RCVR
    jmp IRQ_RCVR

;; Empties the event queue: clears every entry and links all but the first into the free list.
;;
;; The first entry, at offset 0, heads the list of queued events, which starts empty.
;; Uses:  A, X, Y
;; See:   <EV_QUEUE>, <QUEEVENT>
EVQ_INIT:
    ldy #EVQ_LEN
    lda #$00
EVQI010:
    sta EV_QUEUE-1,y
    dey
    bne EVQI010
    ldx #EVQ_CNT-2
    lda #EVQ_SIZ
    sta EVQ_FREE
EVQI020:
    tay
    clc
    adc #EVQ_SIZ
    sta EVQ_LINK,y
    dex
    bne EVQI020
    rts
