; retrocore: style=strict

;; The reports of this ROM's errors.

;; Reports an error of this ROM's while a program runs, as the Spectrum's ROM does with its own. It doesn't return.
;; In: SP = where the address of the error's code is
.proc ReportError
    LD [IY+InterfaceFlags-ErrorNumber],0
    EI
    HALT                                ; waits for the keyboard's interrupt
    CALL CloseTemporaryChannels
    RES NEW_KEY,[IY+Flags-ErrorNumber]
    BIT PRINTER_USED,[IY+MoreFlags-ErrorNumber]
    JR Z,ReportCode
    CallMain MainRom::PrintBuffer
    ReportCode:
    POP HL
    LD A,[HL]                           ; A = the code
    LD [IY],A                           ; <ErrorNumber>, as with the errors of the Spectrum's ROM
    INC A
    PUSH AF
    LD HL,0
    LD [IY+AssignmentFlags-ErrorNumber],H
    LD [IY+ErrorPosition+1-ErrorNumber],H ; the line has no place for a `?`
    LD [FunctionArguments],HL
    INC L                               ; HL = 1
    LD [Streams+6],HL                   ; the keyboard's stream is as it was at the start
    CallMain MainRom::ClearAfterProgram
    RES INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    CallMain MainRom::ClearLowerScreen
    SET CLEAR_LOWER,[IY+ScreenFlags-ErrorNumber]
    RES MODE_CHANGED,[IY+ScreenFlags-ErrorNumber]

    ; The text follows its code, and the next one's code ends it.
    POP AF
    LD HL,ErrorTexts
    LD B,4                              ; more than the texts have
    CPIR
    NextCharacter:
    LD A,[HL]
    CP ' '
    JR C,TextDone
    PUSH HL
    CallMain MainRom::Restart10
    POP HL
    INC HL
    JR NextCharacter

    ; The Spectrum's ROM puts the line's and the statement's numbers after it, and waits for the next line.
    TextDone:
    LD SP,[ErrorStack]
    INC SP                              ; without the address that <ErrorStack> points to
    INC SP
    LD HL,MainRom::ReportShowCode+13
    PUSH HL
    RST 0
.endproc

;; The reports, each after its <Interface1Error> and 1. A code, which is less than a space, ends the text before it.
ErrorTexts:
    .byte (Interface1Error::PROGRAM_FINISHED + 1) & $FF, "Program finished"
    .byte Interface1Error::NONSENSE + 1, "Nonsense in BASIC"
    .byte Interface1Error::INVALID_STREAM + 1, "Invalid stream number"
    .byte Interface1Error::INVALID_DEVICE + 1, "Invalid device expression"
    .byte Interface1Error::INVALID_NAME + 1, "Invalid name"
    .byte Interface1Error::INVALID_DRIVE + 1, "Invalid drive number"
    .byte Interface1Error::INVALID_STATION + 1, "Invalid station number"
    .byte Interface1Error::MISSING_NAME + 1, "Missing name"
    .byte Interface1Error::MISSING_STATION + 1, "Missing station number"
    .byte Interface1Error::MISSING_DRIVE + 1, "Missing drive number"
    .byte Interface1Error::MISSING_BAUD_RATE + 1, "Missing baud rate"
    ; Nothing reports the next error. The second version took bytes of its text for longer code before it.
    .if VERSION = VERSION_1
    .byte Interface1Error::HEADER_MISMATCH + 1, "Header mismatch error"
    .else
    .byte Interface1Error::HEADER_MISMATCH + 1, "er mismatch e"
    .endif
    .byte Interface1Error::STREAM_OPEN + 1, "Stream already open"
    .byte Interface1Error::WRITING_READ_FILE + 1, "Writing to a 'read' file"
    .byte Interface1Error::READING_WRITE_FILE + 1, "Reading a 'write' file"
    .byte Interface1Error::WRITE_PROTECTED + 1, "Drive 'write' protected"
    .byte Interface1Error::MICRODRIVE_FULL + 1, "Microdrive full"
    .byte Interface1Error::NO_MICRODRIVE + 1, "Microdrive not present"
    .byte Interface1Error::FILE_NOT_FOUND + 1, "File not found"
    .byte Interface1Error::HOOK_CODE + 1, "Hook code error"
    .byte Interface1Error::CODE_ERROR + 1, "CODE error"
    .byte Interface1Error::MERGE_ERROR + 1, "MERGE error"
    .byte Interface1Error::VERIFICATION + 1, "Verification has failed"
    .byte Interface1Error::WRONG_FILE_TYPE + 1, "Wrong file type"
    .byte Interface1Error::WRONG_FILE_TYPE + 2 ; ends the last text
