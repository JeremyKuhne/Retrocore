;; THE FIRST HALF'S IDENTITY, THE INTERRUPTS AND THE VERTICAL BLANK ($C000-$C28F)
;;
;; The identity bytes the start of the ROM carries; INTINV's interrupt set-up; the NMI handler, which tells a display
;; list interrupt from the vertical blank; the IRQ handler, which finds the interrupt's cause among the devices on the
;; parallel bus (not on the 1200XL), POKEY's IRQST bits, the PIA's two interrupt lines and BRK, and jumps through its
;; page-two vector; the vertical blank (SYSVBV), with its exit (XITVBV); and SETVBV, which sets a timer or a vertical
;; blank vector safely.
;;
;; The IRQ handler and SETVBV are the 400's and 800's rev. B's but for the parallel bus and CTRL+F1. The rest changed
;; with the machine: SYSTEM RESET is the 6502's own reset now, not an NMI; joystick ports 3 and 4 are gone, so the
;; vertical blank copies ports 1 and 2 to both pairs of shadows; and the vertical blank watches the cartridge slot, does
;; the editor's fine scrolling and takes the auto-repeat's rate from KEYREP.

; ---------------------------------------------------------------------------------------------------------------------
; Constants for the interrupt handlers
; ---------------------------------------------------------------------------------------------------------------------

; Where the IRQ handler starts its scan of <IRQ_SOURCE_BITS>, and the one source it takes only when enabled.

IRQ_SCAN_FIRST = 6                  ;; serial output needed; serial input ready, entry 7, is tested before the scan
IRQ_SERIAL_DONE_ENTRY = 5           ;; serial output finished, which stays pending while nothing is being sent

IRQ_JUMP = $028C                    ;; the IRQ handler's jump vector, and its place for A while it tests for BRK

; The 6502's status register, as an interrupt pushes it.

CPU_FLAG_BREAK = %00010000          ;; the break flag: set when BRK, not an IRQ, pushed it
CPU_FLAG_INTERRUPT = %00000100      ;; the interrupt flag: set while IRQs are masked

VBLANK_STACKED_P = $0104            ;; with X = S after the NMI handler's pushes, the interrupted code's P is here,X

; The PIA's control registers, as the start-up sets them: CA2 and CB2 outputs held high (the cassette motor off and the
; serial bus's command line not asserted), and the CA1 and CB1 interrupts disabled.

PIA_SELECT_DIRECTION = $38          ;; bit 2 clear: PORTA or PORTB reaches the port's data direction register
PIA_SELECT_PORT = $3C               ;; bit 2 set: PORTA or PORTB reaches the port itself

; The vertical blank's settings.

ATTRACT_NORMAL_MASK = $FE           ;; DRKMSK without attract mode: the colours at full brightness
ATTRACT_DIM_MASK = $F6              ;; DRKMSK in attract mode: bit 3 of each colour's brightness cleared
SKSTAT_KEY_HELD = %00000100         ;; SKSTAT's bit that is 0 while a key is held
CONSOL_SPEAKER = %00001000          ;; CONSOL's speaker bit, written set to leave the speaker at rest
SETVBV_DELAY = 5                    ;; the delay loop's count after WSYNC, to carry SETVBV past the NMI's point

; The keys the auto-repeat leaves alone, as KBCODE gives them; the 1200XL's revision 10 repeats CTRL+F4.

KEY_CONTROL_F1 = $83                ;; CTRL+F1, which turns the keyboard off and on
KEY_CONTROL_F2 = $84                ;; CTRL+F2, which turns the screen off until the next key
KEY_CONTROL_F4 = $94                ;; CTRL+F4, which swaps the two character sets
KEY_CONTROL_1 = $9F                 ;; CTRL+1, which stops and starts the screen's output
KEY_HELP = $11                      ;; HELP, without its SHIFT and CTRL bits
KEY_CODE_MASK = $3F                 ;; a key code without its SHIFT and CTRL bits

IRQ_BREAK_ENTRY = 0                 ;; BREAK's entry in <IRQ_SOURCE_BITS>

FINE_SCROLL_LINES = 8               ;; the scan lines of a text row, and so the steps of a fine scroll

