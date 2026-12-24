; retrocore: style=strict
;; The interrupt handler: it finds what interrupted, and calls that source's vector in bank $E1. A vector's routine
;; returns with the carry clear once it has dealt with its interrupt. For the others, the user's handler runs, through
;; <UserIrqVector>, in emulation mode at the slow speed.
;;
;; COP, ABORT and BRK come here too, and go to the user's BRK handler, through <BreakVector>.

;; Where the hardware's vectors for ABORT, with the carry set, and COP, with it clear, come from bank $00, for the jumps
;; to them in bank $E1.
.proc AbortOrCoprocessor
    bcc Coprocessor
    jml AbortVector

    ;; A COP.
    Coprocessor:
    jml CoprocessorVector
.endproc

;; Handles COP and ABORT as a BRK: what <CoprocessorVector> and <AbortVector> jump to.
.proc BreakLike
    ; The carry gets the mode.
    clc
    xce
    bcs Emulation
    sep #%01000000
    bra HandleInterrupt

    ;; In emulation mode the B flag in the pushed P tells a BRK from an IRQ, so it sets that.
    Emulation:
    xce
    clv
    pla
    ora #PROCESSOR_BREAK
    pha
    ; Falls into HandleInterrupt.
.endproc

;; Handles an IRQ, or a BRK: what <InterruptVectors> jumps to.
;;
;; The serial chip comes first, with as little saved as it can do with. The rest of the machine's state is saved, and
;; main memory's page zero, stack and page one of text put in place, only once it is clear that the serial chip is not
;; what interrupted, or that no one has dealt with it.
;; In: overflow = set for a BRK in native mode, clear for an IRQ in either mode or a BRK in emulation mode
;; See: <RestoreProgram>, <CallUser>
.proc HandleInterrupt
    clc
    xce
    rep #%00110000
    .a16
    .i16

    ; The carry of this P is the mode: set for emulation.
    php
    phb

    ; One of its two bytes stays on the stack for now.
    pea .hiword(BreakAccumulator) << 8 | .hiword(BreakAccumulator)
    plb
    sta a:BreakAccumulator

    ; The shadow and speed registers: fast, with shadowing on for text page one, the I/O space and the language
    ; card's area.
    lda ShadowRegister
    sta a:BreakShadow
    ora #SPEED_FAST << 8
    and #INTERRUPT_SPEED << 8 | INTERRUPT_SHADOW
    sta ShadowRegister
    stx a:BreakX
    sty a:BreakY
    tdc
    sta a:BreakDirect
    lda #0
    tcd
    sep #%00110000
    .a8
    .i8
    bcc HaveKind

    ; In emulation mode: $10 for the B flag gives $81, which sets the overflow, and 0 gives $71, which does not.
    lda 4,s
    and #PROCESSOR_BREAK
    adc #%01110000

    ;; Overflow set is a BRK.
    HaveKind:
    bvs SaveRest

    ; The serial chip's pending interrupts: channel B's in bits 0-2 and channel A's in bits 3-5.
    lda #SCC_INTERRUPT_PENDING
    sta SccCommandA
    lda SccCommandA
    bit a:NetworkInterrupts
    beq NotNetwork

    ; The network's port: two bytes of data, then the handler for the rest.
    pha
    and #SCC_CHANNEL_B_PENDING
    bne ChannelB
    lda SccDataA
    sta a:NetworkData
    lda SccDataA
    sta a:NetworkData + 1
    jsl NetworkVector
    bra NetworkDone

    ;; The network is on channel B.
    ChannelB:
    lda SccDataB
    sta a:NetworkData
    lda SccDataB
    sta a:NetworkData + 1
    jsl NetworkVector

    ;; Notes in bit 7 when the handler did not deal with it.
    NetworkDone:
.if ROM_VERSION = 3
    lda EmulationStack + 1
    sta a:KeptSecondStack
.endif
    lda #0
    ror a
    sta a:SerialForUser
    pla
    bra CheckSerial

    ;; Not the network.
    NotNetwork:
