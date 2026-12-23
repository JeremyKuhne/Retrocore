; retrocore: style=strict
;; TOS 1.04: GEMDOS'S NAMES
;;
;; Names of files and directories: as text, and as a directory has them, with eight characters and three, filled with
;; blanks. And small routines for bytes. Tos.asm describes the system as a whole.

;; Finds the number of the highest bit of a number that is a power of two, up to $4000. With $8000 it never ends, as the
;; shift keeps the sign.
;; Out: d0 = the bit's number, or -1 for 0
.proc GetLogarithm
    .enum Frame
        NUMBER = 8
    .endenum
    ; D7: the bit.
    link a6,#0
    movem.l d6-d7,-[a7]
    clr.w d7
    bra TestNumber
    NextBit:
    asr [Frame::NUMBER,a6]
    addq.w #1,d7
    TestNumber:
    tst.w [Frame::NUMBER,a6]
    bne NextBit
    move.w d7,d0
    subq.w #1,d0
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; Copies bytes, one by one.
.proc MoveBytes
    .enum Frame
        COUNT = 8
        FROM = $A
        TO = $E
    .endenum
    ; D7: the left.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    move.w [Frame::COUNT,a6],d7
    movea.l [Frame::FROM,a6],a5
    movea.l [Frame::TO,a6],a4
    bra TestByte
    NextByte:
    move.b [a5]+,[a4]+
    TestByte:
    move.w d7,d0
    subq.w #1,d7
    tst.w d0
    bne NextByte
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; Compares two names, large and small letters alike.
;; Out: d0 = 1 when they are equal, or else 0
.proc AreNamesEqual
    .enum Frame
        FIRST = 8
        SECOND = $C
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::FIRST,a6],a5
    movea.l [Frame::SECOND,a6],a4
    clr.w d7
    bra TestCharacter
    NextCharacter:
    move.b [a4]+,d0
    ext.w d0
    move.w d0,[a7]
    jsr [MakeCapital]
    move.w d0,-[a7]
    move.b [a5]+,d0
    ext.w d0
    move.w d0,-[a7]
    jsr [MakeCapital]
    addq.l #2,a7
    cmp.w [a7]+,d0
    beq StepCharacter
    clr.w d0
    bra Return
    StepCharacter:
    addq.w #1,d7
    TestCharacter:
    cmp.w #PACKED_NAME_BYTES,d7
    blt NextCharacter
    moveq #1,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; Sees whether a directory's entry matches a pattern, and whether it has one of the attributes after it. An entry
;; without attributes matches all, except when only a volume's name is wanted.
;; Out: d0 = 1 when it does, or else 0
.proc MatchesPattern
    .enum Frame
        PATTERN = 8
        ENTRY = $C
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [Frame::PATTERN,a6],a5
    movea.l [Frame::ENTRY,a6],a4

    ; An erased entry matches only a pattern that starts so.
    cmpi.b #ERASED,[a4]
    bne CompareNames
    cmpi.b #'?',[a5]
    bne TestErased
    clr.w d0
    bra.w Return
    Unreached:
    bra CompareNames
    TestErased:
    cmpi.b #ERASED,[a5]
    bne CompareNames
    moveq #1,d0
    bra.w Return
    CompareNames:
    clr.w d7
    bra TestCharacter
    NextCharacter:
    cmpi.b #'?',[a5]
    beq StepCharacter
    cmpi.b #'a',[a5]
    blt HasNoLetter
    cmpi.b #'z',[a5]
    bgt HasNoLetter
    move.b [a5],d0
    ext.w d0
    and.w #~('a' ^ 'A') & $7F,d0
    bra HasPattern
    HasNoLetter:
    move.b [a5],d0
    ext.w d0
    HasPattern:
    cmpi.b #'a',[a4]
    blt HasNoLetter2
    cmpi.b #'z',[a4]
    bgt HasNoLetter2
    move.b [a4],d1
    ext.w d1
    and.w #~('a' ^ 'A') & $7F,d1
    bra Compare
    HasNoLetter2:
    move.b [a4],d1
    ext.w d1
    Compare:
    cmp.w d1,d0
    beq StepCharacter
    clr.w d0
    bra Return
    StepCharacter:
    addq.w #1,d7
    addq.l #1,a5
    addq.l #1,a4
    TestCharacter:
    cmp.w #PACKED_NAME_BYTES,d7
    blt NextCharacter

    ; The attributes.
    tst.b [a4]
    bne CompareAttributes
    cmpi.b #VOLUME,[a5]
    bne Matches
    CompareAttributes:
    move.b [a5],d0
    ext.w d0
    move.b [a4],d1
    ext.w d1
    and.w d1,d0
    bne Matches
    clr.w d0
    bra Return
    Matches:
    moveq #1,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; Makes a name as a directory has it from a path's text. A star becomes question marks.
