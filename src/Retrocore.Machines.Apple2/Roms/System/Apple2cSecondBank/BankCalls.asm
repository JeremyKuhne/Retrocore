; retrocore: style=strict
;; The second bank's side of the ways between the later IIc ROMs' two banks, $C780-$C829.
;;
;; Each way is a write to <RomBankToggle> and a jump. The write swaps the banks, so the jump that runs is the one at the
;; same address in the other bank. $C780-$C7F0 has the same bytes in both banks but for two jumps: a call from this bank
;; runs its write here and the first bank's jump, and a call from the first bank runs the jump here.

;; Ends an interrupt that came while this bank was in: the first bank jumps to its own copy of these bytes, whose write
;; brings this rti.
.proc ReturnFromInterrupt
    .assert * = $C780, "ReturnFromInterrupt must stay at $C780."
    sta RomBankToggle
    rti
.endproc

;; Returns to a caller in the first bank.
;;
;; At $C784.
;; Keeps: A, X, Y, carry
.proc ReturnToOtherBank
    .assert * = $C784, "ReturnToOtherBank must stay at $C784."
    sta RomBankToggle

    ;; Returns: bit 6 of its opcode is set, for <InterruptInFirstBank>.
    Return:
    rts
.endproc

;; Resets, in the first bank: this bank's vectors for reset and NMI point here.
;;
;; At $C788.
.proc ResetInFirstBank
    .assert * = $C788, "ResetInFirstBank must stay at $C788."
    sta RomBankToggle
    jmp ResetEntry
.endproc

;; Handles an interrupt or a BRK that came in this bank, in the first one: this bank's vector for them points here.
;;
;; At $C78E.
.proc InterruptInFirstBank
    .assert * = $C78E, "InterruptInFirstBank must stay at $C78E."
    sta RomBankToggle
    bit ReturnToOtherBank::Return
    jmp HandleInterruptForBank
.endproc

;; The first bank's interrupt handler, past its clv: overflow set is for an interrupt that came in this bank.
HandleInterruptForBank = $C804

;; Points both hooks at the video firmware, in the first bank.
;;
;; At $C797. The jump here is for the first bank's `SmartPort::CallInSecondBank`, which the IIc Plus doesn't have: there
;; it goes to <SmartPort::SendZero>, at the same address, and nothing uses it.
;; Keeps: carry
.proc SetBothHooks
    .assert * = $C797, "SetBothHooks must stay at $C797."
    sta RomBankToggle
    .if ROM_VERSION = 5
    jmp SmartPort::SendZero
    .else
    jmp SmartPort::Perform
    .endif
.endproc

;; Points both hooks at the keyboard and the screen, in the first bank.
;;
;; At $C79D. The jump here is for the first bank's `ReadMouseLineInSecondBank`.
.proc ResetBothHooks
    .assert * = $C79D, "ResetBothHooks must stay at $C79D."
    sta RomBankToggle
    jmp ReadMouseLine
.endproc

;; Where the first bank's calls arrive, each at the address of its own routine there.
.scope Arrivals

;; For the first bank's `Serial::SetTerminalMode`.
SetTerminalMode:
    FromFirstBank SetTerminalModeForFirst

;; For the first bank's `Serial::TakeCommand`.
TakeCommand:
    FromFirstBank TakeCommandForFirst

;; For the first bank's `CopyMainAux`.
CopyMainAuxArrival:
    FromFirstBank CopyMainAux

;; For the first bank's `JumpMainAux`.
JumpMainAuxArrival:
    FromFirstBank JumpMainAux

;; For the first bank's `HandleDeviceInterrupt`.
DeviceInterrupt:
    FromFirstBank HandleInterrupt

;; For the first bank's `SelfTest`.
SelfTestArrival:
    FromFirstBank SelfTest::Run

;; For the first bank's `CallAppleTalk` or `CallAccelerator`.
Call:
    .if ROM_VERSION = 5
    FromFirstBank SecondBank::CallAccelerator
    .else
    FromFirstBank SecondBank::CallAppleTalk
    .endif

;; For the first bank's `Serial::SendToChip`.
SendToChip:
    FromFirstBank Serial::SendToChip

;; For the first bank's `Serial::ReadStatus`.
ReadStatus:
    FromFirstBank Serial::ReadStatus

;; For the first bank's `Serial::Receive`.
Receive:
    FromFirstBank Serial::Receive

;; For the first bank's `Serial::TakeFromBuffer`.
TakeFromBuffer:
    FromFirstBank Serial::TakeFromBuffer

;; For the first bank's `TypeNames`.
TypeNamesArrival:
    FromFirstBank Names::TypeNames

.endscope

;; Jumps to the program at the address at $03ED with the first bank in, for <JumpMainAux>.
;;
;; At $C7EB.
.proc JumpToTransferAddress
    .assert * = $C7EB, "JumpToTransferAddress must stay at $C7EB."
    sta RomBankToggle
    jmp (TransferAddress)
.endproc

;; Turns a port's terminal mode on or off for the first bank, with the ROM read in place of the language card's RAM: the
;; routine is above $D000.
;; In: X = the port, carry = set to start it
;; Keeps: X
.proc SetTerminalModeForFirst
    .assert * = SecondBank::SetTerminalMode, "SetTerminalModeForFirst must stay at $C7F1."
    phx
    jsr SwitchRomIn
    phy
    jsr Serial::SetTerminalMode
    bra ReturnWithLanguageCard

    ; Unused.
    .res $C803 - *
.endproc

;; Where the interrupt vector in the language card's RAM points, at an address both banks have: an interrupt while this
;; bank is in.
;;
;; At $C803.
.proc InterruptFromRam
    .assert * = $C803, "InterruptFromRam must stay at $C803."
    jmp InterruptInFirstBank
.endproc

;; Takes a character that may belong to a serial port's command, for the first bank, with the ROM read in place of the
;; language card's RAM.
;; In: A = the character, X = the port
;; Out: carry = clear when it was a command's
;; Keeps: A, X
.proc TakeCommandForFirst
    .assert * = SecondBank::TakeCommand, "TakeCommandForFirst must stay at $C806."
    phx
    jsr SwitchRomIn
    phy
    jsr Serial::TakeCommand
    ; Falls into ReturnWithLanguageCard.
.endproc

;; Returns to the first bank from a call that has pushed X and then the language card's switch, and brings that switch
;; back.
;; Out: X = as it was pushed
;; Keeps: A, Y, carry
.proc ReturnWithLanguageCard
    .assert * = SecondBank::ReturnWithLanguageCard, "ReturnWithLanguageCard must stay at $C80E."
    plx

    ; inc reads the switch before it writes it, as the language card's switches need for its RAM to be written.
    inc Keyboard,x
    plx
    jmp ReturnToOtherBank
.endproc

;; Reads the ROM in place of the language card's RAM.
;; Out: Y = the low byte of the switch that puts the language card back
;; Keeps: A, X, carry
.proc SwitchRomIn
    .assert * = SecondBank::SwitchRomIn, "SwitchRomIn must stay at $C816."
    ldy #<LanguageCardRomWriteBank2
    bit LanguageCardRamState
    bpl Done
    ldy #<LanguageCardBank1ReadWrite
    bit LanguageCardBank2State
    bpl Switch
    ldy #<LanguageCardBank2ReadWrite

    ;; Turns the ROM on.
    Switch:
    sta LanguageCardRomWriteBank2

    ;; Returns.
    Done:
    rts
.endproc
