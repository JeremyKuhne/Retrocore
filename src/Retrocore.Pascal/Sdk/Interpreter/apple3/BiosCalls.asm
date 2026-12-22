; retrocore: style=strict
;; The BIOS's calls to SOS's devices: turning SOS's errors into Pascal's I/O results, opening a device that is not open,
;; and the unit calls that every kind of device handles the same way.

;; The SOS errors that <ToIoResult> translates, each at the same place as its I/O result in <IoResults>.
SosErrors:
    .byte 0
    .byte SOS_ERROR_BAD_CALL
    .byte SOS_ERROR_BAD_ZERO_PAGE
    .byte SOS_ERROR_BAD_X_BYTE
    .byte SOS_ERROR_BAD_PARAMETER_COUNT
    .byte SOS_ERROR_BAD_ADDRESS
    .byte SOS_ERROR_BAD_CONTROL_CODE
    .byte SOS_ERROR_BAD_OPERATION
    .byte SOS_ERROR_NOT_BLOCK_DEVICE
    .byte SOS_ERROR_NO_DEVICE
    .byte SOS_ERROR_NO_DRIVE
    .byte SOS_ERROR_VOLUME_NOT_FOUND
    .byte SOS_ERROR_BAD_DEVICE_NUMBER
    .byte SOS_ERROR_IO
    .byte SOS_ERROR_WRITE_PROTECTED
    .byte SOS_ERROR_BAD_PATH
    .byte SOS_ERROR_FILE_NOT_FOUND
    .byte SOS_ERROR_DUPLICATE_FILE
    .byte SOS_ERROR_DISK_FULL

;; The error being translated, past the table, so that the search always ends.
SosErrorsEnd:
    .byte 0

;; The I/O result for each of <SosErrors>.
IoResults:
    .byte IO_OK
    .byte IO_BAD_SOS_CALL
    .byte IO_BAD_SOS_CALL + 1
    .byte IO_BAD_SOS_CALL + 2
    .byte IO_BAD_SOS_CALL + 3
    .byte IO_BAD_SOS_CALL + 4
    .byte IO_BAD_REQUEST
    .byte IO_BAD_REQUEST
    .byte IO_BAD_REQUEST
    .byte IO_NO_DEVICE
    .byte IO_NO_DEVICE
    .byte IO_NO_DEVICE
    .byte IO_BAD_UNIT
    .byte IO_DEVICE_ERROR
    .byte IO_WRITE_PROTECTED
    .byte IO_BAD_NAME
    .byte IO_NO_FILE
    .byte IO_DUPLICATE_FILE
    .byte IO_NO_ROOM

;; The I/O result for an error the table does not have: the error itself.
IoResultsEnd:
    .byte 0

;; X, kept while <ToIoResult> searches.
SavedX:
    .byte 0

;; Turns a SOS error into an I/O result.
;; In: A = the SOS error, 0 for none
;; Out: A = the I/O result; zero flag = set for <IO_OK>
;; Keeps: X, Y
.proc ToIoResult
    stx SavedX
    sta SosErrorsEnd
    sta IoResultsEnd
    ldx #0
    Next:
    cmp SosErrors,x
    beq Found
    inx
    jmp Next

    Found:
    lda IoResults,x
    ldx SavedX
    ora #0
    rts
.endproc

;; Opens the device in <DeviceInfoParameters::Device>, by its name, so that SOS lets its driver read and write.
;; Out: A = the I/O result; zero flag = set when it opened
;; Keeps: X, Y
.proc OpenDevice
    ; Ask for its name.
    SosCall SOS_DEVICE_INFORMATION, DeviceInfoParameters
    beq Open
    jsr ToIoResult
    rts

    ; Open it as a file.
    Open:
    SosCall SOS_OPEN, OpenDeviceParameters
    jsr ToIoResult
    rts
.endproc

;; The parameters of the call that gives a device's name.
.proc DeviceInfoParameters
    .byte 4

    ;; The SOS device number.
    Device:
    .byte 0
    .word DeviceName
    .word NO_LIST
    .byte 0
.endproc

;; The parameters of the call that opens the device <DeviceName> names.
OpenDeviceParameters:
    .byte 4
    .word DeviceName
    .byte 0
    .word NO_LIST
    .byte 0