.if ROM_VERSION = 3
    pha
    lda EmulationStack + 1
    sta a:KeptSecondStack
    stz a:SerialForUser
    jsl EarlyInterruptVector
    pla
    bcc Return
    clc
.else
    stz a:SerialForUser
.endif

    ;; Looks at the serial ports that the firmware serves.
    CheckSerial:
    pha
    and a:SerialInterrupts
    beq NotSerial
    jsl SerialVector
    ror a:SerialForUser
    pla

    ;; The serial chip has interrupted: goes straight back to the program, unless a vector left it for the user's
    ;; handler.
    CheckHandled:
    lda a:SerialForUser
    bne SaveRestOfInterrupt
.if ROM_VERSION = 3

    ;; Goes back to the program: also for an interrupt that <EarlyInterruptVector> took.
    Return:
.endif
    rep #%00110000
    .a16
    .i16
    plb
    jmp RestoreProgram::Registers
    .a8
    .i8

    ;; Not a port that the firmware serves: looks for another source only when the serial chip has no interrupt at all.
    NotSerial:
    pla
    bne CheckHandled

    ;; An IRQ, for the code below.
    SaveRestOfInterrupt:
    clv

    ;; Saves the rest of the machine's state.
    SaveRest:
.if ROM_VERSION = 3
    lda EmulationStack + 1
    sta a:KeptSecondStack
.endif
    rep #%00110000
    .a16
    .i16
    plb

    ; The data bank, and the P with the mode.
    pla
    sta a:BreakDataBank
    stz a:MegaInterruptsSeen
    stz a:AdbStatusSeen
    bvc SaveStack

    ; A BRK: P, the address and the program bank, which only native mode pushes.
    sep #%00010000
    .i8
    ply
    phy
    sty a:BreakProcessor
    sty SavedStatus
    lda 2,s
    sta a:BreakProgramCounter
    sta ProgramCounter
    ldy #0
    lda a:BreakEmulation
    lsr a
    bcs HaveBank
    lda 4,s
    tay

    ;; Y is the bank.
    HaveBank:
    sty a:BreakProgramBank

    ;; Saves the stack pointer, and takes main memory's stack: S stays when it is in page one of main memory. Otherwise
    ;; S becomes the one kept at <EmulationStack>, and page one of auxiliary memory keeps its own right after that.
    SaveStack:
    tsc
    sta a:BreakStack
    sep #%00110000
    .a8
    .i8
    xba
    eor #1
    bne TakeMainStack
    ldx AuxZeroPageState
    bpl HaveStack
    xba
    sta EmulationStack + 1

    ;; Takes the stack pointer kept for main memory.
    TakeMainStack:
    lda #1
    xba
    lda EmulationStack
    tcs

    ;; Shows main memory and ROM. PAGE2 stays as it is, unless 80STORE makes it the switch between main and auxiliary
    ;; memory.
    HaveStack:
    lda StateRegister
    sta a:BreakState
    ldx Store80State
    bpl KeepPage2
    and #<~STATE_PAGE_2

    ;; Clears the rest.
    KeepPage2:
    and #STATE_PAGE_2
    ora #STATE_LANGUAGE_CARD_ROM
    sta StateRegister
    lda l:ExpansionRomSlot
    sta a:BreakSlot
    bvc Interrupt
    stz a:UserInterrupts
    jmp CallUser::KeepKind

    ;; An IRQ.
    Interrupt:
    inc a:InterruptDepth
    lda a:SerialForUser
    beq FindSource

    ; The serial chip's, for the user.
    sta a:UserInterrupts
    lda #0
    pha
    plb
    jmp CallUserIfAny

    ;; Looks for the source: the scan line first, whose interrupt must be on and have come.
    FindSource:
    lda #0
    pha
    plb
    lda VgcInterrupts
    bpl NotScanLine
    and #VGC_SCAN_LINE_ENABLE | VGC_SCAN_LINE
    lsr a
    lsr a
    bcc NotScanLine
    beq NotScanLine
    jsl ScanLineVector
    jmp ReturnOrCallUser

    ;; Looks at the sound chip, whose registers are read through the sound registers, so those are kept, but not in ROM
    ;; 00.
    NotScanLine:
