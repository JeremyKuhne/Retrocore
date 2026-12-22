; retrocore: style=strict
;; VOLUMES.INV: an invokable module of Business BASIC's that lists SOS's devices, one at a call.
;;
;; `PERFORM INITVOLUMES` starts at the first device, and each `PERFORM GETVOLUMES(@A$)` makes `A$` a line about the
;; next (<Line>): a block device's name, its volume's and the free blocks, or a character device's name and whether it
;; is open. After the last device an OUT OF DATA error ends the statement, and the next call starts again. Apple's disk
;; has the program VOLUMES, and VOLUMES.DOC, which describes the module. They spell the names out; the file has
;; their first 8 characters, which are all BASIC compares.
;;
;; The names in this file's `Also:` sections are the ones Apple's code file keeps to link the two procedures; the rest
;; are ours.

.include "ModuleCalls.asm"

;; The size of a device's or a volume's name: its length, and 15 characters.
NAME_SIZE = 16

;; The line <GetVolumes> makes, 56 characters.
.struct Line
    DEVICE .res 14                          ;; the device's name
    SPACE .res 1
    ;; The volume's name, or for a character device what it is doing. <GetVolumes::NoVolume>'s text starts a character
    ;; before it.
    VOLUME .res 15
    .res 2
    FREE .res 6                             ;; the free blocks
    LABEL .res 18                           ;; "BLOCKS FREE", after a space
.endstruct

;; `PERFORM INITVOLUMES`: starts again at the first device, with an empty line.
;; Also: INITVOLU (BBINV)
.proc InitVolumes
    lda #1
    sta CurrentDevice

    ;; Fills the line with spaces.
    ;; Uses: A, X
    ;; Keeps: Y
    ;; Also: CLRBUF (BBINV)
    ClearLine:
    ldx #.sizeof(Line)
    lda #' '

    ;; Clears the next character, from one past the line's end down.
    ClearNext:
    sta Text,X
    dex
    bpl ClearNext
    rts

    ;; The number of the device the next call describes.
    ;; Also: CURDEVNU (BBINV)
    CurrentDevice:
    .byte 0

    ;; <Text>'s address as a pointer in the bank.
    ;; Also: BUFPNTR (BBINV)
    TextAddress:
    BankPointer Text

    ;; The line, and one character more, which <ClearNext> clears.
    ;; Also: BUFFER (BBINV)
    Text:
    .res .sizeof(Line)+1
    EndProcedure 3
.endproc

