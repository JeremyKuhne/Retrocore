; retrocore: style=strict

;; Names of files, as programs write them: `15A:NAME.TYP`, with a user area and a drive that can be left out.

;; Reads the name of one file.
;; In: HL = the name, up to <DOS_NAME_END>, BC = the <FileBlock> for it
;; Out: carry = set if it is right; or else A = the error
;; Keeps: BC, IX
;; Errors: <DosError::BAD_NAME>, also for one with `?` or `*`
.proc ReadFileName
    CALL ReadName
    RET NC
    LD HL,FileBlock::NAME
    ADD HL,BC
    LD E,NAME_SIZE
    NextLetter:
    LD A,[HL]
    INC HL
    CP '?'
    LD A,DosError::BAD_NAME
    RET Z
    DEC E
    JR NZ,NextLetter
    SCF
    RET
.endproc

;; Reads a name that can be that of several files.
;; In: HL = the name, up to <DOS_NAME_END>, BC = the <FileBlock> for it
;; Out: carry = set if it is right; or else A = the error
;; Keeps: BC, IX
;; Errors: <DosError::BAD_NAME>
.proc ReadFileNames
    JP ReadName
.endproc

;; Reads what is before the colon: a user area, a drive's letter, or both.
;; In: A = the first character, HL = its place, BC = the <FileBlock>
;; Out: carry = set if it is right
.proc ReadUserAndDrive
    CALL ReadUser
    JR NC,ReadDrive
    CALL ReadDrive                      ; the letter can be left out after a number
    SCF
    RET
.endproc

;; Reads a user area.
;; In: A = the first character, HL = its place, BC = the <FileBlock>
;; Out: carry = set if there is one, below 16
.proc ReadUser
    CALL GetDigit
    RET NC
    LD E,A
    CALL GetNextCharacter
    CALL C,GetDigit
    JR NC,HaveUser
    LD D,A                              ; the second digit
    LD A,E
    ADD A,A                             ; the first, times 10
    LD E,A
    ADD A,A
    ADD A,A
    ADD A,E
    ADD A,D
    LD E,A
    CALL GetNextCharacter
    HaveUser:
    LD A,E
    CP 16
    RET NC
    LD [BC],A
    RET
.endproc

;; Reads a drive's letter.
;; In: HL = the place, BC = the <FileBlock>
;; Out: carry = set if there is one
.proc ReadDrive
    CALL GetNonSpace
    RET NC
    CP 'A'
    CCF
    RET NC
    CP 'P'+1
    RET NC
    PUSH HL
    LD HL,FileBlock::DRIVE
    ADD HL,BC
    LD [HL],A
    POP HL
    CALL GetNextCharacter
    SCF
    RET
.endproc

;; Makes a character a number.
;; In: A = the character
;; Out: carry = set for a digit, with A = 0 to 9
;; Keeps: BC, DE, HL, IX
.proc GetDigit
    SUB '0'
    CCF
    RET NC
    CP $0A
    RET
.endproc

;; Reads a name.
;; In: HL = the name, BC = the <FileBlock>
;; Out: carry = set if it is right; A = <DosError::BAD_NAME>
;; Keeps: BC, IX
.proc ReadName
    PUSH BC
    CALL ReadNameParts
    POP BC
    LD A,DosError::BAD_NAME
    RET
.endproc