.if ROM_VERSION = 0
    lda FirmwareFlagD6
    bne NotSound
.else
    lda SoundControl
    and #%11110000
    pha
    rep #%00110000
    .a16
    .i16
    lda SoundAddress
    pha
    sep #%00110000
.endif
    .a8
    .i8
    lda #SOUND_CHIP_INTERRUPT
    sta SoundAddress
    lda SoundControl
.if ROM_VERSION = 0
    and #%11010000
.else
    and #%10010000
.endif
    ora SoundVolume
    sta SoundControl

    ; The first read gives what the one before it asked for.
    lda SoundData
    lda SoundData
    sta SoundInterruptSeen
    bmi NotSound
    jsl SoundVector
.if ROM_VERSION != 0
    rep #%00110000
    .a16
    .i16
    pla
    sta SoundAddress
    sep #%00110000
    .a8
    .i8
    pla
    ora SoundVolume
    sta SoundControl
.endif
    jmp ReturnOrCallUser

    ;; Puts the sound registers back after ROM 00, then looks at vertical blanking and the quarter-second timer.
    NotSound:
.if ROM_VERSION != 0
    rep #%00110000
    .a16
    .i16
    pla
    sta SoundAddress
    sep #%00110000
    .a8
    .i8
    pla
    ora SoundVolume
    sta SoundControl
.endif
    lda MegaInterruptFlags
    and MegaInterruptEnable
    sta MegaInterruptsSeen
    and #VERTICAL_BLANK_INTERRUPT | QUARTER_SECOND_INTERRUPT
    pha
    and #VERTICAL_BLANK_INTERRUPT
    beq NotVerticalBlank
    jsl VerticalBlankVector
    lda VerticalBlankForUser
    bne CallForBlank
    bcc NotVerticalBlank

    ; No one wants it, so it goes off.
    lda #VERTICAL_BLANK_INTERRUPT
    trb MegaInterruptEnable
    sta MegaInterruptsOff
    bra NotVerticalBlank

    ;; The user's handler gets it in any case, for the mouse.
    CallForBlank:
    sec
    jsr NoteForUser

    ;; Looks at the mouse, whose interrupt must be on and have come.
    NotVerticalBlank:
    lda KeyboardMouseStatus
    sta AdbStatusSeen
    asl a
    bpl NotMouse
    bcc NotMouse
    jsl MouseVector

    ; Overflow clear says that the mouse had one.
    clv
    jsr NoteForUser
    bra CheckTimer

    ;; Not the mouse.
    NotMouse:
    sep #%01000000

    ;; Looks at the bits pushed for vertical blanking and the quarter-second timer. With neither of them and no mouse,
    ;; goes on with the ADB microcontroller.
    CheckTimer:
    pla
    bne CheckQuarterSecond
    bvc Finish
    bvs CheckAdbData

    ;; Vertical blanking or the timer had interrupted.
    CheckQuarterSecond:
    and #QUARTER_SECOND_INTERRUPT
    beq Finish
    jsl QuarterSecondVector
    bra NoteAndFinish

    ;; Looks at the ADB microcontroller's data, whose interrupt must be on and have come.
    CheckAdbData:
    lda AdbStatusSeen
    and #ADB_DATA_FULL | ADB_DATA_INTERRUPT
    asl a
    asl a
    asl a
    bpl CheckKeyboard
    bcc CheckKeyboard
    lda AdbData
    sta AdbDataSeen
    bpl NotResponse
    jsl ResponseVector
    jsr NoteForUser

    ;; Looks for a device that asks for service.
    NotResponse:
    lda AdbDataSeen
    and #ADB_SERVICE_REQUEST
    beq NotServiceRequest
    jsl ServiceRequestVector
    jsr NoteForUser

    ;; Looks for Control-Apple-Escape.
    NotServiceRequest:
    lda AdbDataSeen
    and #ADB_DESK_MANAGER
    beq NotDeskManager
