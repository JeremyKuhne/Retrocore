; retrocore: style=strict
;; ROM 03's reset of the ADB microcontroller, $7F62-$81C1. ROM 01 has its own in its ADB firmware, before the functions.

;; How many times <ResetAdb> looks for the microcontroller to take the last byte.
RESET_LOOKS = 6000

;; How many times <SendByte> looks for the last byte to be taken.
ADB_LOOKS = 7500

;; How many times <ReadByte> looks for a byte.
ADB_READ_LOOKS = 11500

;; How many times <SendByte> starts again while the microcontroller has not taken the byte before.
SEND_TRIES = 10

;; How many times <ResetAdb> tries <ADB_COMMAND_ABORT>.
ABORT_TRIES = 16

; The microcontroller's commands.

;; Stops what it does and clears its buffers.
ADB_COMMAND_ABORT = $01

;; Sets the modes whose bits are set in the byte that follows.
ADB_COMMAND_SET_MODES = $04

;; Clears the modes whose bits are set in the byte that follows.
ADB_COMMAND_CLEAR_MODES = $05

;; Sets the configuration, from three bytes.
ADB_COMMAND_CONFIGURE = $06

;; Starts it again, with the modes and the configuration. The one of a machine with 1 MB takes four bytes more, the ones
;; of <ADB_COMMAND_MOUSE> and <ADB_COMMAND_LAST_SETTINGS>.
ADB_COMMAND_SYNC = $07

;; Writes a byte to its memory: the address and the byte follow.
ADB_COMMAND_WRITE_MEMORY = $08

;; Reads a byte of its memory, whose address follows, low byte first.
ADB_COMMAND_READ_MEMORY = $09

;; Gives the version of its ROM.
ADB_COMMAND_READ_VERSION = $0D

;; Sets the keypad's mouse from two bytes, with the microcontroller of a machine with 1 MB alone.
ADB_COMMAND_MOUSE = $12

;; Sends the two bytes at <SettingMicroByte1>, with the microcontroller of a machine with 1 MB alone. Apple's documents
;; don't have it, nor what the bytes do.
ADB_COMMAND_LAST_SETTINGS = $13

;; Stops a device's requests for service: its address goes in the low bits.
ADB_COMMAND_STOP_REQUESTS = $70

;; Writes two bytes to a device's register: the register goes in bits 5 and 4, and the address in the low ones.
ADB_COMMAND_LISTEN = $80

;; Register 3 of a device, with its address and handler, for <ADB_COMMAND_LISTEN>.
ADB_REGISTER_3 = $30

;; The mouse's address on the bus.
MOUSE_ADDRESS = 3

;; The keyboard's address on the bus.
KEYBOARD_ADDRESS = 2

;; The byte of the microcontroller's memory that says that the machine was on before.
MICRO_MARK = $A5

;; The address of <MICRO_MARK> there.
MICRO_MARK_ADDRESS = $51

;; The address of the microcontroller's port 3, whose bits 7 and 6 go to <MicrocontrollerFlags>.
MICRO_PORT_3 = $E8

;; The error for a microcontroller that does not answer.
ADB_ERROR_NO_SYNC = $0911

;; The display languages that the settings have.
LANGUAGE_COUNT = 8

;; The keyboard layouts that the settings have.
LAYOUT_COUNT = 10

