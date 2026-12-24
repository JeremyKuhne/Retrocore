; retrocore: style=strict
;; The bell, the Monitor's registers and modes, paddles, returning from bank $00, the firmware's memory and vectors in
;; bank $E1, and power-up, $A05D-$A2A2.

;; Rings the bell (function $9E): the program's own through <BellVector>, or the firmware's when it sets the carry.
;; Out: Y = 0
.proc RingBell
    jsl BellVector
    bcs BellTone
    rts
.endproc

; The firmware's bell.

;; The bits of <SettingPitch> that <BellTone> turns over, so that a higher setting counts less, for a higher tone.
PITCH_BITS = %00001111

;; The bits that <BellTone> turns through: one in four is set, and moves the speaker when the pitch's count runs out.
SPEAKER_BITS = %1000100010001000

;; How many times <BellTone> goes around, at the slow speed.
BELL_LENGTH = $2000

;; How many times <BellTone> goes around at each volume, before the next lower one.
BELL_FADE = $0250

;; The passes of the loop that takes the time of lowering the volume.
BELL_FADE_WAIT = 5

;; Rings the firmware's own bell (function $A0): a tone at the Control Panel's pitch that fades from its volume, at the
;; slow speed.
;; Out: Y = 0
;; Keeps: X
.proc BellTone
.if ROM_VERSION != 0
    php
    sei
.endif
    lda #$B0
    jsr Delay
    lda SpeedRegister
    pha
    and #<~SPEED_FAST
    sta SpeedRegister
    phx
    phb
    jsr SetFirmwareDataBank

    ; The data bank is $E1, so these are the low words of the bank's names.
    lda a:SettingPitch
    eor #PITCH_BITS
    sta a:BellPitch
    stz a:BellPitch + 1
    rep #%00100000
    .a16
    lda #SPEAKER_BITS
    sta a:BellBits
    lda #BELL_LENGTH
    sta a:BellCount
    sep #%00110000
    .a8
    lda a:SoundVolume
    sta a:BellVolume
    pha
.if ROM_VERSION = 3
    and #SOUND_VOLUME_BITS
    bne Ring

    ; Without a volume the border flashes white twice, and gets its color back.
    lda ClockControl
    and #BORDER_COLOR_BITS
    pha
    cli
    jsr WaitFrame
    lda #BORDER_COLOR_BITS
    tsb ClockControl
    jsr FlashDelay
    jsr WaitFrame
    lda #BORDER_COLOR_BITS
    trb ClockControl
    jsr FlashDelay
    jsr WaitFrame
    lda #BORDER_COLOR_BITS
    tsb ClockControl
    jsr FlashDelay
    jsr WaitFrame
    lda #BORDER_COLOR_BITS
    trb ClockControl
    jsr FlashDelay
    plx
    sei
    lda #BORDER_COLOR_BITS
    trb ClockControl
    txa
    tsb ClockControl
    bra Done

    ;; Rings it.
    Ring:
.endif
    clc
    rep #%00110000
    .a16
    .i16
    ldy a:BellPitch

    ;; Starts a new volume's count.
    Volume:
    ldx #BELL_FADE

    ;; One time around: Y counts the pitch down, X the volume.
    Around:
    dey
    bne CountVolume
    ldy a:BellPitch
    rol a:BellBits
    bcc CountVolume
    lda Speaker

    ;; Lowers the volume when X runs out, and stops at 0.
    CountVolume:
    dex
    bne Wait
    ldx #BELL_FADE
    sep #%00100000
    .a8
    lda a:BellVolume
    beq Done
    dec a
    sta a:BellVolume
    sta a:SoundVolume
    sta SoundControl
    rep #%00100000
    .a16
    bra Next

    ;; As long as lowering the volume takes.
    Wait:
    lda #BELL_FADE_WAIT

    ;; Counts it down.
    WaitMore:
    dec a
    bne WaitMore

    ;; Counts the times around.
    Next:
    dec a:BellCount
    bne Around

    ;; Puts everything back.
    Done:
    sep #%00110000
    .a8
    .i8
    pla
    sta a:SoundVolume
    sta SoundControl
    plb
    plx
    ldy #0
.if ROM_VERSION = 0
    jmp ReadPaddle::Done
.else
    pla
    sta SpeedRegister
    plp
    rts
.endif
.endproc

.if ROM_VERSION = 3
;; Waits as long as the border has a color, for <BellTone>.
.proc FlashDelay
    lda #$FF
    jmp Delay
.endproc

;; Waits for the start of a vertical blanking, for <BellTone>.
;; Out: X, Y = 8 bits wide, with their low bytes as they were
.proc WaitFrame
    rep #%00010000

    ;; Waits for the end of one.
    InBlanking:
    lda DrawingState
    bmi InBlanking

    ;; Waits for the start.
    Drawing:
    lda DrawingState
    bpl Drawing
    sep #%00010000
    rts