.if ROM_VERSION = 3
    .assert KEY_MODIFIER_SHIFT = %00000001, "The carry is the bit for Shift."
    lda KeyModifiers
    ror a
    bcc CallDeskManager
    jsl ShiftedDeskManager
    bra NoteDeskManager

    ;; Without Shift.
    CallDeskManager:
.endif
    jsl DeskManagerVector
.if ROM_VERSION = 3

    ;; Notes it.
    NoteDeskManager:
.endif
    jsr NoteForUser

    ;; Looks for the flush of the keyboard's buffer.
    NotDeskManager:
    lda AdbDataSeen
    and #ADB_ABORT | ADB_FLUSH

    ; The carry gets the abort's bit, and the flush's is left. With both, the last key is forgotten too.
    asl a
    asl a
    beq NotFlush
    bcc Flush
    sta KeyboardStrobe

    ;; Flushes it.
    Flush:
    jsl FlushVector

    ;; Looks for the microcontroller's abort, which comes alone.
    NotFlush:
    lda AdbDataSeen
    cmp #ADB_ABORT
    bne Finish
    jsl MicroVector

    ;; Notes for the user's handler what no one dealt with.
    NoteAndFinish:
    jsr NoteForUser

    ;; Calls the user's handler when something was noted.
    Finish:
    jmp CallUserIfAny

    ;; Looks at the keyboard, whose interrupt must be on and have come.
    CheckKeyboard:
    lda AdbStatusSeen
    tay
    and #KEYBOARD_INTERRUPT | KEYBOARD_FULL
    lsr a
    lsr a
    lsr a
    bcc NotKeyboard
    beq NotKeyboard
    jsl KeyboardVector
    bra ReturnOrCallUser

    ;; Looks at the clock's second.
    NotKeyboard:
    lda VgcInterrupts
    bpl NotSecond
    and #VGC_SECOND_ENABLE | VGC_SECOND
    asl a
    asl a
    beq NotSecond
    bcc NotSecond
    jsl SecondVector
    bra ReturnOrCallUser

    ;; Looks at the video chip's external interrupt.
    NotSecond:
    lda VgcInterrupts
    bpl Other
    and #VGC_EXTERNAL_ENABLE | VGC_EXTERNAL
    lsr a
    bcc Other
    beq Other
    jsl ExternalVector

    ;; Goes back to the program when the vector's routine left the carry clear, and calls the user's handler otherwise.
    ReturnOrCallUser:
    bcc RestoreProgram::State
    jmp CallUser

    ;; Something else, a card in a slot.
    Other:
.if ROM_VERSION = 3
    jsl OtherHook
.endif
    jsl OtherVector
    bra ReturnOrCallUser
.endproc

;; Goes back to an interrupted program, with the registers from <BreakAccumulator> up.
;;
;; The user's handler comes back here too, through an rtl that <CallUser> put on the stack, and is called again while
;; <UserInterrupts> has more bits.
;; Entry:
;;   State = restores all but the slot's ROM
;;   Registers = restores the registers, the shadow register and the speed register
.proc RestoreProgram
    ; The rtl's byte.
    pla

    ;; Goes on when there is nothing left for the user's handler.
    NextInterrupt:
    clc
    xce
.if ROM_VERSION = 3
    jsl InterruptEndHook
