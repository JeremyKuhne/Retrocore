; retrocore: style=strict
;; The BIOS's console: reading keys, writing, its modes, and the break key.

;; Reads a key from the console, with the cursor showing while it waits. In the keyboard mode that gives a second byte
;; with each key, the modifier keys', the next call returns that byte.
;; Out: A = the character, X = the I/O result
.proc ConsoleRead
    ; Is the last key's second byte still to come?
    lda KeyboardMode
    beq Wait
    lda HasModifiers
    beq WaitForBoth
    lda KeyboardData+1
    dec HasModifiers
    ldx #IO_OK
    rts

    ; Show the cursor, and read one byte, or two.
    WaitForBoth:
    inc HasModifiers
    Wait:
    lda #SCREEN_SHOW_CURSOR
    jsr WriteCharacter
    lda ConsoleDevice
    sta DeviceReadParameters::Device
    lda KeyboardDataAddress
    sta DeviceReadParameters::Buffer
    lda KeyboardDataAddress+1
    sta DeviceReadParameters::Buffer+1
    ldy #1
    lda KeyboardMode
    beq Read
    iny
    Read:
    tya
    sta DeviceReadParameters::Count
    lda #0
    sta DeviceReadParameters::Count+1
    jsr DeviceRead
    tax

    ; Hide the cursor again.
    lda #SCREEN_HIDE_CURSOR
    jsr WriteCharacter
    lda KeyboardData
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

;; The console's keyboard mode, which <UnitRequest> and <SetConsoleModes> set: not 0 when each key gives two bytes.
KeyboardMode:
    .byte 0

;; Writes to the console.
;; In: Stack = under the return address: how many bytes, then their address
;; Out: X = the I/O result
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
    lda ConsoleDevice
    sta DeviceWriteParameters::Device
    pla
    sta DeviceWriteParameters::Count
    pla
    sta DeviceWriteParameters::Count+1
    pla
    sta Characters
    pla
    sta Characters+1
    lda XBytes+DataBase+1
    sta XBytes+Characters+1
    lda #<Characters
    sta DeviceWriteParameters::Buffer
    lda #0
    sta DeviceWriteParameters::Buffer+1

    ; Write them.
    jsr DeviceWrite
    tax
    lda Caller+1
    pha
    lda Caller
    pha
    rts
.endproc

;; Sets the console's modes: reads that end at no character, a byte for each key, reads that wait, and no echo; and
;; drops the keys already typed.
;; Out: X = the I/O result of the last request that failed, or <IO_OK>
.proc SetConsoleModes

    ;; The result.
    Result = $03

    ; No new-line character.
    lda ConsoleDevice
    sta DeviceRequestParameters::Device
    lda ConsoleZerosAddress
    sta DeviceRequestParameters::List
    lda ConsoleZerosAddress+1
    sta DeviceRequestParameters::List+1
    lda #0
    sta Result
    lda #CONSOLE_CONTROL_NEW_LINE
    sta DeviceRequestParameters::Code
    jsr RequestControl
    beq Keyboard
    sta Result

    ; A byte for each key.
    Keyboard:
    lda #CONSOLE_CONTROL_KEYBOARD_MODE
    sta DeviceRequestParameters::Code
    jsr RequestControl
    beq TypeAhead
    sta Result

    ; Drop what was typed ahead.
    TypeAhead:
    lda #0
    sta KeyboardMode
    lda #CONSOLE_CONTROL_FLUSH_KEYS
    sta DeviceRequestParameters::Code
    jsr RequestControl
    beq Waiting
    sta Result

    ; Wait for keys.
    Waiting:
    lda #CONSOLE_CONTROL_NO_WAIT
    sta DeviceRequestParameters::Code
    jsr RequestControl
    beq Echo
    sta Result

    ; No echo.
    Echo:
    lda #CONSOLE_CONTROL_ECHO
    sta DeviceRequestParameters::Code
    jsr RequestControl
    beq Done
    sta Result
    Done:
    ldx Result
    rts
.endproc

;; Turns off the console driver's editing keys, and clears the whole screen.
;; Out: X = the I/O result of the last request that failed, or <IO_OK>
.proc ClearConsole

    ;; The result.
    Result = $03

    ; No character copy.
    lda ConsoleDevice
    sta DeviceRequestParameters::Device
    lda ConsoleZerosAddress
    sta DeviceRequestParameters::List
    lda ConsoleZerosAddress+1
    sta DeviceRequestParameters::List+1
    lda #0
    sta Result
    lda #CONSOLE_CONTROL_CHARACTER_COPY
    sta DeviceRequestParameters::Code
    jsr RequestControl
    beq CharacterDelete
    sta Result

    ; No key that deletes a character.
    CharacterDelete:
    lda #CONSOLE_CONTROL_CHARACTER_DELETE
    sta DeviceRequestParameters::Code
    jsr RequestControl
    beq LineDelete
    sta Result

    ; None that deletes the line.
    LineDelete:
    lda #CONSOLE_CONTROL_LINE_DELETE
    sta DeviceRequestParameters::Code
    jsr RequestControl
    beq Escape
    sta Result

    ; No escape mode.
    Escape:
    lda #CONSOLE_CONTROL_ESCAPE
    sta DeviceRequestParameters::Code
    jsr RequestControl
    beq Clear
    sta Result

    ; Make the viewport the whole screen, clear it, and have it scroll, wrap, and move on after each character. Return
    ; does not move the cursor down.
    Clear:
    lda #SCREEN_WHOLE_VIEWPORT
    jsr WriteCharacter
    lda #SCREEN_CLEAR
    jsr WriteCharacter
    lda #SCREEN_SET_MOTION
    jsr WriteCharacter
    lda #SCREEN_MOTION
    jsr WriteCharacter
    ldx Result
    rts
.endproc

;; The BIOS's console init: arms the break key, and sets the console's modes.
;; In: Stack = under the return address: the address of the flag the break key sets, then SYSCOM's address
;; Out: X = the I/O result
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

    ; Arm SYSCOM's break key, and set the modes.
    ldy #SyscomRecord::BREAK_KEY
    lda (SyscomAddress),y
    sta SetBreakEvent::Key
    jsr SetBreakEvent
    jsr SetConsoleModes
    lda Caller+1
    pha
    lda Caller
    pha
    rts
.endproc

;; The list <SetConsoleModes> and <ClearConsole> give each request: all its flags off. The second byte is the new-line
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
.if VERSION >= 110
    sta XBytes+Flag+1
.else
    ; 1.0 clears the byte after the pointer's X-byte instead.
    sta XBytes+Flag+2
.endif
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
    sta DeviceRequestParameters::Device
    jmp UnitRequest
.endproc
