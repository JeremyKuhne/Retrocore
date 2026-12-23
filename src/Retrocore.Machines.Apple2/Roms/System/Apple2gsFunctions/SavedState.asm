; retrocore: style=strict
;; ROM 03's text page two in the shadow register, and the program's registers and machine state as commands start and
;; stop it, $7A2E-$7B6F.

;; The bit of <ShadowRegister> that keeps what is written to text page two from the screen's memory. Only the chip of a
;; machine with 1 MB has it.
SHADOW_NO_TEXT_PAGE_2 = %00100000

;; Keeps the hardware from copying text page two to the screen's memory while <TextPage2TaskFlag> is 0, or lets it. A
;; machine whose ADB microcontroller is older than <MICRO_VERSION_1_MB> always has the bit clear: it does not copy.
;; Out: carry = set for a machine with 1 MB, clear for another
;; Keeps: X, Y
.proc ShadowTextPage2
    phb
    jsr SetFirmwareDataBank
    lda a:MicroVersion
    cmp #MICRO_VERSION_1_MB
    bcc ClearBit
    lda a:TextPage2TaskFlag
    bne ClearBit
    lda #SHADOW_NO_TEXT_PAGE_2
    tsb ShadowRegister
    bra Done

    ;; Clears the bit.
    ClearBit:
    lda #SHADOW_NO_TEXT_PAGE_2
    trb ShadowRegister

    ;; Puts the data bank back.
    Done:
    plb
    rts
.endproc

;; Puts <SavedAccumulatorWidth> and <SavedIndexWidth> in <SavedProcessor>'s bits 5 and 4, from any widths. A loses its
;; low byte and Y is not kept. The high byte of a 16-bit X is lost too.
;; Keeps: P
.proc KeepWidthFlags
    php
    sep #%00110000
    lda a:SavedAccumulatorWidth
    asl a
    ora a:SavedIndexWidth
    asl a
    asl a
    asl a
    asl a
    pha
    lda a:SavedProcessor
    and #<~%00110000
    ora 1,s
    ply
    sta a:SavedProcessor
    plp
    rts
.endproc

;; Gives the machine the program's state and registers: the state and the speed registers, the shadow register, D, the
;; data bank, A, X, Y, the flags and the mode. The language card's bank comes from M here, not from L.
;;
;; Interrupts stay off whatever the program's flags say, and the return address must be on the program's stack.
.proc LoadProgramState
    pea $E1E1
    plb
    plb

    ; M's bit for page two follows the switch, not what was saved.
    lda Page2State
    bpl Page1
    lda a:SavedMachine
    ora #STATE_PAGE_2
    bra SetState

    ;; Page one.
    Page1:
    lda a:SavedMachine
    and #<~STATE_PAGE_2

    ;; Sets the state register.
    SetState:
    sta StateRegister

    ; Q's bit 7 is the speed's fast bit, and the rest is the shadow register.
    lda a:SavedQuagmire
    asl a
    php
    lda SpeedRegister
    asl a
    plp
    ror a
    and #INTERRUPT_SPEED
    sta SpeedRegister
    lda a:SavedQuagmire
    and #SHADOW_FROM_QUAGMIRE
    sta ShadowRegister

    ; The registers. The carry has the mode.
    lda a:SavedEmulation
    ror a
    lda a:SavedProcessor
    ora #PROCESSOR_NO_INTERRUPTS
    xba
    lda a:SavedDataBank
    rep #%00110000
    .a16
    .i16
    pha
    lda a:SavedDirect
    tcd
    ldy a:SavedIndexY
    ldx a:SavedIndexX
    lda a:SavedAccumulator
    plb
    bcc Native

    ; Emulation mode. The program's carry goes in after the mode.
    plp
    bcc EmulationNoCarry
    sec
    bra SetModeWithCarry

    ;; Without the program's carry.
    EmulationNoCarry:
    sec
    bra SetMode

    ;; Native mode.
    Native:
    plp
    bcc NativeNoCarry
    clc

    ;; Sets the mode, then the carry.
    SetModeWithCarry:
    xce
    sec
    bra Done

    ;; Without the program's carry.
    NativeNoCarry:
    clc

    ;; Sets the mode, and clears the carry.
    SetMode:
    xce
    clc

    ;; Returns to the program's next instruction.
    Done:
    rts
    .a8
    .i8
.endproc

;; Keeps the program's registers and state, for the way back from it: A, X, Y, D, the data bank, the flags, the mode
;; and the state, shadow and speed registers.
;; Out: native mode, 8-bit registers, D = 0, DBR = 0, the fast speed
.proc KeepProgramState
    sta SavedAccumulator
    php
    sep #%00100000
    pla
    and #<~PROCESSOR_NO_INTERRUPTS
    sta SavedProcessor
    clc
    xce
    cld
    sep #%00100000
    xba
    sta SavedAccumulator + 1
    lda #0
    rol a
    sta SavedEmulation
    phb
    pla
    sta SavedDataBank
    rep #%00110000
    .a16
    .i16
    jsr SetFirmwareDataBank
    tdc
    sta a:SavedDirect
    stx a:SavedIndexX
    sty a:SavedIndexY
    sep #%00110000
    .a8
    .i8
    lda a:SavedProcessor
    and #%00110000
    lsr a
    jsr HighNibble
    sta a:SavedAccumulatorWidth
    lda #0
    rol a
    sta a:SavedIndexWidth
    lda StateRegister
    sta a:SavedMachine
    and #STATE_LANGUAGE_CARD_BANK
    lsr a
    lsr a
    sta a:SavedLanguageBank

    ; Q: the shadow register, with the speed's fast bit.
    lda SpeedRegister
    asl a
    php
    lda ShadowRegister
    asl a
    plp
    ror a
    sta a:SavedQuagmire
    and #SHADOW_FROM_QUAGMIRE
    sta ShadowRegister
    lda SpeedRegister
    ora #SPEED_FAST
    sta SpeedRegister
    pea 0
    pld
    pea 0
    plb
    plb
    rts
.endproc

;; Keeps <EmulationStack>'s byte in <KeptEmulationStack>, and puts this routine's caller's stack pointer there, for an
;; interrupt while the program runs.
;; Keeps: X, Y
.proc KeepEmulationStack
    lda EmulationStack
    sta KeptEmulationStack
    tsc
    inc a
    inc a
    sta EmulationStack
    rts
.endproc

    ; Unused, up to <Startup>.
    .res $7B70 - *, $00
