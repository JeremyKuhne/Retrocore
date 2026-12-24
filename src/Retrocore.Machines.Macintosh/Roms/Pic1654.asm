; retrocore: style=strict
;; PIC1654 INSTRUCTIONS
;;
;; General Instrument's PIC1654 microcontroller, which the Macintosh SE has on the Apple Desktop Bus with the firmware
;; that AdbTransceiver.asm builds. The assembler has no PIC1654 instructions of its own: this file defines a macro for
;; each, under .cpu Pic1654, and they expand only under it. A source includes it, and then writes the firmware.
;;
;; Each macro writes its instruction, a 12-bit word, as a word of the ROM's dump: 16 bits, low byte first. So the
;; program counter counts words while addresses in the source count bytes, and the macros for GOTO and CALL halve them.
;; The names and operands are those of General Instrument's data manual, in lowercase: "movf Port, TO_W". Where an
;; instruction can put its result in W or in the register, <TO_W> asks for W, and nothing for the register.
;;
;; Registers: W, the working register, and 32 registers of the file, of which the first are <PicFile>'s. The return
;; stack has two levels.
;;
;; Source: General Instrument's PIC Series Microcomputer Data Manual (1983).
;;
;; Maintained by hand. MacSeRomSourceTests check the firmware that uses it, byte for byte.

    .cpu Pic1654

;; Of an instruction whose result goes to W instead of to the register.
TO_W = 0

;; The registers of the file with a job of their own. The PIC1654 has memory from 7 on.
.enum PicFile
    ;; Not a register: an instruction with it uses the one whose number is in <PicFile::SELECT>.
    ;; Also: F0 (GIPIC83)
    INDIRECT = 0
    ;; Counts the pulses of a pin.
    ;; Also: F1 (GIPIC83), RTCC (GIPIC83)
    COUNTER = 1
    ;; The program counter's low 8 bits. The ninth becomes 0 when something is written here.
    ;; Also: F2 (GIPIC83), PC (GIPIC83)
    PROGRAM_COUNTER = 2
    ;; The status: <PicStatus>.
    ;; Also: F3 (GIPIC83)
    STATUS = 3
    ;; The number of the register that <PicFile::INDIRECT> is, 5 bits. The other three read as ones.
    ;; Also: F4 (GIPIC83), FSR (GIPIC83)
    SELECT = 4
    ;; Port A, 4 bits.
    ;; Also: F5 (GIPIC83)
    PORT_A = 5
    ;; Port B, 8 bits.
    ;; Also: F6 (GIPIC83)
    PORT_B = 6
.endenum

;; The bits of <PicFile::STATUS>.
.enum PicStatus
    ;; The carry: set by a sum over 8 bits and by a difference that isn't negative, and the bit that a rotation moves
    ;; out.
    CARRY = 0
    ;; The carry out of the low 4 bits.
    DIGIT_CARRY = 1
    ;; Set for a result of 0.
    ZERO = 2
.endenum

; Moves.

;; Writes the word of an instruction that works on a register of the file.
;; Parameters:
;;   operation = the instruction, with the other bits 0
;;   file = the register
;;   to = <TO_W>, or nothing for the register
.macro PicFileWord operation, file, to
    .assert (file) >= 0 && (file) < 32, "The PIC1654 has 32 registers."
    .ifblank to
        .word operation | $20 | (file)
    .else
        .assert (to) = TO_W, "The result goes to W with TO_W, or to the register with nothing."
        .word operation | (file)
    .endif
.endmacro

;; Writes the word of an instruction that works on a bit of a register.
;; Parameters:
;;   operation = the instruction, with the other bits 0
;;   file = the register
;;   bit = the bit, 0 to 7
.macro PicBitWord operation, file, bit
    .assert (file) >= 0 && (file) < 32 && (bit) >= 0 && (bit) < 8, "A bit is 0 to 7, of one of 32 registers."
    .word operation | (bit) << 5 | (file)
.endmacro

