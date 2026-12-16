; retrocore: style=strict
;; COP421 INSTRUCTIONS
;;
;; National Semiconductor's COP421 microcontroller, which the Lisa uses twice: one reads the keyboard and the other
;; keeps the clock, the mouse and the power switch, each running the same 1K firmware (CopRom.asm). The assembler has
;; no COP421 instructions of its own: this file defines a macro for each, under .cpu Cop421, and they expand only
;; under it. A source includes it, then writes the firmware under .cpu Cop421.
;;
;; Each macro writes its instruction's bytes, named and written as National's COP420/421 data sheet writes them, in
;; lowercase: "lbi 0, $F", "jp Loop". Where the data sheet's assembler picks a form by where the instruction is, as
;; for JP and JSRP, or by its operand, as for LBI, the macro does too, and an .assert names a target that no form
;; reaches.
;;
;; Registers: A, the 4-bit accumulator; B, the RAM address, Br (register, bits 4-5) and Bd (digit, bits 0-3); M, the
;; RAM digit B addresses; C, the carry; Q, the 8-bit L port latch; SA, SB and SC, the subroutine return stack; G, D,
;; L and SI/SO/SK, the ports. The COP421 is the COP420 without its IN port, so ININ and INIL read 0.
;;
;; Sources: National's COP420/COP421 data sheet and MAME's cop400.cpp, which Cop421Processor follows.
;;
;; Maintained by hand. LisaChipSourceTests check the firmware that uses it, byte for byte.

    .cpu Cop421

; Arithmetic.

;; ASC: adds M and C to A, sets C to the carry and skips the next instruction if it is set.
.macro asc
    .byte $30
.endmacro

;; ADD: adds M to A, leaving C alone.
.macro add
    .byte $31
.endmacro

;; ADT: adds ten to A, for decimal adjustment.
.macro adt
    .byte $4A
.endmacro

;; AISC: adds y, 1 to 15, to A and skips the next instruction on a carry.
.macro aisc y
    .if (y) < 1 || (y) > 15
        .error "AISC adds 1 to 15."
    .endif
    .byte $50 | (y)
.endmacro

;; CASC: adds M and C to A's complement, sets C to the carry and skips the next instruction if it is set.
.macro casc
    .byte $10
.endmacro

;; CLRA: clears A.
.macro clra
    .byte $00
.endmacro

;; COMP: complements A.
.macro comp
    .byte $40
.endmacro

;; NOP: does nothing.
.macro nop
    .byte $44
.endmacro

;; RC: clears C.
.macro rc
    .byte $32
.endmacro

;; SC: sets C.
.macro sc
    .byte $22
.endmacro

;; XOR: exclusive-ors M into A.
.macro xor
    .byte $02
.endmacro

; Transfers of control.

;; JID: jumps within the 256-byte block of the next instruction to the address in the byte A and M point to there.
.macro jid
    .byte $FF
.endmacro

;; JMP: jumps to target, anywhere in the 1K.
.macro jmp target
    .byte $60 | ((target) >> 8), (target) & $FF
.endmacro

;; Whether the address after the instruction at * is in the subroutine pages 2 and 3 ($080-$0FF), 1 or 0, where JP
;; reaches its own 128 bytes and the JSRP encoding is JP's.
.define AFTER_IN_SUBROUTINE_PAGES (((* + 1) & $380) = $080)

;; JP: jumps to target in one byte. Where the address after it is in the subroutine pages 2 and 3 ($080-$0FF), it
;; reaches those 128 bytes; elsewhere it reaches its own 64-byte page. Neither form reaches the last byte of a 64-byte
;; page, whose encoding is JID's (or, at $0BF, LQID's).
.macro jp target
    .assert AFTER_IN_SUBROUTINE_PAGES || (((target) ^ (* + 1)) & $3C0) = 0, "JP reaches its own 64-byte page."
    .assert .not AFTER_IN_SUBROUTINE_PAGES || ((target) & $380) = $080, "JP from $07F-$0FE reaches $080-$0FF."
    .assert ((target) & $3F) != $3F, "JP can't reach a 64-byte page's last byte."
    .byte $80 | (.not AFTER_IN_SUBROUTINE_PAGES << 6) | ((target) & ($3F | (AFTER_IN_SUBROUTINE_PAGES << 6)))
.endmacro

;; JSRP: calls target in the subroutine page 2 ($080-$0BE) in one byte, from outside the subroutine pages.
.macro jsrp target
    .assert .not AFTER_IN_SUBROUTINE_PAGES, "JSRP can't be used at $07F-$0FE, where its encoding is JP's."
    .assert ((target) & $3C0) = $080 && (target) != $0BF, "JSRP calls $080-$0BE."
    .byte $80 | ((target) & $3F)
.endmacro

;; JSR: calls target, anywhere in the 1K.
.macro jsr target
    .byte $68 | ((target) >> 8), (target) & $FF
.endmacro

;; RET: returns from a subroutine.
.macro ret
    .byte $48
.endmacro

;; RETSK: returns from a subroutine and skips the instruction after the call.
.macro retsk
    .byte $49
.endmacro

; Memory.

;; CAMQ: copies A and M to Q, A to its high four bits.
.macro camq
    .byte $33, $3C
.endmacro

;; CQMA: copies Q to M and A, its high four bits to M.
.macro cqma
    .byte $33, $2C
.endmacro

;; LD: loads M into A, then exclusive-ors r into Br.
.macro ld r
    RegisterOperand r
    .byte $05 | ((r) << 4)
.endmacro