.endproc
.endif

;; Gives the Monitor's saved registers their standard values (function $96), for the Control-R command and
;; <Apple2gsMonitor:CommandLine>.
.proc ResetRegisters
    jsr StandardRegisters
    rts
.endproc

;; Resets the firmware's memory: the firmware's own cursor, its flags, and the heartbeat task that copies text page two;
;; then the Monitor's registers (<StandardRegisters>).
.proc ResetMemory
    lda #$FF
    sta CursorCharacter
    phb
    lda #.bankbyte(CursorCharacter)
    pha
    plb
.if ROM_VERSION = 3
    lda #SCREEN_STATE_TEXT
    sta a:ProgramScreen
    lda #RTL_OPCODE
    sta a:MidiPollVector
.endif
    stz a:OutputState
    stz a:VerticalBlankForUser
    stz a:InterruptDepth
    stz a:SerialForUser
    rep #%00100000
    .a16
    stz a:NetworkInterrupts
    stz a:PrinterPortFlag
    stz a:MegaInterruptsSeen
    stz a:AdbStatusSeen

    ; The task: every heartbeat, with the Toolbox's signature and a jump to its code.
    lda #1
    sta a:TextPage2Task + 4
    lda #HEARTBEAT_SIGNATURE
    sta a:TextPage2Task + 6
    lda #.hiword(FIRMWARE_BANK) << 8 | >CopyTextPage2Task
    sta a:TextPage2Task + 10
    lda #<CopyTextPage2Task << 8 | JML_OPCODE
    sta a:TextPage2Task + 8
.if ROM_VERSION = 3

    ; The two hooks do nothing.
    lda #.hiword(FIRMWARE_BANK) << 8 | >NoHook
    sta a:OtherHook + 2
    lda #<NoHook << 8 | JML_OPCODE
    sta a:OtherHook
    lda #.hiword(FIRMWARE_BANK) << 8 | >NoHook
    sta a:InterruptEndHook + 2
    lda #<NoHook << 8 | JML_OPCODE
    sta a:InterruptEndHook
.endif
    sep #%00110000
    .a8
    stz a:TextPage2TaskFlag
.if ROM_VERSION = 3
    sep #%00110000
.endif
    plb
    ; Falls into StandardRegisters.
.endproc

;; The bytes of the stack from what <StandardRegisters> pushes to what <Apple2gsMonitor:CallFirmware> does: a data bank,
;; the returns to its caller and to <ReturnFromFunction>, the ROM's state, the far return address, the speed and A.
STACK_ABOVE_CALLER = 11

;; Where <StandardRegisters> finds the speed on the stack: under two data banks, the return to its caller, and what a
;; function finds above it (<STACKED_SPEED>).
STACKED_SPEED_REGISTERS = STACKED_SPEED + 4

;; Sets the Monitor's saved registers: S, D and the banks as they are, the memory the machine shows, A, X, Y and P 0,
;; emulation mode with 8-bit registers, the language card's bank 2, and no bits taken from typed text.
.proc StandardRegisters
    phb
    phb
    jsr SetFirmwareDataBank

    ; M: the state register, but for the slots' or built-in ROM.
    lda StateRegister
    and #<~STATE_INTERNAL_ROM
    sta a:SavedMachine

    ; Q: the shadow register, and the speed's fast bit.
    lda STACKED_SPEED_REGISTERS,s
    and #SPEED_FAST
    ora ShadowRegister
    sta a:SavedQuagmire

    ; K, B and the bank for addresses typed without one: the data bank.
    pla
    sta a:SavedDataBank
    sta a:SavedProgramBank
.if ROM_VERSION = 3
    sta a:KeepListWidths
.endif
    sta a:TypedBank
.if ROM_VERSION = 3
    sta a:EndBank
.endif
    rep #%00110000
    .a16
    .i16
    tdc
    sta a:SavedDirect
    tsc
    clc
    adc #STACK_ABOVE_CALLER
    sta a:SavedStack

    ; L and m, x and e: all 1.
    lda #$0101
    sta a:SavedLanguageBank
    sta a:SavedIndexWidth
    sep #%00110000
    .a8
    .i8
    ldy #SavedStack - SavedAccumulator - 1
    lda #0

    ;; A, X and Y.
    ClearRegister:
    sta a:SavedAccumulator,y
    dey
    bpl ClearRegister
    sta a:SavedProcessor

    ; Y is $FF: every bit of a character is kept.
    sty a:TextFilter
    plb
    rts
.endproc