.endif
    lda UserInterrupts
    asl a
    sta UserInterrupts
    bne CallUser
    lda #SPEED_FAST
    tsb SpeedRegister

    ; The slot whose $C800 ROM the program had: reading its ROM at $Cn00 selects it again.
    lda BreakSlot
    sta ExpansionRomSlot
    rep #%00010000
    .i16
    xba
    lda #0
    tax
    bit ExpansionRomOff
    lda a:0,x
    sep #%00010000
    .i8

    ;; Restores the memory switches and the stack.
    State:
    lda #.hiword(BreakAccumulator)
    pha
    plb

    ; Two reads let the language card's RAM be written. The state register then picks its bank, and ROM or RAM.
    lda LanguageCardBank1ReadWrite
    lda LanguageCardBank1ReadWrite
    lda a:BreakState
    sta StateRegister
    dec a:InterruptDepth
    rep #%00110000
    .a16
    .i16
    stz a:MegaInterruptsSeen
    lda a:BreakStack
    tcs
    lda a:BreakDataBank
    pha

    ;; Restores the registers.
    Registers:
    lda a:BreakDirect
    tcd
    ldy a:BreakY
    ldx a:BreakX
    lda a:BreakShadow
    sta ShadowRegister
.if ROM_VERSION = 3
    sep #%00100000
    .a8
    lda a:KeptSecondStack
    sta EmulationStack + 1
    jsr ShadowTextPage2
    rep #%00100000
    .a16
.endif
    lda a:BreakAccumulator
    plb

    ; The mode, from the carry.
    plp
    bcs Emulation
    rti

    ;; Goes back in emulation mode, by an rti in bank $00.
    Emulation:
    xce
    jml InterruptReturn
    .a8
    .i8
.endproc

;; Notes in <UserInterrupts> that a vector's routine left its interrupt.
;; In: carry = set when it did
;; Keeps: X, Y
.proc NoteForUser
    bcc Done
    lda UserInterrupts
    ror a
    sta UserInterrupts

    ;; Returns.
    Done:
    rts
.endproc

;; Calls the user's handler when <UserInterrupts> has something, and goes back to the program otherwise.
.proc CallUserIfAny
    lda UserInterrupts
.if ROM_VERSION = 3
    bne CallUser
    jmp RestoreProgram::NextInterrupt
.else
    beq RestoreProgram::NextInterrupt
    ; Falls into CallUser.
.endif
.endproc

;; Calls the user's handler for an IRQ, through <Apple2gsMonitor:CallUserIrq>, or for a BRK, through
;; <Apple2gsMonitor:Break>'s jump, in emulation mode at the slow speed. An IRQ's returns with an rti.
;; Entry:
;;   KeepKind = calls it for a BRK, when the overflow is set
.proc CallUser
    clv

    ;; Calls it for a BRK, when the overflow is set.
    KeepKind:
    lda #0
    pha
    plb

    ; As the handler left it, main memory's page zero, stack and text.
    lda StateRegister
    ldx Store80State
    bpl KeepPage2
    and #<~STATE_PAGE_2

    ;; Clears the rest.
    KeepPage2:
    and #STATE_PAGE_2
    ora #STATE_LANGUAGE_CARD_ROM
    sta StateRegister
    lda #SPEED_FAST
    trb SpeedRegister
    bvc Call

    ; A BRK: a debugger may take it, and the overflow is set again for one that does not.
    jsl DebuggerVector
.if ROM_VERSION = 3
    bcc CallUserIfAny
.else
    bcs NotTaken
    jmp CallUserIfAny
.endif

    ;; No debugger took it.
    NotTaken:
    sep #%01000000

    ;; Puts an rtl on the stack with the far address of <RestoreProgram> for it, and the address of the rtl and a P for
    ;; the handler's rti.
    Call:
    rep #%00100000
    .a16
    tsc
    ldx #RTL_OPCODE
    phx
    phk
    pea RestoreProgram - 1
    pha
    sec
    xce
    .a8
.if ROM_VERSION = 3
    sep #%00100000
.endif
    lda #PROCESSOR_NO_INTERRUPTS
    pha
    bvs Break
    jml CallUserIrq

    ;; A BRK: page zero gets the registers as the earlier Apple IIs' firmware leaves them.
    Break:
    lda BreakAccumulator
    sta Address5High
    lda BreakX
    sta SavedX
    lda BreakY
    sta SavedY
    lda BreakStack
    sta SavedStackPointer
    sec
    xce
    jml JumpThroughBreakVector
.endproc
