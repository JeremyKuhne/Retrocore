; retrocore: style=strict
;; The IIc Monitor's reset handler, power-up, register display and paddle routine ($FA62-$FB2E), with the last mnemonics
;; and register names the space between them holds.

; The reset handler's soft entry check.

;; What <SoftEntryVector>'s high byte is exclusive-ored with to give <SoftEntryCheck> when the soft entry vector is
;; valid.
SOFT_ENTRY_CHECK = $A5

;; The bytes of <BreakVector>, <SoftEntryVector> and <SoftEntryCheck>, which <Startup::PowerUp> sets from
;; <Startup::PowerUpVectors>.
POWER_UP_VECTOR_BYTES = 5

; The port power-up starts.
.if ROM_VERSION = $FF || ROM_VERSION = 0

;; The port whose firmware <Startup::PowerUp> starts: 6, the built-in disk drive's.
START_PORT = 6
.else

;; The port whose firmware <Startup::PowerUp> starts: 4, the memory expansion's, which goes on to the disk drives when
;; it has nothing to start.
START_PORT = 4
.endif

;; Taking the machine from reset or power-up to a program: the reset handler, power-up and their data, and the older
;; reset sequence to the Monitor.
;;
;; The IIc has it in seven pieces: <Startup::Reset> and <Startup::PowerUp>, <Startup::CheckAppleKeys>,
;; <Startup::PowerUpVectors>, <Startup::Title> and <Startup::StartPort>, <Startup::ShowTitle>,
;; <Startup::ClearMemory>, and the older reset (<Startup::ResetToMonitor>).
.scope Startup

