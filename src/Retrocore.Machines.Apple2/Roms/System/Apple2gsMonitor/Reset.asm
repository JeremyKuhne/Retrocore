; retrocore: style=strict
;; The reset handler, power-up and the BRK entries ($F9D1-$FB2E), with the register display and the game paddles.

; The slots.

;; The page of the last slot whose disk motor the speed register can follow, slot 4.
FIRST_MOTOR_PAGE = SLOT_ROM_PAGE + 4

;; The offset in a slot's ROM of the last byte of <Startup::DiskSignature> that is compared, $Cn05.
SIGNATURE_LAST = 5

;; What the Control Panel's startup setting holds for slot 7, which may have the AppleTalk network.
STARTUP_SLOT_7 = 7

;; The slot whose built-in SmartPort starts the machine from the RAM disk and the ROM disk.
SMARTPORT_SLOT = 5
.if ROM_VERSION = 3

;; What the Control Panel's startup setting holds for the RAM disk, the first after the slots.
STARTUP_RAM_DISK = 8

;; What the Control Panel's startup setting holds for the AppleTalk network.
STARTUP_NETWORK = 10
.endif

; The reset handler's soft entry check.

;; What <SoftEntryVector>'s high byte is exclusive-ored with to give <SoftEntryCheck> when the vector is valid.
SOFT_ENTRY_CHECK = $A5

;; The bytes of <BreakVector>, <SoftEntryVector> and <SoftEntryCheck>, which <Startup::PowerUp> sets.
POWER_UP_VECTOR_BYTES = 5

;; The stack pointer the reset handler starts with, in page one.
RESET_STACK = $FB

; Slot 3's signature.

;; What the Pascal 1.1 firmware protocol has at $Cn05.
PASCAL_SIGNATURE_1 = $38

;; What the Pascal 1.1 firmware protocol has at $Cn07.
PASCAL_SIGNATURE_2 = $18

; Startup: the slots and the speed.
.scope Startup continued

;; Tells the AppleTalk network of a reset, then restores the slots and the speed.
;;
;; <Startup::WarmStart> calls it before it goes on with a program, and <Startup::FixSoftEntry> before `BASIC`.
.proc RestoreMachine
    clc
    xce
    php
    jsl ResetNetwork
    plp
    xce
    ; Falls into RestoreSlotsAndSpeed.
.endproc

;; Lets the ADB microcontroller's data interrupt, puts the Control Panel's slot settings in <SlotRomSelect>, and gives
;; the speed register the program's speed and the slots whose disk motors slow the machine down: those of 4 to 7 with a
;; Disk II controller.
.proc RestoreSlotsAndSpeed
    sei
    lda #ADB_DATA_INTERRUPT
    tsb KeyboardMouseStatus
    cli
    lda SlotRomSettings
    sta SlotRomSelect

    ; The program's bytes of page zero.
    ldy SlotPointer
    phy
    ldy LOC1
    phy

    ; The bits of the slots found, on the stack; slot 7's goes in first and ends up as bit 3.
    lda #0
    pha
    lda #SLOT_ROM_PAGE + 8
    stz SlotPointer
    sta LOC1

    ;; No Disk II controller: the slot's bit is 0.
    NotDisk:
    clc

    ;; Shifts the carry in as the slot's bit, then looks at the next slot down. Before slot 7 it shifts in the first
    ;; pass's 0.
    AddBit:
    pla
    rol a
    pha
    ldy #SIGNATURE_LAST
    dec LOC1
    lda LOC1
    cmp #FIRST_MOTOR_PAGE
    bcc Finish

    ;; Compares the slot's ROM with the signature, from $Cn05 down to $Cn01.
    CompareByte:
    lda (SlotPointer),y
    cmp a:DiskSignature - 1,y
    bne NotDisk
    dey
    dey
    bpl CompareByte

    ; Y is $FF now, and the carry set. $CnFF tells the disk controllers apart: 0 for the Disk II's with 16 sectors,
    ; and $FF with 13.
    lda (SlotPointer),y
    beq AddBit
    inc a
    bne NotDisk
    beq AddBit

    ;; Restores page zero, then sets the speed register with the slots' bits.
    Finish:
    pla
    ply
    sty LOC1
    ply
    sty SlotPointer
    jmp RestoreSpeed::Merge
.endproc

;; Finds whether the Control Panel asks for 80 columns and slot 3 has the 80-column firmware.
;; Out: zero = set when both are so
;; Uses: A, X
.proc CheckColumnSetting
    lda SettingColumns
    bne CheckSlot3Rom

    ; 40 columns: clears the zero flag.
    inc a
    rts
.endproc

