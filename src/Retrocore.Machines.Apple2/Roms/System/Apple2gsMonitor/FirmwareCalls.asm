; retrocore: style=strict
;; The way into the rest of the Apple IIgs's firmware and back ($F882-$F8F3): <CallFirmware>, the entries that only
;; load a function's number for it, small routines for the firmware in this bank, and two that AppleSoft calls.

;; Sets the data bank for the firmware in this bank to $E1, where its memory is.
;;
;; At $F882, a near call for code in this bank. It pushes two bytes at once, and pulls both into the data bank. In ROM
;; 00 the first one pulled is 0, and the second $E1; in the others both are $E1.
;; Keeps: A, X, Y, carry
.proc SetFirmwareDataBank
    .if ROM_VERSION = 0
    pea $E100
    .else
    pea $E1E1
    .endif
    plb
    plb
    rts
.endproc

;; Reads a number and the character after it from the input line, through the firmware, for <CommandLine>.
;;
;; It starts at <CommandPosition> in <InputBuffer>. Numbers have up to 8 digits, a bank and a slash may come before an
;; address, and text in apostrophes is a number.
;; Out: A = the character's code, as <Commands::Keys> holds it, Y = the index after it
.proc ReadCommandNumber
    ldy #FIRMWARE_READ_NUMBER
    bra CallFirmware
.endproc

;; Gets the length of the instruction at <ProgramCounter>/<ProgramCounterHigh>, for a 6502.
;;
;; At $F88C. The Firmware Reference calls it INSDS1.2.
;; In: X = the index of the instruction from <ProgramCounter>, normally 0
;; Out: OperandLength = the bytes after the opcode, 0 for BRK and for an opcode the 6502 does not have, Y = 0
;; Uses: A, X
;; Entry:
;;   Opcode6502 = gets the length for the opcode in A, for a 6502
;;   Opcode65816 = gets the length for the opcode in A, for a 65C816
.proc GetInstructionLength
    .assert * = $F88C, "GetInstructionLength must stay at $F88C."
    lda (ProgramCounter,x)

    ;; Gets the length for the opcode in A, for a 6502.
    ;;
    ;; At $F88E.
    ;; In: A = the opcode
    ;; Out: OperandLength = the bytes after it, 0 for BRK and for an opcode the 6502 does not have, Y = 0
    ;; Uses: A, X
    ;; Also: INSDS2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
    Opcode6502:
    .assert * = $F88E, "GetInstructionLength::Opcode6502 must stay at $F88E."
    sec
    ; The opcode of BCC, which is not taken: its displacement is the clc.
    .byte $90

    ;; Gets the length for the opcode in A, for a 65C816.
    ;;
    ;; At $F890.
    ;; In: A = the opcode
    ;; Out: OperandLength = the bytes after it, 1 for BRK, Y = 0
    ;; Uses: A, X
    ;; Also: GET816LEN (IIGSFR87)
    Opcode65816:
    .assert * = $F890, "GetInstructionLength::Opcode65816 must stay at $F890."
    clc
    jmp GetLengthByProcessor
.endproc

; Three near calls to code lower in this bank, which calls the routines back in bank $00: the firmware calls them here.

;; Prints a character through the output hook, for firmware that runs in this bank.
;;
;; At $F894.
;; In: A = the character
.proc FarCharacterOut
    jmp CallCharacterOut
.endproc

;; Prints a character on the screen, for firmware that runs in this bank.
;;
;; At $F897.
;; In: A = the character
.proc FarScreenOut
    jmp CallScreenOut
.endproc

;; Rings the bell when the machine is reset, whatever the output hook holds.
;;
;; <CallFirmware> follows, with its function's number for the bell's tone, $A0.
.proc ResetBell
    ldy #FIRMWARE_BELL_TONE
    ; Falls into CallFirmware.
.endproc

