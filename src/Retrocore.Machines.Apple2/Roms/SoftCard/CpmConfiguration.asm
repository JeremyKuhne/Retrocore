; retrocore: style=strict
;; SoftCard CP/M 2.20 and 2.20B: the I/O Configuration Block, as the disk holds it ($1200-$13FF)
;;
;; The last two pages of the loader, which <ColdStart> copies to where they stay, the 6502's $0200-$03FF and the
;; Z80's $F200-$F3FF. CpmLayout.asm describes the block and names its parts. The first page and the first part of the
;; second are free, for drivers the user installs with CONFIGIO; after them come a driver for a terminal on a
;; communications card in slot 3, the vectors and tables, the code that switches processors and the disk driver's
;; request, and last the 6502's own vectors in $03F0-$03FF, all of them pointed at the switch.
;;
;; The labels are the 6502's addresses, or the Z80's in its driver.

;; The I/O Configuration Block's image.
.scope Configuration

;; Where the image is on the way to $0200.
Image:
.logicalorg $0200

    ; Free, for the user's drivers. The manual gives a driver 128 bytes for each of slots 1, 2 and 3, at $F200, $F280
    ; and $F300 (SOFTCARD80, page 2-18); the terminal's driver below is at the end of slot 3's.
    .res $034A - *, 0

; The driver for a terminal on a communications card in slot 3, run by the Z80. Its vectors are in the table below. It
; goes to the BIOS's own routines when slot 3 has no such card, so on an Apple with just its keyboard and screen it only
; passes characters on.
.cpu Z80
.logicalorg TERMINAL_STATUS

;; The communications card's status register, its ACIA's, in slot 3: bit 0 set when a character has come, bit 1 when one
;; can go.
TerminalCardStatus = $E08E + CONSOLE_SLOT * 16

;; <TerminalCardStatus>'s bit 1: ready to send.
TERMINAL_READY = 2

;; The card type of <CONSOLE_SLOT>, at the Z80's address.
TerminalCardType = $F000 + CardTypes + CONSOLE_SLOT - 1

;; The console's status: A = $FF when a character is waiting.
;; Out: A = $FF or 0
.proc TerminalStatus
    ld a,[TerminalCardType]
    cp CARD_COMMUNICATIONS
    jp nz,BIOS_KEYBOARD_STATUS
    ld a,[TerminalCardStatus]
    rra                             ; bit 0 into the carry...
    sbc a,a                         ; ...and into every bit of A
    ret
.endproc

;; Console input #1: the device's next character, without bit 7.
;;
;; In 2.20 this redefines the key, through <Bios::RedefinedInput>; in 2.20B the BIOS does so after the vector.
;; Out: A = the character
.proc TerminalInput
    .if VERSION_220B
    call BIOS_KEYBOARD_INPUT
    .else
    call BIOS_REDEFINED_INPUT
    .endif
    and $7F
    ret
.endproc

;; Console output #1: sends C to the terminal.
;;
;; It has the 6502 store the character, through <SendToTerminal>, rather than write to the card itself, as the BIOS's
;; <Bios::CommunicationsOutput> does. The manual doesn't say why.
;; In: C = the character, B = what it is for, as for <Bios::ScreenOutput>
.proc TerminalOutput

    ;; The 6502's A, which its routines get when the Z80 calls them, at the Z80's address.
    SavedA6502 = $F045

    ;; <SubroutineAddress> at the Z80's address.
    Subroutine = $F000 + SubroutineAddress

    ;; <CardAddress> at the Z80's address.
    Card = $F000 + CardAddress

    ld a,[TerminalCardType]
    cp CARD_COMMUNICATIONS
    jp nz,BIOS_SCREEN_OUTPUT

    ;; Waits until the card can take a character.
    Wait:
    ld a,[TerminalCardStatus]
    and TERMINAL_READY
    jr z,Wait
    ld a,c
    ld [SavedA6502],a
    ld hl,SendToTerminal
    ld [Subroutine],hl
    ld hl,[Card]
    ld [hl],a                       ; gives the 6502 the bus
    ret
.endproc

.cpu Mos6502
.logicalorg $037C

;; Stores A in the communications card's data register, on the 6502.
;; In: A = the character
;; Keeps: A, X, Y
.proc SendToTerminal

    ;; The card's data register in slot 3.
    TerminalCardData = $C08F + CONSOLE_SLOT * 16

    sta TerminalCardData
    rts
.endproc

.assert * = ConsoleStatusVector, "The vectors are at $0380."
    .word TERMINAL_STATUS
    .word TERMINAL_INPUT
    .if VERSION_220B
    .word BIOS_KEYBOARD_INPUT
    .else
    .word BIOS_REDEFINED_INPUT
    .endif
    .word TERMINAL_OUTPUT
    .word BIOS_SCREEN_OUTPUT
    .word BIOS_READER_INPUT, BIOS_READER_INPUT
    .word BIOS_PUNCH_OUTPUT, BIOS_PUNCH_OUTPUT
    .word BIOS_PRINTER_OUTPUT, BIOS_PRINTER_OUTPUT

