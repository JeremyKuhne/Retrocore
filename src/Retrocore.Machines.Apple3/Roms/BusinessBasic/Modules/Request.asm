; retrocore: style=strict
;; REQUEST.INV: an invokable module of Business BASIC's that makes SOS's device requests, and reads and writes files by
;; the array.
;;
;; `PERFORM CONTROL(%REQUEST,@LIST$) NAME$` and `PERFORM STATUS(%REQUEST,@LIST$) NAME$` make a control or a status
;; request of the device `NAME$` names, `PERFORM DEVINFO(@INFO$) NAME$` tells what the device is, and
;; `PERFORM FILREAD(%FILE,@ARRAY$,%BYTES,@COUNT%)` and `PERFORM FILWRITE(%FILE,@ARRAY$,%BYTES)` read and write an array
;; in a file a program has opened. Apple's disk has REQUEST.DOC, a program that describes the module.
;;
;; The names in this file's `Also:` sections are the ones Apple's code file keeps to link the procedures; the rest are
;; ours.

.include "ModuleCalls.asm"

;; The bytes SOS's information call gives of a device: slot, unit, type, subtype, a spare byte, then blocks,
;; manufacturer and version, two bytes each.
INFORMATION_SIZE = 11

;; What makes NEWLINE's reads stop at its character.
NEWLINE_ON = $80

;; `PERFORM CONTROL(%REQUEST,@LIST$) NAME$`: makes a control request of a device, with the string as its parameters.
;; In: ReferencePointersXByte = the bank of `LIST$`'s variable; its address and the request are on the stack
;; Errors: <ERROR_TYPE_MISMATCH> = a name that isn't a string; and SOS's
;; Also: CONTROL (BBINV)
.proc DeviceControl
    jmp Start

    ;; Where the procedure returns to, for <DeviceInformation::GetParameters>.
    ;; Also: RETADR (BBINV)
    ProcedureReturn:
    .res 2

    ;; Where <DeviceInformation::GetParameters> returns to.
    ;; Also: RETURN (BBINV)
    ReturnAddress:
    .res 2

    ;; The request's number, for <DeviceInformation::GetParameters>.
    ;; Also: REQNUM (BBINV)
    RequestNumber:
    .res 1

    ;; Gets the arguments and makes the request.
    Start:
    ldx #0
    jsr DeviceInformation::GetParameters
    sta ControlDevice
    stx ControlRequest
    brk
    .byte SOS_DEVICE_CONTROL
    .word ControlList
    bne ToError
    rts

    ;; Ends the statement with the SOS error.
    ToError:
    jmp DeviceInformation::EndWithError

    ;; `D_CONTROL`'s parameters: the device, the request, and where the string is.
    ControlList:
    .byte 3

    ;; The device number in <ControlList>.
    ControlDevice:
    .byte 0

    ;; The request in <ControlList>.
    ControlRequest:
    .byte 0
    .word Pointer1

    ;; Where the procedures build and copy their strings. The first byte is the length <DeviceInformation::CopyString>
    ;; gives a string, or the first of a device's information; <DeviceStatus> leaves it, and starts at the second.
    ;; Also: BUF (BBINV)
    Buffer:
    .res 1

    ;; The string's characters.
    BufferText:
    .res 255
    EndProcedure 6
.endproc

