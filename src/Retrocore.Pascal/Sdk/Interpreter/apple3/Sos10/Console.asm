; retrocore: style=strict
;; The first interpreter's console: reading keys, writing, its modes, and the break key.

;; Reads a key from the console, with the cursor showing while it waits. In the keyboard mode that gives a second byte
;; with each key, the modifier keys', the next call returns that byte.
;; Out: A = the character, X = the SOS error
.proc ConsoleRead
    ; Is the last key's second byte still to come?
    lda KeyboardMode
    beq Wait
    lda HasModifiers
    beq WaitForBoth
    lda KeyboardData+1
    dec HasModifiers
    ldx #IO_OK
    beq Done

    ; Show the cursor, and read one byte, or two.
    WaitForBoth:
    inc HasModifiers
    Wait:
    lda #SCREEN_SHOW_CURSOR
    jsr WriteCharacter
    lda #5
    sta SosParameters
    lda ConsoleDevice
    sta SosParameter
    lda KeyboardDataAddress
    sta SosParameter+1
    lda KeyboardDataAddress+1
    sta SosParameter+2
    ldy #1
    lda KeyboardMode
    beq Read
    iny
    Read:
    tya
    sta SosParameter+3
    lda #0
    sta SosParameter+4
    SosCall SOS_DEVICE_READ, SosParameters
    tax

    ; Hide the cursor again.
    lda #SCREEN_HIDE_CURSOR
    jsr WriteCharacter
    lda KeyboardData
    Done:
    rts
.endproc

;; The key <ConsoleRead> reads, and the byte that tells of its modifier keys.
KeyboardData:
    .byte 0, 0

;; The address of <KeyboardData>.
KeyboardDataAddress:
    .word KeyboardData

;; Not 0 when <ConsoleRead> has a key's second byte to return.
HasModifiers:
    .byte 0

;; The console's keyboard mode, which <UnitRequest> and <ConsoleInit> set: not 0 when each key gives two bytes.
KeyboardMode:
    .byte 0

;; Writes to the console.
;; In: Stack = under the return address: how many bytes, then their address
;; Out: X = the SOS error
.proc ConsoleWrite

    ;; The return address.
    Caller = $04

    ;; The bytes' address, in the data's banks.
    Characters = $FC

    ; Pull the return address, the count and the address, which SOS finds through zero page.
    pla
    sta Caller
    pla
    sta Caller+1
    lda #4
    sta SosParameters
    lda ConsoleDevice
    sta SosParameter
    pla
    sta SosParameter+3
    pla
    sta SosParameter+4
    pla
    sta Characters
    pla
    sta Characters+1
    lda XBytes+DataBase+1
    sta XBytes+Characters+1
    lda #<Characters
    sta SosParameter+1
    lda #0
    sta SosParameter+2

    ; Write them.
    SosCall SOS_DEVICE_WRITE, SosParameters
    tax
    lda Caller+1
    pha
    lda Caller
    pha
    rts
.endproc