;; Synchronizes with the microcontroller and gives it the settings, or shows a fatal error. Then it looks at Open Apple
;; and Option: both start the self-test, and one makes the start a cold one. With Shift too, the RAM disk is made
;; again.
;;
;; The power that just came on makes the start a cold one too. The speed register has a bit for that on a machine with
;; 1 MB. On another it is a mark in the microcontroller's memory, which is not there then.
;;
;; Unlike ROM 01's, it does not ask for the languages and the layouts: the lists have all that there are.
;; In: DBR = $E1
;; Out: A, X, Y = 8 bits wide
;; Entry:
;;   SendAll = aborts the bus's work, then sends the settings
.proc ResetAdb
    rep #%00010000
    .i16
    ldx #RESET_LOOKS

    ;; Takes what the microcontroller sends, until it can get a command.
    Empty:
    dex
    beq Synchronize
    lda AdbData
    lda KeyboardMouseStatus
    ror a
    bcs Empty

    ;; The microcontroller starts again, and gets the modes, the configuration and the rest.
    Synchronize:
    lda #ADB_COMMAND_SYNC
    jsr SendByte
    lda AdbData
    jsr SendModes
    jsr SendConfiguration
    jsr SendMouseSettings
    jsr SendLastSettings

    ; No event and no absolute device.
    stz a:AdbEvents
    stz a:AdbState

    ; Time for the keyboard's keys to come.
    lda #$FF
    jsr Delay
    lda Button0
    sta a:OpenAppleAtReset
    rol a
    lda Button1
    sta a:OptionKeyAtPowerUp
    bpl CheckBurnIn
    bcc CheckBurnIn

    ;; Open Apple and Option, or the burn-in's bit, start the self-test.
    StartSelfTest:
    sep #%00110000
    .i8
    jsr InitVectors
    jml FIRMWARE_BANK + SelfTest

    ;; Looks at the burn-in's bit.
    CheckBurnIn:
    .i16
    lda MegaInterruptFlags
    bmi StartSelfTest

    ; One of the two keys makes the start a cold one.
    lda a:OpenAppleAtReset
    ora a:OptionKeyAtPowerUp
    bpl StopMouseRequests
    lda #0
    sta l:SoftEntryCheck
    sta l:SoftEntryVector + 1

    ; With Shift, the tools start again as at power-up, so the RAM disk is made again.
    lda KeyModifiers
    ror a
    bcc StopMouseRequests
    stz a:ToolsLoadedFlag

    ;; Stops the mouse's requests for service.
    StopMouseRequests:
    lda #ADB_COMMAND_STOP_REQUESTS | MOUSE_ADDRESS
    jsr SendByte

    ; The flush and the abort do nothing yet.
    rep #%00110000
    .a16
    lda #(FIRMWARE_BANK >> 8) | >DefaultVector
    sta a:FlushVector + 2
    sta a:MicroVector + 2
    lda #JML_OPCODE | (<DefaultVector << 8)
    sta a:FlushVector
    sta a:MicroVector
    sep #%00100000
    .a8

    ; The version says which machine it is.
    lda #ADB_COMMAND_READ_VERSION
    jsr SendByte
    jsr ReadByte
    sta a:MicroVersion
    cmp #MICRO_VERSION_1_MB
    bcc CheckMark

    ; With 1 MB, the speed register's bit says that the power just came on.
    .assert SPEED_POWER_ON = %01000000, "The overflow is the bit for the power."
    bit SpeedRegister
    bvc SendSettings
    stz a:MicrocontrollerFlags
    lda #ADB_COMMAND_READ_MEMORY
    jsr SendByte
    lda #MICRO_PORT_3
    jsr SendByte
    lda #0
    jsr SendByte
    jsr ReadByte
    and #%11000000
    sta a:MicrocontrollerFlags
    lda #SPEED_POWER_ON
    sta a:PowerOnFlag
    trb SpeedRegister
    bra ColdStart

    ;; With another, the mark in the microcontroller's memory does.
    CheckMark:
    stz a:PowerOnFlag
    stz a:MicrocontrollerFlags
    lda #ADB_COMMAND_READ_MEMORY
    jsr SendByte
    lda #MICRO_MARK_ADDRESS
    jsr SendByte
    lda #0
    jsr SendByte
    jsr ReadByte
    sta a:MicroMarkRead
    cmp #MICRO_MARK
    beq SendSettings
    lda #ADB_COMMAND_WRITE_MEMORY
    jsr SendByte
    lda #MICRO_MARK_ADDRESS
    jsr SendByte
    lda #MICRO_MARK
    jsr SendByte

    ;; The machine just came on: no tools are loaded, and the start is a cold one.
    ColdStart:
    stz a:ToolsLoadedFlag
    stz a:SlotHolesCleared
    lda #0
    sta l:SoftEntryVector + 1
    sta l:SoftEntryCheck

    ;; The configuration.
    SendSettings:
    lda #ADB_COMMAND_CONFIGURE
    jsr SendByte
    jsr SendConfiguration

    ; The keyboard layouts: all of them, by number.
    ldy #0
    lda #LAYOUT_COUNT

    ;; Stores the count, then the next number.
    NextLayout:
    sta a:SettingLayoutCount,y
    tya
    cmp a:SettingLayoutCount
    iny
    bcc NextLayout

    ; The display languages, in the same way.
    ldy #0
    lda #LANGUAGE_COUNT

    ;; Stores the count, then the next number.
    NextLanguage:
    sta a:SettingLanguageCount,y
    tya
    cmp a:SettingLanguageCount
    iny
    bcc NextLanguage

    ;; Aborts the bus's work, then sends the settings.
    ;; Out: A, X, Y = 8 bits wide
    SendAll:
    ; The abort has no bytes: the count and the address are 0.
    sep #%00110000
    .i8
    lda #ABORT_TRIES - 1

    ;; Tries it.
    Abort:
    pha
    jsr PushZeros
    .a16
    .i16
    pea ADB_COMMAND_ABORT
    phk
    per AbortReturn
    jsl SendMicroCommand

    ;; The function returns here, and this to the next instruction.
    AbortReturn:
    rtl
    sep #%00110000
    .a8
    .i8
    bcc Aborted
    pla
    dec a
    bpl Abort
    jmp AdbFailed::Show

    ;; The mouse's register 3 gets its address and its handler: 1 is the normal speed, and 2 the high one, for
    ;; <SettingMouseTracking> from 2 up.
    Aborted:
    rep #%00010000
    .i16
    pla
    lda #ADB_COMMAND_LISTEN | ADB_REGISTER_3 | MOUSE_ADDRESS
    jsr SendByte
    lda #MOUSE_ADDRESS
    jsr SendByte
    lda a:SettingMouseTracking
    cmp #2
    bcs FastMouse
    lda #1
    bra SendHandler

    ;; The high speed.
    FastMouse:
    lda #2

    ;; Sends the handler.
    SendHandler:
    jsr SendByte

    ; Clears all the modes, and sets those of the settings.
    lda #ADB_COMMAND_CLEAR_MODES
    jsr SendByte
    lda #$FF
    jsr SendByte
    lda #ADB_COMMAND_SET_MODES
    jsr SendByte
    jsr SendModes

    ; The configuration again.
    lda #ADB_COMMAND_CONFIGURE
    jsr SendByte
    jsr SendConfiguration

    ; What only the microcontroller of a machine with 1 MB has.
    lda a:MicroVersion
    cmp #MICRO_VERSION_1_MB
    bcc Done
    lda #ADB_COMMAND_MOUSE
    jsr SendByte
    jsr SendMouseSettings
    lda #ADB_COMMAND_LAST_SETTINGS
    jsr SendByte
    jsr SendLastSettings

    ;; No event and no absolute device.
    Done:
    stz a:AdbEvents
    stz a:AdbState
    sep #%00110000
    .i8
    rts
