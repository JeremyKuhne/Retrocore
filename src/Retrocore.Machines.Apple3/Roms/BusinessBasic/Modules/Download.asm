; retrocore: style=strict
;; DOWNLOAD.INV: an invokable module of Business BASIC's that loads a character set from a file and shows it.
;;
;; `PERFORM GETFONT(@NAME$,@ARRAY$)` reads a font file into an array, and `PERFORM LOADFONT(@ARRAY$)` makes the array
;; the console's character set. `NAME$` is the file's name in quotes, as `OPEN` takes it, and `ARRAY$` the array's name,
;; such as `A%`, which needs 512 integers and must have had its `DIM`. Apple's disk has the program DOWNLOAD, and
;; DOWNLOAD.DOC, which describes the module.
;;
;; The names in this file's `Also:` sections are the ones Apple's code file keeps to link the two procedures; the rest
;; are ours.

.include "ModuleCalls.asm"

;; The bytes of a character set: 8 for each of 128 characters.
FONT_SIZE = $0400

;; SOS's type of a font file.
FILE_TYPE_FONT = 7

;; The console's control request that takes a whole character set.
CONTROL_LOAD_FONT = $10

;; Points <TextPointer> at <GetFont::ArrayName>, in the module's bank.
.macro PointAtName
    lda GetFont::ArrayNameAddress
    sta TextPointer
    lda GetFont::ArrayNameAddress+1
    sta TextPointer+1
    lda BankRegister
    and #BANK_NUMBER
    ora #X_BYTE_ON
    sta TextPointerXByte
.endmacro

;; `PERFORM GETFONT(@NAME$,@ARRAY$)`: reads a font file into an array.
;;
;; BASIC reports a name that is not a file's, or a file of another type; an error in reading is ignored.
;; In: ReferencePointersXByte = the bank of `NAME$`'s variable, ReferencePointersXByte+2 = the bank of `ARRAY$`'s
;; Errors: <ERROR_BAD_SUBSCRIPT> = the array too small, <ERROR_TYPE_MISMATCH> = an array of strings
;; Also: GETFONT (BBINV)
.proc GetFont
    pla
    sta ReturnAddress
    pla
    sta ReturnAddress+1
    jsr FindFontArray
    lda SourceStart                         ; READ stores through the zero page
    sta FontPointer
    lda SourceStart+1
    sta FontPointer+1
    lda SourceStartXByte
    sta FontPointerXByte
    pla                                     ; NAME$'s string
    sta Pointer1
    pla
    sta Pointer1+1
    lda ReferencePointersXByte
    sta Pointer1XByte
    lda #ROUTINE_FIND_STRING
    sta ModuleRoutineNumber
    jsr ModuleCallJump

    ; Open the file, with BASIC reading its name from the string.
    lda TextPointer
    pha
    lda TextPointer+1
    pha
    lda TextPointerXByte
    pha
    lda Pointer1
    sta TextPointer
    lda Pointer1+1
    sta TextPointer+1
    lda Pointer1XByte
    sta TextPointerXByte
    lda #ROUTINE_OPEN_FILE
    sta ModuleRoutineNumber
    lda #OPEN_READ
    ldx #FILE_TYPE_FONT
    jsr ModuleCallJump
    sta ReadReference
    sta CloseReference
    pla
    sta TextPointerXByte
    pla
    sta TextPointer+1
    pla
    sta TextPointer
    brk
    .byte SOS_READ
    .word ReadList
    brk
    .byte SOS_CLOSE
    .word CloseList
    lda ReturnAddress+1
    pha
    lda ReturnAddress
    pha
    rts

    ;; Where READ stores the font: the place of a third argument's address, which these procedures don't have.
    FontPointer = ReferencePointers+4

    ;; <FontPointer>'s X-byte.
    FontPointerXByte = FontPointer+X_BYTE_OFFSET

    ;; `READ`'s parameters: the file, where the font goes, how much to read and how much was.
    ReadList:
    .byte 4

    ;; The file's reference number in <ReadList>.
    ReadReference:
    .byte 0
    .word FontPointer, FONT_SIZE, 0

    ;; `CLOSE`'s parameters: the file.
    CloseList:
    .byte 1

    ;; The file's reference number in <CloseList>.
    CloseReference:
    .byte 1

    ;; Where to return to.
    ReturnAddress:
    .res 2

    ;; <ArrayName>'s address as a pointer in the bank.
    ArrayNameAddress:
    BankPointer ArrayName

    ;; The array's name, with a colon after it, where BASIC stops reading. A string of 255 characters puts the colon
    ;; over <FindArray>'s first instruction.
    ArrayName:
    .res 255

    ;; Finds the array whose name is the string in the variable on the stack, and checks its size.
    ;;
    ;; The variable's address is under the return address, and is dropped.
    ;; In: ReferencePointersXByte+2 = the variable's bank, FacMantissa3 = the bytes the array must have, low first
    ;; Out: SourceStart = the array's first element (<SourceStartXByte> its bank)
    ;; Errors: <ERROR_BAD_SUBSCRIPT> = the array too small, <ERROR_TYPE_MISMATCH> = an array of strings
    FindArray:
    pla
    tax
    pla
    tay
    pla
    sta Pointer1
    pla
    sta Pointer1+1
    lda ReferencePointersXByte+2
    sta Pointer1XByte
    tya
    pha
    txa
    pha
    lda #ROUTINE_FIND_STRING
    sta ModuleRoutineNumber
    jsr ModuleCallJump
    tay
    lda #':'

    sta ArrayName,Y

    ;; Copies the name, from its last character down.
    CopyName:
    dey
    lda (Pointer1),Y
    sta ArrayName,Y
    tya
    bne CopyName

    ; Have BASIC read the name, first as a simple variable's.
    lda TextPointer
    pha
    lda TextPointer+1
    pha
    lda TextPointerXByte
    pha
    PointAtName
    lda #0
    sta SubscriptMode
    lda #ROUTINE_FIND_VARIABLE
    sta ModuleRoutineNumber
    jsr ModuleCallJump

    ; Then as the array's.
    PointAtName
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
    ;; by up to 2 bytes for each subscript is taken, and READ stores past its end.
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

    ;; Ends the statement with BAD SUBSCRIPT.
    TooSmall:
    ldx #ERROR_BAD_SUBSCRIPT

    ;; Ends the statement with error X.
    ToError:
    lda #ROUTINE_REPORT_ERROR
    sta ModuleRoutineNumber
    jsr ModuleCallJump                      ; doesn't return

    ;; Finds the array for the font, as <FindArray> does.
    ;; In: ReferencePointersXByte+2 = the bank of the variable with the array's name
    ;; Out: SourceStart = the array's first element (<SourceStartXByte> its bank)
    ;; Also: DOARRAY2 (BBINV)
    FindFontArray:
    lda #<(FONT_SIZE)
    sta FacMantissa3
    lda #>(FONT_SIZE)
    sta FacMantissa3+1
    jmp FindArray

    ;; Where the subscripts' sizes start in the array's entry, for the sum that passes them.
    EntryOffset = ForVariableType
    EndProcedure 18
