; retrocore: style=strict
;; TOS 1.04: TEXT FIELDS
;;
;; Text that is typed into dialogs, <EditedText>, and where dialogs go on the screen. The template of a text field has
;; an underline character for each place that takes a character. While a field is typed in, its text, its template and
;; what it allows are copied to <GemMemory::FIELD_TEXT> and behind it.

;; Puts a dialog into the middle of the screen under the menu bar, and tells which part of the screen it needs: the
;; AES's `form_center`.
;; In: a7 = the stack, with the return address, the tree, and the address for a <Rectangle>, which gets the dialog's
;;   rectangle with its second frame and its shadow
;; Uses: d0-d2, a0-a2
.proc CenterDialog
    .enum Frame
        LOCALS = -$10
        AREA = -$10
        DETAILS = -8
        BORDER = -4
        IGNORED = -2
        TREE = 8
        ANSWER = $C
    .endenum
    ; D7, D6, D5 and D4: the column, the line, the width and the height. D3: the address of the root's rectangle.
    link a6,#Frame::LOCALS
    movem.l d2-d7,-[a7]
    move.l [Frame::TREE,a6],d3
    add.l #$10,d3
    movea.l d3,a0
    addq.l #Rectangle::WIDTH,a0
    move.w [a0],d5
    movea.l d3,a0
    addq.l #Rectangle::HEIGHT,a0
    move.w [a0],d4
    move.w [GemScreenWidth],d7
    sub.w d5,d7
    ext.l d7
    divs #2,d7
    move.w [GemScreenHeight],d6
    sub.w [BoxHeight],d6
    sub.w d4,d6
    ext.l d6
    divs #2,d6
    add.w [BoxHeight],d6
    movea.l d3,a0
    move.w d7,[a0]
    movea.l d3,a0
    addq.l #Rectangle::Y,a0
    move.w d6,[a0]

    ; The second frame takes 3 pixels more on each side, but the place isn't moved past the screen's edge for it.
    movea.l [Frame::TREE,a6],a0
    adda.l #ScreenObject::STATE + 1,a0
    btst #4,[a0] ; <ObjectState::OUTLINED>
    beq TestShadow
    cmp.w #3,d7
    blt TakeLeft
    moveq #3,d0
    bra MoveLeft
    TakeLeft:
    move.w d7,d0
    MoveLeft:
    sub.w d0,d7
    cmp.w #3,d6
    blt TakeTop
    moveq #3,d0
    bra MoveUp
    TakeTop:
    move.w d6,d0
    MoveUp:
    sub.w d0,d6
    addq.w #6,d5
    addq.w #6,d4
    TestShadow:
    movea.l [Frame::TREE,a6],a0
    adda.l #ScreenObject::STATE + 1,a0
    btst #5,[a0] ; <ObjectState::SHADOWED>
    beq SetAnswer

    ; The shadow is twice as thick as the root's border.
    pea [Frame::BORDER,a6]
    pea [Frame::AREA,a6]
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    pea [Frame::IGNORED,a6]
    pea [Frame::DETAILS,a6]
    clr.w -[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem TakeObjectDetails
    adda.w #30,a7
    tst.w [Frame::BORDER,a6]
    ble NegateBorder
    move.w [Frame::BORDER,a6],d0
    bra AddShadow
    NegateBorder:
    move.w [Frame::BORDER,a6],d0
    neg.w d0
    AddShadow:
    move.w d0,[Frame::BORDER,a6]
    move.w [Frame::BORDER,a6],d0
    asl.w #1,d0
    move.w d0,[Frame::BORDER,a6]
    add.w [Frame::BORDER,a6],d5
    add.w [Frame::BORDER,a6],d4
    SetAnswer:
    move.w d4,[a7]
    move.w d5,-[a7]
    move.w d6,-[a7]
    move.w d7,-[a7]
    move.l [Frame::ANSWER,a6],-[a7]
    CallGem MakeRectangle
    adda.w #10,a7
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Finds a character in a template, and counts the places in front of it.
;; In: a7 = the stack, with the return address, the address in the template, the number of the place there, and the
;;   character, two words
;; Out: d0 = the number of the first place behind the character, or without the character the number of all places
;; Uses: d1-d2, a0-a2
.proc FindInTemplate
    .enum Frame
        TEMPLATE = 8
        PLACE = $C
        CHARACTER = $E
    .endenum
    ; D7: the place.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [Frame::TEMPLATE,a6],a5
    move.w [Frame::PLACE,a6],d7
    bra TestCharacter
    NextCharacter:
    cmpi.b #'_',[a5]+
    bne TestCharacter
    addq.w #1,d7
    TestCharacter:
    tst.b [a5]
    beq Return
    move.b [a5],d0
    ext.w d0
    cmp.b [Frame::CHARACTER + 1,a6],d0
    bne NextCharacter
    Return:
    move.w d7,d0
    ReturnGem SAVED_D7 | SAVED_A5
.endproc

;; Puts a character into a text, and cuts what then is too long.
;; In: a7 = the stack, with the return address, the text, the place for the character, the character, and the bytes that
;;   the text can have with its 0, three words
;; Uses: d0-d2, a0-a2
.proc InsertCharacter
    .enum Frame
        TEXT = 8
        PLACE = $C
        CHARACTER = $E
        TEXT_BYTES = $10
    .endenum
    ; D5: the length. D6: the place. D7: the most bytes.
    link a6,#0
    movem.l d4-d7/a5,-[a7]
    movea.l [Frame::TEXT,a6],a5
    move.w [Frame::TEXT_BYTES,a6],d7
    move.l a5,[a7]
    CallGem MeasureText
    move.w d0,d5
    move.w d5,d6
    bra TestIfMoved
    MoveNext:
    movea.l a5,a0
    movea.w d6,a1
    adda.l a1,a0
    movea.l a5,a1
    movea.w d6,a2
    adda.l a2,a1
    move.b [-1,a1],[a0]
    subq.w #1,d6
    TestIfMoved:
    cmp.w [Frame::PLACE,a6],d6
    bgt MoveNext
    movea.l a5,a0
    movea.w d6,a1
    adda.l a1,a0
    move.b [Frame::CHARACTER + 1,a6],[a0]
    move.w d5,d0
    addq.w #1,d0
    cmp.w d0,d7
    ble CutText
    movea.l a5,a0
    movea.w d5,a1
    adda.l a1,a0
    clr.b [1,a0]
    bra Return
    CutText:
    movea.l a5,a0
    movea.w d7,a1
    adda.l a1,a0
    clr.b [-1,a0]
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Finds the place in a template where a character of the text goes. Behind the template's last place it is the one
;; right behind that.
;; In: a7 = the stack, with the return address, the template, and the number of the text's characters in front, a word
;; Out: d0 = the distance from the template's start
;; Uses: d1-d2, a0-a2
.proc FindPlace
    .enum Frame
        TEMPLATE = 8
        COUNT = $C
    .endenum
    ; D6: the place. D7: the count.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    movea.l [Frame::TEMPLATE,a6],a5
    move.w [Frame::COUNT,a6],d7

    ; It skips as many places as there are characters in front, without a look at the template's end.
    clr.w d6
    bra TestIfSkipped
    NextPlace:
    movea.l a5,a0
    movea.w d6,a1
    adda.l a1,a0
    cmpi.b #'_',[a0]
    bne Skip
    subq.w #1,d7
    Skip:
    addq.w #1,d6
    TestIfSkipped:
    tst.w d7
    bgt NextPlace

    ; Then it looks for the next place.
    bra TestIfPlace
    SkipText:
    addq.w #1,d6
    TestIfPlace:
    tst.b [0,a5,d6.w]
    beq TestIfEnd
    movea.l a5,a0
    movea.w d6,a1
    adda.l a1,a0
    cmpi.b #'_',[a0]
    bne SkipText

    ; At the end it goes back to the last place. Without a place in the template it comes to the byte in front of the
    ; template.
    TestIfEnd:
    movea.l a5,a0
    movea.w d6,a1
    adda.l a1,a0
    tst.b [a0]
    bne Return
    bra TestIfLast
    GoBack:
    subq.w #1,d6
    TestIfLast:
    movea.l a5,a0
    movea.w d6,a1
    adda.l a1,a0
    cmpi.b #'_',[a0]
    beq TestIfText
    tst.w d6
    bge GoBack
    TestIfText:
    tst.b [0,a5,d6.w]
    beq Return
    addq.w #1,d6
    Return:
    move.w d6,d0
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Tells where a character of a text field is on the screen. It takes <FieldDetails>. All fonts count as the normal one.
;; In: a7 = the stack, with the return address, the tree, the object, and the character's distance from the template's
;;   start, two words, and the address for a <Rectangle>
;; Uses: d0-d2, a0-a2
.proc GetCharacterArea
    .enum Frame
        LOCALS = -$A
        FITTING = -$A
        AREA = -8
        TREE = 8
        OBJECT = $C
        CHARACTER = $E
        ANSWER = $10
    .endenum
    ; D6: the object. D7: the tree.
    link a6,#Frame::LOCALS
    movem.l d5-d7/a5,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    movea.l [Frame::ANSWER,a6],a5
    pea [Frame::AREA,a6]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallGem GetObjectArea, GetObjectArea2
    adda.w #10,a7
    pea [Frame::AREA,a6]
    move.l [Frame::AREA + Rectangle::WIDTH,a6],-[a7]
    move.l [FieldDetails + EditedText::TEMPLATE],-[a7]
    move.w [FieldDetails + EditedText::FONT],-[a7]
    move.w [FieldDetails + EditedText::ALIGN],-[a7]
    CallGem PlaceText
    adda.w #16,a7
    move.w d0,[Frame::FITTING,a6]
    move.w [Frame::CHARACTER,a6],d0
    muls [LetterWidth],d0
    add.w [Frame::AREA,a6],d0
    move.w d0,[a5]
    move.w [Frame::AREA + Rectangle::Y,a6],[Rectangle::Y,a5]
    move.w [LetterWidth],[Rectangle::WIDTH,a5]
    move.w [LetterHeight],[Rectangle::HEIGHT,a5]
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Draws some characters of a text field, or the cursor. It inverts the cursor's line, so drawing that again takes it
;; away.
;; In: a7 = the stack, with the return address, the tree, the object, the first character's distance from the template's
;;   start, and the number of characters, or 0 for the cursor in front of that character, three words
;; Uses: d0-d2, a0-a2
.proc DrawFieldPart
    .enum Frame
        LOCALS = -$14
        AREA = -$10
        OLD_AREA = -8
        TREE = 8
        OBJECT = $C
        CHARACTER = $E
        COUNT = $10
    .endenum
    link a6,#Frame::LOCALS
    pea [Frame::AREA,a6]
    move.l [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallNear GetCharacterArea
    adda.w #12,a7
    tst.w [Frame::COUNT,a6]
    beq PrepareCursor

    ; The characters are drawn with the whole field, but only their part of the screen changes.
    move.w [Frame::COUNT,a6],d0
    subq.w #1,d0
    muls [LetterWidth],d0
    add.w d0,[Frame::AREA + Rectangle::WIDTH,a6]
    bra DrawIt

    ; The cursor is 3 pixels higher than the characters, and 3 lower.
    PrepareCursor:
    move.w #1,[a7]
    move.w #INVERT_MODE,-[a7]
    clr.w -[a7]
    CallGem SetColors, SetColors2
    addq.l #4,a7
    subq.w #3,[Frame::AREA + Rectangle::Y,a6]
    addq.w #6,[Frame::AREA + Rectangle::HEIGHT,a6]
    DrawIt:
    move.l a6,[a7]
    subq.l #8,[a7]
    CallGem GetDrawingArea, GetDrawingArea2
    move.l a6,[a7]
    addi.l #Frame::AREA,[a7]
    CallGem SetDrawingArea
    tst.w [Frame::COUNT,a6]
    beq DrawCursor
    clr.w [a7]
    move.w [Frame::OBJECT,a6],-[a7]
    move.l [Frame::TREE,a6],-[a7]
    CallGem DrawObjects
    addq.l #6,a7
    bra SetOldArea
    DrawCursor:
    move.w [Frame::AREA + Rectangle::Y,a6],[a7]
    move.w [Frame::AREA + Rectangle::HEIGHT,a6],d0
    add.w d0,[a7]
    subq.w #1,[a7]
    move.w [Frame::AREA,a6],-[a7]
    move.l [Frame::AREA,a6],-[a7]
    CallGem DrawStraightLine, DrawStraightLine2
    addq.l #6,a7
    SetOldArea:
    move.l a6,[a7]
    subq.l #8,[a7]
    CallGem SetDrawingArea
    ReturnGem 0
.endproc

;; Whether a character is in a list, such as `0..9a..z_`, of characters and of ranges. Bytes from $80 on are below 0 for
;; the comparisons.
;; In: a7 = the stack, with the return address, the character, a word, and the list's address
;; Out: d0 = 1 when it is in the list, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc IsInRanges
    .enum Frame
        CHARACTER = 9
        LIST = $A
    .endenum
    ; D5: the last. D6: the first. D7: the character.
    link a6,#0
    movem.l d4-d7/a5,-[a7]
    move.b [Frame::CHARACTER,a6],d7
    movea.l [Frame::LIST,a6],a5
    bra TestIfEnd
    NextRange:
    move.b [a5]+,d0
    ext.w d0
    move.b d0,d5
    move.b d0,d6
    cmpi.b #'.',[a5]
    bne TestRange
    cmpi.b #'.',[1,a5]
    bne TestRange
    addq.l #2,a5
    move.b [a5]+,d5
    TestRange:
    cmp.b d6,d7
    blt TestIfEnd
    cmp.b d5,d7
    bgt TestIfEnd
    moveq #1,d0
    bra Return
    TestIfEnd:
    tst.b [a5]
    bne NextRange
    clr.w d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Whether a place of a text field takes a character. For some places a small letter becomes a capital.
;;
;; The place's letter tells what it takes. `9`: digits. `A`: capitals and the space. `a`: letters and the space. `N`:
;; digits, capitals and the space. `n`: digits, letters and the space. `f`: digits, letters and `_`. `F`: also `:`, `?`
;; and `*`. `p`: digits, letters, `_`, `:` and `\`. `P`: also `.`, `?` and `*`. `X` and `x`: everything. Small letters
;; become capitals for `F`, `f`, `P`, `p` and `x`.
;; In: a7 = the stack, with the return address, the character's address, and the place's letter, a word
;; Out: d0 = 1 when it is taken, and otherwise 0
;; Uses: d1-d2, a0-a2
.proc IsAllowed
    .enum Frame
        CHARACTER = 8
        LETTER = $C
    .endenum
    ; D6: the number of the text with the ranges, the AES's texts from 1 on, or -1. D7: 1 when small letters become
    ; capitals.
    link a6,#0
    movem.l d5-d7/a5,-[a7]
    movea.l [Frame::CHARACTER,a6],a5
    moveq #1,d7
    moveq #-1,d6
    move.b [Frame::LETTER + 1,a6],d0
    ext.w d0
    bra FindLetter
    Digits:
    moveq #1,d6
    clr.w d7
    bra TestRanges
    Capitals:
    moveq #2,d6
    bra TestRanges
    DigitsAndCapitals:
    moveq #3,d6
    bra TestRanges
    PathWithWildcards:
    moveq #4,d6
    bra TestRanges
    PathOnly:
    moveq #5,d6
    bra TestRanges
    NameWithWildcards:
    moveq #6,d6
    bra TestRanges
    NameOnly:
    moveq #7,d6
    bra TestRanges
    Letters:
    moveq #8,d6
    clr.w d7
    bra TestRanges
    DigitsAndLetters:
    moveq #9,d6
    clr.w d7
    bra TestRanges
    MakeCapital:
    move.b [a5],d0
    ext.w d0
    move.w d0,[a7]
    CallGem ToCapital
    move.b d0,[a5]
    moveq #1,d0
    bra Return
    TakeIt:
    moveq #1,d0
    bra Return
    OtherLetter:
    bra TestRanges
    FindLetter:
    ext.l d0
    movea.l #FieldLetters,a0
    moveq #12 - 1,d1
    NextLetter:
    cmp.l [a0]+,d0
    dbeq d1,NextLetter

    ; The entry behind the letter's, 12 longs on, is the routine. After the last letter it is that for others.
    movea.l [4 * 11,a0],a0
    jmp [a0]
    TestRanges:
    cmp.w #-1,d6
    beq Refuse
    move.w d6,[a7]
    CallGem FindSystemText
    move.l d0,[a7]
    move.b [a5],d0
    ext.w d0
    move.w d0,-[a7]
    CallNear IsInRanges
    addq.l #2,a7
    tst.w d0
    beq Refuse
    tst.w d7
    beq Allow
    move.b [a5],d0
    ext.w d0
    move.w d0,[a7]
    CallGem ToCapital
    move.b d0,[a5]
    Allow:
    moveq #1,d0
    bra Return
    Refuse:
    clr.w d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7 | SAVED_A5
.endproc

;; Tells which part of a text field has the text from a character to its end.
;; In: a7 = the stack, with the return address, the number of the character in <GemMemory::FIELD_TEXT>, a word, and the
;;   addresses for the two distances from the template's start: that of the character and that of the text's end
;; Uses: d0-d2, a0-a2
.proc GetTypedPart
    .enum Frame
        CHARACTER = 8
        FIRST_ANSWER = $A
        END_ANSWER = $E
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l #GemData,a5
    move.w [Frame::CHARACTER,a6],[a7]
    pea [GemMemory::FIELD_TEMPLATE,a5]
    CallNear FindPlace
    addq.l #4,a7
    move.w d0,-[a7]
    movea.l [Frame::FIRST_ANSWER,a6],a0
    move.w [a7]+,[a0]
    move.l a5,[a7]
    addi.l #GemMemory::FIELD_TEXT,[a7]
    CallGem MeasureText
    move.w d0,[a7]
    pea [GemMemory::FIELD_TEMPLATE,a5]
    CallNear FindPlace
    addq.l #4,a7
    move.w d0,-[a7]
    movea.l [Frame::END_ANSWER,a6],a0
    move.w [a7]+,[a0]
    ReturnGem SAVED_A5
.endproc

;; Takes a character out of <GemMemory::FIELD_TEXT>.
;; In: a7 = the stack, with the return address, and the character's number, a word
;; Out: d0 = 0, or 1 when the text ends there
;; Uses: d1-d2, a0-a2
.proc DeleteCharacter
    .enum Frame
        CHARACTER = 8
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l #GemData,a5
    movea.l a5,a0
    movea.w [Frame::CHARACTER,a6],a1
    adda.l a1,a0
    tst.b [GemMemory::FIELD_TEXT,a0]
    beq NothingThere
    move.l a5,d0
    move.w [Frame::CHARACTER,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #GemMemory::FIELD_TEXT,[a7]
    move.l a5,d0
    move.w [Frame::CHARACTER,a6],d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #GemMemory::FIELD_TEXT + 1,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    clr.w d0
    bra Return
    NothingThere:
    moveq #1,d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Shows the cursor in a text field, or takes a key for it: the AES's `objc_edit`.
;; In: a7 = the stack, with the return address; the tree; the object and the key, two words; the address of a word with
;;   the number of the character that the cursor is in front of, which it changes; and a word that is 1 to start, 2 for
;;   a key, 3 to end, or 0 to do nothing
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc EditField
    .enum Frame
        LOCALS = -$32
        CHARACTER = -$2E
        NEW_END = -$2C
        NEW_FIRST = -$2A
        END = -$28
        FIRST = -$26
        IS_SAME = -$24
        ALLOWED_LENGTH = -$22
        COUNT = -8
        FLAGS = -6
        LENGTH = -4
        FOUND = -2
        TREE = 8
        OBJECT = $C
        KEY = $E
        PLACE = $10
        ACTION = $14
    .endenum
    ; D7: the tree. D6: the object. D5: the address of its details. D4: 1 when the field was full. D3: the cursor's
    ; distance from the template's start. A5: the address of the character's number.
    link a6,#Frame::LOCALS
    movem.l d2-d7/a4-a5,-[a7]
    move.l [Frame::TREE,a6],d7
    move.w [Frame::OBJECT,a6],d6
    movea.l [Frame::PLACE,a6],a5
    movea.l #GemData,a4
    tst.w [Frame::ACTION,a6]
    beq ReturnAtOnce
    tst.w d6
    bgt GetDetails
    ReturnAtOnce:
    moveq #1,d0
    bra.w Return
    GetDetails:
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    addq.l #ScreenObject::FLAGS,a0
    move.w [a0],[Frame::FLAGS,a6]
    movea.l d7,a0
    move.w d6,d1
    muls #ScreenObject::SIZE,d1
    adda.l d1,a0
    adda.l #ScreenObject::DETAILS,a0
    move.l [a0],d5
    btst #0,[Frame::FLAGS,a6] ; <ObjectFlag::INDIRECT_DETAILS>
    beq CopyDetails
    movea.l d5,a0
    move.l [a0],d5
    CopyDetails:
    move.w #28,[a7]
    move.l d5,-[a7]
    move.l #FieldDetails,-[a7]
    CallGem CopyBytesDown
    addq.l #8,a7
    move.l [FieldDetails + EditedText::TEMPLATE],[a7]
    pea [GemMemory::FIELD_TEMPLATE,a4]
    CallGem CopyText
    addq.l #4,a7
    move.l [FieldDetails],[a7]
    pea [GemMemory::FIELD_TEXT,a4]
    CallGem CopyText
    addq.l #4,a7
    move.l [FieldDetails + EditedText::ALLOWED],[a7]
    pea [GemMemory::FIELD_ALLOWED,a4]
    CallGem CopyText
    addq.l #4,a7

    ; The last letter of what the field allows is repeated for the places behind it.
    move.w d0,[Frame::ALLOWED_LENGTH,a6]
    move.w d0,[Frame::LENGTH,a6]
    bra TestIfRepeated
    RepeatLetter:
    movea.l a4,a0
    movea.w [Frame::LENGTH,a6],a1
    adda.l a1,a0
    movea.l a4,a1
    movea.w [Frame::ALLOWED_LENGTH,a6],a2
    adda.l a2,a1
    move.b [GemMemory::FIELD_ALLOWED - 1,a1],[GemMemory::FIELD_ALLOWED,a0]
    addq.w #1,[Frame::LENGTH,a6]
    TestIfRepeated:
    tst.w [Frame::ALLOWED_LENGTH,a6]
    ble MakeLine
    move.w [FieldDetails + EditedText::TEMPLATE_BYTES],d0
    cmp.w [Frame::LENGTH,a6],d0
    bgt RepeatLetter
    MakeLine:
    movea.l a4,a0
    movea.w [Frame::LENGTH,a6],a1
    adda.l a1,a0
    clr.b [GemMemory::FIELD_ALLOWED,a0]
    pea [GemMemory::FIELD_LINE,a4]
    pea [GemMemory::FIELD_TEMPLATE,a4]
    pea [GemMemory::FIELD_TEXT,a4]
    move.w [FieldDetails + EditedText::ALIGN],-[a7]
    CallGem FillTemplate, FillTemplate2
    adda.w #14,a7
    move.w [Frame::ACTION,a6],d0
    bra.w ChooseAction

    ; At the start the cursor goes behind the text.
    Start:
    move.l a4,[a7]
    addi.l #GemMemory::FIELD_TEXT,[a7]
    CallGem MeasureText
    move.w d0,[a5]
    bra.w DrawCursor

    ; First the cursor is taken away. The key's routine sets <Frame::IS_SAME> to 0 when it has changed the text.
    TakeKey:
    move.w #1,[Frame::IS_SAME,a6]
    pea [Frame::END,a6]
    pea [Frame::FIRST,a6]
    move.w [a5],-[a7]
    CallNear GetTypedPart
    adda.w #10,a7
    move.w [Frame::FIRST,a6],d3
    clr.w [a7]
    move.w d3,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallNear DrawFieldPart
    addq.l #8,a7
    move.w [Frame::KEY,a6],d0
    bra.w FindKey
    Backspace:
    tst.w [a5]
    ble BackspaceDone
    subq.w #1,[a5]
    move.w [a5],[a7]
    CallNear DeleteCharacter
    move.w d0,[Frame::IS_SAME,a6]
    BackspaceDone:
    bra.w TakeText
    Escape:
    clr.w [a5]
    clr.b [GemMemory::FIELD_TEXT,a4]
    clr.w [Frame::IS_SAME,a6]
    bra.w TakeText
    Delete:
    move.w [FieldDetails + EditedText::TEXT_BYTES],d0
    subq.w #2,d0
    cmp.w [a5],d0
    blt DeleteDone
    move.w [a5],[a7]
    CallNear DeleteCharacter
    move.w d0,[Frame::IS_SAME,a6]
    DeleteDone:
    bra.w TakeText
    GoLeft:
    tst.w [a5]
    ble GoLeftDone
    subq.w #1,[a5]
    GoLeftDone:
    bra.w TakeText
    GoRight:
    move.l a4,[a7]
    addi.l #GemMemory::FIELD_TEXT,[a7]
    CallGem MeasureText
    cmp.w [a5],d0
    ble GoRightDone
    addq.w #1,[a5]
    GoRightDone:
    bra.w TakeText

    ; A character at the end of a full field takes the place of the last one.
    TypeCharacter:
    clr.w d4
    move.w [FieldDetails + EditedText::TEXT_BYTES],d0
    subq.w #2,d0
    cmp.w [a5],d0
    bge TestCharacter
    subq.w #1,d3
    move.w d3,[Frame::FIRST,a6]
    moveq #1,d4
    subq.w #1,[a5]
    TestCharacter:
    move.w [Frame::KEY,a6],d0
    and.w #$FF,d0
    move.b d0,[Frame::CHARACTER,a6]
    tst.b [Frame::CHARACTER,a6]
    beq.w TypeDone
    movea.l a4,a0
    movea.w [a5],a1
    adda.l a1,a0
    move.b [GemMemory::FIELD_ALLOWED,a0],d0
    ext.w d0
    move.w d0,[a7]
    pea [Frame::CHARACTER,a6]
    CallNear IsAllowed
    addq.l #4,a7
    tst.w d0
    beq NotAllowed
    move.w [FieldDetails + EditedText::TEXT_BYTES],[a7]
    move.b [Frame::CHARACTER,a6],d0
    ext.w d0
    move.w d0,-[a7]
    move.w [a5],-[a7]
    pea [GemMemory::FIELD_TEXT,a4]
    CallNear InsertCharacter
    addq.l #8,a7
    addq.w #1,[a5]
    clr.w [Frame::IS_SAME,a6]
    bra TypeDone

    ; A character that isn't allowed, but is in the template further on, moves the cursor behind it. The places between
    ; are filled with spaces. When fewer than two places are behind the character, nothing happens.
    NotAllowed:
    tst.w d4
    beq FindCharacter
    addq.w #1,[a5]
    addq.w #1,d3
    FindCharacter:
    move.b [Frame::CHARACTER,a6],d0
    ext.w d0
    move.w d0,[a7]
    move.w [a5],-[a7]
    move.l a4,d0
    move.w d3,d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    addi.l #GemMemory::FIELD_TEMPLATE,[a7]
    CallNear FindInTemplate
    addq.l #6,a7
    move.w d0,[Frame::FOUND,a6]
    move.w [FieldDetails + EditedText::TEXT_BYTES],d0
    subq.w #2,d0
    cmp.w [Frame::FOUND,a6],d0
    ble TypeDone
    move.l a4,d0
    move.w [a5],d1
    ext.l d1
    add.l d1,d0
    move.l d0,[a7]
    addi.l #GemMemory::FIELD_TEXT,[a7]
    move.w #'9' << 8 | ' ',-[a7] ; only the space counts
    move.w [Frame::FOUND,a6],-[a7]
    move.w [a5],d0
    sub.w d0,[a7]
    CallGem FillMemory
    addq.l #4,a7
    movea.l a4,a0
    movea.w [Frame::FOUND,a6],a1
    adda.l a1,a0
    clr.b [GemMemory::FIELD_TEXT,a0]
    move.w [Frame::FOUND,a6],[a5]
    clr.w [Frame::IS_SAME,a6]
    TypeDone:
    bra TakeText
    FindKey:
    ext.l d0
    movea.l #FieldKeys,a0
    moveq #6 - 1,d1
    NextKey:
    cmp.l [a0]+,d0
    dbeq d1,NextKey

    ; The entry 6 longs on is the key's routine.
    movea.l [4 * 5,a0],a0
    jmp [a0]

    ; The field's own text changes, and what is new on the screen is drawn: from the smaller of the two starts to the
    ; larger of the two ends.
    TakeText:
    pea [GemMemory::FIELD_TEXT,a4]
    move.l [FieldDetails],-[a7]
    CallGem CopyText
    addq.l #8,a7
    tst.w [Frame::IS_SAME,a6]
    bne KeyDone
    pea [GemMemory::FIELD_LINE,a4]
    pea [GemMemory::FIELD_TEMPLATE,a4]
    pea [GemMemory::FIELD_TEXT,a4]
    move.w [FieldDetails + EditedText::ALIGN],-[a7]
    CallGem FillTemplate, FillTemplate2
    adda.w #14,a7
    pea [Frame::NEW_END,a6]
    pea [Frame::NEW_FIRST,a6]
    move.w [a5],-[a7]
    CallNear GetTypedPart
    adda.w #10,a7
    move.w [Frame::NEW_FIRST,a6],[a7]
    move.w [Frame::FIRST,a6],-[a7]
    CallGem GetSmaller
    addq.l #2,a7
    move.w d0,[Frame::FIRST,a6]
    move.w [Frame::NEW_END,a6],[a7]
    move.w [Frame::END,a6],-[a7]
    CallGem GetLarger
    addq.l #2,a7
    sub.w [Frame::FIRST,a6],d0
    move.w d0,[Frame::COUNT,a6]
    tst.w [Frame::COUNT,a6]
    beq KeyDone
    move.w [Frame::COUNT,a6],[a7]
    move.w [Frame::FIRST,a6],-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallNear DrawFieldPart
    addq.l #8,a7
    KeyDone:
    bra DrawCursor
    End:
    bra DrawCursor
    ChooseAction:
    cmp.w #1,d0
    beq.w Start
    cmp.w #2,d0
    beq.w TakeKey
    cmp.w #3,d0
    beq End

    ; For all three the cursor's line is inverted, which at the end takes it away.
    DrawCursor:
    move.w [a5],[a7]
    pea [GemMemory::FIELD_TEMPLATE,a4]
    CallNear FindPlace
    addq.l #4,a7
    move.w d0,d3
    clr.w [a7]
    move.w d3,-[a7]
    move.w d6,-[a7]
    move.l d7,-[a7]
    CallNear DrawFieldPart
    addq.l #8,a7
    moveq #1,d0
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Puts a text into the places of a template, from the left, or for a text that lies at the right from its end. A text
;; that starts with `@` is made empty.
;; In: a7 = the stack, with the return address; how the text lies, <EditedText::ALIGN>, a word; and the addresses of the
;;   text, the template and the room for the line
;; Uses: d0-d2, a0-a2
.proc FillTemplate
    .enum Frame
        LOCALS = -$C
        TEXT_END = -$C
        TEMPLATE_END = -8
        LINE_END = -4
        ALIGN = 8
        TEXT = $A
        TEMPLATE = $E
        LINE = $12
    .endenum
    ; D5: the text length. D6: the length. D7: the step.
    link a6,#Frame::LOCALS
    movem.l d4-d7/a3-a5,-[a7]
    movea.l [Frame::TEXT,a6],a0
    cmpi.b #'@',[a0]
    bne MeasureThem
    clr.b [a0]
    MeasureThem:
    movea.l [Frame::LINE,a6],a5
    movea.l [Frame::TEMPLATE,a6],a4
    movea.l [Frame::TEXT,a6],a3
    move.l [Frame::TEMPLATE,a6],[a7]
    CallGem MeasureText
    move.w d0,d6
    move.l [Frame::TEXT,a6],[a7]
    CallGem MeasureText
    move.w d0,d5
    moveq #1,d7
    movea.l a5,a0
    movea.w d6,a1
    adda.l a1,a0
    clr.b [a0]
    cmpi.w #1,[Frame::ALIGN,a6]
    bne SetEnds
    moveq #-1,d7
    adda.w d6,a5
    subq.l #1,a5
    adda.w d6,a4
    subq.l #1,a4
    adda.w d5,a3
    subq.l #1,a3
    SetEnds:
    move.l a5,d0
    move.w d7,d1
    muls d6,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[Frame::LINE_END,a6]
    move.l a4,d0
    move.w d7,d1
    muls d6,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[Frame::TEMPLATE_END,a6]
    move.l a3,d0
    move.w d7,d1
    muls d5,d1
    ext.l d1
    add.l d1,d0
    move.l d0,[Frame::TEXT_END,a6]
    bra TestIfDone
    NextCharacter:
    cmpi.b #'_',[a4]
    beq FillPlace
    move.b [a4],[a5]
    bra GoOn
    FillPlace:
    cmpa.l [Frame::TEXT_END,a6],a3
    beq LeavePlace
    move.b [a3],[a5]
    adda.w d7,a3
    bra GoOn
    LeavePlace:
    move.b #'_',[a5]
    GoOn:
    adda.w d7,a5
    adda.w d7,a4
    TestIfDone:
    cmpa.l [Frame::TEMPLATE_END,a6],a4
    bne NextCharacter
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A3 | SAVED_A4 | SAVED_A5
.endproc