;; Finds whether slot 3 has firmware that follows the Pascal 1.1 protocol, as the 80-column firmware does.
;; Out: zero = set when it does
;; Uses: A, X
.proc CheckSlot3Rom
    ldx #0

    ;; Compares the two signature bytes, 256 times.
    Loop:
    lda Slot3Signature1
    cmp #PASCAL_SIGNATURE_1
    bne Done
    lda Slot3Signature2
    cmp #PASCAL_SIGNATURE_2
    bne Done
    inx
    bne Loop
    Done:
    rts
.endproc
    .if ROM_VERSION != 3
    ; Unused.
    .byte $00
    .endif

.endscope

;; The Monitor's interrupt entry, from the earlier Apple IIs: goes to the firmware's interrupt handler.
;;
;; At $FA40. The interrupt vectors point at the handler, <InterruptEntry>, so only code that jumps here by address comes
;; this way, with the stack as the interrupt left it.
;; Also: IRQ (A2RM78, A2RM79, IIEROM82, IIETRM85), OLDIRQ (IIGSFR87)
.proc Interrupt
    .assert * = $FA40, "Interrupt must stay at $FA40."
    jmp InterruptEntry
.endproc

;; Enters the Monitor with a beep, after restoring the slots and the speed: the end of <EnterMonitor> and
;; <ShowBreak>.
.proc BeepAndEnter
    jsr Beep
    jsr Startup::RestoreSlotsAndSpeed
    jmp CommandLine::KeepRegisters
.endproc

