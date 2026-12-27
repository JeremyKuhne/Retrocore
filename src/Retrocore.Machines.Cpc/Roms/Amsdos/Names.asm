; retrocore: style=strict

;; The names of files, as the user writes them: a user, a drive with a colon, a name and a type.
;;
;; A name becomes an <OpenFile> in <Area::RECORD>, up to <DirectoryEntry::EXTENT_HIGH>.

.scope Names

;; Gets the old name of |REN.
;; In: HL = the characters; B = their number
;; Out: BC = the name, for all extents
.proc ParseOldName
    LD DE,Area::RECORD
    JR ParseNewName::Parse
.endproc

;; Gets the new name of |REN.
;; In: HL = the characters; B = their number
;; Out: BC = the name, for all extents
.proc ParseNewName
    LD DE,Area::RECORD+SECOND_NAME
    Parse:
    LD C,' '
    CALL ParseName
    JR SetAnyExtent
.endproc

;; Gets the name of a file to write.
;; In: HL = the characters; B = their number
;; Out: BC = the name, for all extents; the type begins with $FF if there is none
.proc ParseOutputName
    CALL ParseInputName
    JR SetAnyExtent
.endproc

;; Gets the name of a file to read.
;; In: HL = the characters; B = their number
;; Out: BC = the name, for the first extent; the type begins with $FF if there is none
.proc ParseInputName
    LD C,$FF
    LD DE,Area::RECORD
    ; Falls into ParseName.
.endproc

;; Gets a name that can't have `?` or `*`.
;; In: HL = the characters; B = their number; DE = the name's place in the <Area>; C = what the type is filled with if
;;   there is none
;; Out: BC = the name, for the first extent
.proc ParseName
    CALL ParseNeeded
    PUSH BC
    LD D,NAME_SIZE
    INC BC
    Next:
    INC BC
    LD A,[BC]
    CP '?'
    JR Z,Parse::Bad
    DEC D
    JR NZ,Next
    POP BC
    RET
.endproc

;; Makes the pattern for all files, for the catalog.
;; Out: BC = the name, for all extents
.proc ParseAll
    LD B,0
    CALL ParsePattern
    JR SetAnyExtent
.endproc

;; Gets a pattern for |ERA, which can't be empty.
;; In: HL = the characters; B = their number
;; Out: BC = the name, for all extents
.proc ParseNeededPattern
    LD C,' '
    LD DE,Area::RECORD
    CALL ParseNeeded
    ; Falls into SetAnyExtent.
.endproc

;; Makes a name one for all extents.
;; In: BC = the name
;; Keeps: A, BC, DE, zero
.proc SetAnyExtent
    LD HL,OpenFile::ENTRY+DirectoryEntry::EXTENT
    ADD HL,BC
    LD [HL],$FF
    INC HL
    INC HL                              ; <DirectoryEntry::EXTENT_HIGH>
    LD [HL],$FF
    RET
.endproc

;; Gets a name or pattern that can't be empty.
;; In: HL, B, DE, C = as for <Parse>
;; Out: BC = the name, for the first extent; DE = the third byte of it
.proc ParseNeeded
    CALL Parse
    JR Z,Parse::Bad
    RET
.endproc

;; Gets a pattern. If there is no name it is for all files.
;; In: HL = the characters; B = their number
;; Out: BC = the name, for the first extent
.proc ParsePattern
    LD C,' '
    LD DE,Area::RECORD
    CALL Parse
    PUSH BC
    LD C,NAME_SIZE
    CALL Z,FillWithAny
    POP BC
    RET
.endproc

