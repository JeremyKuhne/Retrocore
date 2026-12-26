; retrocore: style=strict
;; The ways between the later IIc ROMs' two banks, $C780-$C7FF.
;;
;; Each is a write to <RomBankToggle> and a jump. The write swaps the banks, so the jump that runs is the one at the
;; same address in the other bank. $C780-$C7F0 has the same bytes in both banks but for two jumps,
;; <SmartPort::CallInSecondBank>'s and <ReadMouseLineInSecondBank>'s, so what is called here runs in the second bank.
;; The jumps for calls from the second bank to this one are here too: <ResetFromSecondBank>, <InterruptFromSecondBank>,
;; <SetBothHooks>, <ResetBothHooks> and <JumpToTransferAddress>. What was called goes back through <ReturnToOtherBank>.

;; Ends an interrupt that came while the second bank was in.
;;
;; At $C780.
.proc ReturnFromInterrupt
    .assert * = $C780, "ReturnFromInterrupt must stay at $C780."
    sta RomBankToggle
    rti
.endproc

;; Returns to a caller in the other bank.
;;
;; At $C784.
;; Keeps: A, X, Y, carry
;; Entry:
;;   Return = its rts, whose bit 6 is set, for <InterruptFromSecondBank>
.proc ReturnToOtherBank
    .assert * = $C784, "ReturnToOtherBank must stay at $C784."
    sta RomBankToggle

    ;; Returns.
    Return:
    rts
.endproc

;; Where the second bank's reset vector points, and its vector for NMI: goes on with the Monitor's reset here.
.proc ResetFromSecondBank
    sta RomBankToggle
    jmp ResetEntry
.endproc

;; Where the second bank's interrupt vector points: goes to <HandleInterrupt> past its clv, with overflow set for an
;; interrupt that came in the second bank.
.proc InterruptFromSecondBank
    sta RomBankToggle
    bit ReturnToOtherBank::Return
    jmp HandleInterrupt::ForBank
.endproc

.scope SmartPort continued

;; Performs a call to the drives on the disk port, in the second bank. (The IIc Plus does not use this one.)
;;
;; The jump here is for the second bank's calls: it is <SetBothHooks>.
.proc CallInSecondBank
    sta RomBankToggle
    jmp SetBothHooks
.endproc

.endscope

;; Puts the mouse's position into <InputBuffer>, in the second bank.
;;
;; The jump here is for the second bank's calls: it is <ResetBothHooks>.
.proc ReadMouseLineInSecondBank
    sta RomBankToggle
    jmp ResetBothHooks
.endproc

.scope Serial continued

;; Turns the port's terminal mode on or off, in the second bank.
;; In: X = the port, carry = set to start it
;; Also: SETTERM (IICREF84)
.proc SetTerminalMode
    sta RomBankToggle
    jmp SecondBank::SetTerminalMode
.endproc

;; Takes a character that may belong to a command for the port, in the second bank.
;; In: A = the character, X = the port
;; Out: carry = clear when it was a command's
;; Also: COMMAND (IICREF84)
.proc TakeCommand
    sta RomBankToggle
    jmp SecondBank::TakeCommand
.endproc

.endscope

; retrocore: ignore=keeps:A -- the jump goes on in the second bank, whose routine saves A
;; Copies memory between main and auxiliary RAM, for <Port3::AuxMove>, in the second bank.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, carry = set to copy main to auxiliary memory, clear for auxiliary to main
;; Out: Address1/Address1High = the address after the last, Address4/Address4High = the address after the copy
;; Keeps: A, X, Y
;; Also: MOVEAUX (IICREF84)
.proc CopyMainAux
    sta RomBankToggle
    jmp SecondBank::CopyMainAux
.endproc

;; Jumps to the address at $03ED in main or auxiliary memory, for <Port3::AuxTransfer>. The second bank does the work
;; and ends at <JumpToTransferAddress>.
;; In: carry = set to run in auxiliary memory, clear for main, overflow = set for the auxiliary zero page and stack,
;;     clear for main's
;; Also: XFER (IICREF84)
.proc JumpMainAux
    sta RomBankToggle
    jmp SecondBank::JumpMainAux
.endproc