;; Sets up the PIA: port A an input for the joysticks, and port B an output, with every bit 1; the cassette's motor off
;; and the serial bus's command line high.
;; Uses: A
.macro PIA_SET_UP
    lda #PIA_SELECT_PORT            ; set the port's bits before making it an output, so none falls to 0
    sta PBCTL
    lda #PORTB_START
    sta PORTB
    lda #PIA_SELECT_DIRECTION
    sta PACTL
    sta PBCTL
    lda #$00                        ; port A: every line an input, for the joysticks
    sta PORTA
    lda #$FF                        ; port B: every line an output
    sta PORTB
    lda #PIA_SELECT_PORT
    sta PACTL
    sta PBCTL
.endmacro

;; The checksum of the ROM's first half, which <CHECKSUM_ROM_1> compares: the 16-bit sum of the bytes of $C002-$CFFF,
;; the self-test and the floating point package.
ROM_1_CHECKSUM:
    .word ROM_1_SUM

;; The first half's identity: the date (day, month and year, in BCD), an option byte, the part number (two letters and
;; six BCD digits) and the revision, the build's VERSION.
;; See: <ROM_2_IDENTITY>
ROM_1_IDENTITY:
    .byte ROM_DAY, ROM_MONTH, ROM_YEAR
    .byte $00                       ; the option byte
.if OS_1200XL
    .byte "AA", $00, $00, ROM_PART  ; the part number
.else
    .byte "BB", $00, $00, ROM_PART  ; the part number
.endif
    .byte VERSION

;; Sets up the interrupt hardware: enables the vertical blank NMI (and no display list interrupts), and notes whether a
;; cartridge is in, for the vertical blank to watch.
;;
;; INTINV jumps here, at power-up and SYSTEM RESET. <CLEAR_HARDWARE> has set up the PIA already, but for the 1200XL,
;; which does it here.
;; Out: GINTLK = TRIG3, 1 with a cartridge in
;; Uses: A
;; Keeps: X, Y
;; See: <INTINV>, <SYSTEM_VBLANK>
INIT_INTERRUPTS:
    lda #NMI_VBLANK
    sta NMIEN
.if OS_1200XL
    PIA_SET_UP
.endif
    lda TRIG3
    sta GINTLK
    rts

;; The 6502's NMI handler: a display list interrupt goes to VDSLST with nothing pushed; the vertical blank goes to
;; VVBLKI with A, X and Y pushed and decimal mode clear.
;;
;; The XL's RESET key pulls the 6502's reset line, so there is no third cause as on the 400 and 800.
;; Calls: VDSLST, VVBLKI
;; See: <CPU_VECTORS>
NMI_HANDLER:
    bit NMIST
    bpl NMI_HANDLER_VBLANK
    jmp (VDSLST)
NMI_HANDLER_VBLANK:
    cld
    pha
    txa
    pha
    tya
    pha
    sta NMIRES                      ; clear NMIST
    jmp (VVBLKI)

;; The 6502's IRQ handler: clears decimal mode and jumps through VIMIRQ, normally to <IRQ_HANDLER>.
;; Calls: VIMIRQ
;; See: <CPU_VECTORS>
IRQ_ENTRY:
    cld
    jmp (VIMIRQ)

;; The OS's IRQ handler, VIMIRQ's default: finds one pending interrupt, clears it, and jumps through its vector.
;;
;; Serial input ready comes first, as the most urgent. Then, except on the 1200XL, a device on the parallel bus that
;; PDIMSK allows, to VPIRQ, which is entered with X pushed after A, so its handler pulls both. Then the other POKEY
;; interrupts in <IRQ_SOURCE_BITS> from serial output needed down to BREAK, where serial output finished counts only
;; while POKMSK enables it; a POKEY interrupt is cleared by writing IRQEN with its bit clear, then POKMSK again. Then
;; the PIA's CA1 (the serial bus's proceed line, to VPRCED) and CB1 (its interrupt line, to VINTER), each cleared by
;; reading its port. Last, a BRK goes to VBREAK. Each other vector is entered with the interrupted A on the stack, so
;; its handler ends PLA, RTI; with nothing found, the handler returns at once. One interrupt is handled each time, so
;; several pending ones each raise the IRQ again.
;; Calls: VSERIN, VPIRQ (except on the 1200XL), VSEROR, VSEROC, VTIMR1, VTIMR2, VTIMR4, VKEYBD, BRKKY, VPRCED, VINTER,
;; VBREAK
;; See: <IRQ_ENTRY>, <IRQ_SOURCE_BITS>, <IRQ_SOURCE_VECTORS>
IRQ_HANDLER:
    pha
    lda IRQST
    and #IRQ_SERIAL_INPUT
    bne IRQ_HANDLER_SCAN            ; not pending
    lda #IRQ_SERIAL_INPUT ^ $FF     ; clear it
    sta IRQEN
    lda POKMSK
    sta IRQEN
    jmp (VSERIN)