;; Reads a name's parts into a <FileBlock>, or the usual ones for what isn't there. No name at all is one for every
;; file.
;; In: HL = the name, BC = the <FileBlock>
;; Out: carry = set if it is right
.proc ReadNameParts
    PUSH HL
    LD HL,FileBlock::DRIVE
    ADD HL,BC
    LD A,[DefaultDrive]
    LD [HL],A
    POP HL
    LD A,[DefaultUser]
    LD [BC],A
    CALL GetNonSpace
    JR NC,EveryFile

    ; Is there a colon?
    LD E,A
    PUSH HL
    FindColon:
    CP ':'
    SCF
    JR Z,HaveColon
    CALL GetNextCharacter
    JR C,FindColon
    HaveColon:
    POP HL
    LD A,E
    JR NC,ReadLetters
    CALL ReadUserAndDrive
    RET NC
    CALL GetNonSpace
    RET NC
    XOR ':'
    RET NZ
    CALL GetNextNonSpace
    JR C,ReadLetters
    EveryFile:
    INC BC
    LD E,NAME_SIZE
    SCF
    JR FillWithAny
    ReadLetters:
    INC BC
    CP '.'
    RET Z
    LD E,8
    CALL ReadPart
    CCF
    LD E,3
    JR NC,ReadPart::FillPart
    XOR '.'
    RET NZ
    CALL GetNextNonSpace
    JR NC,ReadPart::FillPart
.endproc

;; Reads the name or the type.
;; In: A = the first character, HL = its place, BC = the target, E = the longest length
;; Out: carry = set if the text is at its end, or clear with A = the character after it or for one that is too long; BC
;; = the place after the target
.proc ReadPart
    PUSH HL
    CP ' '
    LD HL,NameSeparators
    CALL NC,FindCharacter
    POP HL
    JR C,FillPart
    DEC E
    RET M
    CP '*'
    CALL Z,FillWithAny                  ; the others are `?`
    LD [BC],A
    INC BC
    CALL GetNextCharacter
    JR NZ,ReadPart
    CALL C,GetNextNonSpace              ; only spaces may come now
    FillPart:
    PUSH AF
    LD A,' '
    CALL FillWithAny::Fill
    POP AF
    CCF
    RET
.endproc

;; Writes `?`.
;; In: BC = the place, E = how many
;; Out: A = '?', BC = the place after them, E = 0
.proc FillWithAny
    LD A,'?'
    Fill:
    INC E
    Next:
    DEC E
    RET Z
    LD [BC],A
    INC BC
    JR Next
.endproc

;; Gives the next character that isn't a space.
;; In: HL = the character before
;; Out: carry = set if there is one, with A = it, HL = its place; clear at the end
;; Keeps: BC, DE, IX
.proc GetNextNonSpace
    CALL GetNextCharacter
    RET NC
.endproc

;; Gives this character, or the next one that isn't a space.
;; In: HL = the place
;; Out: carry = set if there is one, with A = it, HL = its place; clear at the end
;; Keeps: BC, DE, IX
.proc GetNonSpace
    CALL GetCharacter
    TestSpace:
    RET NZ
    CALL GetNextCharacter
    JR C,TestSpace
    RET
.endproc

;; Gives the next character.
;; In: HL = the character before
;; Out: carry = set if there is one, with A = it as a capital, HL = its place, zero = set for a space; carry = clear at
;; the end, with zero = set
;; Keeps: BC, DE, IX
.proc GetNextCharacter
    LD A,[HL]
    CP DOS_NAME_END
    RET Z
    INC HL
.endproc

;; Gives this character.
;; In: HL = the place
;; Out: carry = set if there is one, with A = it as a capital, zero = set for a space; carry = clear at the end, with
;; zero = set
;; Keeps: BC, DE, HL, IX
.proc GetCharacter
    LD A,[HL]
    CP DOS_NAME_END
    RET Z
    AND $7F
    CALL MakeCapital
    CP ' '
    SCF
    RET
.endproc

;; Tests whether a character is in a list that ends with bit 7. A stays as it is.
;; In: A = the character, HL = the list
;; Out: carry = set if it is
;; Keeps: BC, DE, IX
.proc FindCharacter
    CP [HL]
    SCF
    RET Z
    INC HL
    BIT 7,[HL]
    JR Z,FindCharacter
    OR A
    RET
.endproc

;; The characters that a name can't have, up to one with bit 7.
NameSeparators:
    .byte "!&()+,-./:;<=>[\]|",$80
    .res $0C20 - *                      ; not used
