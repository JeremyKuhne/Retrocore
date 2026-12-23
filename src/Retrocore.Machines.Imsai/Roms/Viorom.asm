; retrocore: style=strict
;; The VIOROM, the firmware of the VIO-C, IMSAI's video board for the IMSAI 8080: 2K at $F800. It assembles
;; byte-identically to SMP/80.0, of June 1977 (ImsaiVioSourceTests).
;;
;; It is two programs. The first makes the screen a terminal: a program calls <Vectors::Initialize> once, and then
;; <Vectors::Write> with each character, control code or escape sequence. The second, from <Vectors::RunMonitor>, is a
;; system monitor that takes commands from a keyboard and answers on the screen.
;;
;; The board's refresh memory is at $F000, a byte a character. The largest screen leaves its last 128 bytes over, and
;; the firmware keeps its variables, and the monitor its stack, in those. The very last is the board's command port.
;;
;; The names IMSAI's source uses are kept as historical names.

.cpu I8080

.include "VioEquates.asm"

.org FIRMWARE

;; The addresses that programs call and jump to.
.scope Vectors

;; Sets the terminal up: 80 by 24, capitals, a blank screen. Tab stops and modes are cleared. The flags
;; come back as they were.
;; Keeps: A, B, C, D, E, H, L
.proc Initialize
    jmp Terminal::Initialize
.endproc

;; Writes a character on the screen, or does what a control code or an escape sequence says. <Tables::ControlCodes> and
;; <Tables::EscapeSequences> list them. The flags come back as they were.
;; In: A = the character
;; Keeps: A, B, C, D, E, H, L
.proc Write
    jmp Terminal::Write
.endproc

;; Starts the monitor. It doesn't return.
.proc RunMonitor
    jmp Monitor::Start
.endproc

;; Shows on the screen what is typed, to try the terminal out. It doesn't return.
;; Also: VIOTEST (VIOFM77)
.proc Test
    lxi sp,Variables + TEST_STACK
    call Terminal::Initialize
    Loop:
    call Console::Read
    jmp Loop
.endproc

.endscope

.include "VioTerminal.asm"
.include "VioControls.asm"
.include "VioTables.asm"
.include "VioMonitor.asm"
.include "VioCommands.asm"
.include "VioTape.asm"
.include "VioConsole.asm"

.assert * <= FIRMWARE + FIRMWARE_SIZE - 3, "The firmware leaves room for its identifier."
    .res FIRMWARE + FIRMWARE_SIZE - 3 - *, 0

;; What a program looks for to know that the board is there: CP/M 2.2's BIOS for the IMSAI does.
Identifier:
    .byte "VI0"