;; Gets a name or pattern, or ends the command if it is a bad one.
;; In: HL = the characters; B = their number; DE = the name's place in the <Area>; C = what the type is filled with if
;;   there is none
;; Out: BC = the name, for the first extent; DE = its first character; zero = set if there is no name
;; Changes: A, F, HL
.proc Parse
    PUSH HL
    CALL Messages::AddDeToArea
    PUSH DE
    LD A,[IY+Area::DRIVE]
    LD [DE],A
    INC DE
    LD A,[IY+Area::USER]
    LD [DE],A
    INC DE
    PUSH BC
    LD B,C
    LD C,8
    CALL PadWithBlanks
    LD A,B
    LD C,3
    CALL Fill
    LD BC,3                             ; <DirectoryEntry::EXTENT> to <DirectoryEntry::EXTENT_HIGH>
    CALL Messages::Clear
    POP BC
    POP DE
    POP HL
    PUSH DE
    CALL ParseParts
    POP DE
    JR NC,Bad
    LD B,D
    LD C,E
    INC DE
    INC DE
    LD A,[DE]
    CP ' '
    RET
    Bad:
    JP Tapes::FailBadCommand
.endproc

;; Gets the parts of a name, over the defaults.
;; In: HL = the characters; B = their number; DE = the name
;; Out: carry = set if the name is a good one
;; Changes: A, F, BC, DE, HL
.proc ParseParts
    DEC HL
    CALL NextNonBlank
    CCF
    RET C                               ; no characters
    LD C,A

    ; If there is a colon, there is a user or a drive before it.
    PUSH HL
    PUSH BC
    FindColon:
    CP ':'
    JR Z,Prefix
    CALL NextCharacter
    JR C,FindColon
    SCF                                 ; no colon
    Prefix:
    POP BC
    POP HL
    LD A,C
    JR C,GetName
    INC DE
    CP '0'
    JR C,GetDrive
    CP '9'+1
    JR NC,GetDrive
    SUB '0'
    LD C,A
    LD [DE],A
    CALL NextCharacter
    CP '0'
    JR C,GetDrive
    CP '9'+1
    JR NC,GetDrive
    OR A
    DEC C
    RET NZ                              ; only 1 can have another digit after it
    ADD A,<(-('0'-10))
    CP 16
    RET NC
    LD [DE],A
    CALL NextCharacter
    GetDrive:
    DEC DE
    CP 'P'+1
    JR NC,GetColon
    CP 'A'
    JR C,GetColon
    SUB 'A'
    LD [DE],A
    CALL NextCharacter
    GetColon:
    CALL SkipBlanks
    XOR ':'
    RET NZ                              ; no colon after the drive
    CALL NextNonBlank
    CCF
    RET C
    GetName:
    INC DE
    INC DE
    CP '.'
    RET Z                               ; no name before the point
    LD C,8
    CALL ParsePart
    RET C                               ; the end
    XOR '.'
    RET NZ
    CALL NextNonBlank
    LD C,3
    JR NC,PadWithBlanks                 ; a point with nothing after it: the type is blank
    ; Falls into ParsePart.
.endproc

;; Gets a name or a type up to a character that isn't allowed in it or the end, and fills it with blanks. `*` becomes
;; `?` for the rest.
;; In: A = the first character; HL and B as <NextCharacter> has them; DE = where the part goes; C = its size
;; Out: carry = set at the end of the characters. If not: A = the character after the part, or one too many; DE = the
;;   byte after the part, or the one after the size
.proc ParsePart
    CP ' '
    JR C,PadWithBlanks
    PUSH HL
    PUSH BC
    LD B,A
    LD HL,Forbidden
    Next:
    LD A,[HL]
    INC HL
    OR A                                ; carry = clear
    JR Z,Test
    CP B
    JR NZ,Next
    SCF                                 ; carry = it isn't allowed
    Test:
    LD A,B
    POP BC
    POP HL
    JR C,PadWithBlanks
    DEC C
    RET M                               ; there are too many characters
    CP '*'
    CALL Z,FillWithAny
    LD [DE],A
    INC DE
    CALL NextCharacter
    JR NC,PadWithBlanks
    CP ' '
    JR NZ,ParsePart
    CALL SkipBlanks                     ; nothing but blanks can come before the end or the point
    ; Falls into PadWithBlanks.
.endproc

;; Fills the rest of a part with blanks.
;; In: DE = where; C = how many; A, F = as <NextCharacter> has given them
;; Out: DE = the byte after them; carry = the opposite of what it was
;; Keeps: A, B, HL
.proc PadWithBlanks
    PUSH AF
    LD A,' '
    CALL Fill
    POP AF
    CCF
    RET
.endproc