.endproc

;; `PERFORM LOADFONT(@ARRAY$)`: makes an array the console's character set.
;;
;; SOS's errors are ignored.
;; In: ReferencePointersXByte = the bank of `ARRAY$`'s variable
;; Errors: <ERROR_BAD_SUBSCRIPT> = the array too small, <ERROR_TYPE_MISMATCH> = an array of strings
;; Also: LOADFONT (BBINV)
.proc LoadFont
    pla
    sta ReturnAddress
    pla
    sta ReturnAddress+1
    lda ReferencePointersXByte              ; FindFontArray takes the second argument's bank
    sta ReferencePointersXByte+2
    jsr GetFont::FindFontArray
    brk
    .byte SOS_GET_DEVICE_NUMBER
    .word ConsoleList
    lda ConsoleNumber
    sta ControlDevice
    brk
    .byte SOS_DEVICE_CONTROL
    .word ControlList
    lda ReturnAddress+1
    pha
    lda ReturnAddress
    pha
    rts

    ;; `GET_DEV_NUM`'s parameters: the console's name, and where its number goes.
    ConsoleList:
    .byte 2
    .word ConsoleName

    ;; The console's device number.
    ConsoleNumber:
    .byte 0

    ;; The console's name, after its length.
    ConsoleName:
    .byte 8, ".CONSOLE"

    ;; `D_CONTROL`'s parameters: the device, the request, and where the font is.
    ControlList:
    .byte 3

    ;; The device number in <ControlList>.
    ControlDevice:
    .byte 0
    .byte CONTROL_LOAD_FONT
    .word SourceStart

    ;; Where to return to.
    ReturnAddress:
    .res 2
    EndProcedure 10
.endproc

;; The procedure dictionary.
Dictionary:
    ProcedureEntry LoadFont
    ProcedureEntry GetFont
    EndDictionary 2

;; The linker records, which are not part of the code.
LinkerRecords:
    ProcedureRecord "GETFONT ", 1, 2
    ProcedureRecord "LOADFONT", 2, 1