.if ROM_VERSION != 0
;; Runs the Monitor's Control-N command (function $91): the saved m, x and e 0, native mode with 16-bit registers.
.proc SetNativeMode
    lda #0
    ldx #SavedEmulation - SavedAccumulatorWidth

    ;; Clears one.
    Clear:
    sta SavedAccumulatorWidth,x
    dex
    bpl Clear
    rts
.endproc
.endif

;; Reads a paddle's timer (function $95), at the slow speed that its loop counts by.
;; In: X = the paddle, 0-3
;; Out: Y = the position, 0-255
;; Keeps: X
.proc ReadPaddle
    lda SpeedRegister
    pha
    and #<~SPEED_FAST
.if ROM_VERSION != 0
    php
    sei
.endif
    sta SpeedRegister
    lda PaddleTrigger
    ldy #0
    nop
    nop

    ;; Counts until the timer runs out, or to 255.
    Count:
    lda Paddle0,x
    bpl Done
    iny
    bne Count
    dey

    ;; Puts the speed back.
    Done:
.if ROM_VERSION != 0
    plp
.endif
    pla
    sta SpeedRegister
    rts
.endproc

;; Where a routine in bank $00 that <CallBank0> ran comes back to, by <Apple2gsMonitor:NativeReturn>: 8-bit registers,
;; the fast speed and the built-in ROM again.
;; In: A = what the routine returned
;; Keeps: A, X, Y, carry
.proc ReturnFromBank0
    sep #%00110000
    xba
    lda #SPEED_FAST
    tsb SpeedRegister
    xba
    sta InternalCxRomOn
    rts
.endproc

; The firmware's vectors.

;; The bytes of each vector table that <InitVectors> copies.
VECTOR_TABLE_SIZE = $28
.if ROM_VERSION = 3

;; The bytes of <VectorTable3>, which <InitVectors> copies to <MoveInfoVector>.
SYSTEM_TABLE_SIZE = $20
.endif

.if ROM_VERSION = 0

; <InitVectors>'s test for a sound chip.

;; The sound chip's register that the first test byte goes to, the volume of oscillator 0.
SOUND_TEST_ADDRESS = $40

;; The bit of <SoundControl> that makes <SoundAddress> go up by one with each byte.
SOUND_AUTO_INCREMENT = %00100000

;; The first test byte. The second one has the other bits set.
SOUND_TEST_BYTE = $AA
.endif

;; Sets the vectors in bank $E1 and page three of bank $00, then the slots (<SelectSlots>).
;;
;; <VectorTable2> goes to $E10080, and <VectorTable1> to $E10010. The rest of the vectors from $E10020 to $E1007F begin
;; as jumps to <DefaultVector>, but for <MicroVector> and, after ROM 00, <RomToolsVector>. In page three, `&` goes to
;; BASIC's warm start, and $03D0, Control-Y and the interrupt vector to the Monitor.
.proc InitVectors
    phb
    jsr SetFirmwareDataBank
    ldx #VECTOR_TABLE_SIZE - 1

    ;; Copies the tables. What follows the four jumps of <VectorTable1> is written over below.
    CopyTables:
    lda l:FIRMWARE_BANK + VectorTable2,x
    sta a:FirmwareVectors,x
    lda l:FIRMWARE_BANK + VectorTable1,x
    sta a:InterruptVectors,x
.if ROM_VERSION = 3
    cpx #SYSTEM_TABLE_SIZE
    bcs NextByte
    lda l:FIRMWARE_BANK + VectorTable3,x
    sta a:MoveInfoVector,x

    ;; The next byte of the tables.
    NextByte:
.endif
    dex
    bpl CopyTables
    ldx #.loword(MessagePointer) - .loword(FreeVectors) - 1

    ;; Clears the vectors after them.
    ClearVectors:
    stz a:FreeVectors,x
    dex
    bpl ClearVectors
    lda #.bankbyte(FIRMWARE_BANK)
    sta a:MessagePointer + 2

    ; Page three's jumps.
    lda #JMP_OPCODE
    sta l:WarmStartJump
    sta l:AmpersandJump
    sta l:UserJump
    rep #%00110000
    .a16
    .i16
    lda #EnterMonitor
    sta l:UserIrqVector
    sta l:WarmStartJump + 1
    sta l:UserJump + 1
    lda #BasicWarmStart
    sta l:AmpersandJump + 1
    lda #.loword(MessageTable)
    sta a:MessagePointer

    ; The vectors at $E10020 and up.
    ldx #LAST_DEFAULT_VECTOR

    ;; Stores a jump to <DefaultVector>, in two words.
    NextVector:
    ldy #.hiword(FIRMWARE_BANK) << 8 | .loword(DefaultVector) >> 8
    lda #(.loword(DefaultVector) & $FF) << 8 | JML_OPCODE
    sta a:DefaultVectors,x
    tya
    sta a:DefaultVectors + 2,x
    dex
    dex
    dex
    dex
    bpl NextVector
    lda #.loword(MicroInterrupt)
    sta a:MicroVector + 1