;; Reads from the device in <DeviceReadParameters>, opening it first if SOS says it is not open.
;; Out: A = the I/O result; zero flag = set for <IO_OK>
;; Keeps: X, Y
.proc DeviceRead
    ; Read.
    SosCall SOS_DEVICE_READ, DeviceReadParameters
    bne Failed
    rts

    Failed:
    cmp #SOS_ERROR_NOT_OPEN
    beq Open
    jsr ToIoResult
    rts

    ; Open the device, and read again.
    Open:
    lda DeviceReadParameters::Device
    sta DeviceInfoParameters::Device
    jsr OpenDevice
    beq Retry
    rts

    Retry:
    SosCall SOS_DEVICE_READ, DeviceReadParameters
    jsr ToIoResult
    rts
.endproc

;; The parameters of <DeviceRead>'s call.
.proc DeviceReadParameters
    .byte 5

    ;; The SOS device number.
    Device:
    .byte 0

    ;; Where to read to.
    Buffer:
    .word 0

    ;; How many bytes to read.
    Count:
    .word 0

    ;; The first block, for a block device.
    Block:
    .word 0

    ;; How many bytes SOS read.
    BytesRead:
    .word 0
.endproc

;; Writes to the device in <DeviceWriteParameters>, opening it first if SOS says it is not open.
;; Out: A = the I/O result; zero flag = set for <IO_OK>
;; Keeps: X, Y
.proc DeviceWrite
    ; Write.
    SosCall SOS_DEVICE_WRITE, DeviceWriteParameters
    bne Failed
    rts

    Failed:
    cmp #SOS_ERROR_NOT_OPEN
    beq Open
    jsr ToIoResult
    rts

    ; Open the device, and write again.
    Open:
    lda DeviceWriteParameters::Device
    sta DeviceInfoParameters::Device
    jsr OpenDevice
    beq Retry
    rts

    Retry:
    SosCall SOS_DEVICE_WRITE, DeviceWriteParameters
    jsr ToIoResult
    rts
.endproc

;; The parameters of <DeviceWrite>'s call.
.proc DeviceWriteParameters
    .byte 4

    ;; The SOS device number.
    Device:
    .byte 0

    ;; Where to write from.
    Buffer:
    .word 0

    ;; How many bytes to write.
    Count:
    .word 0

    ;; The first block, for a block device.
    Block:
    .word 0
.endproc

;; Asks the device in <DeviceRequestParameters> for its status, opening it first if SOS says it is not open.
;; Out: A = the I/O result; zero flag = set for <IO_OK>
;; Keeps: X, Y
.proc RequestStatus
    ; Ask.
    SosCall SOS_DEVICE_STATUS, DeviceRequestParameters
    bne Failed
    rts

    Failed:
    cmp #SOS_ERROR_NOT_OPEN
    beq Open
    jsr ToIoResult
    rts

    ; Open the device, and ask again.
    Open:
    lda DeviceRequestParameters::Device
    sta DeviceInfoParameters::Device
    jsr OpenDevice
    beq Retry
    rts

    Retry:
    SosCall SOS_DEVICE_STATUS, DeviceRequestParameters
    jsr ToIoResult
    rts
.endproc

;; The parameters of <RequestStatus>' and <RequestControl>'s calls.
.proc DeviceRequestParameters
    .byte 3

    ;; The SOS device number.
    Device:
    .byte 0

    ;; The status or control code.
    Code:
    .byte 0

    ;; The code's list.
    List:
    .word 0
.endproc

;; Gives the device in <DeviceRequestParameters> a control request, opening it first if SOS says it is not open.
;; Out: A = the I/O result; zero flag = set for <IO_OK>
;; Keeps: X, Y
.proc RequestControl
    ; Ask.
    SosCall SOS_DEVICE_CONTROL, DeviceRequestParameters
    bne Failed
    rts

    Failed:
    cmp #SOS_ERROR_NOT_OPEN
    beq Open
    jsr ToIoResult
    rts

    ; Open the device, and ask again.
    Open:
    lda DeviceRequestParameters::Device
    sta DeviceInfoParameters::Device
    jsr OpenDevice
    beq Retry
    rts

    Retry:
    SosCall SOS_DEVICE_CONTROL, DeviceRequestParameters
    jsr ToIoResult
    rts
.endproc