IRQ_HANDLER_SCAN:
    txa
    pha
.if OS_1200XL = 0
    lda PDVREG                      ; a device on the parallel bus with a handler: its bit is set
    and PDIMSK
    beq IRQ_HANDLER_POKEY
    jmp (VPIRQ)
IRQ_HANDLER_POKEY:
.endif
    ldx #IRQ_SCAN_FIRST
IRQ_HANDLER_LOOP:
    lda IRQ_SOURCE_BITS,x
    cpx #IRQ_SERIAL_DONE_ENTRY
    bne IRQ_HANDLER_TEST
    and POKMSK                      ; serial output finished only counts when enabled
    beq IRQ_HANDLER_NEXT
IRQ_HANDLER_TEST:
    bit IRQST
    beq IRQ_HANDLER_FOUND           ; its bit is 0: pending
IRQ_HANDLER_NEXT:
    dex
    bpl IRQ_HANDLER_LOOP
    jmp IRQ_HANDLER_PIA
IRQ_HANDLER_FOUND:
    eor #$FF                        ; clear just this interrupt
    sta IRQEN
    lda POKMSK
    sta IRQEN
    cpx #IRQ_BREAK_ENTRY
    bne IRQ_HANDLER_DISPATCH
    lda KEYDIS                      ; BREAK is ignored while CTRL+F1 has the keyboard off
    bne IRQ_HANDLER_PIA
IRQ_HANDLER_DISPATCH:
    lda IRQ_SOURCE_VECTORS,x
    tax
    lda VDSLST,x
    sta IRQ_JUMP
    lda VDSLST+1,x
    sta IRQ_JUMP+1
    pla
    tax
    jmp (IRQ_JUMP)

;; The BREAK key's handler: notes the key in BRKKEY and clears the start/stop flag, the cursor's inhibit flag and
;; attract mode.
;;
;; It is BRKKY's default, which <IRQ_HANDLER> jumps through, leaving the interrupted A on the stack for this to pull.
;; Out: BRKKEY = 0
;; Uses: SSFLAG, CRSINH, ATRACT
;; See: <IRQ_HANDLER>
BREAK_KEY_HANDLER:
    lda #$00
    sta BRKKEY
    sta SSFLAG
    sta CRSINH
    sta ATRACT
    pla
    rti

IRQ_HANDLER_PIA:
    pla                             ; X back, as the scan found nothing
    tax
    bit PACTL
    bpl IRQ_HANDLER_PORT_B          ; no CA1 interrupt
    lda PORTA                       ; reading the port clears it
    jmp (VPRCED)
IRQ_HANDLER_PORT_B:
    bit PBCTL
    bpl IRQ_HANDLER_BRK             ; no CB1 interrupt
    lda PORTB
    jmp (VINTER)
IRQ_HANDLER_BRK:
    pla                             ; hold A while looking at the stacked P
    sta IRQ_JUMP
    pla
    pha
    and #CPU_FLAG_BREAK
    beq IRQ_HANDLER_RETURN
    lda IRQ_JUMP
    pha
    jmp (VBREAK)
IRQ_HANDLER_RETURN:
    lda IRQ_JUMP                    ; push A back, to share the PLA, RTI below
    pha

;; Returns from an IRQ, pulling the A that the IRQ handler pushed: the default of VPRCED, VINTER, VBREAK, VTIMR1,
;; VTIMR2 and VTIMR4.
IGNORE_IRQ:
    pla

;; Returns from an NMI at once: VDSLST's default.
IGNORE_NMI:
    rti

;; The POKEY interrupts the IRQ handler scans, by IRQST bit, from the last entry down; <IRQ_SOURCE_VECTORS> holds
;; each one's vector.
;;
;; The scan starts at entry 6, since <IRQ_HANDLER> tests serial input ready first, so entry 7 is never read.
;; See: <IRQ_HANDLER>, <IRQ_SOURCE_VECTORS>
IRQ_SOURCE_BITS:
    .byte IRQ_BREAK                 ; 0
    .byte IRQ_KEY                   ; 1
    .byte IRQ_TIMER_4               ; 2
    .byte IRQ_TIMER_2               ; 3
    .byte IRQ_TIMER_1               ; 4
    .byte IRQ_SERIAL_DONE           ; 5
    .byte IRQ_SERIAL_OUTPUT         ; 6
    .byte IRQ_SERIAL_INPUT          ; 7, not scanned

