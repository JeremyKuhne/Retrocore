; retrocore: style=strict
; Opening the console and setting it up, and the sign-on.

.scope Console continued

;; Opens .CONSOLE and sets it up: copies its reference number and device number into BASIC's console parameter
;; lists, resets it, turns on the `CONTROL-C` attention event, makes reads end at a carriage return, and prints the
;; sign-on.
;;
;; Invokable modules can call it through <ModuleRoutines>.
;; Errors: a SOS error goes to <ReportSosError>
;; See: <Console::OpenParameters>, <Console::DeviceNumberParameters>, <Console::ResetParameters>,
;;   <Console::AttentionParameters>, <Console::NewlineParameters>, <Console::WriteParameters>
;; Also: INITCNS (BB13)
.proc Initialize
    brk
    .byte SOS_OPEN
    .word OpenParameters
.if VERSION < 120
    bne ReadLineFailed
.else
    bne Failed
.endif
.if VERSION < 123

    ;; Ends with the SOS error of one of the calls.
    Failed = Files::CloseExecFile::ToReportSosError
.endif
    lda a:Reference
    sta a:CharacterParameters+SosCalls::ReadList::REFERENCE
    sta a:LineParameters+SosCalls::ReadList::REFERENCE
    sta a:WriteParameters+SosCalls::WriteList::REFERENCE
    sta a:NewlineParameters+SosCalls::NewlineList::REFERENCE
    sta a:KeyParameters+SosCalls::ReadList::REFERENCE
    brk
    .byte SOS_GET_DEVICE_NUMBER
    .word DeviceNumberParameters
    bne Failed
    lda a:Device
    sta a:ResetDevice
    sta a:AttentionDevice
    sta a:AnyKeyDevice
    sta a:EchoDevice
    sta a:CursorDevice
    sta a:FlushTypeAheadDevice
    brk                                     ; Control 0: reset
    .byte SOS_DEVICE_CONTROL
    .word ResetParameters
    bne Failed
    brk                                     ; Control 6: the attention event
    .byte SOS_DEVICE_CONTROL
    .word AttentionParameters
    bne Failed
    brk
    .byte SOS_NEWLINE
    .word NewlineParameters
    bne Failed
    brk
    .byte SOS_WRITE
    .word WriteParameters
    bne Failed
    rts
.if VERSION >= 123

    ;; Ends with the SOS error of one of the calls.
    ;; Also: FUK2 (BB13)
    Failed:
    jmp ReportSosError
.endif
.endproc

;; The sign-on <Console::Initialize> writes: console codes that set the screen up, then BASIC's name, version and
;; copyright.
;;
;; It sets 80-column text mode and the text options, resets the viewport to the whole screen, clears it, turns the
;; cursor off and beeps. After the text come three zeros, then a carriage return and two line feeds;
;; in 1.0, only a carriage return and a line feed.
;; See: <Console::WriteParameters>
;; Also: SICHRS (BB13)
SignOn:
.if VERSION < 123
    .byte SET_TEXT_MODE, TEXT_MODE_80_COLUMNS, SET_TEXT_OPTIONS, TEXT_OPTIONS
    .byte RESET_VIEWPORT
    .byte CLEAR_VIEWPORT
    .byte CURSOR_OFF
    .byte CHARACTER_BELL
    .byte CHARACTER_RETURN
.if VERSION = 100
    .byte "APPLE BUSINESS BASIC V 1.0 - (C) APPLE COMPUTER INC. 11/20/80"
.elseif VERSION = 110
    .byte "         Apple Business BASIC v1.1  -  (C) Apple Computer 1980, 1981         "
.else
    .byte "       Apple Business BASIC v1.2  -  (C) Apple Computer 1980, 1981, 1982       "
.endif
.else
    .byte SET_TEXT_MODE, TEXT_MODE_80_COLUMNS, SET_TEXT_OPTIONS, TEXT_OPTIONS
    .byte RESET_VIEWPORT
    .byte CLEAR_VIEWPORT
    .byte CURSOR_OFF
    .byte CHARACTER_BELL
    .byte CHARACTER_RETURN
.if RUNTIME
    .byte "    "
.else
    .byte "       "
.endif
    .byte "Apple Business BASIC "
.if RUNTIME
    .byte "Run-Time "
.endif
.if VERSION = 123
    .byte "v1.23"
.else
    .byte "v1.3"
.endif
.if DEBUG
    .byte "D"                               ; The debugger's version
.endif
    .byte " - Copyright Apple Computer, 1980-83"
.if RUNTIME
.else
    .byte "       "
.endif
.endif
.if VERSION = 100
    .byte CHARACTER_RETURN, CHARACTER_LINE_FEED
.else
    .byte 0, 0, 0
    .byte CHARACTER_RETURN, CHARACTER_LINE_FEED, CHARACTER_LINE_FEED
.endif

;; The sign-on's length.
;; Also: SICLEN (BB13)
SIGN_ON_LENGTH = * - SignOn
.if VERSION >= 123
    .byte $DA, $19, $83                     ; Three bytes nothing uses
.endif

.endscope