;; What <UNITSTATUS at StandardProcedures::UnitStatus> does for every device: a SOS status or control request, as the
;; control word says.
;;
;; The control word's bit 1 is set for control and clear for status, and bits 2-9 are SOS's code. Bit 0 matters only
;; for the remote line, whose request goes to its output device when the bit is clear.
;; In:
;;   Stack = under the return address: the list's address, then the control word
;;   DeviceRequestParameters::Device = the SOS device number
;;   UnitRequest::SplitsRemote = not 0 for the remote line, whose output device is in
;;     <UnitRequest::OutputDevice>
;; Out: X = the I/O result
.proc UnitRequest

    ;; The control word's low byte.
    ControlWord = $00

    ;; Not 0 for a unit with a second device for output.
    SplitsRemote = $01

    ;; The second device's number.
    OutputDevice = $02

    ;; The return address.
    Caller = $04

    ;; The list's address, in the data's banks.
    List = $FE

    ; Pull the return address and the list, which SOS finds through zero page.
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    sta List
    pla
    sta List+1
    lda XBytes+DataBase+1
    sta XBytes+List+1
    lda #<List
    sta DeviceRequestParameters::List
    lda #0
    sta DeviceRequestParameters::List+1

    ; The code is the control word's bits 2-9.
    pla
    sta ControlWord
    pla
    ror a
    tax
    lda ControlWord
    ror a
    tay
    txa
    ror a
    tya
    ror a
    sta DeviceRequestParameters::Code

    ; The remote line's output device, unless bit 0 is set.
    lda ControlWord
    ror a
    tay
    lda SplitsRemote
    beq Chosen
    bcs Chosen
    lda OutputDevice
    sta DeviceRequestParameters::Device

    ; Bit 1: status, or control.
    Chosen:
    tya
    ror a
    bcs Control
    jsr RequestStatus
    tax
    jmp Done

    ; Follow the console's keyboard mode, which says how many bytes a key gives (see ConsoleRead).
    Control:
    jsr RequestControl
    tax
    lda DeviceRequestParameters::Device
    cmp ConsoleDevice
    bne Done
    lda DeviceRequestParameters::Code
    cmp #CONSOLE_CONTROL_KEYBOARD_MODE
    bne Done
    ldy #0
    lda (List),y
    sta KeyboardMode
    lda #0
    sta HasModifiers

    Done:
    lda Caller+1
    pha
    lda Caller
    pha
    rts
.endproc

;; Resets the device in <DeviceRequestParameters::Device>, with control code 0.
;; Out: X = the I/O result
.proc ResetDevice
    lda #CONTROL_RESET
    sta DeviceRequestParameters::Code
    lda NoListAddress
    sta DeviceRequestParameters::List
    lda NoListAddress+1
    sta DeviceRequestParameters::List+1
    jsr RequestControl
    tax
    rts
.endproc

;; What <UNITSTATUS at StandardProcedures::UnitStatus> does for unit 0. A control word whose low byte is 0 gives the
;; SOS device number of each unit, a byte each: units 1 to 20, then 128 to 147. 1 sets the console's modes again and
;; clears the screen.
;; In: Stack = under the return address: the list's address, then the control word
;; Out: X = the I/O result, <IO_BAD_REQUEST> for any other low byte
.proc DeviceTable

    ;; The return address.
    Caller = $04

    ;; The list's address, in the data's banks.
    List = $FE

    ; Pull the return address, the list and the control word.
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    sta List
    pla
    sta List+1
    lda XBytes+DataBase+1
    sta XBytes+List+1
    pla
    tax
    pla
    txa
    bne NotTable

    ; Units 1 and 2: the console.
    ldy #0
    lda ConsoleDevice
    sta (List),y
    iny
    sta (List),y

    ; Units 3 to 8: the graphics screen, two disks, the printer and the remote line.
    iny
    lda GraphicsDevice
    sta (List),y
    iny
    lda DiskDevices
    sta (List),y
    iny
    lda DiskDevices+1
    sta (List),y
    iny
    lda PrinterDevice
    sta (List),y
    iny
    lda RemoteInDevice
    sta (List),y
    iny
    lda RemoteOutDevice
    sta (List),y

    ; Units 9 to 12: the other disks.
    iny
    ldx #2
    NextDisk:
    lda DiskDevices,x
    sta (List),y
    iny
    inx
    cpx #MAX_DISKS
    bne NextDisk

    ; Units 13 to 20: none.
    ldx #8
    lda #0
    NextUnused:
    sta (List),y
    iny
    dex
    bne NextUnused

    ; Units 128 to 147: the attached devices. X is 0.
    NextAttached:
    lda AttachedDevices,x
    sta (List),y
    iny
    inx
    cpx #MAX_ATTACHED
    bne NextAttached
    ldx #IO_OK
    beq Done

    ; 1: the console's modes and screen.
    NotTable:
    cmp #1
    beq Reset
    ldx #IO_BAD_REQUEST
    bne Done
    Reset:
    jsr SetConsoleModes
    jsr ClearConsole
    ldx #IO_OK

    Done:
    lda Caller+1
    pha
    lda Caller
    pha
    rts
.endproc