;; The page-two vector of each interrupt in <IRQ_SOURCE_BITS>, as an offset from VDSLST.
;;
;; BREAK goes through BRKKY, which points at <BREAK_KEY_HANDLER>.
;; See: <IRQ_HANDLER>, <IRQ_SOURCE_BITS>
IRQ_SOURCE_VECTORS:
    .byte BRKKY - VDSLST
    .byte VKEYBD - VDSLST
    .byte VTIMR4 - VDSLST
    .byte VTIMR2 - VDSLST
    .byte VTIMR1 - VDSLST
    .byte VSEROC - VDSLST
    .byte VSEROR - VDSLST
    .byte VSERIN - VDSLST

;; Stops the machine, once a cartridge has gone in or come out with the power on: only RESET or the power gets out. The
;; 1200XL and 600XL wait instead, about a fifth of a second with the vertical blank off, and start the machine again
;; themselves.
;; See: <SYSTEM_VBLANK>, <WARM_START>
CARTRIDGE_CHANGED:
.if (VERSION = VERSION_600XL) | OS_1200XL
    lda #$00
    sta NMIEN
    sei
    tax
    tay
CARTRIDGE_CHANGED_DELAY:
    dey
    bne CARTRIDGE_CHANGED_DELAY
    dex
    bne CARTRIDGE_CHANGED_DELAY
    jmp COLD_START
.else
    jmp CARTRIDGE_CHANGED
.endif

;; The OS's vertical blank, VVBLKI's default, which SYSVBV jumps to: counts the clock, runs attract mode and the
;; timers, copies the shadow registers to the hardware and back, repeats keys, and reads the controllers.
;;
;; Stage 1 always runs: RTCLOK counts up, ATRACT counts up each 256 frames, DRKMSK and COLRSH follow attract mode,
;; and system timer 1 counts down, calling through CDTMA1 at zero. Stage 2 is skipped, straight to <EXIT_VBLANK>,
;; during a critical section (CRITIC nonzero) or when the interrupted code had IRQs masked. It reads the light pen,
;; writes the display list, DMA, priority, colour (with attract mode), character set and character control shadows
;; to the hardware, counts system timer 2 (calling through CDTMA2) and timers 3-5 (clearing their
;; flags), counts down the keyboard's debounce, auto-repeats a held key into CH, and reads the joysticks, the paddles
;; and their triggers into their shadows. It ends through VVBLKD, whose default is <EXIT_VBLANK>.
;;
;; IRQs stay masked until the colours are about to be copied. A cartridge that has gone in or come out since the
;; start-up, by TRIG3 and GINTLK, stops it at <CARTRIDGE_CHANGED>. A fine scroll in progress moves on a scan line.
;; <NMI_HANDLER> enters with A, X and Y pushed, which <EXIT_VBLANK> pulls.
;; Calls: CDTMA1, CDTMA2, VVBLKD
;; See: <SYSVBV>, <XITVBV>, <SET_VBLANK_VECTOR>
SYSTEM_VBLANK:
    inc RTCLOK+2
    bne SYSTEM_VBLANK_ATTRACT
    inc ATRACT
    inc RTCLOK+1
    bne SYSTEM_VBLANK_ATTRACT
    inc RTCLOK
SYSTEM_VBLANK_ATTRACT:
    lda #ATTRACT_NORMAL_MASK
    ldx #$00
    ldy ATRACT
    bpl SYSTEM_VBLANK_DIM
    sta ATRACT                      ; $FE: keeps ATRACT negative, so it can't count past $FF to 0
    ldx RTCLOK+1                    ; the colours drift as the clock counts
    lda #ATTRACT_DIM_MASK
SYSTEM_VBLANK_DIM:
    sta DRKMSK
    stx COLRSH
.if OS_1200XL_FIRST = 0
    lda COLOR1                      ; the text's brightness follows attract mode in a critical section too
    eor COLRSH
    and DRKMSK
    sta COLPF1
.endif
    ldx #0                          ; timer 1
    jsr COUNT_DOWN_TIMER
    bne SYSTEM_VBLANK_CRITICAL
    jsr CALL_TIMER_1
