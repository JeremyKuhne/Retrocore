; retrocore: style=strict

;; The high kernel, which is copied to the RAM at $B900: the changes of ROM, the interrupt, and what programs call for
;; them.
;;
;; While the firmware runs, BC' has what the gate array was last told: `B'` is its port, and `C'` the screen's mode in
;; bits 0 and 1, and in bits 2 and 3 which ROMs are off. The carry of AF' is set only in an interrupt.

.scope Kernel continued

;; The high kernel as it is in the ROM.
HighKernelImage:
    .logicalorg HIGH_KERNEL

; The high jump block. Programs call these.

;; Inherit: <EnableUpperRom>
;; Also: KL_U_ROM_ENABLE (SOFT968)
.proc EnableUpperRomEntry
    JP EnableUpperRom
.endproc

;; Inherit: <DisableUpperRom>
;; Also: KL_U_ROM_DISABLE (SOFT968)
.proc DisableUpperRomEntry
    JP DisableUpperRom
.endproc

;; Inherit: <EnableLowerRom>
;; Also: KL_L_ROM_ENABLE (SOFT968)
.proc EnableLowerRomEntry
    JP EnableLowerRom
.endproc

;; Inherit: <DisableLowerRom>
;; Also: KL_L_ROM_DISABLE (SOFT968)
.proc DisableLowerRomEntry
    JP DisableLowerRom
.endproc

;; Inherit: <RestoreRoms>
;; Also: KL_ROM_RESTORE (SOFT968)
.proc RestoreRomsEntry
    JP RestoreRoms
.endproc

;; Inherit: <SelectRom>
;; Also: KL_ROM_SELECT (SOFT968)
.proc SelectRomEntry
    JP SelectRom
.endproc

;; Inherit: <GetRom>
;; Also: KL_CURR_SELECTION (SOFT968)
.proc GetRomEntry
    JP GetRom
.endproc

;; Inherit: <ProbeRom>
;; Also: KL_PROBE_ROM (SOFT968)
.proc ProbeRomEntry
    JP ProbeRom
.endproc

;; Inherit: <DeselectRom>
;; Also: KL_ROM_DESELECT (SOFT968)
.proc DeselectRomEntry
    JP DeselectRom
.endproc

;; Inherit: <CopyUp>
;; Also: KL_LDIR (SOFT968)
.proc CopyUpEntry
    JP CopyUp
.endproc

;; Inherit: <CopyDown>
;; Also: KL_LDDR (SOFT968)
.proc CopyDownEntry
    JP CopyDown
.endproc

;; Tests whether a synchronous event waits that has a higher priority than the one that runs.
;; Out: carry = set if there is one
;; Keeps: BC, DE, HL, IX, IY
;; Also: KL_POLL_SYNCHRONOUS (SOFT968)
.proc PollSynchronous
    LD A,[SynchronousEvents+1]
    OR A
    RET Z
    PUSH HL
    DI
.if MODEL != 464
    JR Compare

    ; Nothing in the firmware comes here: it makes the next interrupt read the keyboard and count the tickers.
    LD HL,InterruptsToTick
    LD [HL],1
    RET
    Compare:
.endif
    LD HL,[SynchronousEvents]
    LD A,H
    OR A
    JR Z,Done
    INC HL
    INC HL
    INC HL                              ; HL = the first event's class
    LD A,[CurrentPriority]
    CP [HL]
    Done:
    POP HL
    EI
    RET
.endproc

; retrocore: ignore=keeps:A|F|BC|DE|HL -- the two EX AF,AF' and EXX give them back
;; Takes an interrupt, 300 times a second or from a device.
;;
;; The gate array ends its interrupt when it is taken. A device goes on with its own, so when interrupts are let in for
;; a moment here, with the carry of AF' set, one that comes at once is a device's, and goes to <ExternalInterrupt>.
;; Keeps: A, F, BC, DE, HL, IX, IY
.proc Interrupt
    DI
    EX AF,AF'
    JR C,DeviceInterrupt
    EXX
    LD A,C
    SCF
    EI                                  ; a device's interrupt comes here
    EX AF,AF'
    DI
    PUSH AF
    RES LOWER_ROM_BIT,C
    OUT [C],C
    CALL ScanTimers
    RunEvents:
    OR A
    EX AF,AF'
    LD C,A
    LD B,>Port::GATE_ARRAY
    LD A,[InterruptFlags]
    OR A
    JR Z,Done                           ; nothing waits
    JP M,Done                           ; events run already
    LD A,C
    AND GateArray::BOTH_ROMS_OFF
    PUSH AF
    RES LOWER_ROM_BIT,C
    EXX
    CALL RunPendingEvents
    EXX
    POP HL
    LD A,C
    AND <(~GateArray::BOTH_ROMS_OFF&$FF) ; the ROMs as they were, but the mode may be another
    OR H
    LD C,A
    Done:
    OUT [C],C
    EXX
    POP AF
    EI
    RET