;; `PERFORM STATUS(%REQUEST,@LIST$) NAME$`: makes a string variable the 255 bytes a device's status request gives.
;;
;; The bytes past the ones the device gives are what was in the buffer, the string's old characters at first.
;; In: ReferencePointersXByte = the bank of `LIST$`'s variable; its address and the request are on the stack
;; Errors: <ERROR_TYPE_MISMATCH> = a name that isn't a string; and SOS's
;; Also: STATUS (BBINV)
.proc DeviceStatus
    ldx #0
    jsr DeviceInformation::GetParameters
    sta StatusDevice
    stx StatusRequest
    lda BufferAddress                       ; SOS stores the status after the length
    clc
    adc #<(DeviceControl::BufferText-DeviceControl::Buffer)
    sta StringPointer
    lda BufferAddress+1
    adc #>(DeviceControl::BufferText-DeviceControl::Buffer)
    sta StringPointer+1
    lda BankRegister                        ; this bank, as an X-byte
    and #BANK_NUMBER
    ora #X_BYTE_ON
    sta StringPointerXByte
    brk
    .byte SOS_DEVICE_STATUS
    .word StatusList
    bne ToError
    ldy #255

    ;; Assigns the Y characters at <StringPointer> to the variable at <AssignedVariable>.
    ;; In: Y = the length
    ;; Also: BLDSTRN (BBINV)
    AssignText:
    lda #ROUTINE_COPY_TEXT
    sta ModuleRoutineNumber
    jsr ModuleCallJump
    lda #ROUTINE_ASSIGN_STRING
    sta ModuleRoutineNumber
    jmp ModuleCallJump

    ;; Ends the statement with the SOS error.
    ToError:
    jmp DeviceInformation::EndWithError

    ;; `D_STATUS`'s parameters: the device, the request, and where the status goes.
    StatusList:
    .byte 3

    ;; The device number in <StatusList>.
    StatusDevice:
    .byte 0

    ;; The request in <StatusList>.
    StatusRequest:
    .byte 0
    .word StringPointer

    ;; <DeviceControl::Buffer>'s address as a pointer in the bank.
    ;; Also: BUFPNT (BBINV)
    BufferAddress:
    BankPointer DeviceControl::Buffer
    EndProcedure 8
.endproc

;; `PERFORM DEVINFO(@INFO$) NAME$`: makes a string variable the <INFORMATION_SIZE> bytes SOS's information call gives
;; of a device.
;; In: ReferencePointersXByte = the bank of `INFO$`'s variable; its address is on the stack
;; Errors: <ERROR_TYPE_MISMATCH> = a name that isn't a string; and SOS's
;; Also: DEVINFO (BBINV)
.proc DeviceInformation
    ldx #1
    jsr GetParameters
    sta InformationDevice
    lda #INFORMATION_SIZE
    sta InformationLength
    ; The information goes first in the buffer, and the device's name after it.
    lda DeviceStatus::BufferAddress
    sta StringPointer
    clc
    adc #INFORMATION_SIZE
    sta Pointer1
    lda DeviceStatus::BufferAddress+1
    sta StringPointer+1
    adc #0
    sta Pointer1+1
    lda BankRegister                        ; this bank, as an X-byte
    and #BANK_NUMBER
    ora #X_BYTE_ON
    sta Pointer1XByte
    sta StringPointerXByte
    brk
    .byte SOS_DEVICE_INFORMATION
    .word InformationList
    bne EndWithError
    ldy #INFORMATION_SIZE
    jmp DeviceStatus::AssignText

    ;; The information call's parameters: the device, where its name goes, where the information goes, and how much of
    ;; it.
    InformationList:
    .byte 4

    ;; The device number in <InformationList>.
    InformationDevice:
    .byte 0
    .word Pointer1, StringPointer

    ;; The length in <InformationList>.
    InformationLength:
    .byte 0

    ;; Ends the statement with the SOS error in A.
    ;; Also: ERROR (BBINV)
    EndWithError:
    ldy #ROUTINE_REPORT_SOS_ERROR
    sty ModuleRoutineNumber
    jsr ModuleCallJump                      ; doesn't return

    ;; Gets a procedure's arguments off the stack, and the device's name from the statement's text, after them.
    ;;
    ;; The device's name goes in the buffer for SOS, and then the variable's string does.
    ;; In: X = 0 for a variable and a request before it, 1 for a variable alone; bit 7 set would mean neither, which
    ;;   no procedure asks for
    ;; Out: A = the device's number, X = the request (the last one, with none), AssignedVariable = the variable,
    ;;   Pointer1 = the variable's string, each with its X-byte
    ;; Errors: <ERROR_TYPE_MISMATCH> = a name that isn't a string; and SOS's
    ;; Also: GETPARMS (BBINV)
    GetParameters:
    pla
    sta DeviceControl::ReturnAddress
    pla
    sta DeviceControl::ReturnAddress+1
    pla
    sta DeviceControl::ProcedureReturn
    pla
    sta DeviceControl::ProcedureReturn+1
    txa
    bmi CheckRequest
    pla
    sta AssignedVariable
    pla
    sta AssignedVariable+1
    lda ReferencePointersXByte
    sta AssignedVariableXByte

    ;; Gets the request, when there is one.
    CheckRequest:
    txa
    bne PutBack
    pla
    sta DeviceControl::RequestNumber
    pla                                     ; the high byte is ignored

    ;; Puts the return addresses back, then gets the device's number.
    PutBack:
    lda DeviceControl::ProcedureReturn+1
    pha
    lda DeviceControl::ProcedureReturn
    pha
    lda DeviceControl::ReturnAddress+1
    pha
    lda DeviceControl::ReturnAddress
    pha
    lda #VALUE_TYPE_STRING
    sta ValueType
    lda #ROUTINE_EVALUATE
    sta ModuleRoutineNumber
    jsr ModuleCallJump
    lda FacMantissa3                        ; the string's descriptor
    sta Pointer1
    lda FacMantissa3+1
    sta Pointer1+1
    lda FacMantissa3XByte
    sta Pointer1XByte
    jsr CopyString
    lda #ROUTINE_FREE_STRING
    sta ModuleRoutineNumber
    jsr ModuleCallJump
    brk
    .byte SOS_GET_DEVICE_NUMBER
    .word NumberList
    bne EndWithError
    lda AssignedVariable
    sta Pointer1
    lda AssignedVariable+1
    sta Pointer1+1
    lda AssignedVariableXByte
    sta Pointer1XByte
    jsr CopyString
    lda DeviceNumber
    ldx DeviceControl::RequestNumber
    rts

    ;; Copies a string to <DeviceControl::Buffer>, after its length.
    ;; In: Pointer1 = the string's descriptor, with its X-byte
    ;; Out: Pointer1 = its characters
    ;; Uses: A, X, Y
    ;; Also: MOVESTR (BBINV)
    CopyString:
    lda #ROUTINE_FIND_STRING
    sta ModuleRoutineNumber
    jsr ModuleCallJump
    tay
    sta DeviceControl::Buffer
    beq CopyDone

    ;; Copies the next character, from the last down.
    CopyCharacter:
    dey
    lda (Pointer1),Y
    sta DeviceControl::BufferText,Y
    tya
    bne CopyCharacter

    ;; Returns.
    CopyDone:
    rts

    ;; `GET_DEV_NUM`'s parameters: the device's name, and where its number goes.
    NumberList:
    .byte 2
    .word DeviceControl::Buffer

    ;; The device's number.
    DeviceNumber:
    .byte 0
    EndProcedure 24
