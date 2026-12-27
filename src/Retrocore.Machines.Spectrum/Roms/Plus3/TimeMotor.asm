; retrocore: style=strict

;; The disk drives' motor, in ROMs 1, 2 and 3.

;; Counts <MotorTimer> down at every second interrupt, and stops the drives' motor when it comes to 0.
;;
;; The timer is in page 7, which comes to $C000 for this. <BankSwitch> isn't changed, as interrupts are off.
.proc TimeMotor
    LD BC,BankPort
    LD A,[BankSwitch]
    OR BANK_PAGE
    OUT [C],A
    LD A,[MotorTimer]
    OR A
    JR Z,Done                           ; it doesn't run
    LD A,[FrameCounter]
    BIT 0,A
    JR NZ,Done
    LD A,[MotorTimer]
    DEC A
    LD [MotorTimer],A
    JR NZ,Done
    LD BC,PlusPort
    LD A,[PlusSwitch]
    AND ~MOTOR_ON & $FF
    LD [PlusSwitch],A
    OUT [C],A
    Done:
    LD BC,BankPort
    LD A,[BankSwitch]
    OUT [C],A
    RET
.endproc