;; Fills a part of a pattern with `?`.
;; In: DE = where; C = how many
;; Out: DE = the byte after them; C = 0; A = `?`; zero = set
.proc FillWithAny
    LD A,'?'
    ; Falls into Fill.
.endproc

;; Fills bytes.
;; In: A = the byte; DE = where; C = how many
;; Out: DE = the byte after them; C = 0; zero = set
.proc Fill
    INC C
    Next:
    DEC C
    RET Z
    LD [DE],A
    INC DE
    JR Next
.endproc

;; Gets the next character that isn't a blank.
;; In: HL = the last character; B = how many there are after it
;; Out: carry, A = as <NextCharacter>
.proc NextNonBlank
    CALL NextCharacter
    RET NC
    ; Falls into SkipBlanks.
.endproc

;; Skips blanks.
;; In: A = the character at HL; B = how many there are after it
;; Out: carry = set and A = the character at HL if it isn't a blank; or carry = clear and A = 0 at the end
.proc SkipBlanks
    CP ' '
    SCF
    RET NZ
    CALL NextCharacter
    JR C,SkipBlanks
    RET
.endproc

;; Gets the next character, a letter as a capital one.
;; In: HL = the last character; B = how many there are after it
;; Out: carry = set and A = the character at HL; or carry = clear and A = 0 at the end
;; Keeps: C, DE
.proc NextCharacter
    LD A,B
    OR A
    RET Z
    INC HL
    DEC B
    RST $20                             ; from the RAM
    AND $7F
    CALL Messages::ToUpperCase
    SCF
    RET
.endproc

;; The characters that can't be in a name or type, with 0 at the end.
Forbidden:
    .byte "<>.,;:=[]_%|()/", $5C, Ascii::DEL, 0

;; Shows the gap between names.
;; Keeps: F, BC, HL
.proc ShowGap
    LD A,Message::COLUMN_GAP
    JR ShowWithDrive
.endproc

;; Shows a file's name.
;; In: DE = its <DirectoryEntry>
;; Keeps: F, BC, HL
.proc ShowName
    LD A,Message::NAME
    ; Falls into ShowWithDrive.
.endproc

;; Shows a message, with the drive in use if it has one.
;; In: A = the <Message>; DE = the <DirectoryEntry>, if the message has a name
;; Keeps: A, F, BC, HL
.proc ShowWithDrive
    PUSH BC
    LD C,[IY+Area::SELECTED]
    JR ShowDriveAndUser::Show
.endproc

;; Shows the drive and the user of a name.
;; In: BC = the name in an <OpenFile>, as a <DirectoryEntry>
;; Out: DE = the user
;; Keeps: F, BC, HL
.proc ShowDriveAndUser
    PUSH BC
    LD A,[BC]
    LD E,A
    LD D,0
    DEC BC
    LD A,[BC]
    LD C,A
    LD A,Message::DRIVE_AND_USER
    Show:
    CALL Messages::Show
    POP BC
    RET
.endproc

;; Copies a directory entry.
;; In: HL = the entry; DE = where it goes
;; Keeps: A, BC, DE, HL
.proc CopyEntry
    PUSH HL
    PUSH DE
    PUSH BC
    LD BC,ENTRY_SIZE
    LDIR
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Divides a number by a power of 2.
;; In: HL = the number; A = the power, not 0
;; Out: HL = the number, shifted; A = 0
;; Keeps: BC, DE
.proc ShiftRight
    SRL H
    RR L
    DEC A
    JR NZ,ShiftRight
    RET
.endproc

; retrocore: ignore=keeps:A -- the OR A leaves it as it is
;; Compares two numbers.
;; In: HL, DE = the numbers
;; Out: carry = set if HL is lower; zero = set if they are the same
;; Keeps: A, BC, DE, HL
.proc Compare
    PUSH HL
    OR A
    SBC HL,DE
    POP HL
    RET
.endproc

;; Gets a word.
;; In: HL = its address
;; Out: HL = the word
;; Keeps: A, F, BC, DE
.proc GetWord
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    POP DE
    RET
.endproc

    .res 1024, $FF                      ; not used

.endscope
