; retrocore: style=strict
;; Slots 1 and 2's ROM pages ($C100-$C2FF): their entries, which programs call in bank $00, and more of the serial
;; firmware, which runs in bank $FF.
;;
;; In ROM 03 either port can be AppleTalk's, so each page has the network's entries at $Cn96, as slot 7's has. The calls
;; that they replace are at $0DFA.

;; Slot 1's page, the printer port's.
.scope PrinterSlot

;; The page.
PAGE = PRINTER_PORT

.include "PortPage.asm"

.endscope

.if ROM_VERSION != 0
;; Reads the serial chip's register 0 for a port, or has the network give the same bits.
;; In: X = the port's page
;; Out: A = the bits
;; Out: Y = the port's chip
.proc ReadStatus
    lda l:FIRMWARE_BANK + PortChips - PORT_BASE,x
    tay
    lda NetworkFlag,x
    bpl FromChip
    jsl NetworkStatusVector
    rts

    ;; The chip's.
    FromChip:
    lda SccControl,y
    rts
.endproc
.endif

.if ROM_VERSION = 3
    .res $C196 - *, 0

.scope PrinterNetwork
.include "../Apple2gsSlots/NetworkEntries.asm"
.include "../Apple2gsSlots/NetworkStart.asm"

    ; Unused, and two bytes that nothing in the ROM reads.
    .res $FE - <*, 0
    .byte $20, $10
.endscope
.else
.include "SendQueue.asm"

    ; Unused.
.if ROM_VERSION = 0
    .res $C1FF - *, 0
    .byte $10
.else
    .byte 0, 0, $10, $10
.endif
.endif

;; Slot 2's page, the modem port's.
.scope ModemSlot

;; The page.
PAGE = MODEM_PORT

.include "PortPage.asm"

.endscope

.if ROM_VERSION != 0
;; Gives the serial chip the port's registers, and turns the interrupts on again when the port has buffers.
;; In: X = the port's page
;; In: Y = the port's chip
;; Uses: A, X
.proc UpdatePort
    phx
    jsr ProgramPort
    plx
    lda FlowModes,x
    bit #FLOW_BUFFERED
    beq Return
    jsr EnableInterrupts

    ;; Returns.
    Return:
    rts
.endproc
.endif

.if ROM_VERSION = 3
    .res $C296 - *, 0

.scope ModemNetwork
.include "../Apple2gsSlots/NetworkEntries.asm"
.include "../Apple2gsSlots/NetworkStart.asm"

    ; Unused, and two bytes that nothing in the ROM reads.
    .res $FE - <*, 0
    .byte $20, $10
.endscope
.else
.include "PortCalls.asm"

    ; Unused.
.if ROM_VERSION = 0
    .res $C2FF - *, 0
    .byte $10
.else
    .byte 0, 0, 0, 0, 0, 0, 0, $10, $10
.endif
.endif