;; `PERFORM GETVOLUMES(@A$)`: makes a string variable the line about the next device.
;;
;; A number SOS has no device for is skipped. A block device's line has its volume's name and free blocks, with the
;; zeros before the first other digit as spaces (all of them when nothing is free), or that it has no directory; any
;; other's says whether it is open. Only the device types <GetVolumes::DEVICE_TYPE_C1> and
;; <GetVolumes::DEVICE_TYPE_DISK_III> are taken as block devices, so a ProFile, whose type is $D1, is described as a
;; character device, and never as closed: its driver has no such error as <SOS_ERROR_NOT_OPEN>.
;; In: ReferencePointersXByte = the variable's bank; its address is on the stack
;; Errors: <ERROR_OUT_OF_DATA> = no more devices
;; Also: GETVOLUM (BBINV)
.proc GetVolumes
    pla
    sta ReturnAddress
    pla
    sta ReturnAddress+1
    pla
    sta AssignedVariable
    pla
    sta AssignedVariable+1
    lda ReferencePointersXByte
    sta AssignedVariableXByte
    lda ReturnAddress+1
    pha
    lda ReturnAddress
    pha

    ;; Asks SOS about the device at <InitVolumes::CurrentDevice>.
    NextDevice:
    jsr InitVolumes::ClearLine
    lda InitVolumes::CurrentDevice
    jsr CheckDevice
    sta InformationDevice
    sta StatusDevice
    brk
    .byte SOS_DEVICE_INFORMATION
    .word InformationList
    beq CheckType
    inc InitVolumes::CurrentDevice          ; no such device
    jmp NextDevice

    ;; Goes by the device's type.
    CheckType:
    lda DeviceType
    cmp #DEVICE_TYPE_C1
    beq BlockDevice
    cmp #DEVICE_TYPE_DISK_III
    beq BlockDevice
    jmp CharacterDevice

    ;; Puts a block device's name in the line.
    BlockDevice:
    ldy DeviceName

    ;; Copies the name's next character, from its last down.
    CopyDeviceName:
    lda DeviceName,Y
    sta InitVolumes::Text+Line::DEVICE-1,Y
    dey
    bne CopyDeviceName
    brk
    .byte SOS_VOLUME
    .word VolumeList
    bne NoVolume
    ldy VolumeName

    ;; Copies the volume's name, from its last character down.
    CopyVolumeName:
    lda VolumeName,Y
    sta InitVolumes::Text+Line::VOLUME-1,Y
    dey
    bne CopyVolumeName
    jsr FormatFreeBlocks
    ldy #0

    ;; Copies the next digit of the free blocks, a zero before the first other digit as a space.
    CopyDigit:
    lda Digits,Y
    cmp #'0'
    beq CheckLeadingZero
    inc DigitSeen
    jmp StoreDigit

    ;; A zero: a space unless a digit came before it.
    CheckLeadingZero:
    pha
    lda DigitSeen
    beq LeadingZero
    pla
    bne StoreDigit                          ; always

    ;; Makes a leading zero a space.
    LeadingZero:
    pla
    lda #' '

    ;; Stores the digit, or the space.
    StoreDigit:
    sta InitVolumes::Text+Line::FREE,Y
    iny
    cpy #DIGIT_COUNT
    bcc CopyDigit
    ldy #TEXT_SIZE-1

    ;; Copies the label after the free blocks.
    CopyLabel:
    lda FreeText,Y
    sta InitVolumes::Text+Line::LABEL,Y
    dey
    bpl CopyLabel

    ;; Moves on to the next device and gives the line to the variable.
    Finish:
    lda #0
    sta DigitSeen
    inc InitVolumes::CurrentDevice
    jsr AssignLine
    rts

    ;; A block device SOS finds no volume in: says so.
    NoVolume:
    ldy #TEXT_SIZE-1

    ;; Copies the text's next character, from its last down.
    CopyNoDirectory:
    lda NoDirectoryText,Y
    sta InitVolumes::Text+Line::SPACE,Y
    dey
    bpl CopyNoDirectory
    jmp Finish

    ;; Makes <FreeBlocks> six digits in <Digits>, by way of a decimal number. It leaves <FreeBlocks> zero.
    ;; Uses: A, X, Y
    FormatFreeBlocks:
    ldx #0
    stx Decimal
    stx Decimal+1
    stx Decimal+2
    ldy #16-1

    ;; Doubles the decimal number and adds the free blocks' next bit, the top one first.
    NextBit:
    asl FreeBlocks
    rol FreeBlocks+1
    sed
    ldx #DECIMAL_SIZE-1

    ;; Doubles the decimal number's next byte, from the last up.
    DoubleByte:
    lda Decimal,X
    adc Decimal,X
    sta Decimal,X
    dex
    bpl DoubleByte
    cld
    dey
    bpl NextBit
    ldx #DECIMAL_SIZE-1
    ldy #DIGIT_COUNT-1

    ;; Makes a byte two digits, from the last byte up.
    SplitByte:
    lda Decimal,X
    pha
    and #$0F
    ora #'0'
    sta Digits,Y
    dey
    pla
    lsr
    lsr
    lsr
    lsr
    and #$0F
    ora #'0'
    sta Digits,Y
    dey
    dex
    bpl SplitByte
    rts

    ;; Makes the line a string and assigns it to the variable at <AssignedVariable>.
    ;; Uses: A, X, Y
    AssignLine:
    lda InitVolumes::TextAddress
    sta StringPointer
    lda InitVolumes::TextAddress+1
    sta StringPointer+1
    lda BankRegister                        ; this bank, as an X-byte
    and #BANK_NUMBER
    ora #X_BYTE_ON
    sta StringPointerXByte
    ldy #.sizeof(Line)
    lda #ROUTINE_COPY_TEXT
    sta ModuleRoutineNumber
    jsr ModuleCallJump
    lda #ROUTINE_ASSIGN_STRING
    sta ModuleRoutineNumber
    jsr ModuleCallJump
    rts

    ;; Checks a device number against <DEVICE_LIMIT>. From there, it goes back to the first device and ends
    ;; the statement with OUT OF DATA.
    ;; In: A = the number
    ;; Out: A = the number
    ;; Errors: <ERROR_OUT_OF_DATA> = no more devices
    ;; Keeps: X, Y
    CheckDevice:
    cmp #DEVICE_LIMIT
    bcs NoMoreDevices
    rts

    ;; Ends the statement with OUT OF DATA.
    NoMoreDevices:
    lda #1
    sta InitVolumes::CurrentDevice
    ldx #ERROR_OUT_OF_DATA
    lda #ROUTINE_REPORT_ERROR
    sta ModuleRoutineNumber
    jmp ModuleCallJump

    ;; Puts a character device's name in the line, with whether it is open: the error from its status request 0 tells.
    CharacterDevice:
    ldy DeviceName

    ;; Copies the name's next character, from its last down.
    CopyCharacterName:
    lda DeviceName,Y
    sta InitVolumes::Text+Line::DEVICE-1,Y
    dey
    bne CopyCharacterName
    ldy #TEXT_SIZE-1

    ;; Copies the closed device's text, which another then replaces unless the device is closed.
    CopyClosed:
    lda ClosedText,Y
    sta InitVolumes::Text+Line::VOLUME,Y
    dey
    bpl CopyClosed
    brk
    .byte SOS_DEVICE_STATUS
    .word StatusList
    cmp #SOS_ERROR_NOT_OPEN
    bne CheckMissing
    jmp Finish

    ;; Tells a device that is not there from an open one.
    CheckMissing:
    cmp #SOS_ERROR_NO_DRIVE
    bne DeviceOpen
    ldy #TEXT_SIZE-1

    ;; Copies the missing device's text.
    CopyMissing:
    lda MissingText,Y
    sta InitVolumes::Text+Line::VOLUME,Y
    dey
    bpl CopyMissing
    jmp Finish

    ;; An open device, or any other error.
    DeviceOpen:
    ldy #TEXT_SIZE-1

    ;; Copies the open device's text.
    CopyOpen:
    lda OpenText,Y
    sta InitVolumes::Text+Line::VOLUME,Y
    dey
    bpl CopyOpen
    jmp Finish

    ;; One of the two device types taken as a block device's.
    DEVICE_TYPE_C1 = $C1

    ;; The device type of the built-in disk drives.
    DEVICE_TYPE_DISK_III = $E1

    ;; The first device number that is refused. SOS can have a device 24, which is never described.
    DEVICE_LIMIT = 24

    ;; The size of each of the texts.
    TEXT_SIZE = 16

    ;; The digits of the free blocks.
    DIGIT_COUNT = 6

    ;; The bytes of the free blocks as a decimal number.
    DECIMAL_SIZE = DIGIT_COUNT/2

    ;; The bytes `D_INFO` is asked for: slot, unit, type, subtype, a spare byte, blocks and manufacturer, two each, and
    ;; half the version.
    INFORMATION_SIZE = 10

    ;; `D_INFO`'s parameters: the device, where its name goes, where what it is goes, and how much of that.
    InformationList:
    .byte 4

    ;; The device number in <InformationList>.
    InformationDevice:
    .byte 0
    .word DeviceName, DeviceInformation
    .byte INFORMATION_SIZE

    ;; `VOLUME`'s parameters: the device's name, where the volume's name goes, and its sizes.
    VolumeList:
    .byte 4
    .word DeviceName, VolumeName

    ;; The volume's size in blocks.
    TotalBlocks:
    .res 2

    ;; The volume's free blocks.
    FreeBlocks:
    .res 2

    ;; The text for a block device without a volume.
    NoDirectoryText:
    .byte "  {No Directory}"

    ;; The label after the free blocks.
    FreeText:
    .byte " BLOCKS FREE    "

    ;; Whether a digit other than 0 has been copied.
    DigitSeen:
    .res 1

    ;; The free blocks as a decimal number, the top digits first.
    Decimal:
    .res DECIMAL_SIZE

    ;; The free blocks' digits.
    Digits:
    .res DIGIT_COUNT

    ;; Room for what the status request returns: a ProFile's returns a byte, a character device's nothing.
    StatusResult:
    .res 16

    ;; The device's name, after its length.
    DeviceName:
    .res NAME_SIZE

    ;; What `D_INFO` tells of the device: its slot and unit, then its type.
    DeviceInformation:
    .res 2

    ;; The device's type.
    DeviceType:
    .res 14

    ;; The volume's name, after its length.
    VolumeName:
    .res NAME_SIZE

    ;; Where to return to.
    ReturnAddress:
    .res 2

    ;; `D_STATUS`'s parameters: the device, request 0, and where the status goes.
    StatusList:
    .byte 3

    ;; The device number in <StatusList>.
    StatusDevice:
    .byte 0
    .byte 0
    .word StatusResult

    ;; The text for an open device.
    OpenText:
    .byte "Device Open     "

    ;; The text for a closed device.
    ClosedText:
    .byte "Device Closed   "

    ;; The text for a device that is not there.
    MissingText:
    .byte "Device Not Found"
    EndProcedure 67
.endproc

;; The procedure dictionary.
Dictionary:
    ProcedureEntry GetVolumes
    ProcedureEntry InitVolumes
    EndDictionary 2

;; The linker records, which are not part of the code.
LinkerRecords:
    ProcedureRecord "INITVOLU", 1, 0
    ProcedureRecord "GETVOLUM", 2, 1