.if ROM_VERSION != 0
    lda #<FindRomTools << 8 | JML_OPCODE
    sta a:RomToolsVector
    lda #.hiword(FIRMWARE_BANK) << 8 | >FindRomTools
    sta a:RomToolsVector + 2
.endif
    sep #%00110000
    .a8
    .i8
    lda #.bankbyte(FIRMWARE_BANK)
    sta a:MicroVector + 3
.if ROM_VERSION = 0

    ; Two bytes go to the volumes of oscillators 0 and 1 and come back: without them there is no sound chip.
    lda #SOUND_TEST_ADDRESS
    sta a:SoundAddress
    lda #SOUND_AUTO_INCREMENT
    ora a:SettingVolume
    sta SoundControl
    ldx SpeedRegister
    lda #SOUND_TEST_BYTE
    sta a:SoundData
    ldx SpeedRegister
    lda #SOUND_TEST_BYTE ^ $FF
    sta a:SoundData
    lda #SOUND_TEST_ADDRESS
    sta a:SoundAddress
    lda #SOUND_AUTO_INCREMENT
    ora a:SettingVolume
    sta SoundControl

    ; The first read from the chip gives an old byte.
    lda #SOUND_TEST_BYTE
    cmp a:SoundData
    cmp a:SoundData
    bne SetNoSound
    lda #SOUND_TEST_BYTE ^ $FF
    cmp a:SoundData
    bne SetNoSound
    lda #0

    ;; Stores 0 for a sound chip, or the byte that did not come back.
    SetNoSound:
    sta a:FirmwareFlagD6
.else
    stz a:FirmwareFlagD6
.endif
    plb
    jmp SelectSlots
.endproc

;; Starts the hardware and the Toolbox (function $9D), for <Apple2gsMonitor:Startup::PrepareMachine>.
;;
;; It fills $0800-$0FFF of bank $E0, where text page two is, sets the mode of the mouse in each slot that has one, or in
;; ROM 00 in every slot, to 0, which is off, and starts the Toolbox: when that reports an error, it clears
;; <ToolsLoadedFlag> and starts it again.
.proc PowerUp
.if ROM_VERSION = 0
    jsr InitVectors
.endif
    rep #%00010000
    .i16
    ldx #POWER_UP_FILL_SIZE - 1
    lda #POWER_UP_FILL

    ;; Fills them.
    FillText:
    sta l:TextPage2Slow,x
    dex
    bpl FillText
    sep #%00110000
    .i8
.if ROM_VERSION = 0
    ldx #7

    ;; Clears a slot's mode, the last screen hole of slots 7 to 1.
    ClearMode:
    stz MouseMode,x
    dex
    bne ClearMode
.else

    ; The slots' ROMs, from $C100 up.
    lda StateRegister
    pha
    sta InternalCxRomOff
    lda #$C1
    sta SlotPointer + 1
    stz SlotPointer

    ;; Looks for a mouse card in a slot.
    NextSlot:
    ldx #MOUSE_SIGNATURE_SIZE - 1

    ;; Compares a byte of its signature.
    CompareByte:
    lda l:MouseSignatureOffsets,x
    tay
    lda l:MouseSignature,x
    cmp (SlotPointer),y
    bne Below
    dex
    bpl CompareByte
    lda SlotPointer + 1
    and #%00000111
    tax
    stz MouseMode,x

    ;; Goes to the next slot.
    Below:
    inc SlotPointer + 1
    lda SlotPointer + 1
    cmp #$C8
    bcc NextSlot
    pla
    sta StateRegister
.endif

    ;; Starts the Toolbox.
    StartToolbox:
    jsl StartTools
    bcc Started
    lda #0
    sta ToolsLoadedFlag
    bra StartToolbox

    ;; The Toolbox runs.
    Started:
.if ROM_VERSION = 3

    ; The Toolbox has made the RAM disk again, when the setting asked for it: that is for one reset alone.
    lda SettingResizeRamDisk
    beq HaveRamDisk
    lda #0
    sta SettingResizeRamDisk
    jsl FIRMWARE_BANK + WriteSettings

    ;; Goes on.
    HaveRamDisk:
.endif
    lda #0
    sta PortBuffersMade
    sta PortBuffersMade + 1
    jsl FIRMWARE_BANK + PrepareClock
    jsr StartDiskPort
.if ROM_VERSION = 3
    jsl PrepareNetwork
    rts
.else
    jmp PrepareNetwork
.endif
.endproc