;; The reset handler: restores the screen and keyboard, then continues the program that set the soft entry vector, or
;; powers up.
;;
;; At $FA62, where the processor's reset vector points. It restores normal video, text mode, a full window and the
;; screen and keyboard hooks, resets the mouse and the serial ports' flags, and turns double hi-res off
;; (<Annunciator3On>). Open Apple held makes it a power-up, and both Apple keys start the self-test
;; (<Startup::CheckAppleKeys>). When <SoftEntryCheck> shows the soft entry vector (<SoftEntryVector>) was set by a
;; program, it jumps through it; the first time it holds `BASIC`'s cold start (<BasicColdStart>, $E000) it is changed to
;; $E003 so later resets warm-start `BASIC`. Otherwise this is a power-up (<Startup::PowerUp>).
;;
;; The first ROM beeps here; the later ones do in <Startup::CheckAppleKeys>, and jump over the beep, which only a
;; program that enters at `Startup::Reset::BeepAndCheck` reaches.
;; Entry:
;;   BeepAndCheck = beeps, then warm-starts through <SoftEntryVector> when <SoftEntryCheck> matches it, or powers up
;; Also: RESET (A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc Reset
    .assert * = $FA62, "Startup::Reset must stay at $FA62."

    ; The screen and the hooks. The IIc Plus sets normal video with its accelerator's reset.
    cld
    .if ROM_VERSION = 5
    jsr ResetAccelerator
    .else
    jsr SetNormal
    .endif
    jsr InitDisplay
    .if ROM_VERSION = $FF
    jsr SetScreen
    jsr SetKeyboard
    .else
    jsr ResetHooks
    .endif

    ; The ports: the mouse, and nothing waiting in the serial buffer.
    jsr ResetMouse
    jsr ClearPortFlags
    stz SerialBufferOwner

    ; Double hi-res off, then the Apple keys, and no key waiting.
    lda Annunciator3On
    jsr CheckAppleKeys
    bit KeyboardStrobe
    .if ROM_VERSION != $FF
    bra CheckSoftEntry

    ; Unused.
    .if ROM_VERSION = 5
    .byte $EA
    .else
    .byte $FF
    .endif
    .endif

    ;; Beeps, then warm-starts through <SoftEntryVector> when <SoftEntryCheck> matches it, or powers up.
    ;; Also: NEWMON (A2RM79, IIEROM82, IIETRM85, IICREF84)
    BeepAndCheck:
    .assert * = $FA81, "Startup::Reset::BeepAndCheck must stay at $FA81."
    cld
    jsr Beep

    ;; Warm-starts through <SoftEntryVector> when <SoftEntryCheck> matches it, or powers up.
    CheckSoftEntry:
    lda SoftEntryVector+1
    eor #SOFT_ENTRY_CHECK
    cmp SoftEntryCheck
    bne PowerUp

    ; BASIC's cold start, $E000, the first time only.
    lda SoftEntryVector
    .if ROM_VERSION = $FF
    bne CheckAppleKeys::WarmStart
    .else
    bne WarmStart
    .endif
    lda #>BasicColdStart
    cmp SoftEntryVector+1
    .if ROM_VERSION = $FF
    bne CheckAppleKeys::WarmStart
    .else
    bne WarmStart
    .endif

    ;; Makes <SoftEntryVector> `BASIC`'s warm start, so the next reset keeps the program, then cold-starts `BASIC`.
    ;; Also: FIXSEV (A2RM79, IIEROM82, IIETRM85, IICREF84)
    FixSoftEntry:
    ldy #<BasicWarmStart
    sty SoftEntryVector
    jmp BasicColdStart
    .if ROM_VERSION = $FF

    ;; Beeps, then powers up: a reset with only Open Apple held, which returns to nobody.
    ;; Also: BEEPFIX (IICREF84)
    BeepAndPowerUp:
    jsr Beep
    ; Falls into PowerUp.
    .else

    ;; Warm reset: continues at the program's soft entry vector, <SoftEntryVector>.
    WarmStart:
    jmp (SoftEntryVector)
    .endif
.endproc

;; Power-up: clears memory, sets the vectors to their defaults, then shows the title and starts port
;; <START_PORT>.
;;
;; At $FAA6. It sets <BreakVector>, <SoftEntryVector> and <SoftEntryCheck> from <Startup::PowerUpVectors>, and goes to
;; the firmware of port <START_PORT> (<Startup::StartPort>). There is no search for a disk controller, as the IIc's is
;; built in.
;; Also: PWRUP (A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc PowerUp
    .assert * = $FAA6, "Startup::PowerUp must stay at $FAA6."
    jsr ClearMemory

    ;; Sets <BreakVector>, <SoftEntryVector> and <SoftEntryCheck> from <Startup::PowerUpVectors>.
    ;; Also: SETPG3 (A2RM79, IIEROM82, IIETRM85, IICREF84)
    SetVectors:
    ldx #POWER_UP_VECTOR_BYTES

    ;; Copies a byte of the defaults, from the last.
    ;; Also: SETPLP (A2RM79, IIEROM82, IIETRM85, IICREF84)
    CopyVector:
    lda PowerUpVectors - 1,x
    sta BreakVector - 1,x
    dex
    bne CopyVector

    ; X = 0, the low byte of the port's firmware.
    lda #SLOT_ROM_PAGE + START_PORT
    bra StartPort
.endproc

.endscope

; The high bytes of the packed mnemonics in slots $F8-$FC, which FindNewOpcode gives for PHY, PLY, STZ, TRB and
; "???": MnemonicsLeft indexed by the slot reaches them here.
.assert * = MnemonicsLeft + FIRST_NEW_SLOT, "The new mnemonics' high bytes must be at their slots."
.repeat NEW_SLOT_COUNT, slot
    .byte >.ident(.sprintf("MNEMONIC_%d", FIRST_NEW_SLOT + slot))
.endrepeat

; Startup: the Apple keys, after the new mnemonics.
.scope Startup continued

;; Looks at the Apple keys during a reset: returns with Open Apple up, powers up with only Open Apple down, and starts
;; the self-test with both down.
;;
;; It first sets <EightyColumns::Mode> to $FF, for a video firmware that is off. The later ROMs then beep and reset the
;; SmartPort. Apple's listing calls it `RESET.X`.
.proc CheckAppleKeys
    lda #$FF
    sta EightyColumns::Mode
    .if ROM_VERSION != $FF
    jsr Beep
    jsr ResetSmartPort
    .endif

    ; Closed Apple into the carry, then Open Apple into the negative flag.
    asl Button1
    bit Button0
    bpl ReadPaddle::Done
    .if ROM_VERSION = $FF
    bcc Reset::BeepAndPowerUp
    jmp SelfTest

    ;; Warm reset: continues at the program's soft entry vector, <SoftEntryVector>. <Startup::Reset> branches here.
    ;; Also: NOFIX (A2RM79, IIEROM82, IIETRM85, IICREF84)
    WarmStart:
    jmp (SoftEntryVector)
    .else
    bcc PowerUp
    jmp SelfTest

    ; Unused.
    .byte $EA, $EA
    .endif
.endproc

.endscope
.if ROM_VERSION = $FF

;; The register names <ShowRegisters> prints, "AXYPS", in the order it shows them.
;; Also: RTBL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
RegisterNames:
    .byte "AXYPS"
.assert * - RegisterNames = REGISTER_COUNT, "A name for each register."
.endif

;; Prints a carriage return, then the registers saved by <SaveRegisters> as "A=xx X=xx Y=xx P=xx S=xx".
;;
;; At $FAD7. The later ROMs show the machine's state first, as "M=xx" (<SavedMachineState>).
;; In: SavedA..SavedStackPointer = the registers
;; Out: X = 0
;; Uses: A, Address3/Address3High
;; Entry:
;;   NoReturn = prints the registers without the carriage return first, at $FADA; <ShowBreak> calls it
;; Also: REGDSP (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc ShowRegisters
    .assert * = $FAD7, "ShowRegisters must stay at $FAD7."
    jsr PrintReturn

    ;; Prints the registers without the carriage return first; <ShowBreak> calls it.
    ;; Also: RGDSP1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
    NoReturn:
    .assert * = $FADA, "ShowRegisters::NoReturn must stay at $FADA."
    lda #<SavedRegisters
    sta Address3
    lda #>SavedRegisters
    sta Address3High

    ; X runs up to -1 over the registers.
    ldx #$100 - REGISTER_COUNT

    ;; Prints " r=xx" for one register; in page zero the saved byte's address wraps round to the first of them.
    ;; Also: RDSP1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
    Next:
    lda #' '
    jsr CharacterOut
    lda RegisterNames - ($100 - REGISTER_COUNT),x
    jsr CharacterOut
    lda #'='
    jsr CharacterOut
    lda SavedRegisters + REGISTER_COUNT,x
    bra ShowRegisterValue
.endproc

; The low bytes of the packed mnemonics in slots $F8-$FC, which MnemonicsRight indexed by the slot reaches here.
.assert * = MnemonicsRight + FIRST_NEW_SLOT, "The new mnemonics' low bytes must be at their slots."
.repeat NEW_SLOT_COUNT, slot
    .byte <.ident(.sprintf("MNEMONIC_%d", FIRST_NEW_SLOT + slot))
.endrepeat

; Startup: the power-up defaults.
.scope Startup continued

;; The power-up defaults for $03F0-$03F4: <BreakVector> = <ShowBreak>, <SoftEntryVector> = `BASIC`'s cold start
;; (<BasicColdStart>), and <SoftEntryCheck> to match.
;; Also: PWRCON (A2RM79, IIEROM82, IIETRM85, IICREF84)
PowerUpVectors:
    .word ShowBreak
    .word BasicColdStart
    .byte >BasicColdStart ^ SOFT_ENTRY_CHECK
.assert * - PowerUpVectors = POWER_UP_VECTOR_BYTES, "BreakVector, SoftEntryVector and SoftEntryCheck."

.endscope

;; Prints a register's value, then goes on with the next: the rest of <ShowRegisters>, after the new mnemonics and the
;; power-up defaults.
;; In: A = the value, X = the register
;; Also: RGDSP2 (IICREF84)
.proc ShowRegisterValue
    jsr PrintHexByte
    inx
    bmi ShowRegisters::Next
    rts
.endproc

; Startup: the older title, and starting a port.
.scope Startup continued

;; The Apple IIe's title, "Apple ][", which nothing shows on the IIc, and one more character.
;; Also: TITLE (A2RM79, IIEROM82, IIETRM85, IICREF84)
Title:
    .byte "Apple ][D"

;; Shows the title and starts the firmware of a port.
;; In: X = 0, A = the high byte of the firmware's address, $C1-$C7
;; Out: SlotPointer/LOC1 = the firmware's address
;; Also: PWRUP2 (IICREF84)
.proc StartPort
    stx SlotPointer
    sta LOC1
    jsr ShowTitle
    jmp (SlotPointer)

    ; Unused.
    .if ROM_VERSION = 5
    .byte $00, $00
    .else
    .byte $FF, $FF
    .endif
.endproc

.endscope

;; Reads a game paddle, or the mouse in its place: counts while the paddle's timer runs.
;;
;; At $FB1E. The firmware starts the timers and comes back at <ReadPaddle::Timed>, but when a program has turned the
;; mouse on it returns the mouse's position to the caller, 0 to 255, X for paddle 0 and Y for paddle 1. The count stops
;; at 255.
;; In: X = the paddle, 0-3
;; Out: Y = its position, 0-255
;; Uses: A
;; Entry:
;;   Timed = counts, with the timers started; the firmware jumps here
;; Also: PREAD (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc ReadPaddle
    .assert * = $FB1E, "ReadPaddle must stay at $FB1E."
    jmp StartPaddleOrReadMouse

    ;; Counts, with the timers started; the firmware jumps here.
    Timed:
    .assert * = $FB21, "ReadPaddle::Timed must stay at $FB21, where the firmware jumps to it."
    ldy #0
    nop
    nop

    ;; Counts while the paddle's timer runs.
    ;; Also: PREAD2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
    Count:
    lda Paddle0,x
    bpl Done
    iny
    bne Count

    ; Past 255: stays at 255.
    dey

    ;; Returns. <Startup::CheckAppleKeys> comes here with Open Apple up.
    ;; Also: RTS2D (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
    Done:
    rts
.endproc