.endproc

;; Sends the byte of the keyboard's modes, from the settings.
;; In: A = 8 bits, X, Y = 16 bits wide, DBR = $E1
.proc SendModes
    .i16
    ; Bits 6, 4, 3 and 2 are the settings, and the others 0.
    lda #0
    ora a:SettingShiftLowercase
    asl a
    asl a
    ora a:SettingKeyboardBuffer
    asl a
    ora a:SettingDualSpeedKeys
    asl a
    ora a:SettingFastSpace
    asl a
    asl a
    jmp SendByte
.endproc

;; Sends the three bytes of the configuration: the addresses of the mouse and the keyboard, the language and the layout,
;; and the repeat's delay and speed.
;; In: A = 8 bits, X, Y = 16 bits wide, DBR = $E1
.proc SendConfiguration
    lda #(MOUSE_ADDRESS << 4) | KEYBOARD_ADDRESS
    jsr SendMoreByte

    ; The language and the layout.
    lda a:SettingLanguage
    asl a
    asl a
    asl a
    asl a
    ora a:SettingLayout
    jsr SendMoreByte

    ; The delay and the speed. The settings have the speeds in the other order, and two more, 8 and 9, which
    ; only the microcontroller of a machine with 1 MB takes.
    lda a:SettingRepeatDelay
    asl a
    asl a
    asl a
    asl a
    pha
    lda a:MicroVersion
    cmp #MICRO_VERSION_1_MB
    lda a:SettingRepeatSpeed
    bcs AddSpeed
    cmp #8
    bcc TurnOver
    lda #7

    ;; Turns the order over.
    TurnOver:
    eor #%00000111

    ;; Adds the delay.
    AddSpeed:
    ora 1,s
    sta 1,s
    pla
    jmp SendByte
