; retrocore: style=strict
; The rest of the mouse's page in port 7 of the IIc's ROMs from the third on, $C71A-$C762: the calls that programs
; make, each a way into the second ROM bank (BankCalls.asm tells how those work), and the memory card's.
;
; From $C71C to $C762 the bytes are the same in both banks, so the second bank's own calls to
; <CopyInterruptVectorFromSecondBank> run here.
.scope Mouse continued

;; POSMOUSE, which has nothing to do.
;; Out: carry = clear
;; Keeps: A, X, Y
;; Also: NOERROR (IICREF84)
.proc NoError
    clc
    rts
.endproc

;; SETMOUSE: sets the mouse's mode, and the interrupts it needs.
;; In: A = the mode, 0-15
;; Out: carry = clear, or set for another mode, which changes nothing
;; Also: XSETMOU (IICREF84)
.proc SetMouse
    sta RomBankToggle
    jmp SecondBank::SetMouse
.endproc

;; SERVEMOUSE: tells the program's interrupt handler whether the mouse interrupted; what did is in <Mouse::MouseStatus>.
;; Out: carry = clear for the mouse, set for another interrupt
;; Also: XMTSTINT (IICREF84)
.proc ServeMouse
    sta RomBankToggle
    jmp SecondBank::ServeMouse
.endproc

;; READMOUSE: brings <Mouse::MouseStatus> up to date with the button and the movement.
;; Out: carry = clear
;; Also: XMREAD (IICREF84)
.proc ReadMouse
    sta RomBankToggle
    jmp SecondBank::ReadMouse
.endproc

;; CLEARMOUSE: makes the position 0.
;; Out: carry = clear
;; Also: XMCLEAR (IICREF84)
.proc ClearMouse
    sta RomBankToggle
    jmp SecondBank::ClearMouse
.endproc

;; CLAMPMOUSE: sets the bounds of one axis, from <Mouse::NewMinimum> and <Mouse::NewMaximum> and their high bytes.
;; In: A = 0 for X, 1 for Y
;; Out: carry = clear
;; Also: XMCLAMP (IICREF84)
.proc SetBounds
    sta RomBankToggle
    jmp SecondBank::SetBounds
.endproc

;; HOMEMOUSE: puts the mouse at its lower bounds.
;; Out: carry = clear
;; Also: XMHOME (IICREF84)
.proc HomeMouse
    sta RomBankToggle
    jmp SecondBank::HomeMouse
.endproc

.endscope

;; Clears the mouse's state and turns its interrupts off: the bounds become 0 and 1023, and the position 0.
;;
;; At $C740.
;; Out: carry = clear
;; Also: INITMOUSE (IICREF84)
.proc ResetMouse
    .assert * = $C740, "ResetMouse must stay at $C740."
    sta RomBankToggle
    jmp SecondBank::ResetMouse
.endproc

;; Copies the interrupt vector to the language card's RAM for a call from the second bank: its write to
;; <RomBankToggle> brings this bank's jump.
.proc CopyInterruptVectorFromSecondBank
    sta RomBankToggle
    jmp CopyInterruptVectorAndReturn
.endproc

.scope MemoryCard continued

;; Reads the first block of the memory card's program to <MemoryCard::BootBlock>, in the second bank, or makes DOS 3.3
;; use the card.
;;
;; `IN#4` while DOS is in memory gets the second, and then does not come back. Otherwise the byte after
;; <MemoryCard::BootBlock> is 0 when there is no program.
;; In: A = <InputHookHigh>, which is <MemoryCard::PORT_PAGE> after `IN#4`
.proc ReadBootBlock
    sta RomBankToggle
    jmp SecondBank::StartMemoryCard
.endproc

;; Performs a call to the memory card, in the second bank.
;;
;; After the swap the second bank's bytes at the same address go on: they save X, read the ROM in place of the language
;; card's RAM, save the switch that brings it back in <MemoryCard::LanguageCardSwitch> too, and make the call.
;; In: A = the call: twice SmartPort's command, plus the unit, or from <MemoryCard::FIRST_PRODOS_CALL> up the others
.proc CallInSecondBank
    sta RomBankToggle
    phx
    jsr SecondBank::SwitchRomIn
    phy
    sty LanguageCardSwitch
    jsr SecondBank::CallMemoryCard
    jmp SecondBank::ReturnWithLanguageCard
.endproc

.endscope
.if ROM_VERSION = 5

.scope DiskBoot continued

;; Turns the 5.25-inch drive's motor on for <DiskBoot::Boot>, if there is a drive.
;;
;; It calls the drives' firmware with <SmartPort::FindDriveCommand>. For the error that there is no device it returns
;; with the motor off, and the start then fails for want of nibbles. Otherwise it makes the table of nibbles too,
;; which the other ROMs do later.
.proc StartDrive
    ldx #SmartPort::FIND_DRIVE_SIZE - 1

    ;; The next byte of the command, from the last.
    Next:
    lda SmartPort::FindDriveCommand,x
    sta SmartPort::Command,x
    dex
    bpl Next
    jsr ReadSector::CallDrive
    eor #NO_DEVICE_ERROR
    bne TurnOn
    rts

    ;; There is a drive. The command becomes ProDOS's to read a block.
    TurnOn:
    bit MotorOn + DISK_SLOT
    lda #SmartPort::READ_BLOCK
    sta SmartPort::Command
    jmp MakeReadTranslate
.endproc

;; ProDOS's error when there is no device connected.
NO_DEVICE_ERROR = $28

.endscope
.endif

    ; Unused.
    .res $C780 - *
