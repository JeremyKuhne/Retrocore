; retrocore: style=strict
;; OHIO SCIENTIFIC H/D/M BOOT PROM ($FF00-$FFFF)
;;
;; The boot PROM for Ohio Scientific's 510 CPU board, the version with hard-disk support. Reset clears a video
;; system's screen, sets up the terminal's ACIA, and shows the prompt H/D/M? on the screen and, on a serial system, the
;; terminal. Then it takes one key:
;;
;;   H   jumps to $FD00, where a system with a hard disk has its boot code
;;   D   loads track 0 of the floppy disk and runs it from $2200
;;   any other key starts the PROM monitor at $FE00, through the reset vector the monitor keeps at $FEFC
;;
;; It tells which monitor is at $FE00 by its second byte. The serial 65A monitor (Monitor65A.asm) starts by reading the
;; ACIA's status at $FC00, so that byte is 0, and the boot PROM reads keys with the monitor's <ReadCharacter> and sends
;; the prompt with its <WriteCharacter>. With any other byte there, the system is taken to be a video system, whose
;; monitor reads its keyboard at $FEED.
;;
;; A floppy's track 0 starts, after the index pulse, with the address to load it at, high byte first, and the number
;; of pages to load. <LoadTrackZero> reads it through the disk's ACIA, a byte at a time, with no checks.
;;
;; Maintained by hand, with names for what the code does. OsiRomSourceTests check that it assembles byte-identically
;; to the PROM image 65A_boot_FF00.bin.

.cpu Mos6502
.include "Hardware.asm"

; ---------------------------------------------------------------------------------------------------------------------
; Interrupts

;; Where NMI goes: RAM in page 1, for a program to fill.
NmiHandler = $0130

;; Where IRQ and BRK go: RAM in page 1, for a program to fill.
IrqHandler = $01C0

; ---------------------------------------------------------------------------------------------------------------------
; The PROMs at $FD00 and $FE00

;; Where a system with a hard disk has its boot code.
HardDiskBoot = $FD00

;; The serial monitor's routine that waits for a key from the terminal, echoes it, and returns with carry set.
;; Also: INCH (OSIPM)
ReadCharacter = $FE00

;; The PROM monitor's second byte: 0 for the serial monitor, whose first instruction reads <AciaControl>.
MonitorSecondByte = $FE01

;; The serial monitor's routine that sends A to the terminal.
;; Also: OUTCH (OSIPM)
WriteCharacter = $FE0B

