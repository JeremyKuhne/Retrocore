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
    jsr CallToggleTextPage2Copy
    lda TextPage2TaskFlag
    eor #$FF
    sta TextPage2TaskFlag

    ;; Goes back to the Desk Manager.
    Leave:
    jmp RestoreSlotRomsAndReturn
.endproc

;; The line that the startup menu starts on.
STARTUP_MENU_LINE = 8

;; Asks how to go on when the machine starts with the Option key down: with the Control Panel, with every setting's
;; standard value at 60 or 50 Hz, or as it is. <Apple2gsMonitor:Startup::PowerUp> calls it.
;; Entry:
;;   EnterPanel = shows the Control Panel, in the columns that the settings have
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