.endproc

;; Goes on with an interrupt that came from a device: calls <ExternalInterrupt>, with the lower ROM off.
.proc DeviceInterrupt
    EX AF,AF'
    POP HL                              ; the interrupt came in <Interrupt>, which isn't gone back to
    PUSH AF
    SET LOWER_ROM_BIT,C
    OUT [C],C
    CALL ExternalInterrupt
    JR Interrupt::RunEvents
.endproc

;; Jumps to the routine in the lower 16K whose word is in HL.
;; In: HL = the address, bit 14 set to turn the lower ROM off, and bit 15 the upper ROM
.proc LowJumpHl
    DI
    PUSH HL
    EXX
    POP DE
    JR LowJump::Go
.endproc

;; Goes on with <Restart08>: jumps to a routine by the word after the restart.
.proc LowJump
    DI
    EXX
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    Go:
    EX AF,AF'
    LD A,D
    RES 7,D                             ; the ROMs' bits, and then the address without them
    RES 6,D
    RLCA
    RLCA
    SetRoms:
    RLCA
    RLCA
    XOR C                               ; bits 6 and 7 are in bits 2 and 3 now
    AND GateArray::BOTH_ROMS_OFF
    XOR C
    PUSH BC

    ; The routine runs. When it returns the ROMs are as they were, but the mode may be another.
    CALL CallDe
    DI
    EXX
    EX AF,AF'
    LD A,C
    POP BC
    RestoreRoms:
    AND GateArray::MODE_MASK
    RES 1,C
    RES 0,C
    OR C
    JR Return
    CallDe:
    PUSH DE
    Return:
    LD C,A
    OUT [C],C
    OR A                                ; carry of AF' = clear: this isn't an interrupt
    EX AF,AF'
    EXX
    EI
    RET
.endproc

;; Calls a routine in any ROM or in the RAM.
;; In: HL = the routine; C = its ROM's number, or how the ROMs are to be
.proc FarJumpHl
    DI
    EX AF,AF'
    LD A,C
    PUSH HL
    EXX
    POP DE
    JR FarCall::ToRom
.endproc

;; Calls the routine whose address and ROM are at HL.
;; In: HL = the address of the three bytes
.proc FarCallIndirect
    DI
    PUSH HL
    EXX
    POP HL
    JR FarCall::FromAddress
.endproc

;; Goes on with <Restart18>: calls the routine whose address and ROM are at the word after the restart.
.proc FarCall
    DI
    EXX
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    EX DE,HL
    FromAddress:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX AF,AF'
    LD A,[HL]
    ToRom:
    CP ROMS_UPPER_LOWER
    JR NC,LowJump::SetRoms              ; no ROM's number: bits 0 and 1 are which ROMs are off
    SelectRom:
    LD B,>Port::ROM_SELECT
    OUT [C],A
    LD HL,UpperRom
    LD B,[HL]
    LD [HL],A
    PUSH BC
    PUSH IY
.if MODEL = 464
    DEC A
    CP ROM_COUNT-1
.else
    ; IY has the address of the memory that a background ROM has.
    CP ROM_COUNT