.endproc

;; Sends the two bytes for the keypad's mouse: the delay before it starts and the tracking, and the acceleration and the
;; highest speed. The acceleration's settings are in the other order than the microcontroller's.
;; In: A = 8 bits, X, Y = 16 bits wide, DBR = $E1
.proc SendMouseSettings
    lda a:SettingMouseDelay
    asl a
    asl a
    asl a
    asl a
    ora a:SettingMouseTracking
    jsr SendMoreByte
    lda a:SettingMouseAcceleration
    asl a
    asl a
    asl a
    asl a
    ora a:SettingMouseSpeed
    eor #%01110000
    sec
    sbc #%00110000
    jmp SendByte
.endproc

;; Sends the two bytes of <ADB_COMMAND_LAST_SETTINGS>.
;; In: A = 8 bits, X, Y = 16 bits wide, DBR = $E1
.proc SendLastSettings
    lda a:SettingMicroByte1
    jsr SendMoreByte
    lda a:SettingMicroByte2
    jmp SendByte
.endproc

;; Sends a byte that another one follows: it shows a fatal error from one call deeper than <SendByte> does. Falls into
;; it.
;; In: A = the byte, 8 bits, X, Y = 16 bits wide, DBR = $E1
.proc SendMoreByte
    sec
    bra SendByte::Send
.endproc

;; Sends a byte to the microcontroller, once it has taken the last one, and waits for it to take this one. After
;; <SEND_TRIES> looks before or <ADB_LOOKS> after, it shows a fatal error.
;; In: A = the byte, 8 bits, X, Y = 16 bits wide, DBR = $E1
;; Entry:
;;   Send = goes on for <SendMoreByte>, with the carry set
.proc SendByte
    clc

    ;; Goes on for <SendMoreByte>.
    ;; In: carry = set for a call one deeper
    Send:
    php
    sei
    tax
    ldy #SEND_TRIES

    ;; Looks whether it has taken the last byte.
    WaitReady:
    lda KeyboardMouseStatus
    ror a
    txa
    bcs NotReady
    sta AdbData
    ldx #ADB_LOOKS

    ;; Waits for it to take this one.
    WaitTaken:
    dex
    beq AdbFailed
    lda KeyboardMouseStatus
    ror a
    bcs WaitTaken
    plp
    rts

    ;; Looks again.
    NotReady:
    dey
    beq AdbFailed
    bra WaitReady
.endproc

;; Waits for a byte from the microcontroller, or shows a fatal error.
;; In: A = 8 bits, X, Y = 16 bits wide, DBR = $E1
;; Out: A = the byte
.proc ReadByte
    clc
    php
    sei
    ldx #ADB_READ_LOOKS

    ;; Waits for it.
    Wait:
    dex
    beq AdbFailed
    lda KeyboardMouseStatus
    and #ADB_DATA_FULL
    beq Wait
    lda AdbData
    plp
    rts
.endproc

;; Shows the fatal error <ADB_ERROR_NO_SYNC>. It takes off the stack what the routine that failed left there.
;;
;; The flags that <SendByte> pushed are on the stack, with the carry set for a call one deeper.
;; Entry:
;;   Show = shows it, with nothing to take off
.proc AdbFailed
    plp
    bcc DropTwo
    plx

    ;; The two return addresses that every failure leaves.
    DropTwo:
    plx
    plx

    ;; Shows it.
    Show:
    sep #%00110000
    .i8
    jsr InitVectors
    pea ADB_ERROR_NO_SYNC
    jsr PushZeros
    .a16
    .i16
    phb
    sec
    jml FIRMWARE_BANK + ShowFatalError
.endproc
.a8
.i8
