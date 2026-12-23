; retrocore: style=strict
;; The Monitor's commands, its hexadecimal and character output, and its hook and register routines ($FDA2-$FF58).

; Commands: examining memory, and the numbers after a waiting command.
.scope Commands continued

;; The most bytes a line of memory shows, less one: the mask of an address's place in the line.
WIDE_LINE_MASK = 15

;; The bytes a line of memory shows in 40 columns, less one.
NARROW_LINE_MASK = 7

;; The window's width from which a line of memory shows 16 bytes.
WIDE_LINE_WIDTH = 72

;; Shows memory from A1 to the end of its line: a carriage return alone after another command.
;; In: Address1/Address1High = the first address
;; Entry:
;;   Range = shows memory from A1 to A2
;; Also: XAM8 (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc ExamineLine
    ; The line ends at A1's last address with the same high bits.
    jsr GetLineMask
    ora Address1
    sta Address2
    lda Address1High
    sta Address2High

    ;; Shows memory from A1 to A2.
    ;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Y = 0
    ;; Also: XAM (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Range:
    jmp RunFirmwareCommand
.endproc

;; Ends a number with a blank or a carriage return, for every waiting command but ":": shows memory, or does arithmetic.
;; In: A = the waiting command, or 0 for none, Y = 0
;; Also: XAMPM (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc ExamineOrCalculate
    pha
    pla
    beq ExamineLine::Range
    cmp #'.'
    beq ExamineLine::Range
    ; Falls into Arithmetic.
.endproc

;; Adds, subtracts, multiplies or divides the two numbers and shows the result.
;; In: A = the waiting command: "+", "-", "*" or "_"
.proc Arithmetic
    phy
    ldy #FIRMWARE_ARITHMETIC
    jmp InstructionLength::CallKeepingY
.endproc

.endscope

;; The key that takes back a character on the Apple IIgs's keyboard, with its high bit set.
KEY_DELETE = Ascii::DEL | $80

;; The bits of <KEY_DELETE> that make it a backspace.
DELETE_TO_BACKSPACE = KEY_BACKSPACE

;; Stores a character in the input line, with the Delete key made a backspace.
;;
;; After Control-^ the Delete key gives back the firmware's own cursor, so it stays as it is in 40 columns, and becomes
;; 0 in 80.
;; In: A = the character, X = its position in <InputBuffer>
;; Out: A = the character stored
;; Keeps: X
.proc StoreInputCharacter
    cmp #KEY_DELETE
    bne Store

    ; Whether it is to be the cursor, in the carry.
    xba
    lda OutputState
    asl a
    xba
    bcc ToBackspace
    bit Columns80State
    bpl Store
    inc a

    ;; Makes the Delete key a backspace, and leaves 0 as it is.
    ToBackspace:
    and #DELETE_TO_BACKSPACE

    ;; Stores the character.
    Store:
    sta InputBuffer,x
    rts
.endproc

;; Goes to <ScreenOutByWidth>, for <ScreenOutNoInverse>.
.proc ToScreenOutByWidth
    jmp ScreenOutByWidth
.endproc

;; Prints a byte as two hexadecimal digits.
;;
;; At $FDDA.
;; In: A = the byte
;; Keeps: X, Y
;; Also: PRBYTE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc PrintHexByte
    .assert * = $FDDA, "PrintHexByte must stay at $FDDA."
    ; The high nibble first.
    pha
    lsr a
    lsr a
    lsr a
    lsr a
    jsr PrintHexDigit::Unmasked

    ; Then the low one.
    pla
    ; Falls into PrintHexDigit.
.endproc

;; What a hexadecimal digit's character is moved by when the digit is 10 to 15: the letters before A, after 9.
LETTER_OFFSET = 'A' - '9' - 1

;; Prints the low nibble of A as a hexadecimal digit.
;;
;; At $FDE3.
;; In: A = the nibble, in bits 0-3
;; Keeps: X, Y
;; Entry:
;;   Unmasked = prints A, 0 to 15, as a hexadecimal digit
;; Also: PRHEX (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc PrintHexDigit
    .assert * = $FDE3, "PrintHexDigit must stay at $FDE3."
    and #$0F

    ;; Prints A, 0 to 15, as a hexadecimal digit.
    ;; In: A = the digit, 0 to 15
    ;; Also: PRHEXZ (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Unmasked:
    ora #'0'
    cmp #'9' + 1
    bcc CharacterOut

    ; 10 to 15 are A to F. The carry is set.
    adc #LETTER_OFFSET - 1
    ; Falls into CharacterOut.
.endproc

;; Prints a character through the output hook, <OutputHook>/<OutputHookHigh>: on the screen through <ScreenOut>, or to
;; the routine a program or `PR#` set.
;;
;; At $FDED.
;; In: A = the character, with its high bit set
;; Also: COUT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc CharacterOut
    .assert * = $FDED, "CharacterOut must stay at $FDED."
    jmp (OutputHook)
.endproc

;; The screen's output routine, the output hook's default: prints a character, applying <InverseMask> to a printable
;; one.
;;
;; At $FDF0. A character below $A0, a control character, is printed as it is.
;; In: A = the character, with its high bit set
;; Keeps: X, Y
;; Also: COUT1 (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ScreenOut
    .assert * = $FDF0, "ScreenOut must stay at $FDF0."
    pha
    cmp #' '
    jmp ApplyInverse
.endproc

;; Prints a character on the screen as it is, without <InverseMask>.
;;
;; At $FDF6.
;; In: A = the character, with its high bit set
;; Keeps: X, Y
;; Entry:
;;   Pushed = prints a character, with the one for 80 columns already pushed
;; Also: COUTZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ScreenOutNoInverse
    .assert * = $FDF6, "ScreenOutNoInverse must stay at $FDF6."
    pha

    ;; Prints a character, with the one for 80 columns already pushed.
    ;; In: A = the character for 40 columns, with the one for 80 columns on the stack
    ;; Keeps: X, Y
    Pushed:
    sty SavedOutputY
    tay
    pla
    bra ToScreenOutByWidth
.endproc

; Commands: the Return, blank and mode routines.
.scope Commands continued

;; A carriage return: alone on its line, shows the next line of memory; otherwise ends a number as a blank does.
;;
;; A carriage return is alone when it is the line's first character, so that <CommandPosition>, the index after it,
;; counts down to 0.
;; In: A = the waiting command, or 0, X = 1 after a number, 0 when none, Y = 0
;; Also: BL1 (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc ExamineNextOrBlank
    dec CommandPosition
    beq ExamineLine
    ; Falls into Blank.
.endproc

;; A blank, or a carriage return through <Commands::ExamineNextOrBlank>: runs the waiting command with the number before
;; it.
;;
;; ":" stores the number. Any other waiting command, or none, goes to <Commands::ExamineOrCalculate>. With no number
;; before it, the waiting command stays waiting.
;; In: A = the waiting command, or 0, X = 1 after a number, 0 when none, Y = 0
;; Also: BLANK (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc Blank
    dex
    bne SetMode::FromA
    cmp #':'
    bne ExamineOrCalculate
    jmp Store
.endproc

;; ".", ":", "+", "-", "*" and "_": waits for the next number, setting <CommandMode> to the command character.
;; Entry:
;;   FromA = sets <CommandMode> to A
;; Also: SETMODE (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc SetMode
    ; The command character is the one before InputBuffer,CommandPosition.
    ldy CommandPosition
    lda InputBuffer - 1,y

    ;; Sets <CommandMode> to A.
    ;; In: A = the command, or 0 for none
    ;; Also: SETMDZ (A2RM78, A2RM79, IIEROM82, IIETRM85)
    FromA:
    sta CommandMode
    rts
.endproc

;; Control-Y: runs the user's routine, through the vector in bank $E1 and then the jump a program puts at <UserJump>.
;; Also: USR (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc User
    ; The vector is entered in native mode, and at first comes back to UserFromVector.
    clc
    xce
    jml UserCommandVector
.endproc

;; Goes from <UserCommandVector> to the user's routine at <UserJump>, in emulation mode.
.proc UserFromVector
    sec
    xce
    jmp UserJump
.endproc
    ; Unused.
    .byte $00

.endscope

;; Tells a program which Apple II it runs on: call it with the carry set.
;;
;; At $FE1F. On the earlier Apple IIs this is an rts, so the carry stays set.
;; Out: carry = clear, A = <MACHINE_FEATURES>, X = 0, Y = the ROM's version
;; Also: IDROUTINE (IIGSFR87)
.proc IdentifyMachine
    .assert * = $FE1F, "IdentifyMachine must stay at $FE1F."
    lda a:MachineIdentity
    ldx a:MachineIdentity + 2
    ldy a:MachineIdentity + 4
    clc
    rts
    ; Unused.
    .byte $00, $00
.endproc

;; Copies the bytes from A1 to A2 to A4 on, in bank $00. The M command does not use it (<Commands::Move>).
;;
;; At $FE2C. It copies upward a byte at a time, so a destination inside the source and above its start repeats the
;; source's first bytes.
;; In: Address1/Address1High = the first address, Address2/Address2High = the last, Address4/Address4High = the
;;     destination, Y = 0
;; Out: Address1/Address1High = the address after A2, Address4/Address4High = the address after the last copied
;; Keeps: X, Y
;; Also: MOVE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc MoveMemory
    .assert * = $FE2C, "MoveMemory must stay at $FE2C."
    lda (Address1),y
    sta (Address4),y
    jsr NextInRangeAndTarget
    bcc MoveMemory
    rts
.endproc

; Startup: the devices' reset, for the reset handler.
.scope Startup continued
.if ROM_VERSION != 3

;; Where the firmware keeps the main memory's stack pointer, at $0100 of the auxiliary memory, with the auxiliary
;; memory's after it.
SavedStackPointers = $010100
.endif

;; Resets the serial ports, the Monitor's modes and the ADB devices, then the screen and the hooks
;; (<ResetScreenAndHooks>), for <Startup::Reset>.
;;
;; ROM 00 and 01 keep the stack pointer they start with for main and for auxiliary memory: from X in ROM 00, and from A
;; in ROM 01. In ROM 03, `SetFirmwareVectors` does it.
.proc ResetDevices
    .if ROM_VERSION = 3
    clc
    xce
    jsl SetFirmwareVectors
    sec
    xce
    .else
    .if ROM_VERSION = 0
    txa
    .endif
    sta SavedStackPointers
    sta SavedStackPointers + 1
    .endif
    ldy #FIRMWARE_RESET_DEVICES
    jsr CallFirmware
    ; Falls into ResetScreenAndHooks.
.endproc

.endscope

;; Sets normal text, text mode with a full window, and the screen and keyboard hooks.
.proc ResetScreenAndHooks
    jsr SetNormal
    jsr InitDisplay
    jsr SetScreen
    bra SetKeyboard
.endproc

; Commands: showing the text screen.
.scope Commands continued
.if ROM_VERSION = 3

;; Shows text page one.
.proc ShowText
    ldy #FIRMWARE_SHOW_TEXT
    jmp CallFirmware
.endproc

;; Control-T: shows text page one, or again the screen that a program had.
.proc ToggleText
    ldy #FIRMWARE_TOGGLE_TEXT
    jmp CallFirmware
.endproc
    ; Unused.
    .res 6, $00
.else

;; Control-T: shows text page one, in place of Super Hi-Res or an Apple II graphics mode, with the window's top at line
;; 0.
.proc ToggleText
    lda #VIDEO_SUPER_HI_RES
    trb VideoMode
    lda TextOn
    lda MixedOff
    stz WindowTop
    bra ShowPage1
.endproc
    .if ROM_VERSION = 1
    ; Unused.
    .byte $00
    .endif
.endif

.endscope

;; The earlier Monitors' L command. Apple's reference says that the Apple IIgs does not support it; it runs the V
;; command's function.
;;
;; At $FE5E.
;; Also: LIST (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ListInstructions
    .assert * = $FE5E, "ListInstructions must stay at $FE5E."
    ldy #FIRMWARE_VERIFY
    bra Commands::RunFirmwareCommand::Run
.endproc

;; Sets PC to A1 when the command gave an address, for <GoOldEntry>.
;; In: X = 1 when the command gave an address, 0 when not, Address1/Address1High = the address
;; Out: ProgramCounter/ProgramCounterHigh = A1 when X was 1, X = $FF when it was
;; Keeps: Y
;; Also: A1PC (A2RM78, A2RM79, IIEROM82)
.proc SetPcFromA1
    txa
    beq Done

    ;; Copies X + 1 bytes of A1 to PC.
    ;; Also: A1PCLP (A2RM78, IIEROM82)
    Loop:
    lda Address1,x
    sta ProgramCounter,x
    dex
    bpl Loop

    ;; Also: A1PCRTS (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Done:
    rts
.endproc

; Commands: running a function.
.scope Commands continued

;; Runs a command's function of the firmware: Y's number plus $80.
;;
;; The commands' entries at <Commands::CallTool> come here with a count in Y, and <Commands::ExamineLine> with 0, for
;; <FIRMWARE_EXAMINE>. The function gets A and X as they were.
;; In: Y = the function's number less $80
;; Entry:
;;   Run = runs the function in Y
.proc RunFirmwareCommand
    pha
    tya
    ora #FIRMWARE_EXAMINE
    tay
    pla

    ;; Runs the function in Y.
    ;; In: Y = the function's number
    Run:
    bra SetHook::ToFirmware
.endproc

;; Gets the mask of an address's place in a line of memory: 16 bytes in a window of 72 columns or more, and 8 in a
;; narrower one.
;; Out: A = the bytes in a line, less one
;; Keeps: X, Y
.proc GetLineMask
    lda WindowWidth
    cmp #WIDE_LINE_WIDTH
    lda #WIDE_LINE_MASK
    bcs Done
    lda #NARROW_LINE_MASK
    Done:
    rts
.endproc

.endscope

;; <InverseMask> for inverse text: printable characters lose bits 6 and 7.
TEXT_INVERSE = $3F

;; I: sets inverse text.
;;
;; At $FE80.
;; Out: Y = <InverseMask>
;; Keeps: A, X
;; Also: SETINV (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc SetInverse
    .assert * = $FE80, "SetInverse must stay at $FE80."
    ldy #TEXT_INVERSE
    bne SetNormal::Store
.endproc

;; N: sets normal text.
;;
;; At $FE84.
;; Out: Y = <InverseMask>
;; Keeps: A, X
;; Entry:
;;   Store = sets <InverseMask> to Y
;; Also: SETNORM (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc SetNormal
    .assert * = $FE84, "SetNormal must stay at $FE84."
    ldy #TEXT_NORMAL

    ;; Sets <InverseMask> to Y.
    ;; In: Y = the mask
    ;; Also: SETIFLG (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Store:
    sty InverseMask
    rts
.endproc

;; Sets the input hook to the keyboard, <KeyboardIn>.
;;
;; At $FE89.
;; Uses: A, X, Y
;; Also: SETKBD (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc SetKeyboard
    .assert * = $FE89, "SetKeyboard must stay at $FE89."
    lda #0
    ; Falls into SetInput.
.endproc

;; Sets the input hook to a slot's ROM, $Cn00, or for slot 0 to the keyboard: `IN#`.
;;
;; At $FE8B.
;; In: A = the slot, in bits 0-3
;; Uses: X, Y
;; Entry:
;;   FromA2 = control-K: sets the input hook to the slot in <Address2>, the number before it
;; Also: INPORT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc SetInput
    .assert * = $FE8B, "SetInput must stay at $FE8B."
    sta Address2

    ;; Control-K: sets the input hook to the slot in <Address2>, the number before it.
    ;; In: Address2 = the slot
    ;; Also: INPRT (A2RM78, A2RM79, IIEROM82, IIETRM85)
    FromA2:
    ldx #InputHook
    ldy #<KeyboardIn
    bne SetHook
.endproc

;; Sets the output hook to the screen, <ScreenOut>.
;;
;; At $FE93.
;; Uses: A, X, Y
;; Also: SETVID (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc SetScreen
    .assert * = $FE93, "SetScreen must stay at $FE93."
    lda #0
    ; Falls into SetOutput.
.endproc

;; Sets the output hook to a slot's ROM, $Cn00, or for slot 0 to the screen: `PR#`.
;;
;; At $FE95.
;; In: A = the slot, in bits 0-3
;; Uses: X, Y
;; Entry:
;;   FromA2 = control-P: sets the output hook to the slot in <Address2>, the number before it
;; Also: OUTPORT (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc SetOutput
    .assert * = $FE95, "SetOutput must stay at $FE95."
    sta Address2

    ;; Control-P: sets the output hook to the slot in <Address2>, the number before it.
    ;; In: Address2 = the slot
    ;; Also: OUTPRT (A2RM78, A2RM79, IIEROM82, IIETRM85)
    FromA2:
    ldx #OutputHook
    ldy #<ScreenOut
    ; Falls into SetHook.
.endproc

;; The bits of <Address2> that hold the slot number for `PR#` and `IN#`.
SLOT_NUMBER_MASK = $0F

;; Sets the hook at X to the ROM of the slot in <Address2>, $Cn00, or for slot 0 to the Monitor's routine whose low byte
;; is in Y. The firmware then puts in the Monitor's page for slot 0, or, for the
;; input hook while the output goes to slot 3, the 80-column firmware's input routine.
;; In: X = the hook's address in page zero, <OutputHook> or <InputHook>, Y = the Monitor routine's low byte, Address2 =
;;     the slot
;; Entry:
;;   ToFirmware = goes to the firmware function in Y
;; Also: IOPRT (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc SetHook
    lda Address2
    and #SLOT_NUMBER_MASK
    beq Store
    ora #SLOT_ROM_PAGE
    ldy #0

    ;; Stores the hook, which the firmware then finishes.
    ;; Also: IOPRT2 (A2RM78, A2RM79, IIEROM82)
    Store:
    sty SlotPointer,x
    sta LOC1,x
    ldy #FIRMWARE_SET_HOOK

    ;; Goes to the firmware function in Y.
    ToFirmware:
    bra Commands::ResetRegisters::ToFirmware
.endproc

; Commands: the Control-C, "#", Q and Control-E routines.
.scope Commands continued

;; Control-C: continues BASIC, keeping its program.
;; Also: BASCONT (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc ContinueBasic
    jmp BasicWarmStart
.endproc

.endscope

;; Shows page one.
;;
;; At $FEB0. Apple's reference gives this address to the earlier Monitors' Control-B command, which programs may jump
;; to; <Commands::StartBasic> is that command here.
;; Uses: A
.proc ShowPage1
    lda Page2Off
    rts
.endproc

; Commands: after ShowPage1.
.scope Commands continued
.if ROM_VERSION = 0
    ; Unused.
    .byte $00, $00
.else

;; "#": adds the Monitor and the Memory Peeker to the classic desk accessories.
.proc InstallAccessories
    bra CountAccessories
.endproc
.endif

.endscope

;; Restores the 6502's registers and runs the program at A1, or at PC when X is 0. The G command does not use it
;; (<Commands::Go>).
;;
;; At $FEB6.
;; In: X = 1 to run the program at A1, 0 at PC, Address1/Address1High = the address
;; Also: GO (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc GoOldEntry
    .assert * = $FEB6, "GoOldEntry must stay at $FEB6."
    jsr SetPcFromA1
    jsr RestoreRegisters
    jmp (ProgramCounter)
.endproc

;; The opcode of JMP, which DOS and ProDOS put at <WarmStartJump>.
OPCODE_JMP = $4C

;; Where DOS and ProDOS put a jump to their warm start.
WarmStartJump = $03D0

; Commands: Q and Control-E.
.scope Commands continued

;; Q: leaves the Monitor through DOS's or ProDOS's warm start; with neither in memory it does nothing.
.proc Quit
    lda WarmStartJump
    cmp #OPCODE_JMP
    beq Leave
    rts

    ;; Goes on in DOS or ProDOS.
    Leave:
    jmp WarmStartJump
.endproc

;; Control-E: shows the saved registers (<ShowRegisters>).
;; Also: REGZ (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc Registers
    jmp ShowRegisters
.endproc

.endscope

;; Does nothing: the earlier Monitors' cassette write.
;;
;; At $FECD.
;; Keeps: A, X, Y
;; Also: WRITE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc WriteCassette
    .assert * = $FECD, "WriteCassette must stay at $FECD."
    rts
.endproc

; Commands: the commands that are the firmware's functions. Each is an iny, and the number of inys to the end is its
; function's number less $80; every command comes with Y = 0.
.scope Commands continued
.if ROM_VERSION != 0

;; Control-N: sets the saved e, m and x flags to 0, for native mode with 16-bit registers.
.proc NativeMode
    iny
.endproc
.endif

;; U: calls a Toolbox function, with the parameters before it.
.proc CallTool
    iny
.endproc

;; X: runs a program in any bank, which returns with RTL.
.proc Execute
    iny
.endproc

;; G: runs a program in bank $00, which returns with RTS.
.proc Go
    iny
.endproc

;; The quotation mark: stores the text up to the next one in memory.
.proc StoreText
    iny
.endproc

;; Z: fills memory with a byte.
.proc Fill
    iny
.endproc

;; "\": begins the pattern for P, and ends it.
.proc StartPattern
    iny
.endproc

;; L: disassembles instructions.
.proc List
    iny
.endproc

;; "=": sets a register, shows or sets the time, or converts a number.
.proc SetValue
    iny
.endproc

;; R: goes on with a program that a BRK stopped.
.proc Resume
    iny
.endproc

;; S: calls the step vector in bank $E1, which a debugger may set, and prints "Step" unless that returns with the
;; carry clear. The ROM's own only sets the carry. In ROM 03 the firmware then steps the program.
;; Also: STEPZ (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc Step
    iny
.endproc

;; T: calls the trace vector in bank $E1, which a debugger may set, and prints "Trace" unless that returns with the
;; carry clear. The ROM's own only sets the carry. In ROM 03 the firmware then traces the program.
;; Also: TRACE (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc Trace
    iny
.endproc

;; Stores the number typed after ":" in memory. No key runs it: <Commands::Blank> comes here.
;; Also: STOR (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc Store
    iny
.endproc

;; "!": runs the mini-assembler.
.proc Assemble
    iny
.endproc

;; V: compares two ranges of memory.
;; Also: VFY (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc Verify
    iny
.endproc

;; M: copies memory.
.proc Move
    iny
.endproc

;; P: finds a pattern in memory.
.proc FindPattern
    iny
    bra RunFirmwareCommand
.endproc
.assert FindPattern + 1 - CallTool = FIRMWARE_CALL_TOOL - FIRMWARE_EXAMINE, "The commands count their numbers."
.if ROM_VERSION != 0
.assert FindPattern + 1 - NativeMode = FIRMWARE_NATIVE_MODE - FIRMWARE_EXAMINE, "The commands count their numbers."
.endif

;; Control-R: gives the saved registers their standard values.
;; Entry:
;;   ToFirmware = goes to the firmware function in Y
.proc ResetRegisters
    ldy #FIRMWARE_RESET_REGISTERS

    ;; Goes to the firmware function in Y; <SetHook> and the commands branch here too.
    ToFirmware:
    jmp CallFirmware
.endproc
.if ROM_VERSION = 0

;; A carriage return: ends the command line, after examining memory when it was alone, and prompts again.
;;
;; It drops the return address of the command line's call to <Commands::RunCommand>.
;; In: A = the waiting command, or 0, X = 1 after a number, 0 when none, Y = 0
;; Also: CRMON (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc Return
    jsr ExamineNextOrBlank
    pla
    pla
    jmp CommandLine::KeepRegisters
.endproc
.endif

.endscope

; Startup: BASIC's warm start in the soft entry vector.
.scope Startup continued

;; Makes <SoftEntryVector> BASIC's warm start, so the next reset keeps the program, then cold-starts BASIC.
;; In: Y = the low byte of <BasicWarmStart>
;; Also: FIXSEV (A2RM79, IIEROM82, IIETRM85)
.proc FixSoftEntry
    sty SoftEntryVector
    jsr RestoreMachine
    ; Falls into Commands::StartBasic.
.endproc

.endscope

; Commands: starting BASIC.
.scope Commands continued

;; Control-B: starts BASIC from scratch, clearing its program.
;; Also: XBASIC (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc StartBasic
    jmp BasicColdStart
.endproc

.endscope

; Escape: the end of Escape 8.
.scope Escape continued

;; Ends escape mode for <Escape::TurnOnFirmware>: prints Control-X, so that <CheckOutputState> turns 80 columns on, and
;; returns it to the caller of <ReadCharacter>, so that <GetLine> cancels its line.
.proc CancelLine
    ; The return address of the call to NextKey.
    pla
    pla
    lda #KEY_CONTROL_X
    jmp CharacterOut
.endproc

.endscope
.if ROM_VERSION != 0

; Commands: the Return routine.
.scope Commands continued

;; A carriage return: ends the command line, after examining memory when it was alone, and prompts again.
;;
;; It drops the return address of the command line's call to <Commands::RunCommand>.
;; In: A = the waiting command, or 0, X = 1 after a number, 0 when none, Y = 0
;; Also: CRMON (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc Return
    jsr ExamineNextOrBlank
    pla
    pla
    bra CommandLine::KeepRegisters
.endproc

.endscope
.endif

;; Does nothing: the earlier Monitors' cassette read.
;;
;; At $FEFD.
;; Keeps: A, X, Y
;; Also: READ (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ReadCassette
    .assert * = $FEFD, "ReadCassette must stay at $FEFD."
    rts
.endproc

; Commands: "<", after ReadCassette.
.scope Commands continued

;; "<": sets the destination of the next command, A4 and its bank, to the number before it.
;; Also: LT (A2RM78, A2RM79, IIEROM82, IIETRM85)
.proc Destination
    lda TypedBank
    sta DestinationBank
    ldx #1

    ;; Copies X + 1 bytes of <Address2> to <Address4>.
    ;; Also: LT2 (A2RM78, A2RM79, IIEROM82, IIETRM85)
    Copy:
    lda Address2,x
    sta Address4,x
    dex
    bpl Copy
    rts
.endproc
.if ROM_VERSION = 0
    ; Unused.
    .byte $00, $00, $00
.else

;; The start of the "#" command's count, one before <Commands::NativeMode>.
.proc CountAccessories
    iny
    bra NativeMode
.endproc
.endif

.endscope

;; Reads the next character of the input line that is not a blank, in uppercase.
;;
;; At $FF13, which the firmware's mini-assembler calls in its own bank.
;; In: Y = the index in <InputBuffer>
;; Out: A = the character, Y = the index after it
;; Keeps: X
;; Also: NNBL (IIETRM85)
.proc SkipBlanks
    .assert * = $FF13, "SkipBlanks must stay at $FF13, where the firmware calls it."
    jsr NextInputCharacter
    cmp #' '
    beq SkipBlanks
    rts
.endproc

; Commands: the end of a hexadecimal number, after SkipBlanks.
.scope Commands continued

;; What <ReadHexNumber> makes of an apostrophe, $A7: the character after it is a number, so 'A is $C1.
QUOTE_CODE = (($A7 ^ '0') + KEY_CODE_OFFSET) & $FF

;; Ends a number at a character that is not a decimal digit, for <ReadHexNumber>: A to F are digits, and an apostrophe
;; makes the character after it the number's next 8 bits, its code as typed.
;;
;; An apostrophe before a carriage return clears the number instead. Any other character ends the number, and
;; <ReadHexNumber> returns with it.
;; In: A = the character's code, as <ReadHexNumber> returns it, carry = set for A to F, Y = the index after it
;; Out: A = the code, when the number ends
.proc LetterOrQuote
    bcs ShiftDigit
    cmp #QUOTE_CODE
    bne RestoreRegisters::Done

    ; The next character's 8 bits, unless it is a carriage return, which starts the number again.
    lda InputBuffer,y
    ldx #7
    cmp #KEY_RETURN
    beq ReadHexNumber
    iny
    bne ShiftDigit::NextBit
.endproc

.endscope

;; Prints "ERR" and beeps.
;;
;; At $FF2D.
;; Out: A = a bell
;; Keeps: X, Y
;; Also: PRERR (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc PrintError
    .assert * = $FF2D, "PrintError must stay at $FF2D."
    lda #'E'
    jsr CharacterOut
    lda #'R'
    jsr CharacterOut
    jsr CharacterOut
    ; Falls into Beep.
.endproc

;; Beeps, by printing Control-G.
;;
;; At $FF3A.
;; Out: A = a bell
;; Keeps: X, Y
;; Also: BELL (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc Beep
    .assert * = $FF3A, "Beep must stay at $FF3A."
    lda #KEY_BELL
    jmp CharacterOut
.endproc

;; Restores A, X, Y and P from the registers <SaveRegisters> saved, as a 6502 has them.
;;
;; At $FF3F.
;; Out: A = <SavedA>, X = <SavedX>, Y = <SavedY>, P = <SavedStatus>
;; Entry:
;;   ExceptA = restores all but A, P's value already pushed
;;   Done = the return, which <Commands::LetterOrQuote> returns through too
;; Also: RESTORE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc RestoreRegisters
    .assert * = $FF3F, "RestoreRegisters must stay at $FF3F."
    lda SavedStatus
    pha
    lda SavedA

    ;; Restores all but A, P's value already pushed.
    ;; Out: X = <SavedX>, Y = <SavedY>, P = the value pushed
    ;; Keeps: A
    ;; Also: RESTR1 (A2RM78, A2RM79, IIEROM82)
    ExceptA:
    ldx SavedX
    ldy SavedY
    plp

    ;; The return, which <Commands::LetterOrQuote> returns through too.
    Done:
    rts
.endproc

;; Saves A, X, Y, P and S, as a 6502 has them, then clears decimal mode.
;;
;; At $FF4A.
;; Out: SavedA = A, SavedX = X, SavedY = Y, SavedStatus = P, SavedStackPointer = S less 2 (its return address still
;;   on the stack), A = P, X = SavedStackPointer
;; Keeps: Y
;; Entry:
;;   ExceptA = saves X, Y, P and S, then clears decimal mode
;;   Return = returns: a routine that does nothing
;; Also: SAVE (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc SaveRegisters
    .assert * = $FF4A, "SaveRegisters must stay at $FF4A."
    sta SavedA

    ;; Saves X, Y, P and S, then clears decimal mode.
    ;; Also: SAV1 (A2RM78, A2RM79, IIEROM82, IIETRM85)
    ExceptA:
    stx SavedX
    sty SavedY
    php
    pla
    sta SavedStatus
    tsx
    stx SavedStackPointer
    cld

    ;; Returns: a routine that does nothing.
    ;;
    ;; At $FF58. Programs and cards point a vector here, or call it, when there is nothing to do; and since the rts is
    ;; $60, which has bit 6 set, BIT on it sets overflow. Cards also call it to find their slot, from the return address
    ;; it leaves on the stack.
    ;; Keeps: A, X, Y
    ;; Also: IORTS (IIEROM82, IIGSFR87)
    Return:
    .assert * = $FF58, "SaveRegisters::Return must stay at $FF58."
    rts
.endproc