.endif

    JR NC,Call
    ADD A,A
    ADD A,<BackgroundMemory
    LD L,A
    ADC A,>BackgroundMemory
    SUB L
    LD H,A
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    PUSH HL
    POP IY
    Call:
    LD B,>Port::GATE_ARRAY
    LD A,C
    SET LOWER_ROM_BIT,A
    RES UPPER_ROM_BIT,A
    CALL LowJump::CallDe

    ; The ROM before comes back.
    POP IY
    DI
    EXX
    EX AF,AF'
    LD E,C
    POP BC
    LD A,B
    LD B,>Port::ROM_SELECT
    OUT [C],A
    LD [UpperRom],A
    LD B,>Port::GATE_ARRAY
    LD A,E
    JR LowJump::RestoreRoms
.endproc

;; Calls a routine in another ROM of the program's own.
;; In: HL = the word, as after <Restart10>
;; Keeps: IY
.proc SideJumpHl
    DI
    PUSH HL
    EXX
    POP DE
    JR SideCall::Go
.endproc

;; Goes on with <Restart10>: calls the routine in the upper ROM that the word after the restart says.
.proc SideCall
    DI
    EXX
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    Go:
    EX AF,AF'
    LD A,D
    SET 7,D
    SET 6,D
    AND $C0                             ; the ROM's number after the foreground ROM's, 0 to 3
    RLCA
    RLCA
    LD HL,ForegroundRom
    ADD A,[HL]
    JR FarCall::SelectRom
.endproc

;; Goes on with <Restart28>: calls the routine at the word after the restart, with the lower ROM on, and turns it off
;; after that.
;;
;; It writes the address in its own `CALL`.
.proc FirmJump
    DI
    EXX
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    RES LOWER_ROM_BIT,C
    OUT [C],C
    LD [Call+1],DE
    EXX
    EI
    Call:
    CALL Call                           ; <FirmJump> writes the routine's address here
    DI
    EXX
    SET LOWER_ROM_BIT,C
    OUT [C],C
    EXX
    EI
    RET
.endproc

; retrocore: ignore=keeps:BC|DE|HL -- EXX takes the other registers for the work, and gives them back
;; Turns the lower ROM on.
;; Out: A = how the ROMs were, for <RestoreRoms>
;; Keeps: BC, DE, HL, IX, IY
.proc EnableLowerRom
    DI
    EXX
    LD A,C
    RES LOWER_ROM_BIT,C
.if MODEL = 464
    OUT [C],C
    EXX
    EI
    RET
.else
    JR DisableUpperRom::SetRoms
.endif
.endproc

; retrocore: ignore=keeps:BC|DE|HL -- EXX takes the other registers for the work, and gives them back
;; Turns the lower ROM off.
;; Out: A = how the ROMs were, for <RestoreRoms>
;; Keeps: BC, DE, HL, IX, IY
.proc DisableLowerRom
    DI
    EXX
    LD A,C
    SET LOWER_ROM_BIT,C
.if MODEL = 464
    OUT [C],C
    EXX
    EI
    RET
.else
    JR DisableUpperRom::SetRoms
.endif
.endproc

; retrocore: ignore=keeps:BC|DE|HL -- EXX takes the other registers for the work, and gives them back
;; Turns the upper ROM on.
;; Out: A = how the ROMs were, for <RestoreRoms>
;; Keeps: BC, DE, HL, IX, IY
.proc EnableUpperRom
    DI
    EXX
    LD A,C
    RES UPPER_ROM_BIT,C
.if MODEL = 464
    OUT [C],C
    EXX
    EI
    RET
.else
    JR DisableUpperRom::SetRoms
.endif
.endproc

; retrocore: ignore=keeps:BC|DE|HL -- EXX takes the other registers for the work, and gives them back
;; Turns the upper ROM off.
;; Out: A = how the ROMs were, for <RestoreRoms>
;; Keeps: BC, DE, HL, IX, IY
.proc DisableUpperRom
    DI
    EXX
    LD A,C
    SET UPPER_ROM_BIT,C
.if MODEL != 464
    SetRoms:
.endif
    OUT [C],C
    EXX
    EI
    RET
.endproc

; retrocore: ignore=keeps:BC|DE|HL -- EXX takes the other registers for the work, and gives them back
;; Turns the ROMs on or off as they were.
;; In: A = how they were, from the four routines before
;; Keeps: BC, DE, HL, IX, IY
.proc RestoreRoms
    DI
    EXX
    XOR C
    AND GateArray::BOTH_ROMS_OFF
    XOR C
    LD C,A
