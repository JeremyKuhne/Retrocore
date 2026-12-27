; retrocore: style=strict

;; The restarts, $0000 to $003F, which are also copied to the RAM below, so that they work with the ROM on or off.
;;
;; `RST 0` starts the computer afresh. `RST 1` to `RST 5` are instructions of their own, for calls and jumps between the
;; ROMs and the RAM, and `RST 4` loads a byte of the RAM: two bytes follow `RST 1`, `RST 2`, `RST 3` and `RST 5`. `RST
;; 6` is the user's, and the interrupts come to `RST 7`. Between the restarts are entries for programs to call.

.scope Kernel continued

;; Starts the computer afresh: turns the upper ROM off, chooses mode 1, and goes on with <Machine::Restart>.
;; Also: RESET_ENTRY (SOFT968)
.proc Reset
    LD BC,Port::GATE_ARRAY|GateArray::MODE_AND_ROMS|GateArray::UPPER_ROM_OFF|1
    OUT [C],C
    JP Machine::Restart
.endproc

;; Jumps to a routine in the lower 16K, in the ROM or the RAM: `RST $08` and a word stand in for `JP`.
;;
;; Bits 0 to 13 of the word are the address, a set bit 14 turns the lower ROM off, and a set bit 15 the upper ROM. When
;; the routine returns, the ROMs are as they were.
;;
;; <LowJump> does it.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: LOW_JUMP (SOFT968)
.proc Restart08
    JP LowJump
.endproc

;; Jumps to the routine in the lower 16K whose word, as after <Restart08>, is in HL.
;; In: HL = the word
;; Also: KL_LOW_PCHL (SOFT968)
.proc LowJumpHlEntry
    JP LowJumpHl
.endproc

;; Jumps to the address in BC.
;; In: BC = the address
;; Also: PCBC_INSTRUCTION (SOFT968)
.proc JumpBc
    PUSH BC
    RET
.endproc

;; Calls a routine in another ROM of the program's own: `RST $10` and a word stand in for `CALL`.
;;
;; Bits 0 to 13 of the word are the address, less $C000, and bits 14 and 15 are added to the foreground ROM's number.
;; <SideCall> does it.
;; Also: SIDE_CALL (SOFT968)
.proc Restart10
    JP SideCall
.endproc

;; Calls the routine whose word, as after <Restart10>, is in HL.
;; In: HL = the word
;; Keeps: IY
;; Also: KL_SIDE_PCHL (SOFT968)
.proc SideJumpHlEntry
    JP SideJumpHl
.endproc

;; Jumps to the address in DE.
;; In: DE = the address
;; Also: PCDE_INSTRUCTION (SOFT968)
.proc JumpDe
    PUSH DE
    RET
.endproc

;; Calls a routine in any ROM or in the RAM: `RST $18` and a word stand in for `CALL`.
;;
;; The word is the address of three bytes: the routine's address, and its ROM's number or how the ROMs are to be, from
;; <ROMS_UPPER_LOWER> on. <FarCall> does it.
;; Also: FAR_CALL (SOFT968)
.proc Restart18
    JP FarCall
.endproc

;; Calls a routine in any ROM or in the RAM.
;; In: HL = the routine; C = its ROM's number, or how the ROMs are to be, from <ROMS_UPPER_LOWER> on
;; Also: KL_FAR_PCHL (SOFT968)
.proc FarJumpHlEntry
    JP FarJumpHl
.endproc

;; Jumps to the address in HL.
;; In: HL = the address
;; Also: PCHL_INSTRUCTION (SOFT968)
.proc JumpHl
    JP [HL]
.endproc

    .byte $00                           ; not used

;; Loads A from the RAM at HL, whether the ROMs are on or off: `RST $20` stands in for `LD A,[HL]`. <LoadFromRam> does
;; it.
;; In: HL = the address
;; Out: A = the byte
;; Keeps: BC, DE, HL, IX, IY
;; Also: RAM_LAM (SOFT968)
.proc Restart20
    JP LoadFromRam
.endproc

;; Calls the routine whose three bytes, as after <Restart18>, are at HL.
;; In: HL = the address of the three bytes
;; Also: KL_FAR_ICALL (SOFT968)
.proc FarCallIndirectEntry
    JP FarCallIndirect
.endproc

    .res 2, $00                         ; not used

;; Jumps to a routine with the lower ROM on: `RST $28` and a word, the address, stand in for `JP`. <FirmJump> does it.
;; Also: FIRM_JUMP (SOFT968)
.proc Restart28
    JP FirmJump
.endproc

    .byte $00                           ; in the RAM <Restart30> notes here how the ROMs were

;; The end of <Restart30> in the ROM: turns the lower ROM off, by C, and goes on at the next address, $0030, which is in
;; the RAM then.
.proc LeaveRom
    OUT [C],C
    EXX
    EI
    ; Falls into Restart30.
.endproc

;; The user's restart. In the RAM a program can put a jump here.
;;
;; In the ROM this notes in the RAM how the ROMs were, turns the lower ROM off and goes on in the RAM, at the same
;; address. Until a program puts something there, that is an `RST 0`.
;; Also: USER_RESTART (SOFT968)
.proc Restart30
    DI
    EXX
    LD HL,$2B
    LD [HL],C
    JR TurnRomOff
.endproc

;; Where the interrupts come. <Interrupt> takes them.
;; Also: INTERRUPT_ENTRY (SOFT968)
.proc Restart38
    JP Interrupt
.endproc

;; Where an interrupt that isn't the gate array's goes, in the RAM: a program that has a device which makes them puts a
;; jump in these five bytes. It is called with the lower ROM off.
;; Keeps: A, BC, DE, HL, IX, IY
;; Also: EXT_INTERRUPT (SOFT968)
.proc ExternalInterrupt
    RET
.endproc

    .res 4, $00                         ; not used

;; The rest of <Restart30>, past what is copied to the RAM: C gets the bit that turns the lower ROM off.
.proc TurnRomOff
    SET 2,C
    JR LeaveRom
.endproc

;; Copies the restarts to the RAM at the same addresses, but with an `RST 0` at $0030, and the high kernel to its place
;; at <HIGH_KERNEL>. Then it goes on as <ChokeOff>.
;; Keeps: IX, IY
.proc InitializeHighKernel
    LD HL,RESTARTS_SIZE
    CopyRestarts:
    DEC L
    LD A,[HL]
    LD [HL],A
    JR NZ,CopyRestarts

    ; The user's restart is an RST 0 in the RAM.
    LD A,$C7                            ; RST 0
    LD [Restart30],A

    ; And the high kernel.
    LD HL,HighKernelImage
    LD DE,HIGH_KERNEL
    LD BC,HIGH_KERNEL_SIZE
    LDIR
    ; Falls into ChokeOff.
.endproc

.endscope