SYSTEM_VBLANK_CRITICAL:
    lda CRITIC
    bne SYSTEM_VBLANK_SKIP
    tsx
    lda VBLANK_STACKED_P,x
    and #CPU_FLAG_INTERRUPT
    beq SYSTEM_VBLANK_STAGE_2
SYSTEM_VBLANK_SKIP:
    jmp EXIT_VBLANK
SYSTEM_VBLANK_STAGE_2:
    lda TRIG3                       ; a cartridge put in or taken out since INTINV
    cmp GINTLK
    bne CARTRIDGE_CHANGED
    lda PENV
    sta LPENV
    lda PENH
    sta LPENH
    lda SDLSTH
    sta DLISTH
    lda SDLSTL
    sta DLISTL
    lda SDMCTL
    sta DMACTL
    lda GPRIOR
    sta PRIOR
    lda VSFLAG                      ; a fine scroll in progress: the next of its scan lines
    beq SYSTEM_VBLANK_COPY_COLOURS
    dec VSFLAG
    lda #FINE_SCROLL_LINES
    sec
    sbc VSFLAG
    and #FINE_SCROLL_LINES-1
    sta VSCROL
    .assert COLBK - COLPM0 = CONSOL_SPEAKER, "The colour loop starts at the speaker bit."
SYSTEM_VBLANK_COPY_COLOURS:
    ldx #CONSOL_SPEAKER             ; also the last colour's index, COLBK's
    stx CONSOL
SYSTEM_VBLANK_COLOURS:
    cli                             ; IRQs may come from here on (repeated each time round)
    lda PCOLR0,x
    eor COLRSH
    and DRKMSK
    sta COLPM0,x
    dex
    bpl SYSTEM_VBLANK_COLOURS
    lda CHBAS
    sta CHBASE
    lda CHACT
    sta CHACTL
    ldx #CDTMV2 - CDTMV1
    jsr COUNT_DOWN_TIMER
    bne SYSTEM_VBLANK_TIMERS
    jsr CALL_TIMER_2
SYSTEM_VBLANK_TIMERS:
    ldx #CDTMV2 - CDTMV1
SYSTEM_VBLANK_TIMER_LOOP:
    inx                             ; timers 3, 4 and 5
    inx
    lda CDTMV1,x
    ora CDTMV1+1,x
    beq SYSTEM_VBLANK_TIMER_NEXT    ; not running
    jsr COUNT_DOWN_TIMER
    sta CDTMF3 - (CDTMV3 - CDTMV1),x ; the timer's flag: 0 at zero, $FF while it counts
SYSTEM_VBLANK_TIMER_NEXT:
    cpx #CDTMV5 - CDTMV1
    bne SYSTEM_VBLANK_TIMER_LOOP
    lda SKSTAT
    and #SKSTAT_KEY_HELD
    beq SYSTEM_VBLANK_REPEAT        ; the debounce counts only while no key is held
    lda KEYDEL
    beq SYSTEM_VBLANK_REPEAT
    dec KEYDEL
SYSTEM_VBLANK_REPEAT:
    lda SRTIMR
    beq SYSTEM_VBLANK_STICKS
    lda SKSTAT
    and #SKSTAT_KEY_HELD
    bne SYSTEM_VBLANK_STOP_REPEAT   ; the key was let go
    dec SRTIMR
    bne SYSTEM_VBLANK_STICKS
    lda KEYDIS                      ; the keyboard is off
    bne SYSTEM_VBLANK_STICKS
    lda KEYREP
    sta SRTIMR
    lda KBCODE                      ; the key again, unless it is one of the console's functions
    cmp #KEY_CONTROL_1
    beq SYSTEM_VBLANK_STICKS
    cmp #KEY_CONTROL_F1
    beq SYSTEM_VBLANK_STICKS
    cmp #KEY_CONTROL_F2
    beq SYSTEM_VBLANK_STICKS
.if OS_1200XL_FIRST = 0
    cmp #KEY_CONTROL_F4
    beq SYSTEM_VBLANK_STICKS
.endif
    and #KEY_CODE_MASK
    cmp #KEY_HELP
    beq SYSTEM_VBLANK_STICKS
    lda KBCODE
    sta CH
    jmp SYSTEM_VBLANK_STICKS
SYSTEM_VBLANK_STOP_REPEAT:
    lda #$00
    sta SRTIMR
