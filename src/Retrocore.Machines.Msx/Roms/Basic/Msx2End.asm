; retrocore: style=strict

;; The end of an MSX2's BASIC, with what other ROMs and page 0 of this one need in page 1.

;; Reads a byte in page 0 of a slot inside slot 0, for <Bios::ReadSlot>, which would lose its own page.
;;
;; In: A = the slot, as <Bios::ReadSlot> takes it; HL = the address
;; Out: A, E = the byte
;; Keeps: HL
.proc ReadPage0
    CALL SelectPage0
    LD E,[HL]
    JR WritePage0::Restore
.endproc

;; Writes a byte in page 0 of a slot inside slot 0, for <Bios::WriteSlot>.
;;
;; In: A = the slot, as <Bios::ReadSlot> takes it; HL = the address; E = the byte
;; Out: A = the byte
;; Keeps: E, HL
.proc WritePage0
    CALL SelectPage0
    LD [HL],E
    Restore:
    IN A,[SlotSelect]
    AND $3F
    OUT [SlotSelect],A
    LD A,C
    JR SelectPage0::Finish
.endproc

;; Selects a slot inside slot 0 for page 0.
;;
;; In: A = the slot, as <Bios::ReadSlot> takes it
;; Out: B = <SlotSelect> as it was; C = slot 0's secondary slots as they were
;; Entry: Finish = with the secondary slots to select in A and slot 0 selected for page 3: gives page 3 back
;; Keeps: E, HL
.proc SelectPage0
    RRCA
    RRCA
    AND $03
    LD D,A
    IN A,[SlotSelect]
    LD B,A
    AND $3F                             ; the register is at the end of page 3
    OUT [SlotSelect],A
    LD A,[SecondarySlotRegister]
    CPL
    LD C,A
    AND $FC
    OR D
    LD D,A
    Finish:
    LD [SecondarySlotRegister],A
    LD A,B
    OUT [SlotSelect],A
    LD A,E
    RET
.endproc

;; Unused.
UnusedBytes:
    .if MODEL < MODEL_FSA1WX
    .res 7, $00
    .else
    .res 4, $00
    .endif

;; Calls a cartridge's start for <StartCartridges> when the next frame has begun, which leaves the video chip's
;; interrupt off.
;;
;; In: IX = the address, IY = the slot in the high byte
.proc CallAfterFrame
    IN A,[VdpControl]
    RLCA
    JR NC,CallAfterFrame
    JP Bios::CallSlot
.endproc

.if MODEL >= MODEL_FSA1WX
;; Calls the extended BIOS, for the extension ROM.
.proc CallExtended
    JP HookExtended
.endproc
.endif

;; Calls a function of MSX-DOS, for the extension ROM.
;;
;; In: C = the function's number
.proc CallDos
    JP FunctionsJump
.endproc
