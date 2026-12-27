; retrocore: style=strict

;; The interrupt of the editor ROM, and the routines that go from this ROM to the one with 48 BASIC in it. A part of
;; them is copied to the RAM at $5B00, as the ROMs are exchanged there.

;; The interrupt: lets the other ROM do its work.
;;
;; Three returns wait on the stack: <SwapRom> goes to the interrupt's routine in the other ROM, that goes back to
;; <SwapRom>, and that goes to <Restart38::Done>.
;; Keeps: AF, BC, DE, HL, IX, IY
.proc Restart38
    PUSH HL
    LD HL,Done
    PUSH HL
    LD HL,SwapRom
    PUSH HL
    LD HL,$0038                         ; the same place in the other ROM
    PUSH HL
    JP SwapRom
    Done:
    POP HL
    RET
.endproc

;; Ends with the report OK, from the other ROM.
.proc EndWithoutError
    LD BC,BankPort
    XOR A                               ; page 0, and this ROM
    DI
    OUT [C],A
    LD [BankSwitch],A
    EI
    DEC A                               ; $FF: no error
    LD [IY],A
    JP Report
.endproc

;; Goes to a routine of the other ROM, which comes back to <ReturnAddress>.
;; In: HL = its address; the stack has the caller's HL, which the routine gets
.proc CallBasicRoutine
    LD [CallTarget],HL
    LD HL,ReturnFromBasicRom
    EX [SP],HL
    PUSH HL
    ;; Goes to <CallTarget> in the other ROM. A return address is on the stack, with HL again above it.
    WithReturn:
    LD HL,[CallTarget]
    EX [SP],HL
    JP SwapRom
.endproc

;; <SwapRom>, before it is copied. All up to <GoToErrorRoutine> goes to $5B00.
.proc SwapRomCode
    PUSH AF
    PUSH BC
    LD BC,BankPort
    LD A,[BankSwitch]
    XOR ROM_LOW
    DI
    LD [BankSwitch],A
    OUT [C],A
    EI
    POP BC
    POP AF
    RET
.endproc

;; <ReturnFromBasicRom>, before it is copied.
.proc ReturnFromBasicRomCode
    CALL SwapRom
    PUSH HL
    LD HL,[ReturnAddress]
    EX [SP],HL
    RET
.endproc

;; <HandleError>, before it is copied.
.proc HandleErrorCode
    DI
    LD A,[BankSwitch]
    AND ~ROM_LOW & $FF                  ; this ROM
    LD [BankSwitch],A
    LD BC,BankPort
    OUT [C],A
    EI
    JP GoToErrorRoutine
.endproc

;; <SerialInput>, before it is copied.
.proc SerialInputCode
    LD HL,ReadSerial
    JR SerialOutputCode::Call
.endproc

;; <SerialOutput>, before it is copied, and what the two share.
.proc SerialOutputCode
    LD HL,PrintSerial
    Call:
    EX AF,AF'
    LD BC,BankPort
    LD A,[BankSwitch]
    PUSH AF                             ; for <SerialDone>
    AND ~ROM_LOW & $FF                  ; this ROM
    DI
    LD [BankSwitch],A
    OUT [C],A
    JP CallSerialRoutine
.endproc

;; <SerialDone>, before it is copied.
.proc SerialDoneCode
    EX AF,AF'
    POP AF
    LD BC,BankPort
    DI
    LD [BankSwitch],A
    OUT [C],A
    EI
    EX AF,AF'
    RET
.endproc

;; Goes on after an error, where <ErrorRoutine> says.
.proc GoToErrorRoutine
    LD HL,[ErrorRoutine]
    JP [HL]
.endproc