.proc PackName
    .enum Frame
        TEXT = 8
        NAME = $C
    .endenum
    ; D6: the filler. D7: the count.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    movea.l [Frame::NAME,a6],a4
    clr.w d7
    bra TestCharacter
    NextCharacter:
    move.b [a5]+,d0
    ext.w d0
    move.w d0,[a7]
    jsr [MakeCapital]
    move.b d0,[a4]+
    addq.w #1,d7
    TestCharacter:
    cmp.w #NAME_CHARACTERS,d7
    bge NameDone
    tst.b [a5]
    beq NameDone
    cmpi.b #'*',[a5]
    beq NameDone
    cmpi.b #BACKSLASH,[a5]
    beq NameDone
    cmpi.b #'.',[a5]
    beq NameDone
    cmpi.b #' ',[a5]
    bne NextCharacter

    ; What is too long is left out.
    NameDone:
    cmp.w #NAME_CHARACTERS,d7
    bne Skipped
    bra TestSkipped
    SkipCharacter:
    addq.l #1,a5
    TestSkipped:
    tst.b [a5]
    beq Skipped
    cmpi.b #'.',[a5]
    beq Skipped
    cmpi.b #BACKSLASH,[a5]
    bne SkipCharacter
    Skipped:
    cmpi.b #'*',[a5]
    bne IsNoStar
    moveq #'?',d0
    bra HasFiller
    IsNoStar:
    moveq #' ',d0
    HasFiller:
    move.b d0,d6
    cmpi.b #'*',[a5]
    bne TestPeriod
    addq.l #1,a5
    TestPeriod:
    cmpi.b #'.',[a5]
    bne FillName
    addq.l #1,a5
    FillName:
    bra TestFiller
    NextFiller:
    move.b d6,[a4]+
    addq.w #1,d7
    TestFiller:
    cmp.w #NAME_CHARACTERS,d7
    blt NextFiller

    ; The extension.
    clr.w d7
    bra TestExtension
    NextExtension:
    move.b [a5]+,d0
    ext.w d0
    move.w d0,[a7]
    jsr [MakeCapital]
    move.b d0,[a4]+
    addq.w #1,d7
    TestExtension:
    cmp.w #EXTENSION_CHARACTERS,d7
    bge ExtensionDone
    tst.b [a5]
    beq ExtensionDone
    cmpi.b #'*',[a5]
    beq ExtensionDone
    cmpi.b #BACKSLASH,[a5]
    beq ExtensionDone
    cmpi.b #'.',[a5]
    beq ExtensionDone
    cmpi.b #' ',[a5]
    bne NextExtension
    ExtensionDone:
    cmpi.b #'*',[a5]
    bne HasNoStar
    moveq #'?',d0
    bra HasFiller2
    HasNoStar:
    moveq #' ',d0
    HasFiller2:
    move.b d0,d6
    bra TestFiller2
    NextFiller2:
    move.b d6,[a4]+
    addq.w #1,d7
    TestFiller2:
    cmp.w #EXTENSION_CHARACTERS,d7
    blt NextFiller2
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; Reads a directory's name from a path. The last name isn't one, unless the caller wants it.
;; Out: d0 = its length, 0 for the last name or an empty one, -1 for `.` or -2 for `..`
.proc ReadPathName
    .enum Frame
        PATH = 8
        NAME = $C
        TO_END = $10
    .endenum
    ; D6: the dots. D7: the length.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::PATH,a6],a5
    clr.w d7
    movea.l a5,a4
    bra TestCharacter
    NextCharacter:
    cmpi.b #BACKSLASH,[a4]
    beq NameDone
    addq.l #1,a4
    addq.w #1,d7
    TestCharacter:
    tst.b [a4]
    bne NextCharacter
    NameDone:
    tst.b [a4]
    bne HasName
    tst.w [Frame::TO_END,a6]
    beq IsLast
    HasName:
    move.b [a4],d0
    ext.w d0
    move.w d0,[a7]
    move.l a5,-[a7]
    bsr.w CountDots
    addq.l #4,a7
    move.w d0,d6
    bge IsNoDots
    move.w d6,d0
    bra Return
    IsNoDots:
    tst.w d7
    beq HasLength
    move.l [Frame::NAME,a6],[a7]
    move.l a5,-[a7]
    bsr.w PackName
    addq.l #4,a7
    HasLength:
    move.w d7,d0
    bra Return
    IsLast:
    clr.w d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; Writes a directory's name of a file as text, with a period before the extension.