;; Runs a function of the firmware: goes to native mode with 8-bit registers and the fast speed, calls the firmware's
;; dispatcher in its own bank, and puts the speed and emulation mode back.
;;
;; The function gets A and X as they were, and what it returns in A, X, Y and the carry comes back to the
;; caller, with N and Z for A.
;; In: Y = the function's number
;; Entry:
;;   EmulationReturn = goes back to emulation mode, keeps the flags, and returns
;; Also: GOTOCX (IIEROM82, IIETRM85)
.proc CallFirmware
    ; clc and xce are native mode; the flags come back from the stack.
    php
    clc
    xce
    plp
    sep #$30

    ; The fast speed, with the program's kept on the stack.
    pha
    lda SpeedRegister
    pha
    ora #SPEED_FAST
    sta SpeedRegister
    jsl DispatchFunction
    pla
    sta SpeedRegister
    pla

    ;; Goes back to emulation mode, keeps the flags, and returns. Firmware that calls a routine in bank $00 comes back
    ;; to emulation mode here.
    EmulationReturn:
    php
    sec
    xce
    plp
    rts
.endproc

; The memory that power-up clears.

;; The first byte of main memory that power-up clears, above the text screen.
CLEARED_MEMORY = $0800

;; The first byte above the memory that power-up clears.
CLEARED_MEMORY_END = $C000

;; Clears main memory from $0800 to $BFFF, for <Startup::PrepareMachine>.
;;
;; The block move copies each byte to the one after it, so the 0 in the first one fills them all. The move
;; leaves the data bank 0.
.proc ClearMemory
    .if ROM_VERSION = 0
    lda #0
    sta CLEARED_MEMORY
    .else
    stz CLEARED_MEMORY
    .endif
    clc
    xce
    rep #$30
    .a16
    .i16
    ldx #CLEARED_MEMORY
    txy
    iny
    ; One less than the bytes to copy.
    lda #CLEARED_MEMORY_END - CLEARED_MEMORY - 2
    mvn 0, 0
    .a8
    .i8
    bra CallFirmware::EmulationReturn
.endproc
    .if ROM_VERSION != 0
    ; Unused.
    .byte $00, $00
    .endif

;; Disassembles and prints the instruction at <ProgramCounter>/<ProgramCounterHigh>, in bank $00.
;;
;; At $F8D0.
;; Uses: A, X, Y
;; Also: INSTDSP (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc PrintInstruction
    .assert * = $F8D0, "PrintInstruction must stay at $F8D0."
    ldy #FIRMWARE_PRINT_INSTRUCTION
    bra CallFirmware
.endproc

;; Goes to native mode, keeps the flags, and returns with rtl: how firmware that called a routine in bank $00 gets
;; back.
;;
;; At $F8D4. The firmware pushes its own return address, then this one, so that the routine's rts comes here.
;; Keeps: A, X, Y
.proc NativeReturn
    .assert * = $F8D4, "NativeReturn must stay at $F8D4."
    php
    clc
    xce
    plp
    rtl
.endproc

;; The columns of a double lo-res line.
DOUBLE_COLUMNS = 80

;; Reads the line of an AppleSoft HLIN in double lo-res: two endpoints and AT with the row.
;;
;; At $F8D9, which AppleSoft calls. The first endpoint is checked here. The second is compared too, but nothing acts on
;; it: AppleSoft checks the higher endpoint later.
;; Out: BasicLineStart, HorizontalLineEnd, VerticalLineEnd = as <BasicOrderLine> leaves them
.proc ReadHorizontalLine
    .assert * = $F8D9, "ReadHorizontalLine must stay at $F8D9, where AppleSoft calls it."
    jsr BasicReadByte
    cpx #DOUBLE_COLUMNS
    bcs Reject
    stx BasicLineStart
    jsr BasicTakeComma

    ; The second endpoint.
    jsr BasicReadByte
    cpx #DOUBLE_COLUMNS
    stx HorizontalLineEnd
    stx VerticalLineEnd
    jmp BasicOrderLine

    ;; Stops the program with ILLEGAL QUANTITY.
    Reject:
    jmp BasicRejectLine
.endproc