;; LDD: loads A from register r's digit d, leaving B alone.
.macro ldd r, d
    RegisterOperand r
    DigitOperand d
    .byte $23, ((r) << 4) | (d)
.endmacro

;; LQID: loads Q from the byte A and M point to in the 256-byte block of the next instruction, pushing and popping
;; the return stack to do it.
.macro lqid
    .byte $BF
.endmacro

;; RMB: clears bit bit of M.
.macro rmb bit
    .if (bit) = 0
        .byte $4C
    .elseif (bit) = 1
        .byte $45
    .elseif (bit) = 2
        .byte $42
    .elseif (bit) = 3
        .byte $43
    .else
        .error "RMB clears bit 0 to 3."
    .endif
.endmacro

;; SMB: sets bit bit of M.
.macro smb bit
    .if (bit) = 0
        .byte $4D
    .elseif (bit) = 1
        .byte $47
    .elseif (bit) = 2
        .byte $46
    .elseif (bit) = 3
        .byte $4B
    .else
        .error "SMB sets bit 0 to 3."
    .endif
.endmacro

;; STII: stores y in M, then counts Bd up.
.macro stii y
    DigitOperand y
    .byte $70 | (y)
.endmacro

;; X: exchanges A and M, then exclusive-ors r into Br.
.macro x r
    RegisterOperand r
    .byte $06 | ((r) << 4)
.endmacro

;; XAD: exchanges A with register r's digit d, leaving B alone.
.macro xad r, d
    RegisterOperand r
    DigitOperand d
    .byte $23, $80 | ((r) << 4) | (d)
.endmacro

;; XDS: exchanges A and M, exclusive-ors r into Br and counts Bd down, skipping the next instruction if it went
;; from 0 to 15.
.macro xds r
    RegisterOperand r
    .byte $07 | ((r) << 4)
.endmacro

;; XIS: exchanges A and M, exclusive-ors r into Br and counts Bd up, skipping the next instruction if it went from
;; 15 to 0.
.macro xis r
    RegisterOperand r
    .byte $04 | ((r) << 4)
.endmacro

; Registers.

;; CAB: copies A to Bd.
.macro cab
    .byte $50
.endmacro

;; CBA: copies Bd to A.
.macro cba
    .byte $4E
.endmacro

;; LBI: loads B with register r and digit d: one byte for a digit of 9 to 15 or 0, otherwise two. An LBI that
;; follows an executed LBI is skipped, so a run of them gives the first's.
.macro lbi r, d
    RegisterOperand r
    DigitOperand d
    .if (d) = 0 || (d) >= 9
        .byte ((r) << 4) | (((d) - 1) & $0F)
    .else
        .byte $33, $80 | ((r) << 4) | (d)
    .endif
.endmacro

;; LEI: loads y into EN, the enable register.
.macro lei y
    DigitOperand y
    .byte $33, $60 | (y)
.endmacro

;; XABR: exchanges A with Br, A's high two bits cleared.
.macro xabr
    .byte $12
.endmacro

; Tests.

;; SKC: skips the next instruction if C is set.
.macro skc
    .byte $20
.endmacro

;; SKE: skips the next instruction if A equals M.
.macro ske
    .byte $21
.endmacro

;; SKGZ: skips the next instruction if the G port's four inputs are all 0.
.macro skgz
    .byte $33, $21
.endmacro

;; SKGBZ: skips the next instruction if bit bit of the G port is 0.
.macro skgbz bit
    BitOperand bit
    .byte $33, (((bit) & 1) << 4) | ((bit) & 2) | 1
.endmacro

;; SKMBZ: skips the next instruction if bit bit of M is 0.
.macro skmbz bit
    BitOperand bit
    .byte (((bit) & 1) << 4) | ((bit) & 2) | 1
.endmacro

;; SKT: skips the next instruction if the timer has overflowed since the last SKT.
.macro skt
    .byte $41
.endmacro

; Input and output.

;; ING: copies the G port's inputs to A.
.macro ing
    .byte $33, $2A
.endmacro

;; ININ: copies the IN port's inputs to A: 0 on the COP421, which has no IN port.
.macro inin
    .byte $33, $28
.endmacro

;; INIL: copies the IN port's latches to A and clears them: 0 on the COP421, which has no IN port.
.macro inil
    .byte $33, $29
.endmacro

;; INL: copies the L port's inputs to M (the high four bits) and A.
.macro inl
    .byte $33, $2E
.endmacro

;; OBD: copies Bd to the D port's outputs.
.macro obd
    .byte $33, $3E
.endmacro

;; OGI: copies y to the G port's outputs.
.macro ogi y
    DigitOperand y
    .byte $33, $50 | (y)
.endmacro

;; OMG: copies M to the G port's outputs.
.macro omg
    .byte $33, $3A
.endmacro

;; XAS: exchanges A with SIO, the serial shift register, and copies C to SK's latch (SKL).
.macro xas
    .byte $4F
.endmacro

; The checks and encodings the macros share.

;; Checks that r, an instruction's register operand, is 0 to 3.
.macro RegisterOperand r
    .if (r) < 0 || (r) > 3
        .error "A register is 0 to 3."
    .endif
.endmacro

;; Checks that d, an instruction's digit operand, is 0 to 15.
.macro DigitOperand d
    .if (d) < 0 || (d) > 15
        .error "A digit is 0 to 15."
    .endif
.endmacro

;; Checks that bit, an instruction's bit operand, is 0 to 3.
.macro BitOperand bit
    .if (bit) < 0 || (bit) > 3
        .error "A bit is 0 to 3."
    .endif
.endmacro