;; A video system's monitor's (the 65V's) routine that waits for a key from the keyboard.
;; Also: INPUT (OSIPM)
ReadKeyboard = $FEED

;; The PROM monitor's copy of the reset vector, the address it starts at.
MonitorResetVector = $FEFC

; ---------------------------------------------------------------------------------------------------------------------
; Page zero and the loaded program

;; Where the next byte from the disk is stored, low byte first.
;; See: <LoadAddressHigh>
LoadAddress = $FD

;; The high byte of <LoadAddress>, which is the start's again once the load is done.
LoadAddressHigh = $FE

;; The pages of the track still to load.
PagesLeft = $FF

;; Where D runs what it loaded from track 0.
DiskProgram = $2200

; ---------------------------------------------------------------------------------------------------------------------
; Timing

;; The delay after a step, in <Delay>'s units of about 1.25 ms at 1 MHz.
STEP_DELAY = $18

;; The count of <Delay>'s inner loop.
DELAY_INNER = $F8

; ---------------------------------------------------------------------------------------------------------------------
; The prompt

;; Where the prompt appears on the screen.
PROMPT_POSITION = $C6

;; The key that jumps to the hard disk's boot code.
KEY_HARD_DISK = 'H'

;; The key that loads track 0 of the floppy disk and runs it.
KEY_DISK = 'D'

    .org $FF00

;; Sets up the disk's PIA, steps the head to track 0, loads the track and unloads the head.
;; Out: LoadAddress = the address the track was loaded at, X = its high byte
.proc LoadTrackZero
    ; Port A all inputs, port B all outputs, high: every line to the drive inactive.
    ldy #0
    sty DiskPiaControlA
    sty DiskPiaPortA
    ldx #PIA_PORT_SELECTED
    stx DiskPiaControlA
    sty DiskPiaControlB
    dey
    sty DiskPiaPortB
    stx DiskPiaControlB
    sty DiskPiaPortB

    ; One step with the direction low, away from track 0, then steps the other way until the drive sees track 0.
    lda #DISK_STEP_IN
    bne Step
    StepOut:
    lda #DISK_TRACK_ZERO
    bit DiskPiaPortA
    beq AtTrackZero
    lda #DISK_IDLE
    Step:
    sta DiskPiaPortB
    jsr ShortDelay
    and #<~DISK_STEP
    sta DiskPiaPortB
    jsr ShortDelay
    ora #DISK_STEP
    sta DiskPiaPortB
    ldx #STEP_DELAY
    jsr Delay
    beq StepOut

    ; Loads the head and waits for it to settle, then for the index pulse to start and end. <DISK_LOAD_HEAD> in X is
    ; also the delay: 127 units, about 160 ms.
    AtTrackZero:
    ldx #DISK_LOAD_HEAD
    stx DiskPiaPortB
    jsr Delay
    WaitIndex:
    lda DiskPiaPortA
    bmi WaitIndex
    WaitIndexEnd:
    lda DiskPiaPortA
    bpl WaitIndexEnd

    ; The disk's ACIA, then the track's header: the load address, high byte first, and its pages.
    lda #ACIA_MASTER_RESET
    sta DiskAciaControl
    lda #ACIA_DISK_FORMAT
    sta DiskAciaControl
    jsr ReadDiskByte
    sta LoadAddressHigh
    tax
    jsr ReadDiskByte
    sta LoadAddress
    jsr ReadDiskByte
    sta PagesLeft

    ; The pages.
    ldy #0
    Load:
    jsr ReadDiskByte
    sta (LoadAddress),y
    iny
    bne Load
    inc LoadAddressHigh
    dec PagesLeft
    bne Load

    ; The start again, and the head unloaded.
    stx LoadAddressHigh
    lda #DISK_IDLE
    sta DiskPiaPortB
    rts
.endproc

;; Waits for X units of about 1.25 ms at 1 MHz.
;; In: X = the units, 1 to 255, or 0 for 256
;; Out: X = 0, Y = 0, zero = set
.proc Delay
    ldy #DELAY_INNER
    Inner:
    dey
    bne Inner
    ; Four cycles more each unit, for their time only: it changes A, which no caller needs.
    eor $FF,x
    dex
    bne Delay
    rts
.endproc

;; Waits for a byte from the disk.
;; Out: A = the byte
;; Keeps: X, Y
.proc ReadDiskByte
    lda DiskAciaControl
    lsr a
    bcc ReadDiskByte
    lda DiskAciaData
    ; Falls into ShortDelay.
.endproc

;; Returns at once: the JSR and RTS make a 12-cycle pause, before and during a step pulse.
;; Keeps: A, X, Y
.proc ShortDelay
    rts
.endproc

;; The prompt, ending at the first byte with bit 7 set: the CLD that starts <Reset>.
Prompt:
    .byte "H/D/M?"

;; Clears the screen, sets up the terminal's ACIA, shows the prompt and runs what the key chooses.
.proc Reset
    ;; The screen address being cleared, in <LoadAddress> before any load.
    ScreenPointer = LoadAddress

    ;; The high byte of <ScreenPointer>.
    ScreenPointerHigh = LoadAddressHigh

    cld

    ; Spaces in every cell of a video system's screen.
    ldx #SCREEN_END_PAGE
    lda #>Screen
    sta ScreenPointerHigh
    ldy #<Screen
    sty ScreenPointer
    lda #' '
    Clear:
    sta (ScreenPointer),y
    iny
    bne Clear
    inc ScreenPointerHigh
    cpx ScreenPointerHigh
    bne Clear

    ; The terminal's ACIA.
    lda #ACIA_MASTER_RESET
    sta AciaControl
    lda #ACIA_TERMINAL_FORMAT
    sta AciaControl

    ; The prompt on the screen, and on a serial system the terminal.
    ShowPrompt:
    lda Prompt,y
    bmi Prompted
    sta Screen + PROMPT_POSITION,y
    ldx MonitorSecondByte
    bne NextCharacter
    jsr WriteCharacter
    NextCharacter:
    iny
    bne ShowPrompt

    ; A key from the terminal on a serial system, which returns with carry set, or the keyboard on a video system.
    Prompted:
    lda MonitorSecondByte
    bne Keyboard
    jsr ReadCharacter
    bcs Choose
    Keyboard:
    jsr ReadKeyboard
    Choose:
    cmp #KEY_HARD_DISK
    beq HardDisk
    cmp #KEY_DISK
    bne Monitor
    jsr LoadTrackZero
    jmp DiskProgram

    HardDisk:
    jmp HardDiskBoot

    ; Three bytes no code reaches: a call to LoadTrackZero.
    jsr LoadTrackZero

    Monitor:
    jmp (MonitorResetVector)
.endproc

    ; A byte no code reaches.
    nop

;; The 6502's vectors.
Vectors:
    .word NmiHandler
    .word Reset
    .word IrqHandler
.assert Vectors = $FFFA, "The vectors are the PROM's last six bytes."
