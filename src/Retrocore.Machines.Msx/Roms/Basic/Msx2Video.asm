; retrocore: style=strict

;; The statements for the video chip that an MSX2 and after have in the extension ROM, and what was put where the first
;; MSXs have theirs.

;; The VDP statement: writes to a register of the video chip.
;;
;; In: HL = the text, at the "("
;; Errors: Syntax error, Illegal function call
.proc VdpStatement
    LD IX,Extension::VdpStatement
    JP Bios::CallExtension
.endproc

;; Tells which of a pad's values are 0 to 255, for <PadFunction>: X and Y of a touch pad and the light pen, but not a
;; mouse's, which have a sign.
;;
;; In: A = 0 to 19, what PAD reads
;; Out: A = 0 or 1 for such an X or Y, any other number for the rest
;; Keeps: BC, DE, HL
.proc ClassifyPad
    ADD A,4
    AND $F3                             ; 16 and more stay so: a mouse
    DEC A
    RET
.endproc

;; What is left of the first MSXs' <VdpStatement>.
UnusedVdp:
    JP Bios::WriteVdp

;; The VDP function: gives what was written to a register of the video chip, or its status.
;;
;; In: HL = the text, at the token
;; Out: Accumulator = the value, HL = the text after the ")"
;; Errors: Syntax error, Illegal function call
.proc VdpFunction
    LD IX,Extension::VdpFunction
    JP Bios::CallExtension
.endproc

;; What is left of the first MSXs' <VdpFunction>.
UnusedVdpFunction:
    LD D,0
    LD HL,VdpRegister0
    ADD HL,DE
    LD A,[HL]
    CALL ReturnByte
    POP HL
    RET

;; The BASE statement: sets where a table of the video chip is.
;;
;; In: HL = the text, at the "("
;; Errors: Syntax error, Illegal function call
.proc BaseStatement
    LD IX,Extension::BaseStatement
    JP Bios::CallExtension
.endproc

;; Goes on with the start, once <Start> has found the RAM: selects it, clears the work area, and notes which slots are
;; expanded and what each has selected.
;;
;; In: SP = the RAM's place: the primary slots in its high byte and the secondary ones in its low byte, as their
;;   registers take them; C = the expanded slots, slot 3's in bit 0 and slot 0's in bit 3
.proc InitializeWorkArea
    LD HL,0
    ADD HL,SP
    LD A,H
    OUT [SlotSelect],A
    LD A,L
    LD [SecondarySlotRegister],A
    LD A,C
    LD BC,$0C77                         ; up to $FFF7
    LD DE,ReadPrimary+1
    LD HL,ReadPrimary
    LD [HL],0
    LDIR
    LD C,A
    LD B,4
    LD HL,ExpandedSlots+3
    NextSlot:
    RR C
    SBC A,A
    AND $80
    LD [HL],A
    DEC HL
    DJNZ NextSlot

    ; Read each slot's register, through page 3. A slot that isn't expanded gives something, which nothing uses.
    IN A,[SlotSelect]
    LD C,A
    XOR A
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD L,A
    LD A,$40
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD H,A
    LD A,$80
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD E,A
    LD A,$C0
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD D,A
    LD A,C
    OUT [SlotSelect],A
    LD [SecondarySlots],HL
    EX DE,HL
    LD [SecondarySlots+2],HL
    IM 1
    JP InitializeBasic
.endproc

.if MODEL < MODEL_FSA1WX
;; Waits about 0.35 seconds, and goes on with the start.
.proc WaitAndFindMemory
    LD HL,$A0F9
    Wait:
    DEC HL
    LD A,H
    OR L
    JR NZ,Wait
    JP Start::FindMemory
.endproc

;; What is left of the first MSXs' `BaseMasks`.
UnusedMasks:
    .word $07FF
.else
;; What is left of the first MSXs' `BaseMasks`.
UnusedMasks:
    .byte $00
    .word $07FF
    .word $03FF, $003F, $07FF, $007F, $07FF
.endif

;; The BASE function: gives where a table of the video chip is.
;;
;; In: HL = the text, at the token
;; Out: Accumulator = the address, HL = the text after the ")"
;; Errors: Syntax error, Illegal function call
.proc BaseFunction
    LD IX,Extension::BaseFunction
    JP Bios::CallExtension
.endproc

.if MODEL < MODEL_FSA1WX
;; Sets the video chip to 50 frames a second, for <Start>, with the cassette's motor off.
.proc SetPalFrame
    LD A,$50
    OUT [KeyboardRow],A
    LD A,$02
    OUT [VdpControl],A
    LD A,$80 | 9
    OUT [VdpControl],A
    JP WaitAndFindMemory
.endproc

;; What is left of the first MSXs' <BaseFunction>.
UnusedBase:
    RET
.elseif MODEL < MODEL_FSA1ST
;; What is left of the first MSXs' <BaseFunction>.
UnusedBase:
    LD D,0
    LD HL,Screen0Names
    ADD HL,DE
    ADD HL,DE
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    CALL UnsignedToSingle
    POP HL
    RET
.else
;; Calls a cartridge's STATEMENT routine in page 2 with the stack at the end of <LineBuffer>, for
;; <CallStatementRoutine>.
;;
;; In: IX = the routine's address, IY = its slot in the high byte
;; Out: carry = set if it doesn't know the statement
.proc CallWithOwnStack
    EX AF,AF'
    LD [LineBuffer+256],SP
    LD SP,LineBuffer+256
    CALL Bios::CallSlot
    LD SP,[LineBuffer+256]
    RET
.endproc
.endif

;; The VPOKE statement: writes a byte to video memory.
;;
;; In: HL = the text after VPOKE
;; Errors: Syntax error, Illegal function call
.proc VpokeStatement
    LD IX,Extension::VpokeStatement
    JR ShowTitleLines::ToExtension
.endproc

;; Shows BASIC's prompt: `Ok`, or what `SET PROMPT` chose.
.proc ShowPrompt
    LD IX,Extension::ShowPrompt
    JR ShowTitleLines::ToExtension
.endproc

;; Sets the screen up again as the clock's memory has it, and shows the first lines of the title, for <ShowTitle>.
.proc ShowTitleLines
    LD IX,Extension::ShowTitle
    ToExtension:
    JP Bios::CallExtension
.endproc

;; The VPEEK function: gives a byte of video memory.
;;
;; In: Accumulator = the address
;; Out: Accumulator = the byte
;; Errors: Illegal function call
.proc VpeekFunction
    LD IX,Extension::VpeekFunction
    JP Bios::CallExtension
.endproc

;; What is left of the first MSXs' <VpeekFunction>.
UnusedVpeek:
    .word ReturnByte