;; Handles an interrupt of the mouse, the serial ports or the keyboard, in the second bank.
;; In: X = <MouseX1>, Y = <MouseY1>, read as soon as the interrupt came
;; Out: carry = clear when it is done, set when the program has to handle it
.proc HandleDeviceInterrupt
    sta RomBankToggle
    jmp SecondBank::HandleInterrupt
.endproc

;; Starts the self-test, in the second bank.
;;
;; At $C7C1, where the Monitor's reset goes with both Apple keys down.
.proc SelfTest
    .assert * = $C7C1, "SelfTest must stay at $C7C1."
    sta RomBankToggle
    jmp SecondBank::SelfTest
.endproc
.if ROM_VERSION = 5

;; Performs a call to the accelerator, in the second bank.
;;
;; At $C7C7. The caller has pushed the call's number.
;; Also: Accelerator_Entry (IICTRM89)
.proc CallAccelerator
    .assert * = $C7C7, "CallAccelerator must stay at $C7C7."
    sta RomBankToggle
    jmp SecondBank::CallAccelerator
.endproc
.else

;; In the second ROM ($00), performs a call to the AppleTalk network, in the second bank: with the carry set it starts
;; the machine from there. In the third and the fourth it is left over: the memory card's code is at that address.
;;
;; At $C7C7. Nothing in the ROMs calls it: the second's `AppleTalk::StartOrCall` calls <Serial::ReadStatus>.
.proc CallAppleTalk
    .assert * = $C7C7, "CallAppleTalk must stay at $C7C7."
    sta RomBankToggle
    jmp SecondBank::CallAppleTalk
.endproc
.endif

.scope Serial continued

;; Sends a character once the port's chip can take it and the other end is ready, in the second bank.
;; In: A = the character, X = the port
.proc SendToChip
    sta RomBankToggle
    jmp SecondBank::SendToChip
.endproc

;; Reads the status of a port's chip, in the second bank, which first does the work of an interrupt that waits.
;; In: X = the port
;; Out: A = the status
.proc ReadStatus
    sta RomBankToggle
    jmp SecondBank::ReadStatus
.endproc

;; Takes a character that came from the port, out of the buffer or from the chip, in the second bank.
;; In: X = the port
;; Out: carry = set for a character, A = the character
;; Also: XRDSER (IICREF84)
.proc Receive
    sta RomBankToggle
    jmp SecondBank::Receive
.endproc

;; Takes the next character out of a buffer, in the second bank.
;; In: Y = <Serial::SERIAL_BUFFER> or <Serial::KEY_BUFFER>
;; Out: carry = set for a character, A = the character
;; Also: GETBUF (IICREF84)
.proc TakeFromBuffer
    sta RomBankToggle
    jmp SecondBank::TakeFromBuffer
.endproc

.endscope

;; Types the names of the people who made the machine into <InputBuffer>, in the second bank, and gives the hooks back
;; to the keyboard and the screen: `IN#1` with no communications.
.proc TypeNames
    sta RomBankToggle
    jmp SecondBank::TypeNames
.endproc

;; Jumps to the program at the address at $03ED, from the second bank's half of <JumpMainAux>.
;;
;; At $C7EB.
.proc JumpToTransferAddress
    .assert * = $C7EB, "JumpToTransferAddress must stay at $C7EB."
    sta RomBankToggle
    jmp (TransferAddress)
.endproc

;; The address <JumpMainAux> jumps to.
TransferAddress = $03ED

;; Points both hooks at the video firmware, for a call from the second bank.
;;
;; At $C7F1.
.proc SetBothHooks
    .assert * = $C7F1, "SetBothHooks must stay at $C7F1."
    jsr SetVideoHooks
    bra ReturnToOtherBank
.endproc

;; Points both hooks at the keyboard and the screen, for a call from the second bank.
.proc ResetBothHooks
    jsr ResetHooks
    bra ReturnToOtherBank
.endproc
.if ROM_VERSION != 0

.scope Mouse continued

;; The byte at $CnFB that tells a mouse's firmware.
;;
;; At $C7FB.
Signature:
.assert * = $C7FB, "Mouse::Signature must stay at $C7FB."
    .byte MOUSE_SIGNATURE

.endscope
.endif

    ; Unused.
    .res $C800 - *
