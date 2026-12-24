; retrocore: style=strict
;; The Alternate Display Mode desk accessory, and the menu that the machine shows when it starts with the Option key
;; down.

;; The line of the accessory's question.
ALTERNATE_LINE = 11

;; The Alternate Display Mode desk accessory: Return turns the copying of text page two to the slow memory on or
;; off and leaves, and Escape leaves.
.proc AlternateDisplayMode
    lda InternalCxRomState
    pha
.if ROM_VERSION = 3
    lda SpeedRegister
    pha
.endif
    jsr CallHome
    jsr SetNormalText
    ldx #1
    ldy #1
    lda #MESSAGE_ALTERNATE_MODE
    jsr PrintMessageAt
    jsr PrintTitleLine

    ; What Return does: turns it on when it is off, and off when it is on.
    ldx #1
    ldy #ALTERNATE_LINE
    lda #MESSAGE_TURN
    jsr PrintMessageAt
    lda #MESSAGE_ALTERNATE_MODE
    jsr PrintMessage
    lda TextPage2TaskFlag
    bne IsOn
    lda #MESSAGE_ON
    bra PrintState

    ;; The mode is on.
    IsOn:
    lda #MESSAGE_OFF

    ;; Prints "On" or "Off", then the keys.
    PrintState:
    jsr PrintMessage
    ldx #1
    ldy #LAST_FRAME_LINE + 1
    lda #MESSAGE_CANCEL
    jsr PrintMessageAt
    lda #MESSAGE_ACCEPT
    jsr PrintMessage
    jsr PrintFrame

    ;; Waits for Return or Escape.
    NextKey:
    jsr TakeKey
    bpl NextKey
    cmp #KEY_RETURN
    beq Toggle
    cmp #KEY_ESCAPE
    beq Leave
    jsr RingBell
    bra NextKey

    ;; Turns the mode on or off.
    Toggle:
.if ROM_VERSION = 3
    jsr ToggleAlternateMode

    ;; Goes back to the Desk Manager, at the speed of before.
    Leave:
    pla
    sta SpeedRegister
.else
    jsr CallToggleTextPage2Copy
    lda TextPage2TaskFlag
    eor #$FF
    sta TextPage2TaskFlag

    ;; Goes back to the Desk Manager.
    Leave:
.endif
    jmp RestoreSlotRomsAndReturn
.endproc
.if ROM_VERSION = 3

;; Turns the copying of text page two on or off: the shadow register's bit for it, on a machine with 1 MB, or else the
;; heartbeat task.
.proc ToggleAlternateMode
    phb
    jsr SetFirmwareDataBank
    lda a:TextPage2TaskFlag
    eor #$FF
    sta a:TextPage2TaskFlag
    jsr ShadowTextPage2
    bcc UseTask
    plb
    rts

    ;; Has the task do it.
    UseTask:
    plb
    ; Falls into ToggleTextPage2Task.
.endproc

;; Adds the heartbeat task that copies text page two, or removes it when it is there, as ROM 00's and ROM 01's
;; <Apple2gsMonitor:ToggleTextPage2Copy> does. The interrupts stay on when it is removed.
;;
;; It runs in emulation mode or native mode, and leaves 8-bit registers.
.proc ToggleTextPage2Task
    ; Overflow set asks to add the task; when that fails, the task is there already, and the second time round
    ; removes it.
    sep #%01000000
    clc
    xce
    php
    rep #%00110000
    .a16
    .i16
    ; The opcode of BVC, which is not taken: its displacement is the clv.
    .byte BVC_OPCODE

    ;; Removes the task instead.
    Remove:
    clv

    ; The address of the task, for either tool.
    pea TEXT_PAGE_2_TASK_BANK
    pea TEXT_PAGE_2_TASK_OFFSET
    ldx #TOOL_SET_HEARTBEAT
    bvs Call
    ldx #TOOL_DELETE_HEARTBEAT

    ;; Calls the Toolbox.
    Call:
    jsl ToolDispatcher
    bcs Remove
    plp
    .a8
    .i8

    ; The interrupts, for the heartbeat.
    lda #VERTICAL_BLANK_INTERRUPT
    tsb MegaInterruptEnable
    xce
    rts
.endproc
.endif

;; The line that the startup menu starts on.
STARTUP_MENU_LINE = 8

;; Asks how to go on when the machine starts with the Option key down: with the Control Panel, with every setting's
;; standard value at 60 or 50 Hz, or as it is. <Apple2gsMonitor:Startup::PrepareMachine>
;; calls it.
.proc OpenStartupMenu
    sei
    lda #ADB_DATA_INTERRUPT
    trb KeyboardMouseStatus
    cli
    jsr CheckSlot3Rom
    beq SetScreen
    sta SlotC3RomOff

    ;; Shows 40 columns, runs fast, and makes the next reset a cold start.
    SetScreen:
    lda #COLUMNS_40
    jsr CallSlot3
    jsr SetNormalText
    lda #SPEED_FAST
    sta SpeedRegister
    sta ProgramSpeed
    ; A isn't used after this.
    asl a
    stz SoftEntryVector + 1
    stz SoftEntryCheck
    ldy #STARTUP_MENU_LINE
    ldx #0
    lda #MESSAGE_STARTUP_MENU
    jsr PrintMessageAt
    jsr PrintFrame
    sta InternalCxRomOff

    ;; Waits for one of the digits.
    NextKey:
    lda Keyboard
    bpl NextKey
    sta KeyboardStrobe
    cmp #'1'
    beq EnterPanel
    cmp #'2'
    beq Set60Hz
    cmp #'3'
    beq Set50Hz
    cmp #'4'
    beq Done
    jsr RingBell
    bra NextKey

    ;; Gives every setting its standard value, of which 60 Hz is one.
    Set60Hz:
    jml FIRMWARE_BANK + ResetSettings

    ;; Gives every setting but the frequency its standard value.
    Set50Hz:
    jsl FIRMWARE_BANK + ResetSettings
    lda #1
    sta SettingFrequency
    jml FIRMWARE_BANK + WriteSettings

    ;; Goes on as it is.
    Done:
    rtl

    ;; Shows the Control Panel, in the columns that the settings have.
    EnterPanel:
    lda SettingColumns
    beq ControlPanel
    lda #MOUSETEXT_ON
    jsr CallSlot3
    ; Falls into ControlPanel.
.endproc