;; Handles a BRK as the earlier Apple IIs do: saves the 6502's registers, sets <ProgramCounter>/<ProgramCounterHigh>
;; from the return address on the stack, then jumps through <BreakVector>.
;;
;; At $FA4C.
;; In: SavedA = the program's A, the stack as the BRK left it
;; Out: SavedA..SavedStatus = the program's registers, SavedStackPointer = its S less 4 (its return address and the
;;   JSR's still on the stack), ProgramCounter/ProgramCounterHigh = the address after the BRK and its signature byte
;; Also: BREAK (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc Break
    .assert * = $FA4C, "Break must stay at $FA4C."
    plp
    jsr SaveRegisters::ExceptA
    pla
    sta ProgramCounter
    pla
    sta ProgramCounterHigh
    jmp (BreakVector)
.endproc

;; The default BRK handler: shows the instruction and the 65C816's registers, which the firmware's interrupt handler
;; saved, and enters the Monitor.
;;
;; At $FA59, reached through <BreakVector>.
;; Also: XBRK (A2RM78, A2RM79), OLDBRK (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ShowBreak
    .assert * = $FA59, "ShowBreak must stay at $FA59."
    ldy #FIRMWARE_SHOW_BREAK
    jsr CallFirmware
    bra BeepAndEnter

    ; Unused.
    .byte $00, $00
.endproc

; Startup: the reset handler and power-up.
.scope Startup continued

;; The reset handler: puts the machine's switches back, then goes on with the program that set the soft entry vector, or
;; powers up.
;;
;; At $FA62, where the reset vector points. When <SoftEntryCheck> shows that a program set the soft entry vector
;; (<SoftEntryVector>), it jumps through it; the first time it holds BASIC's cold start it is changed to the warm start,
;; so later resets keep the program. Otherwise this is a power-up (<Startup::PowerUp>).
;;
;; A program that jumps here must be in emulation mode with the direct page, the data bank and the program bank 0.
;; Also: RESET (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc Reset
    .assert * = $FA62, "Startup::Reset must stay at $FA62."
    lda #VIDEO_BANK_LATCH
    tsb VideoMode
    .if ROM_VERSION = 0
    ldx #RESET_STACK
    .else
    lda #RESET_STACK
    .endif
    sei
    cld
    .if ROM_VERSION = 0
    txs
    .else
    tcs
    .endif
    jsr ResetDevices
    .if ROM_VERSION = 0

    ;; Turns the first two annunciators off.
    ;; Also: INITAN (A2RM79, IIEROM82, IIETRM85)
    Annunciators:
    lda Annunciator0Off
    lda Annunciator1Off
    .else
    ; ROM in the language card area.
    lda #STATE_ROM
    sta StateRegister
    .endif
    ldy #FIRMWARE_RESET
    jsr CallFirmware

    ; No $C800 ROM, and no key waiting.
    lda ExpansionRomOff
    bit KeyboardStrobe

    ; 80 columns, when the Control Panel says so, then the bell.
    jsr CheckColumnSetting
    bne Forty
    jsr TurnOn80

    ;; Rings the bell, then checks the soft entry vector.
    ;; Also: NEWMON (A2RM79, IIEROM82, IIETRM85)
    Forty:
    jsr ResetBell
    lda SoftEntryVector + 1
    eor #SOFT_ENTRY_CHECK
    cmp SoftEntryCheck
    bne PowerUp

    ; BASIC's cold start, $E000, the first time only.
    lda SoftEntryVector
    bne WarmStart
    lda #>BasicColdStart
    cmp SoftEntryVector + 1
    bne WarmStart
    ldy #<BasicWarmStart
    jmp FixSoftEntry
.endproc
    .if ROM_VERSION != 0
    ; Unused.
    .byte $00
    .endif

;; Power-up: prepares the machine (<Startup::PrepareMachine>), sets the vectors to their defaults, then starts the
;; device the Control Panel names, or the first disk controller from slot 7 down.
;;
;; At $FAA6. With nothing to start, it shows "Check startup device!".
;; Entry:
;;   TryBelow = starts looking below the slot page in A
;;   NextSlot = tries the next slot down
;; Also: PWRUP (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc PowerUp
    .assert * = $FAA6, "Startup::PowerUp must stay at $FAA6."
    jsr PrepareMachine

    ;; Sets the vectors to their defaults.
    ;; Also: SETPG3 (A2RM79, IIEROM82, IIETRM85)
    SetVectors:
    ldx #POWER_UP_VECTOR_BYTES

    ;; Copies a byte of the defaults to <BreakVector>, <SoftEntryVector> and <SoftEntryCheck>, from the last.
    ;; Also: SETPLP (A2RM79, IIEROM82, IIETRM85)
    CopyVector:
    lda a:PowerUpVectors - 1,x
    sta BreakVector - 1,x
    dex
    bne CopyVector
    bra StartSelected

    ;; Starts looking below the slot page in A.
    ;; In: A = the page above the first slot to try
    TryBelow:
    sta LOC1
    stz SlotPointer

    ;; Tries the next slot down; past slot 1, there is no device.
    ;;
    ;; At $FABA.
    ;; In: SlotPointer = 0, LOC1 = the page of the slot above
    ;; Also: SLOOP (A2RM79, IIEROM82, IIETRM85, IIGSFR87)
    NextSlot:
    .assert * = $FABA, "Startup::PowerUp::NextSlot must stay at $FABA."
    ldy #SIGNATURE_LAST
    dec LOC1
    lda #0
    lda LOC1
    cmp #SLOT_ROM_PAGE
    beq NoDevice
    sta ExpansionRomSlot

    ;; Compares the slot's ROM with <Startup::DiskSignature>, from $Cn05 down to $Cn01.
    ;; Also: NXTBYT (A2RM79, IIEROM82, IIETRM85)
    CompareByte:
    lda (SlotPointer),y
    cmp a:DiskSignature - 1,y
    bne NextSlot
    dey
    dey
    bpl CompareByte

    ; A disk controller: starts it.
    jmp (SlotPointer)
.endproc

.endscope

;; Shows the registers that a BRK or <SaveRegisters> saved, with the machine state: A, X, Y, S, D, P, the banks, the
;; modes and the switches.
;;
;; At $FAD7.
;; Uses: A, X, Y
;; Also: REGDSP (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ShowRegisters
    .assert * = $FAD7, "ShowRegisters must stay at $FAD7."
    ldy #FIRMWARE_SHOW_REGISTERS
    bra Startup::RunFunction
.endproc

; Startup: the ends of the reset handler and of power-up.
.scope Startup continued

;; Goes on with the program that set the soft entry vector.
;; Also: NOFIX (A2RM79, IIEROM82, IIETRM85)
.proc WarmStart
    jsr RestoreMachine
    jmp (SoftEntryVector)
.endproc

;; Starts the device that the Control Panel's startup setting names, or scans the slots for 0.
;;
;; A slot is tried first, and when it has nothing to start, the slots below it. Slot 7 with its built-in ROM is the
;; AppleTalk network's in ROMs 00 and 01; ROM 03 has a setting for the network. The RAM disk and the ROM disk start
;; through slot 5's SmartPort.
;; Entry:
;;   Slot = starts the slot in A
.proc StartSelected
    lda SettingStartup
    beq Scan
    .if ROM_VERSION = 3
    cmp #STARTUP_RAM_DISK
    bcc Slot
    bra StartBuiltIn

    ;; The RAM disk or the ROM disk.
    SmartPort:
    lda #SMARTPORT_SLOT
    .else
    cmp #STARTUP_SLOT_7
    beq StartSlot7
    bcc Slot

    ; The RAM disk or the ROM disk.
    lda #SMARTPORT_SLOT
    .endif

    ;; Starts the slot in A, or one below it.
    ;; In: A = the slot, 1 to 7
    Slot:
    ora #SLOT_ROM_PAGE
    inc a
    bra PowerUp::TryBelow

    ;; Scans the slots from 7.
    Scan:
    lda #SLOT_ROM_PAGE + 8
    bra PowerUp::TryBelow
.endproc

;; Shows that there is no device to start, and waits for a reset.
.proc NoDevice
    ldy #FIRMWARE_NO_STARTUP_DEVICE
    ; Falls into RunFunction.
.endproc

;; Runs the firmware function in Y, for the routines near here.
;; In: Y = the function's number
.proc RunFunction
    jmp CallFirmware
.endproc

;; The power-up defaults for $03F0-$03F4: <BreakVector> = <ShowBreak>, <SoftEntryVector> = BASIC's cold start
;; (<BasicColdStart>), and <SoftEntryCheck> to match.
;; Also: PWRCON (A2RM79, IIEROM82, IIETRM85)
PowerUpVectors:
    .word ShowBreak
    .word BasicColdStart
    .byte >BasicColdStart ^ SOFT_ENTRY_CHECK
.assert * - PowerUpVectors = POWER_UP_VECTOR_BYTES, "BreakVector, SoftEntryVector and SoftEntryCheck."

;; The disk controller signature, compared at $Cn01, $Cn03 and $Cn05: every other byte. The bytes after the fifth are
;; from the first Monitor with it, and are not compared.
;; Also: DISKID (A2RM79, IIEROM82, IIETRM85)
DiskSignature:
    .byte $20, $FF, $00, $FF, $03, $FF, $3C

;; The Apple IIe's title, "Apple ][". Nothing here uses it: <Startup::ShowTitle> shows the machine's own name.
;; Also: TITLE (A2RM79, IIEROM82, IIETRM85)
OldTitle:
    .byte "Apple ]["

.endscope

;; Escape mode: the escape commands, the cursor keys that keep escape mode on, and the loop that reads them.
.scope Escape

;; The cursor commands of the escape-mode keys I, J, K and M, for <Escape::CursorKey>: D (up), B (left), A (right) and
;; C (down). L's byte and the three after M are not used.
;; Also: XLTBL (A2RM79, IIEROM82, IIETRM85)
CursorKeyCommands:
    .byte "DBA", $FF, "C", $FF, $FF, "M"

.endscope

;; The names of the 6502's registers, "AXYPS".
;;
;; At $FB19. The Monitor does not use them; other programs may.
;; Also: RTBL (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
RegisterNames:
.assert * = $FB19, "RegisterNames must stay at $FB19."
    .byte "AXYPS"

;; Reads a game paddle.
;;
;; At $FB1E.
;; In: X = the paddle, 0-3
;; Out: Y = its position, 0-255
;; Uses: A
;; Keeps: X
;; Entry:
;;   Waiting = waits first until the paddle's timer runs
;; Also: PREAD (A2RM78, A2RM79, IIEROM82, IIETRM85, IIGSFR87)
.proc ReadPaddle
    .assert * = $FB1E, "ReadPaddle must stay at $FB1E."
    jmp StartPaddle

    ;; Waits until the paddle's timer runs, then reads it.
    ;;
    ;; At $FB21. The Firmware Reference says that it checks that the timer has run out, but the test is the other way
    ;; about (<WaitForPaddle>).
    ;; In: X = the paddle, 0-3
    ;; Out: Y = its position, 0-255
    ;; Uses: A
    ;; Keeps: X
    ;; Also: PREAD4 (IIGSFR87)
    Waiting:
    .assert * = $FB21, "ReadPaddle::Waiting must stay at $FB21."
    jmp WaitForPaddle
.endproc

; Startup: the devices that are not in a slot.
.scope Startup continued
.if ROM_VERSION = 3

;; Starts the machine from the RAM disk, the ROM disk or the network.
;; In: A = the startup setting, 8 or more
.proc StartBuiltIn
    cmp #STARTUP_NETWORK
    bne StartSelected::SmartPort
    jmp StartNetwork
.endproc
.else

;; Starts slot 7: its card, or the AppleTalk network when the slot has the built-in ROM.
;; In: A = 7
.proc StartSlot7
    bit SlotRomSelect
    bmi StartSelected::Slot
    jmp StartFromNetwork
.endproc
.endif

.endscope

;; Calls <ResetScreenAndHooks> in bank $00, for firmware that runs in this bank.
.proc FarResetScreen
    jmp CallResetScreen
.endproc
    .if ROM_VERSION = 3
    ; Unused.
    .byte $00
    .endif