;; The BIOS's console init: drops the keys already typed, sets the console's modes, and arms the break key.
;;
;; The modes are reads that end at no character, a byte for each key, reads that wait, and no echo. When dropping the
;; keys or the first mode fails, it does no more; it ignores an error from the other modes.
;; In: Stack = under the return address: the address of the flag the break key sets, then SYSCOM's address
;; Out: X = the SOS error of dropping the keys or of the first mode, or else that of arming the break key
.proc ConsoleInit

    ;; SYSCOM's address, in the data's banks.
    SyscomAddress = $01

    ;; The return address.
    Caller = $04

    ; Pull the return address and the addresses.
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    sta BreakFlagAddress
    pla
    sta BreakFlagAddress+1
    pla
    sta SyscomAddress
    pla
    sta SyscomAddress+1
    lda XBytes+DataBase+1
    sta XBytes+SyscomAddress+1

    ; Drop what was typed ahead.
    lda #3
    sta SosParameters
    lda ConsoleDevice
    sta SosParameter
    lda #CONSOLE_CONTROL_FLUSH_KEYS
    sta SosParameter+1
    lda NoListAddress
    sta SosParameter+2
    lda NoListAddress+1
    sta SosParameter+3
    SosCall SOS_DEVICE_CONTROL, SosParameters
    bne CheckFailed

    ; No new-line character.
    lda #CONSOLE_CONTROL_NEW_LINE
    sta SosParameter+1
    lda ConsoleZerosAddress
    sta SosParameter+2
    lda ConsoleZerosAddress+1
    sta SosParameter+3
    SosCall SOS_DEVICE_CONTROL, SosParameters
    CheckFailed:
    bne Done

    ; A byte for each key, reads that wait, and no echo.
    lda #CONSOLE_CONTROL_KEYBOARD_MODE
    sta SosParameter+1
    SosCall SOS_DEVICE_CONTROL, SosParameters
    lda #0
    sta KeyboardMode
    lda #CONSOLE_CONTROL_NO_WAIT
    sta SosParameter+1
    SosCall SOS_DEVICE_CONTROL, SosParameters
    .assert CONSOLE_CONTROL_ECHO = CONSOLE_CONTROL_NO_WAIT + 1, "The code goes up by 1."
    inc SosParameter+1
    SosCall SOS_DEVICE_CONTROL, SosParameters

    ; Arm SYSCOM's break key.
    ldy #SyscomRecord::BREAK_KEY
    lda (SyscomAddress),y
    sta SetBreakEvent::Key
    jsr SetBreakEvent
    Done:
    tax
    lda Caller+1
    pha
    lda Caller
    pha
    rts
.endproc

;; The list for <FindDevices>' and <ConsoleInit>'s requests: all its flags off. The second byte is the new-line
;; character, Return.
ConsoleZeros:
    .byte 0, ASCII_CR

;; The address of <ConsoleZeros>.
ConsoleZerosAddress:
    .word ConsoleZeros

;; What SOS does when the break key is pressed: calls <BreakPressed>.
;;
;; The event is <SetBreakEvent>'s list for the console: a priority, an ID, the handler's address and bank, and the key.
BreakEvent:
    .byte BREAK_PRIORITY, 0
    .word BreakPressed

;; The interpreter's bank, and the key.
BreakEventEnd:
    .byte 0, 0

;; The address of <BreakEvent>.
BreakEventAddress:
    .word BreakEvent

;; Handles the break key's event: arms it again, as SOS sends an event once, and sets the flag that the fetch looks at.
.proc BreakPressed

    ;; The flag's address.
    Flag = $0A

    jsr SetBreakEvent
    lda BreakFlagAddress
    sta Flag
    lda BreakFlagAddress+1
    sta Flag+1
    lda #0

    ; This clears the byte after the pointer's X-byte instead.
    sta XBytes+Flag+2
    lda #1
    ldy #0
    sta (Flag),y
    rts
.endproc

;; The address of the flag the break key sets, <BreakFlag>, as <ConsoleInit> was given it.
BreakFlagAddress:
    .word 0

;; Has the console send <BreakEvent> when the break key is pressed.
;; Out: A = the SOS error, 0 for none
.proc SetBreakEvent

    ;; The interpreter's bank, in <BreakEvent>.
    Bank = BreakEventEnd

    ;; The key, in <BreakEvent>.
    Key = BreakEventEnd + 1

    lda #3
    sta SosParameters
    lda ConsoleDevice
    sta SosParameter
    lda #CONSOLE_CONTROL_ATTENTION
    sta SosParameter+1
    lda BreakEventAddress
    sta SosParameter+2
    lda BreakEventAddress+1
    sta SosParameter+3
    SosCall SOS_DEVICE_CONTROL, SosParameters
    rts
.endproc

;; The BIOS's console status: see <UnitRequest>.
.proc ConsoleStatus
    lda #0
    sta UnitRequest::SplitsRemote
    lda ConsoleDevice
    sta SosParameter
    jmp UnitRequest
.endproc