.endproc

;; `PERFORM FILREAD(%FILE,@ARRAY$,%BYTES,@COUNT%)`: reads bytes from a file into an array, and sets an integer variable
;; to how many it read.
;;
;; A carriage return doesn't end the read, though BASIC's own reads from a text file end at one. Afterwards reads from
;; the file end at one even when it is a data file, which BASIC had opened without that.
;; In: ReferencePointersXByte = the bank of `ARRAY$`'s variable, ReferencePointers+2 = `COUNT%`'s variable, with its
;;   X-byte; the arguments are on the stack
;; Errors: <ERROR_BAD_SUBSCRIPT> = the array too small, <ERROR_TYPE_MISMATCH> = an array of strings,
;;   <ERROR_ILLEGAL_QUANTITY> = no such file number; and SOS's, the end of the file's among them
;; Also: FILREAD (BBINV)
.proc FileRead
    pla
    sta ReturnAddress
    pla
    sta ReturnAddress+1
    pla                                     ; COUNT%'s address, which ReferencePointers has too
    pla
    pla
    sta ReadCount
    sta FacMantissa3
    pla
    sta ReadCount+1
    sta FacMantissa3+1
    jsr FindArray
    jsr GetReference
    sta ReadReference
    sta NewlineReference
    lda #0
    jsr SetNewline
    brk
    .byte SOS_READ
    .word ReadList
    pha
    lda #NEWLINE_ON
    jsr SetNewline
    pla
    beq SetCount
    jmp DeviceInformation::EndWithError

    ;; Sets the variable to the bytes read, high byte first, and returns.
    SetCount:
    ldy #1
    lda BytesRead
    sta (ReferencePointers+2),Y
    dey
    lda BytesRead+1
    sta (ReferencePointers+2),Y
    lda ReturnAddress+1
    pha
    lda ReturnAddress
    pha
    rts

    ;; `READ`'s parameters: the file, where the bytes go, how many to read and how many it read.
    ReadList:
    .byte 4

    ;; The file's reference number in <ReadList>.
    ReadReference:
    .byte 0
    .word SourceStart

    ;; The bytes to read.
    ReadCount:
    .word 0

    ;; The bytes read.
    BytesRead:
    .word 0

    ;; Where <GetReference> returns to.
    HelperReturn:
    .res 2

    ;; Where the procedure returns to.
    ReturnAddress:
    .res 2

    ;; Makes reads from the file stop at a carriage return, or not.
    ;; In: A = <NEWLINE_ON>, or 0
    SetNewline:
    sta NewlineMask
    brk
    .byte SOS_NEWLINE
    .word NewlineList
    rts

    ;; `NEWLINE`'s parameters: the file, whether reads stop, and the character they stop at.
    NewlineList:
    .byte 3

    ;; The file's reference number in <NewlineList>.
    NewlineReference:
    .byte 0

    ;; Whether reads stop.
    NewlineMask:
    .byte 0
    .byte $0D

    ;; Finds the array whose name is the string in the variable on the stack, and checks its size.
    ;;
    ;; The variable's address is under the return address, and is dropped.
    ;; In: ReferencePointersXByte = the variable's bank, FacMantissa3 = the bytes the array must have, low first
    ;; Out: SourceStart = the array's first element (<SourceStartXByte> its bank)
    ;; Errors: <ERROR_BAD_SUBSCRIPT> = the array too small, <ERROR_TYPE_MISMATCH> = an array of strings
    ;; Also: DOARRAY (BBINV)
    FindArray:
    pla
    tax
    pla
    tay
    pla
    sta Pointer1
    pla
    sta Pointer1+1
    lda ReferencePointersXByte
    sta Pointer1XByte
    tya
    pha
    txa
    pha
    lda #ROUTINE_FIND_STRING
    sta ModuleRoutineNumber
    jsr ModuleCallJump
    tay
    lda #':'                                ; BASIC stops reading at it
    sta DeviceControl::Buffer,Y

    ;; Copies the name, from its last character down.
    CopyName:
    dey
    lda (Pointer1),Y
    sta DeviceControl::Buffer,Y
    tya
    bne CopyName

    ; Have BASIC read the name.
    lda TextPointer
    pha
    lda TextPointer+1
    pha
    lda TextPointerXByte
    pha
    lda DeviceStatus::BufferAddress
    sta TextPointer
    lda DeviceStatus::BufferAddress+1
    sta TextPointer+1
    lda BankRegister
    and #BANK_NUMBER
    ora #X_BYTE_ON
    sta TextPointerXByte
    lda #WHOLE_ARRAY
    sta SubscriptMode
    lda #ROUTINE_FIND_VARIABLE
    sta ModuleRoutineNumber
    jsr ModuleCallJump
    pla
    sta TextPointerXByte
    pla
    sta TextPointer+1
    pla
    sta TextPointer
    ldy #0
    sty SubscriptMode
    lda (SourceStart),Y                     ; the entry's size
    sta Pointer1
    iny
    lda (SourceStart),Y
    sta Pointer1+1
    iny

    ;; Passes the array's name, to its type. An array of bytes has another type, which this doesn't stop at.
    PassName:
    lda (SourceStart),Y
    iny
    cmp #0                                  ; a real
    beq PassSubscripts
    cmp #$40                                ; a long integer
    beq PassSubscripts
    cmp #$80                                ; an integer
    beq PassSubscripts
    cmp #$FF                                ; a string
    bne PassName
    jmp StringArray

    ;; Passes the count of subscripts and their sizes, two bytes each, to the first element.
    PassSubscripts:
    lda (SourceStart),Y
    iny
    asl
    sty EntryOffset
    clc
    adc EntryOffset
    clc
    adc SourceStart
    sta SourceStart
    bcc CheckSize
    inc SourceStart+1

    ;; Checks that what is left of the entry is enough. The subscripts' sizes are counted too, so an array too small
    ;; by up to 2 bytes for each subscript is taken, and the bytes past its end are read or written.
    CheckSize:
    tya
    eor #$FF
    sec
    adc Pointer1
    sta Pointer1
    bcs *+4
    dec Pointer1+1
    cmp FacMantissa3
    lda Pointer1+1
    sbc FacMantissa3+1
    bcc TooSmall
    rts

    ;; Ends the statement with `TYPE MISMATCH`.
    StringArray:
    ldx #ERROR_TYPE_MISMATCH
    bne ToError                             ; always

    ;; Ends the statement with ILLEGAL QUANTITY, for a file number.
    BadFile:
    ldx #ERROR_ILLEGAL_QUANTITY

    ;; Goes on to end the statement with error X.
    ToError:
    bne EndWithError                        ; always

    ;; Ends the statement with BAD SUBSCRIPT.
    TooSmall:
    ldx #ERROR_BAD_SUBSCRIPT

    ;; Ends the statement with error X.
    EndWithError:
    lda #ROUTINE_REPORT_ERROR
    sta ModuleRoutineNumber
    jsr ModuleCallJump                      ; doesn't return

    ;; Gets SOS's reference number for the file whose number, 1 to 10, is on the stack.
    ;;
    ;; The file number is under the return address, and is dropped. A file that isn't open is left for SOS to refuse.
    ;; Out: A = the reference number
    ;; Errors: <ERROR_ILLEGAL_QUANTITY> = no such file number
    ;; Uses: A, Y
    ;; Keeps: X
    ;; Also: GETRFNM (BBINV)
    GetReference:
    pla
    sta HelperReturn
    pla
    sta HelperReturn+1
    pla
    sec
    sbc #1
    cmp #FILE_COUNT
    bcs BadFile
    sta EntryOffset
    ldy #FILE_CONTROL_BLOCK_SIZE-1

    ;; Adds the number again, to multiply it by the control block's size. The carry is clear all through.
    AddBlock:
    adc EntryOffset
    dey
    bne AddBlock
    tay
    pla                                     ; the high byte
    bne BadFile
    lda HelperReturn+1
    pha
    lda HelperReturn
    pha
    lda FileControlBlocks,Y
    rts

    ;; The files a program can have open.
    FILE_COUNT = 10

    ;; Where the subscripts' sizes start in the array's entry, for the sum that passes them; and the file's number less
    ;; 1.
    EntryOffset = ForVariableType
    EndProcedure 27
