; retrocore: style=strict

;; The +3's statements ERASE and MOVE.

;; The statement ERASE: takes files off a disk. For a name with a `*` or a `?` it asks first.
;; Errors: Bad filename, or an error of +3DOS
.proc EraseStatement
    CallBasic Basic48::PopFive
    LD A,B
    OR C
    JR NZ,HasName
    CALL RaiseError
    .byte DiskError::BAD_NAME

    ; Is there a `*` or a `?`?
    HasName:
    PUSH BC
    PUSH DE
    PUSH DE
    POP HL
    PUSH BC
    LD A,'*'
    CPIR
    POP BC
    JR Z,Ask
    PUSH DE
    POP HL
    PUSH BC
    LD A,'?'
    CPIR
    POP BC
    JR Z,Ask
    JR Erase
    Ask:
    LD HL,EraseText
    CALL PrintUntilZero
    CALL PrintCharacters
    LD HL,YesNoText
    CALL PrintUntilZero
    WaitForKey:
    LD HL,Flags
    RES NEW_KEY,[HL]
    TestKey:
    BIT NEW_KEY,[HL]
    JR Z,TestKey
    RES NEW_KEY,[HL]
    LD A,[LastKey]
    AND ~(1<<CASE_BIT) & $FF
    CP 'N'
    JR NZ,NotNo
    POP DE
    POP BC
    RET
    NotNo:
    CP 'Y'
    JR Z,Erase
    JR WaitForKey
    Erase:
    CallBasic Basic48::ClearLowerScreen
    POP DE
    POP BC
    LD HL,NameBuffer
    EX DE,HL
    CALL CopyToPage7
    CALL UseEditorStack
    LD A,DOS_NAME_END
    LD [DE],A
    LD HL,NameBuffer
    CALL UseDosStack
    CallDos Dos::DeleteFiles
    CALL LeaveDosStack
    CALL UseBasicStack
    RET C
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
.endproc

;; Prints a text up to a 0.
;; In: HL = the text
;; Out: HL = the 0
.proc PrintUntilZero
    LD A,[HL]
    OR A
    RET Z
    INC HL
    CallBasic Basic48::Restart10
    JR PrintUntilZero
.endproc

;; Prints some characters.
;; In: DE = the characters; BC = how many, not 0
;; Out: DE = the byte after them; BC = 0
.proc PrintCharacters
    LD A,[DE]
    CallBasic Basic48::Restart10
    INC DE
    DEC BC
    LD A,B
    OR C
    JR NZ,PrintCharacters
    RET
.endproc

;; What <EraseStatement> asks, before the name.
EraseText:
    .byte "Erase ",0

;; The same, after the name.
YesNoText:
    .byte " ? (Y/N)",0

;; The statement MOVE: gives a file another name. With a sign and a letter in place of the new name it gives files an
;; attribute or takes it away.
;; Errors: Bad filename, Invalid attribute, or an error of +3DOS
.proc MoveStatement
    CallBasic Basic48::PopFive
    LD A,B
    OR C
    JR NZ,HasSecond
    CALL RaiseError
    .byte DiskError::BAD_NAME
    HasSecond:
    LD A,[DE]
    CP '+'
    JP Z,Attribute
    CP '-'
    JP Z,Attribute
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
    JR NZ,HasFirst
    CALL RaiseError
    .byte DiskError::BAD_NAME
    HasFirst:
    POP HL
    PUSH HL
    EX DE,HL
    CALL CopyToPage7
    CALL UseEditorStack
    LD A,DOS_NAME_END
    LD [DE],A
    CALL UseBasicStack
    POP HL                              ; HL = the old name
    LD DE,NameBuffer                    ; the new one
    CALL UseEditorStack
    CALL UseDosStack
    CallDos Dos::RenameFile
    CALL LeaveDosStack
    CALL UseBasicStack
    RET C
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS

    ; The second string is `+P`, for example.
    Attribute:
    LD A,C
    DEC A
    DEC A
    OR B
    JR Z,TwoLong
    CALL RaiseError
    .byte DiskError::BAD_ATTRIBUTE
    TwoLong:
    LD A,[DE]
    LD B,A                              ; the sign
    INC DE
    LD A,[DE]
    AND ~(1<<CASE_BIT) & $FF
    CP 'P'
    JR Z,GoodLetter
    CP 'S'
    JR Z,GoodLetter
    CP 'A'
    JR Z,GoodLetter
    CALL RaiseError
    .byte DiskError::BAD_ATTRIBUTE
    GoodLetter:
    PUSH BC
    PUSH AF
    CallBasic Basic48::PopFive
    LD A,B
    OR C
    JR NZ,HasFiles
    CALL RaiseError
    .byte DiskError::BAD_NAME
    HasFiles:
    LD HL,NameBuffer
    EX DE,HL
    CALL CopyToPage7
    CALL UseEditorStack
    LD A,DOS_NAME_END
    LD [DE],A
    CALL UseBasicStack
    LD DE,NoReset                       ; nothing to set or to take away
    LD C,0
    POP AF
    CP 'P'
    JR NZ,NotProtected
    SET ATTRIBUTE_PROTECTED,C
    JR HaveBit
    NotProtected:
    CP 'S'
    JR NZ,NotSystem
    SET ATTRIBUTE_SYSTEM,C
    JR HaveBit
    NotSystem:
    SET ATTRIBUTE_ARCHIVE,C
    HaveBit:
    POP AF                              ; the sign
    CP '+'
    JR NZ,Clear
    LD D,C                              ; D = what is set
    JR Change
    Clear:
    LD E,C                              ; E = what is taken away
    Change:
    LD HL,NameBuffer
    CALL UseEditorStack
    CALL UseDosStack
    CallDos Dos::SetAttributes
    CALL LeaveDosStack
    CALL UseBasicStack
    RET C
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
.endproc