; The SOROC IQ 120's codes: the coordinates come row first, with $20 added, after ESC =.
.assert * = SoftwareScreenTable, "The software screen function table is at $0396."
    .byte $20, $1B                  ; the coordinates' offset and the lead-in, ESC
    .byte '*' | $80                 ; clear the screen
    .byte 'Y' | $80                 ; clear to the end of the page
    .byte 'T' | $80                 ; clear to the end of the line
    .byte ')' | $80                 ; normal text
    .byte '(' | $80                 ; inverse text
    .byte $1E                       ; home
    .byte '=' | $80                 ; address the cursor
    .byte $0B                       ; up
    .byte $0C                       ; forward

; The Datamedia's codes, which Videx's Videoterm takes: the coordinates come column first, with $20 added, after
; Control-^; there is no lead-in.
.assert * = HardwareScreenTable, "The hardware screen function table is at $03A1."
    .byte $20 | $80, 0              ; the coordinates' offset, column first, and no lead-in
    .byte $0C                       ; clear the screen
    .byte $0B                       ; clear to the end of the page
    .byte $1D                       ; clear to the end of the line
    .byte $0E                       ; normal text
    .byte $0F                       ; inverse text
    .byte $19                       ; home
    .byte $1E                       ; address the cursor
    .byte $1F                       ; up
    .byte $1C                       ; forward

.assert * = KeyTable, "The keyboard redefinition table is at $03AC."
    .byte $0B, '['                  ; Control-K
    .byte $00, $7F                  ; Control-@ becomes RUBOUT
    .byte $02, '\'                  ; Control-B
    .byte $15, $09                  ; Control-U, the right arrow, becomes TAB
    .byte $FF, $FF, $FF, $FF        ; no more

; The disk count and the card types, which the cold start fills in; these are what the machine that made the disk had.
.assert * = DiskCount, "The disk count is at $03B8."
    .byte 2
    .byte CARD_COMMUNICATIONS, CARD_NONE, CARD_SERIAL, CARD_UNKNOWN, CARD_NONE, CARD_DISK, CARD_NONE

.assert * = SwitchProcessor, "The processor switch is at $03C0."

;; Gives the Z80 the bus and, each time it gives it back, runs the 6502 subroutine it asks for.
;;
;; The 6502 spends its life here. The store to the card stops it and starts the Z80, with the language card's RAM in
;; place for reading and writing; it goes on after the store when the Z80 writes to the card's address. Then it puts
;; the Monitor's ROM back, with the RAM behind it still open to writes, takes its registers from the
;; Monitor's save area, calls the subroutine at <SubroutineAddress> and saves its registers again, for the Z80 to read.
;;
;; The manual documents the entry at $03C0, to which RESET, BRK, NMI, IRQ and the Monitor's Control-Y also come. The
;; cold start enters at <SwitchCode::SaveAndSwitch>.
;; In: SubroutineAddress = the subroutine, for each call
.proc SwitchCode

    ;; The card's slot the disk holds, before <ColdStart> stores the one it finds.
    DEFAULT_SLOT = 7

    lda LanguageCardBank2ReadWrite
    lda LanguageCardBank2ReadWrite

    ;; The store that gives the Z80 the bus. The cold start sets its address.
    ToZ80:
    sta $C000 + DEFAULT_SLOT * $100

    ; The Z80 has given the bus back.
    lda LanguageCardRomWriteBank2
    jsr RestoreRegisters

    ;; The call; its operand is <SubroutineAddress>. The disk's is left from the machine that made it.
    Call:
    jsr $1010

    ;; Saves the registers for the Z80 and gives it the bus.
    SaveAndSwitch:
    sta LanguageCardRomWriteBank2
    jsr SaveRegisters
    jmp SwitchCode
.endproc
.assert SwitchCode::Call + 1 = SubroutineAddress, "The subroutine's address is at $03D0."

    .byte 0, 0                      ; free
.assert * = LowercaseMask, "The lowercase mask is at $03DD."
    .byte $20
    .word $E700                     ; CardAddress, which the cold start sets

; The disk driver's request, as it stood when this page was written to the disk. The BIOS sets the track, the sector,
; the drive, the slot and the command before each call, and <LoadSystem> leaves the buffer at $0800. The driver
; keeps the previous drive and slot itself. Nothing sets the volume expected: the 0 here has the driver take any.
.assert * = Request, "The disk request is at $03E0."
    .byte 0, 10                     ; the track and the sector
    .byte 0, $CD                    ; the volume expected, any, and the volume found
    .byte 1, 1                      ; the drive and the drive used last
    .byte $60, $60                  ; the slot and the slot used last
    .word $0300                     ; the buffer
    .byte 0                         ; no error
    .byte DISK_WRITE
.assert * - Request = .sizeof(DiskRequest), "The request is a DiskRequest."
    .byte 0, 0, 0, 0                ; free

; The 6502's vectors in page 3, all of them to the processor switch.
.assert * = BreakVector, "The Monitor's vectors are at $03F0."
    .word SwitchProcessor           ; BRK
    .word SwitchProcessor           ; RESET, with the check byte that makes the Monitor use it
    .byte >SwitchProcessor ^ $A5
    jmp SwitchProcessor             ; Applesoft's &
    jmp SwitchProcessor             ; the Monitor's Control-Y
    jmp SwitchProcessor             ; NMI
    .word SwitchProcessor           ; IRQ
.logicalorg
.assert * = Image + $0200, "The image is two pages."

.endscope