.endproc

;; `PERFORM FILWRITE(%FILE,@ARRAY$,%BYTES)`: writes bytes from an array to a file.
;; In: ReferencePointersXByte = the bank of `ARRAY$`'s variable; the arguments are on the stack
;; Errors: <ERROR_BAD_SUBSCRIPT> = the array too small, <ERROR_TYPE_MISMATCH> = an array of strings,
;;   <ERROR_ILLEGAL_QUANTITY> = no such file number; and SOS's
;; Also: FILWRITE (BBINV)
.proc FileWrite
    pla
    sta ReturnAddress
    pla
    sta ReturnAddress+1
    pla
    sta WriteCount
    sta FacMantissa3
    pla
    sta WriteCount+1
    sta FacMantissa3+1
    jsr FileRead::FindArray
    jsr FileRead::GetReference
    sta WriteReference
    brk
    .byte SOS_WRITE
    .word WriteList
    beq Return
    jmp DeviceInformation::EndWithError

    ;; Returns.
    Return:
    lda ReturnAddress+1
    pha
    lda ReturnAddress
    pha
    rts

    ;; `WRITE`'s parameters: the file, where the bytes are, and how many.
    WriteList:
    .byte 3

    ;; The file's reference number in <WriteList>.
    WriteReference:
    .byte 0
    .word SourceStart

    ;; The bytes to write.
    WriteCount:
    .word 0

    ;; Where to return to.
    ReturnAddress:
    .res 2
    EndProcedure 11
.endproc

;; The procedure dictionary.
Dictionary:
    ProcedureEntry FileWrite
    ProcedureEntry FileRead
    ProcedureEntry DeviceInformation
    ProcedureEntry DeviceStatus
    ProcedureEntry DeviceControl
    EndDictionary 5

;; The linker records, which are not part of the code.
LinkerRecords:
    ProcedureRecord "CONTROL ", 1, 2
    ProcedureRecord "STATUS  ", 2, 2
    ProcedureRecord "DEVINFO ", 3, 1
    ProcedureRecord "FILREAD ", 4, 4
    ProcedureRecord "FILWRITE", 5, 3
