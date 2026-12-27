; retrocore: style=strict

;; The +3's statement COPY.

;; The statement COPY: prints the screen, or copies files.
;;
;; `COPY EXP` prints the screen with grays for the colors. `COPY a$ TO b$` copies files to files, or a whole disk;
;; `COPY a$ TO SCREEN$`, `COPY a$ TO LPRINT` and `COPY a$ TO SPECTRUM FORMAT` copy one file. `COPY RANDOMIZE` belongs to
;; <ShowHiddenPicture>.
;; Errors: Nonsense in BASIC, Bad filename, or what <CopyFiles> gives
.proc CopyStatement
    RST $18
    CP Control::ENTER
    JP Z,CopyToPrinter
    CP ':'
    JP Z,CopyToPrinter
    CP Token::EXP
    JP Z,CopyColors
    CP Token::RANDOMIZE
    JP Z,ShowHiddenPicture
    CallBasic Basic48::GetString
    CallBasic Basic48::Restart18
    CP Token::TO
    JR Z,HasTo
    CALL RaiseError
    .byte ErrorCode::NONSENSE
    HasTo:
    CallBasic Basic48::Restart20
    CP Token::SCREEN_STRING
    JP Z,ToDevice
    CP Token::SPECTRUM
    JP Z,ToSpectrumFormat
    CP Token::LPRINT
    JP Z,ToDevice
    CallBasic Basic48::GetString

    ; To files. The strings come off the calculator's stack with the new name first.
    CALL EndOfStatement
    CallBasic Basic48::PopFive
    LD A,B
    OR C
    JR NZ,HasTarget
    CALL RaiseError
    .byte DiskError::BAD_NAME
    HasTarget:
    INC DE
    LD A,[DE]
    DEC DE
    CP ':'
    JR NZ,CopyTargetToBuffer
    LD A,[DE]
    AND ~(1<<CASE_BIT) & $FF
    LD [DE],A
    CopyTargetToBuffer:
    LD HL,NameBuffer
    EX DE,HL
    CALL CopyToPage7
    CALL UseEditorStack
    LD A,DOS_NAME_END
    LD [DE],A
    INC DE                              ; the other name goes after it
    CALL UseBasicStack
    PUSH DE
    CallBasic Basic48::PopFive
    LD A,B
    OR C
    JR NZ,HasSource
    CALL RaiseError
    .byte DiskError::BAD_NAME
    HasSource:
    INC DE
    LD A,[DE]
    DEC DE
    CP ':'
    JR NZ,CopySourceToBuffer
    LD A,[DE]
    AND ~(1<<CASE_BIT) & $FF
    LD [DE],A
    CopySourceToBuffer:
    POP HL
    EX DE,HL
    CALL CopyToPage7
    CALL UseEditorStack
    LD A,DOS_NAME_END
    LD [DE],A
    CALL UseBasicStack
    XOR A                               ; zero = set, carry = set
    SCF
    CALL CopyFiles
    RET
    ToDevice:
    PUSH AF                             ; the word
    CallBasic Basic48::Restart20
    CALL EndOfStatement
    CallBasic Basic48::PopFive
    LD HL,NameBuffer
    EX DE,HL
    CALL CopyToPage7
    CALL UseEditorStack
    LD A,DOS_NAME_END
    LD [DE],A
    CALL UseBasicStack
    POP AF
    AND A                               ; zero = clear
    CALL CopyFiles
    RET
    ToSpectrumFormat:
    CallBasic Basic48::Restart20
    CP Token::FORMAT
    JR Z,HasFormat
    CALL RaiseError
    .byte ErrorCode::NONSENSE
    HasFormat:
    CallBasic Basic48::Restart20
    CALL EndOfStatement
    CallBasic Basic48::PopFive
    LD HL,NameBuffer
    EX DE,HL
    CALL CopyToPage7
    CALL UseEditorStack
    LD A,DOS_NAME_END
    LD [DE],A
    CALL UseBasicStack
    XOR A                               ; zero = set, carry = clear
    CALL CopyFiles
    RET
.endproc