.if MODEL = 464
    OUT [C],C
    EXX
    EI
    RET
.else
    JR DisableUpperRom::SetRoms
.endif
.endproc

;; Chooses an upper ROM and turns it on.
;; In: C = its number
;; Out: C = the number of the one before, B = how the ROMs were: both for <DeselectRom>
;; Keeps: DE, HL, IX, IY
.proc SelectRom
    CALL EnableUpperRom
    JR DeselectRom::Select
.endproc

;; Gets what a ROM says of itself.
;; In: C = its number
;; Out: A = its kind, <ROM_KIND>; L = its mark; H = its version
;; Keeps: DE, IX, IY
.proc ProbeRom
    CALL SelectRom
    LD A,[ROM_KIND]
    LD HL,[ROM_KIND+1]
    ; Falls into DeselectRom.
.endproc

;; Goes back to the upper ROM before, and turns the ROMs on or off as they were.
;; In: B, C = what <SelectRom> gave
;; Out: C = the number of the ROM that was selected
;; Keeps: A, F, DE, HL, IX, IY
.proc DeselectRom
    PUSH AF
    LD A,B
    CALL RestoreRoms
    POP AF
    Select:
    PUSH HL
    DI
    LD B,>Port::ROM_SELECT
    OUT [C],C
    LD HL,UpperRom
    LD B,[HL]
    LD [HL],C
    LD C,B
    LD B,A
    EI
    POP HL
    RET
.endproc

;; Gets the number of the upper ROM.
;; Out: A = its number
;; Keeps: F, BC, DE, HL, IX, IY
.proc GetRom
    LD A,[UpperRom]
    RET
.endproc

;; Copies in the RAM with `LDIR`, with both ROMs off.
;; In: HL = from; DE = to; BC = how many bytes
;; Out: BC, DE, HL, F = as `LDIR` leaves them
;; Keeps: A, IX, IY
.proc CopyUp
    CALL WithRomsOff
    LDIR
    RET
.endproc

;; Copies in the RAM with `LDDR`, with both ROMs off.
;; In: HL = the last byte to copy; DE = where it goes; BC = how many bytes
;; Out: BC, DE, HL, F = as `LDDR` leaves them
;; Keeps: A, IX, IY
.proc CopyDown
    CALL WithRomsOff
    LDDR
    RET
.endproc

;; Runs the rest of the routine that calls this with both ROMs off, and then turns them back.
.proc WithRomsOff
    DI
    EXX
    POP HL
    PUSH BC                             ; for the ROMs at the end
    SET LOWER_ROM_BIT,C
    SET UPPER_ROM_BIT,C
    OUT [C],C
    CALL GoToCaller                     ; goes back to the caller, whose `RET` comes here
    DI
    EXX
    POP BC
    OUT [C],C
    EXX
    EI
    RET
    GoToCaller:
    PUSH HL
    EXX
    EI
    RET
.endproc

; retrocore: ignore=keeps:BC|DE|HL -- EXX takes the other registers for the work, and gives them back
;; Goes on with <Restart20>: loads A from the RAM.
;; In: HL = the address
;; Out: A = the byte
;; Keeps: F, BC, DE, HL, IX, IY
.proc LoadFromRam
    DI
    EXX
    LD E,C
    SET LOWER_ROM_BIT,E
    SET UPPER_ROM_BIT,E
    OUT [C],E
    EXX
    LD A,[HL]
    EXX
    OUT [C],C
    EXX
    EI
    RET
.endproc

; retrocore: ignore=keeps:BC|DE|HL -- EXX takes the other registers for the work, and gives them back
;; Loads A from the RAM at IX, for the cassette's routines, with interrupts off.
;; In: IX = the address
;; Out: A = the byte
;; Keeps: BC, DE, HL, IX, IY
.proc LoadFromRamIx
    EXX
    LD A,C
    OR GateArray::BOTH_ROMS_OFF
    OUT [C],A
    LD A,[IX]
    OUT [C],C
    EXX
    RET
.endproc

    .logicalorg

.if MODEL = 464

    .res 6, $C7                         ; not used

.elseif MODEL = 6128

    .byte $26                           ; not used

.endif

.if MODEL = 6128

    .res 6, $C7                         ; not used

.endif

.endscope