SYSTEM_VBLANK_STICKS:
    lda PORTA                       ; the high nibble is joystick 1, the low nibble joystick 0
    lsr A
    lsr A
    lsr A
    lsr A
    sta STICK1
    sta STICK3                      ; there are two ports: 2 and 3 read as 0 and 1
    lda PORTA
    and #$0F
    sta STICK0
    sta STICK2
    lda TRIG0
    sta STRIG0
    sta STRIG2
    lda TRIG1
    sta STRIG1
    sta STRIG3
    ldx #PADDL3 - PADDL0
SYSTEM_VBLANK_PADDLE_LOOP:
    lda POT0,x
    sta PADDL0,x
    sta PADDL4,x
    dex
    bpl SYSTEM_VBLANK_PADDLE_LOOP
    sta POTGO                       ; start reading the paddles again
    ldx #PTRIG2 - PTRIG0
    ldy #STICK1 - STICK0
SYSTEM_VBLANK_TRIGGER_LOOP:
    lda STICK0,y                    ; a paddle pair's triggers are its port's left and right lines
    lsr A
    lsr A
    lsr A                           ; carry = bit 2, the even paddle's; A = bit 3, the odd paddle's
    sta PTRIG1,x
    sta PTRIG5,x                    ; paddles 4-7 read as 0-3
    lda #$00
    rol A
    sta PTRIG0,x
    sta PTRIG4,x
    dex
    dex
    dey
    bpl SYSTEM_VBLANK_TRIGGER_LOOP
    jmp (VVBLKD)

;; Calls system timer 1's routine, through CDTMA1, when the timer reaches zero.
;; See: <SYSTEM_VBLANK>
CALL_TIMER_1:
    jmp (CDTMA1)

;; Calls system timer 2's routine, through CDTMA2, when the timer reaches zero.
;; See: <SYSTEM_VBLANK>
CALL_TIMER_2:
    jmp (CDTMA2)

;; Counts a system timer down by one, unless it is already zero.
;; In: X = the timer's offset from CDTMV1 (0, 2, 4, 6 or 8)
;; Out: A = 0 when the timer reached zero on this call, $FF otherwise, zero = set when it reached zero
;; Uses: Y
;; Keeps: X
;; See: <SYSTEM_VBLANK>
COUNT_DOWN_TIMER:
    ldy CDTMV1,x
    bne COUNT_DOWN_TIMER_LOW
    ldy CDTMV1+1,x
    beq COUNT_DOWN_TIMER_RUNNING    ; already zero
    dec CDTMV1+1,x
COUNT_DOWN_TIMER_LOW:
    dec CDTMV1,x
    bne COUNT_DOWN_TIMER_RUNNING
    ldy CDTMV1+1,x
    bne COUNT_DOWN_TIMER_RUNNING
    lda #$00
    rts
COUNT_DOWN_TIMER_RUNNING:
    lda #$FF
    rts

;; Sets a system timer or a vertical blank vector, which SETVBV jumps to, so that no vertical blank sees half of it.
;;
;; It waits for the end of a scan line with WSYNC, then a few cycles more, past the point in the next line where ANTIC
;; raises the vertical blank's NMI, before storing both bytes. Item n's word is at VIMIRQ + 2n. The
;; NMIs stay on, so no vertical blank or display list interrupt is lost.
;; In: A = the item: 1-5 for CDTMV1-CDTMV5, 6 for VVBLKI, 7 for VVBLKD, X = the value's high byte, Y = its low byte
;; Out: X = A times two
;; Uses: A, INTEMP
;; Keeps: Y
;; See: <SETVBV>, <SYSTEM_VBLANK>
SET_VBLANK_VECTOR:
    asl A
    sta INTEMP
    txa
    ldx #SETVBV_DELAY
    sta WSYNC
SET_VBLANK_VECTOR_DELAY:
    dex
    bne SET_VBLANK_VECTOR_DELAY
    ldx INTEMP
    sta VIMIRQ+1,x
    tya
    sta VIMIRQ,x
    rts

;; Ends the vertical blank, which XITVBV jumps to and VVBLKD's default: pulls the Y, X and A that the NMI handler
;; pushed and returns from the interrupt.
;; See: <XITVBV>, <SYSTEM_VBLANK>
EXIT_VBLANK:
    pla
    tay
    pla
    tax
    pla
    rti