;; Writes the word of an instruction with a constant.
;; Parameters:
;;   operation = the instruction, with the other bits 0
;;   value = the constant, a byte
.macro PicLiteralWord operation, value
    .assert (value) >= 0 && (value) < 256, "The constant is a byte."
    .word operation | (value)
.endmacro

;; MOVF: copies a register to W, or to itself, and sets the zero bit for a 0.
.macro movf file, to
    PicFileWord $200, file, to
.endmacro

;; MOVWF: copies W to a register.
.macro movwf file
    PicFileWord $000, file
.endmacro

;; MOVLW: puts a constant in W.
.macro movlw value
    PicLiteralWord $C00, value
.endmacro

;; NOP: does nothing.
.macro nop
    .word $000
.endmacro

;; CLRF: clears a register, and sets the zero bit.
.macro clrf file
    PicFileWord $040, file
.endmacro

;; CLRW: clears W, and sets the zero bit.
.macro clrw
    .word $040
.endmacro

;; SWAPF: exchanges a register's low and high 4 bits.
.macro swapf file, to
    PicFileWord $380, file, to
.endmacro

; Arithmetic and logic.

;; ADDWF: adds W to a register.
.macro addwf file, to
    PicFileWord $1C0, file, to
.endmacro

;; SUBWF: subtracts W from a register.
.macro subwf file, to
    PicFileWord $080, file, to
.endmacro

;; INCF: adds 1 to a register, and sets the zero bit for a 0.
.macro incf file, to
    PicFileWord $280, file, to
.endmacro

;; DECF: subtracts 1 from a register, and sets the zero bit for a 0.
.macro decf file, to
    PicFileWord $0C0, file, to
.endmacro

;; ANDWF: ands W and a register.
.macro andwf file, to
    PicFileWord $140, file, to
.endmacro

;; IORWF: ors W and a register.
.macro iorwf file, to
    PicFileWord $100, file, to
.endmacro

;; XORWF: exclusive-ors W and a register.
.macro xorwf file, to
    PicFileWord $180, file, to
.endmacro

;; COMF: complements a register.
.macro comf file, to
    PicFileWord $240, file, to
.endmacro

;; RLF: rotates a register left, by way of the carry.
.macro rlf file, to
    PicFileWord $340, file, to
.endmacro

;; RRF: rotates a register right, by way of the carry.
.macro rrf file, to
    PicFileWord $300, file, to
.endmacro

;; ANDLW: ands a constant and W.
.macro andlw value
    PicLiteralWord $E00, value
.endmacro

;; IORLW: ors a constant and W.
.macro iorlw value
    PicLiteralWord $D00, value
.endmacro

;; XORLW: exclusive-ors a constant and W.
.macro xorlw value
    PicLiteralWord $F00, value
.endmacro

;; BCF: clears a register's bit.
.macro bcf file, bit
    PicBitWord $400, file, bit
.endmacro

;; BSF: sets a register's bit.
.macro bsf file, bit
    PicBitWord $500, file, bit
.endmacro

; Transfers of control.

;; BTFSC: skips the next instruction if a register's bit is clear.
.macro btfsc file, bit
    PicBitWord $600, file, bit
.endmacro

;; BTFSS: skips the next instruction if a register's bit is set.
.macro btfss file, bit
    PicBitWord $700, file, bit
.endmacro

;; DECFSZ: subtracts 1 from a register, and skips the next instruction if the result is 0.
.macro decfsz file, to
    PicFileWord $2C0, file, to
.endmacro

;; INCFSZ: adds 1 to a register, and skips the next instruction if the result is 0.
.macro incfsz file, to
    PicFileWord $3C0, file, to
.endmacro

;; GOTO: goes on at target.
.macro goto target
    .assert ((target) & 1) = 0 && (target) < $400, "The PIC1654 has 512 words."
    .word $A00 | (target) / 2
.endmacro

;; CALL: calls target, which is in the first 256 words.
.macro call target
    .assert ((target) & 1) = 0 && (target) < $200, "CALL reaches the first 256 words."
    .word $900 | (target) / 2
.endmacro

;; RETLW: returns from a call, with a constant in W.
.macro retlw value
    PicLiteralWord $800, value
.endmacro