;; Out: d0 = the address of the text's end, a 0
.proc UnpackName
    .enum Frame
        NAME = 8
        TEXT = $C
    .endenum
    ; D7: the count.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::NAME,a6],a0
    tst.b [a0]
    beq.w Finish
    movea.l [Frame::NAME,a6],a5
    clr.w d7
    bra TestCharacter
    NextCharacter:
    movea.l [Frame::TEXT,a6],a0
    movea.l [Frame::NAME,a6],a1
    move.b [a1],[a0]
    addq.l #1,[Frame::NAME,a6]
    addq.l #1,[Frame::TEXT,a6]
    addq.w #1,d7
    TestCharacter:
    cmp.w #NAME_CHARACTERS,d7
    bge NameDone
    movea.l [Frame::NAME,a6],a0
    tst.b [a0]
    beq NameDone
    movea.l [Frame::NAME,a6],a0
    cmpi.b #' ',[a0]
    bne NextCharacter
    NameDone:
    cmpi.b #'.',[a5]
    beq Finish
    lea [8,a5],a0
    move.l a0,[Frame::NAME,a6]
    movea.l [Frame::NAME,a6],a0
    cmpi.b #' ',[a0]
    beq HasNoExtension
    movea.l [Frame::TEXT,a6],a0
    move.b #'.',[a0]
    addq.l #1,[Frame::TEXT,a6]
    bra CopyExtension
    HasNoExtension:
    bra Finish
    CopyExtension:
    clr.w d7
    bra TestExtension
    NextExtension:
    movea.l [Frame::TEXT,a6],a0
    movea.l [Frame::NAME,a6],a1
    move.b [a1],[a0]
    addq.l #1,[Frame::NAME,a6]
    addq.l #1,[Frame::TEXT,a6]
    addq.w #1,d7
    TestExtension:
    cmp.w #EXTENSION_CHARACTERS,d7
    bge Finish
    movea.l [Frame::NAME,a6],a0
    tst.b [a0]
    beq Finish
    movea.l [Frame::NAME,a6],a0
    cmpi.b #' ',[a0]
    bne NextExtension
    Finish:
    movea.l [Frame::TEXT,a6],a0
    clr.b [a0]
    move.l [Frame::TEXT,a6],d0
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; Writes a directory's path as text, those that it is in first, each with a backslash after it.
;; Out: d0 = the address after the text
.proc WritePath
    .enum Frame
        LOCALS = -4
        UNUSED = -4
        DIRECTORY = 8
        TEXT = $C
    .endenum
    link a6,#Frame::LOCALS
    movea.l [Frame::DIRECTORY,a6],a0
    tst.l [Directory::PARENT,a0]
    beq HasParents
    move.l [Frame::TEXT,a6],[a7]
    movea.l [Frame::DIRECTORY,a6],a0
    move.l [Directory::PARENT,a0],-[a7]
    bsr WritePath
    addq.l #4,a7
    move.l d0,[Frame::TEXT,a6]
    HasParents:
    move.l [Frame::TEXT,a6],[a7]
    move.l [Frame::DIRECTORY,a6],-[a7]
    bsr.w UnpackName
    addq.l #4,a7
    move.l d0,[Frame::TEXT,a6]
    movea.l [Frame::TEXT,a6],a0
    move.b #BACKSLASH,[a0]
    addq.l #1,[Frame::TEXT,a6]
    move.l [Frame::TEXT,a6],d0
    unlk a6
    rts
.endproc

;; Sees whether a path's name is `.` or `..`.
;; Out: d0 = -1 for `.`, -2 for `..`, 1 when the text is at its end, or else 0
.proc CountDots
    .enum Frame
        NAME = 8
        END = $C
    .endenum
    ; D7: the dots.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::NAME,a6],a5
    tst.b [a5]
    bne HasName
    moveq #1,d0
    bra Return
    HasName:
    clr.w d7
    bra StepCharacter
    NextCharacter:
    cmpi.b #'.',[a5]+
    bne IsName
    move.b [a5],d0
    ext.w d0
    cmp.b [Frame::END + 1,a6],d0
    bne StepCharacter
    move.w d7,d0
    bra Return
    StepCharacter:
    subq.w #1,d7
    move.w d7,d0
    cmp.w #$FFFD,d0
    bgt NextCharacter
    IsName:
    clr.w d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; Compares bytes.
;; Out: d0 = 1 when all are equal, or else 0
.proc AreBytesEqual
    .enum Frame
        COUNT = 8
        FIRST = $A
        SECOND = $E
    .endenum
    ; D7: the left.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    move.w [Frame::COUNT,a6],d7
    movea.l [Frame::FIRST,a6],a5
    movea.l [Frame::SECOND,a6],a4
    bra TestByte
    NextByte:
    cmpm.b [a5]+,[a4]+
    beq TestByte
    clr.w d0
    bra Return
    TestByte:
    move.w d7,d0
    subq.w #1,d7
    tst.w d0
    bne NextByte
    moveq #1,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc
