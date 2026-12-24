; retrocore: style=strict
;; The microcontroller's reset and settings ($84F9-$86BA).

;; The microcontroller did not take what <ResetAdb> sent: a fatal error.
;; In: carry = set, A = 8 bits, X, Y = 16 bits wide
.proc ResetFailed
    .i16
    jmp SendAdbSettings::CheckError
.endproc
.i8

;; Synchronizes with the microcontroller and gives it the settings, or shows a fatal error. Then it looks at Open Apple
;; and Option: both start the self-test, and one makes the start a cold one. Falls into <SendAdbSettings>.
;;
;; The microcontroller's memory has a mark, which tells this from a machine that just came on: it is not there then, so
;; the start is a cold one.
;;
;; It is in <AdbFunctions> too, but a program cannot call it there: it returns with RTS.
;; In: A, X, Y = 8 bits wide, DBR = $E1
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

    ;; The microcontroller starts again, and gets the modes and the configuration.
    Synchronize:
    ldx #ADB_LOOKS
    lda #ADB_COMMAND_SYNC
    sta AdbData

    ;; Waits until it has taken the command.
    WaitSync:
    dex
    beq SendSettings
    lda AdbData
    lda KeyboardMouseStatus
    ror a
    bcs WaitSync

    ;; The modes, and the configuration.
    SendSettings:
    jsr SendModes
    bcs ResetFailed
    jsr SendConfiguration
    bcs ResetFailed

    ; No command, no event and no absolute device.
    lda #0
    sta a:AdbEvents
    sta a:AdbState

.if ROM_VERSION != 0
    ; Time for the keyboard's keys to come.
    lda #$FF
    jsr Delay
.endif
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

    ;; Stops the mouse's requests for service.
    StopMouseRequests:
    lda #ADB_COMMAND_STOP_REQUESTS | MOUSE_ADDRESS
    jsr StartCommand::Send

    ; The flush and the abort do nothing yet.
    rep #%00110000
    .a16
    lda #(FIRMWARE_BANK >> 8) | >DefaultVector
    sta FlushVector + 2
    sta MicroVector + 2
    lda #JML_OPCODE | (<DefaultVector << 8)
    sta FlushVector
    sta MicroVector

    ; Reads the mark in the microcontroller's memory. The function is called without the dispatcher: a return address
    ; more is on the stack.
    pea .bankbyte(MicroMarkRead)
    pea MicroMarkRead & $FFFF
    pea FIRMWARE_BANK >> 16
    pea MicroMarkPlace
    pea ADB_COMMAND_READ_MEMORY
    phk
    per ReadReturn
    jsl FIRMWARE_BANK + ReadMicroMemory

    ;; The function returns here, and this to the next instruction.
    ReadReturn:
    rtl
    sep #%00100000
    .a8
    lda a:MicroMarkRead
    cmp #MICRO_MARK
    beq SendAdbSettings

    ; The machine just came on: no tools are loaded, and the desk accessories are not either.
    stz a:ToolsLoadedFlag
.if ROM_VERSION = 0

    ; The start is a cold one.
    lda #0
    sta l:SoftEntryCheck
.else
    stz a:AccessoryFlags

    ; The start is a cold one.
    rep #%00110000
    .a16
    lda #0
.endif
    sta l:SoftEntryVector + 1

    ; Writes the mark.
    pea 2
    pea FIRMWARE_BANK >> 16
    pea MicroMarkBytes
    pea ADB_COMMAND_WRITE_MEMORY
    phk
    per MarkReturn
.if ROM_VERSION = 0
    rep #%00110000
    .a16
.endif
    jsl FIRMWARE_BANK + SendMicroCommand

    ;; The function returns here, and this to the next procedure.
    MarkReturn:
    rtl
.endproc
.a8
.i8

;; Aborts what the microcontroller does, asks it for the character sets and keyboard layouts that it has, for the
;; settings' lists, and gives it the settings: the mouse's speed, the keyboard's modes, the language, the layout and the
;; repeat.
;; In: DBR = $E1
;; Out: A, X, Y = 8 bits wide
;; Entry:
;;   CheckError = goes on after the command for the layouts, or shows a fatal error when the carry is set
.proc SendAdbSettings
    sep #%00110000

    ; The abort has no bytes: the count and the address are 0.
    jsr PushZeros
    .a16
    .i16
    pea ADB_COMMAND_ABORT
    phk
    per AbortReturn
    jsl FIRMWARE_BANK + SendMicroCommand

    ;; The function returns here, and this to the next instruction.
    AbortReturn:
    rtl
    bcs CheckError

    ; The keyboard layouts that it has.
    sep #%00100000
    .a8
    lda #ADB_COMMAND_READ_LAYOUTS
    jsr StartCommand::Send

    ;; Shows the fatal error when the carry is set.
    CheckError:
    bcs FatalError
    ldy #0

    ;; The next byte of the layouts' list, whose first byte is the count of the others.
    NextLayout:
    jsr ReadByte
    bcs FatalError
    sta a:SettingLayoutCount,y
    iny
    tya
    cmp a:SettingLayoutCount
    bcc NextLayout
    beq NextLayout

    ; The character sets that it has.
    lda #ADB_COMMAND_READ_LANGUAGES
    jsr StartCommand::Send
    bcs FatalError
    ldy #0

    ;; The next byte of the character sets' list, in the same way.
    NextLanguage:
    jsr ReadByte
    bcs FatalError
    sta a:SettingLanguageCount,y
    iny
    tya
    cmp a:SettingLanguageCount
    bcc NextLanguage
    beq NextLanguage

    ; The mouse's register 3 gets its address and its handler: 1 is the normal speed, and 2 the high one.
    lda #ADB_COMMAND_LISTEN | ADB_REGISTER_3 | MOUSE_ADDRESS
    jsr StartCommand::Send
    bcs FatalError
    lda #MOUSE_ADDRESS
    jsr SendByte
    bcs FatalError
    lda a:SettingMouseSpeed
    inc a
    jsr SendByte
    bcs FatalError

    ; Clears all the modes, and sets those of the settings.
    lda #ADB_COMMAND_CLEAR_MODES
    jsr StartCommand::Send
    bcs FatalError
    lda #$FF
    jsr SendByte
    bcs FatalError
    lda #ADB_COMMAND_SET_MODES
    jsr StartCommand::Send
    bcs FatalError
    jsr SendModes
    bcs FatalError

    ; The configuration.
    lda #ADB_COMMAND_CONFIGURE
    jsr StartCommand::Send
    bcs FatalError
    jsr SendConfiguration
    bcs FatalError

    ; The end.
    jsr EndCommand
    sep #%00110000

    ;; The end. The carry is set for a byte that was not taken.
    Return:
    .i8
    rts

    ;; Shows the fatal error <ADB_ERROR_NO_SYNC>.
    FatalError:
    .i16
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

;; Sends the byte of the keyboard's modes, from the settings.
;; In: A = 8 bits, X, Y = 16 bits wide, DBR = $E1
;; Out: carry = set when the microcontroller did not take it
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
.if ROM_VERSION = 0
    jsr SendByte

    ;; The carry is <SendByte>'s.
    Return:
    rts
.else
    jmp SendByte
.endif
.endproc
.i8

;; Sends the three bytes of the configuration: the addresses of the mouse and the keyboard, the language and the layout,
;; and the repeat's delay and speed.
;; In: A = 8 bits, X, Y = 16 bits wide, DBR = $E1
;; Out: carry = set when the microcontroller did not take one
.proc SendConfiguration
    .i16
    lda #(MOUSE_ADDRESS << 4) | KEYBOARD_ADDRESS
    jsr SendByte
.if ROM_VERSION = 0
    bcs SendModes::Return
.else
    bcs SendAdbSettings::Return
.endif

    ; The language and the layout.
    lda a:SettingLanguage
    asl a
    asl a
    asl a
    asl a
    ora a:SettingLayout
    jsr SendByte
.if ROM_VERSION = 0
    bcs SendModes::Return
.else
    bcs SendAdbSettings::Return
.endif

    ; The delay and the speed. The settings have the speeds in the other order.
    lda a:SettingRepeatDelay
    asl a
    asl a
    asl a
    asl a
    ora a:SettingRepeatSpeed
    eor #%00000111
    jmp SendByte
.endproc
.i8

;; The place of the mark in the microcontroller's memory and the mark, for <ADB_COMMAND_WRITE_MEMORY>.
MicroMarkBytes:
    .byte MICRO_MARK_ADDRESS, MICRO_MARK

;; The place alone, for <ADB_COMMAND_READ_MEMORY>.
MicroMarkPlace:
    .word MICRO_MARK_ADDRESS

    ; The tools' date, in characters with bit 7 set. Nothing in the ROM uses it.
.if ROM_VERSION = 0
    .byte ' ' | $80, '1' | $80, '8' | $80, ':' | $80, '0' | $80, '0' | $80, ':' | $80, '0' | $80, '0' | $80
    .byte ' ' | $80, 'J' | $80, 'u' | $80, 'n' | $80, 'e' | $80, ' ' | $80, '1' | $80, '8' | $80, ',' | $80
    .byte ' ' | $80, '1' | $80, '9' | $80, '8' | $80, '6' | $80
.else
    .byte ' ' | $80, ' ' | $80, ' ' | $80, 'M' | $80, 'a' | $80, 'r' | $80, 'c' | $80, 'h' | $80, ' ' | $80
    .byte '1' | $80, '7' | $80, ',' | $80, ' ' | $80, '1' | $80, '9' | $80, '8' | $80, '7' | $80
.endif
