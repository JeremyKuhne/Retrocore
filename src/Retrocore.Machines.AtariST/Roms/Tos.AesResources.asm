; retrocore: style=strict
;; TOS: RESOURCES
;;
;; Resources: files with the trees, texts and pictures of a program. A file has distances from its start,
;; <ResourceHeader>, where a program needs addresses, and counts characters for the places of its objects.
;; <LoadResource> changes both.

;; Makes pixels of an object's place and size, which a resource has in characters: the AES's `rsrc_obfix`.
;; In: a7 = the stack, with the return address, the tree, and the object, a word
;; Out: d0 = 1
;; Uses: d1-d2, a0-a2
.proc FixObject
    .enum Frame
        TREE = 8
        OBJECT = $C
    .endenum
    ; D5: the area. D6: whether it is across. D7: the index.
    link a6,#0
    movem.l d4-d7,-[a7]
    move.w [Frame::OBJECT,a6],d0
    muls #ScreenObject::SIZE,d0
    move.l d0,d5
    add.l [Frame::TREE,a6],d5
    add.l #ScreenObject::X,d5
    moveq #1,d6
    clr.w d7
    bra TestIfDone
    NextWord:
    move.w d6,[a7]
    move.l d5,d0
    move.w d7,d1
    asl.w #1,d1
    ext.l d1
    add.l d1,d0
    move.l d0,-[a7]
    CallNear ScaleCoordinate
    addq.l #4,a7
    tst.w d6
    beq AcrossNext
    clr.w d0
    bra SetAcross
    AcrossNext:
    moveq #1,d0
    SetAcross:
    move.w d0,d6
    addq.w #1,d7
    TestIfDone:
    cmp.w #4,d7
    blt NextWord
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Copies one of the AES's own texts to <GemMemory::SEARCH>.
;; In: a7 = the stack, with the return address, and the text's number, a word
;; Out: d0 = the copy's address
;; Uses: d1-d2, a0-a2
.proc FindSystemText
    .enum Frame
        LOCALS = -8
        TEXT = -4
        NUMBER = 8
    .endenum
    link a6,#Frame::LOCALS
    .if TOS_VERSION < $104
    move.l a6,[a7]
    subq.l #4,[a7] ; <Frame::TEXT>
    .else
    pea [Frame::TEXT,a6]
    .endif
    move.w [Frame::NUMBER,a6],-[a7]
    move.w #TEXT_RESOURCE,-[a7]
    move.l [GemGlobals],-[a7]
    CallNear FindResource
    .if TOS_VERSION < $104
    addq.l #8,a7
    .else
    adda.w #12,a7
    .endif
    move.l [Frame::TEXT,a6],[a7]
    move.l #GemData + GemMemory::SEARCH,-[a7]
    CallGem CopyText
    addq.l #4,a7
    move.l #GemData + GemMemory::SEARCH,d0
    ReturnGem 0
.endproc

;; Tells the address of a record or a table's entry in <ResourceNow>.
;; In: a7 = the stack, with the return address, the entry's number, the number of the header's word with the table's
;;   distance, and the bytes of an entry, three words
;; Out: d0 = the address
;; Uses: d1-d2, a0-a2
.proc GetTableEntry
    .enum Frame
        LOCALS = -6
        DISTANCE = -2
        INDEX = 8
        HEADER_WORD = $A
        BYTES = $C
    .endenum
    link a6,#Frame::LOCALS
    movea.w [Frame::HEADER_WORD,a6],a0
    adda.w a0,a0
    adda.l [ResourceNow],a0
    move.w [a0],[Frame::DISTANCE,a6]
    clr.l d0
    move.w [Frame::DISTANCE,a6],d0
    move.w [Frame::BYTES,a6],d1
    muls [Frame::INDEX,a6],d1
    add.l d1,d0
    add.l [ResourceNow],d0
    ReturnGem 0
.endproc

;; Tells the address of something in <ResourceNow>.
;; In: a7 = the stack, with the return address, the kind, from <TREE_RESOURCE> to <PICTURES_RESOURCE>, and the number
;;   among its kind, two words
;; Out: d0 = the address, or -1 for another kind. The number isn't checked.
;; Uses: d1-d2, a0-a2
.proc GetResourceAddress
    .enum Frame
        LOCALS = -4
        OFFSET = -4
        IS_KNOWN = -2
        KIND = 8
        NUMBER = $A
    .endenum
    ; D7: the kind. D6: the number. D3 and D4: the header's word and the size of the kind's records, for
    ; <GetTableEntry>.
    .if TOS_VERSION < $104
    link a6,#-2
    .else
    link a6,#Frame::LOCALS
    .endif
    movem.l d2-d7,-[a7]
    move.w [Frame::KIND,a6],d7
    move.w [Frame::NUMBER,a6],d6
    move.w #1,[Frame::IS_KNOWN,a6]
    move.w d7,d0
    bra.w ChooseKind
    Tree:
    move.w d6,d0
    lsl.w #2,d0
    .if TOS_VERSION < $104
    move.w d0,[TreeOffset]
    .else
    move.w d0,[Frame::OFFSET,a6]
    .endif
    suba.l a0,a0
    .if TOS_VERSION < $104
    movea.w [TreeOffset],a0
    .else
    movea.w [Frame::OFFSET,a6],a0
    .endif
    movea.l [ResourceOwner],a1
    adda.l #GlobalArray::TREES,a1
    movea.l [a1],a1
    move.l [0,a0,a1.l],d0
    bra.w Return
    Object:
    moveq #ResourceHeader::OBJECTS / 2,d3
    moveq #ScreenObject::SIZE,d4
    bra.w GetEntry

    ; The text's address is the first long of its record, so its place is that of the record.
    Text:
    moveq #ResourceHeader::TEXTS / 2,d3
    moveq #EditedText::SIZE,d4
    bra.w GetEntry

    ; It is the same with an icon's mask.
    Icon:
    moveq #ResourceHeader::ICONS / 2,d3
    moveq #IconDetails::SIZE,d4
    bra.w GetEntry
    Picture:
    moveq #ResourceHeader::PICTURES / 2,d3
    moveq #PictureDetails::SIZE,d4
    bra.w GetEntry
    ObjectDetails:
    move.w d6,[a7]
    move.w #OBJECT_RESOURCE,-[a7]
    CallNearest GetResourceAddress
    addq.l #2,a7
    move.l d0,d5
    move.l d5,d0
    add.l #ScreenObject::DETAILS,d0
    bra.w Return
    TemplateOrAllowed:
    move.w d6,[a7]
    move.w #EDITED_TEXT_RESOURCE,-[a7]
    CallNearest GetResourceAddress
    addq.l #2,a7
    move.l d0,d5
    cmp.w #TEMPLATE_PLACE_RESOURCE,d7
    bne Allowed
    move.l d5,d0
    addq.l #EditedText::TEMPLATE,d0
    bra.w Return
    bra PictureOrLabel
    Allowed:
    move.l d5,d0
    addq.l #EditedText::ALLOWED,d0
    bra.w Return
    PictureOrLabel:
    move.w d6,[a7]
    move.w #ICON_RESOURCE,-[a7]
    CallNear GetResourceAddress
    addq.l #2,a7
    move.l d0,d5
    cmp.w #ICON_PLACE_RESOURCE,d7
    bne Label
    move.l d5,d0
    addq.l #IconDetails::PICTURE,d0
    bra.w Return
    bra FreeText
    Label:
    move.l d5,d0
    addq.l #IconDetails::LABEL,d0
    BranchOver bra, Return
    FreeText:
    move.w #4,[a7]
    move.w #ResourceHeader::TEXT_PLACES / 2,-[a7]
    move.w d6,-[a7]
    CallNear GetTableEntry
    addq.l #4,a7
    movea.l d0,a0
    move.l [a0],d0
    bra Return
    FreePicture:
    move.w #4,[a7]
    move.w #ResourceHeader::PICTURE_PLACES / 2,-[a7]
    move.w d6,-[a7]
    CallNear GetTableEntry
    addq.l #4,a7
    movea.l d0,a0
    move.l [a0],d0
    bra Return
    TextPlace:
    moveq #ResourceHeader::TEXT_PLACES / 2,d3
    moveq #4,d4
    bra GetEntry
    PicturePlace:
    moveq #ResourceHeader::PICTURE_PLACES / 2,d3
    moveq #4,d4
    bra GetEntry
    Unknown:
    clr.w [Frame::IS_KNOWN,a6]
    bra GetEntry
    ChooseKind:
    cmp.w #PICTURES_RESOURCE,d0
    bhi Unknown
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ResourceRoutines,a0
    movea.l [a0],a0
    jmp [a0]
    GetEntry:
    tst.w [Frame::IS_KNOWN,a6]
    beq NotFound
    move.w d4,[a7]
    move.w d3,-[a7]
    move.w d6,-[a7]
    CallNear GetTableEntry
    addq.l #4,a7
    bra Return
    bra Return
    NotFound:
    moveq #-1,d0
    Return:
    ReturnGem SAVED_D3 | SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Makes addresses of the trees' distances, and tells the program where the table is.
;; Uses: d0-d2, a0-a2
.proc FixTrees
    ; D6: the table. D7: the index.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.w #4,[a7]
    move.w #ResourceHeader::TREES / 2,-[a7]
    clr.w -[a7]
    CallNear GetTableEntry
    addq.l #4,a7
    move.l d0,d6
    movea.l [ResourceOwner],a0
    adda.l #GlobalArray::TREES,a0
    move.l d6,[a0]
    movea.l [ResourceNow],a0
    adda.l #ResourceHeader::TREE_COUNT,a0
    move.w [a0],d7
    subq.w #1,d7
    bra TestIfDone
    NextTree:
    move.l d6,d0
    move.w d7,d1
    asl.w #2,d1
    swap d1
    clr.w d1
    swap d1
    add.l d1,d0
    move.l d0,[a7]
    CallNear FixPlace
    subq.w #1,d7
    TestIfDone:
    tst.w d7
    bge NextTree
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Gives all objects of <ResourceNow> their places in pixels, and makes addresses of the distances in their details.
;; Uses: d0-d2, a0-a2
.proc FixObjects
    ; D5: the object. D6: the kind. D7: the index.
    link a6,#0
    movem.l d4-d7,-[a7]
    movea.l [ResourceNow],a0
    adda.l #ResourceHeader::OBJECT_COUNT,a0
    move.w [a0],d7
    subq.w #1,d7
    bra TestIfDone
    NextObject:
    move.w d7,[a7]
    move.w #OBJECT_RESOURCE,-[a7]
    CallNear GetResourceAddress
    addq.l #2,a7
    move.l d0,d5
    clr.w [a7]
    move.l d5,-[a7]
    CallNear FixObject
    addq.l #4,a7
    movea.l d5,a0
    addq.l #ScreenObject::KIND,a0
    move.w [a0],d6
    and.w #$FF,d6

    ; The boxes have colors there, and no address.
    cmp.w #ObjectKind::BOX,d6
    beq GoOn
    cmp.w #ObjectKind::FRAME,d6
    beq GoOn
    cmp.w #ObjectKind::BOXED_LETTER,d6
    beq GoOn
    move.l d5,[a7]
    addi.l #ScreenObject::DETAILS,[a7]
    CallNear FixPlace
    GoOn:
    subq.w #1,d7
    TestIfDone:
    tst.w d7
    bge NextObject
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Makes addresses of the distances in all <EditedText> records, and measures their texts and templates.
;; Uses: d0-d2, a0-a2
.proc FixTexts
    .enum Frame
        LOCALS = -$10
        TEXT = -$10
        TEMPLATE = -$C
        TEXT_BYTES = -8
        TEMPLATE_BYTES = -4
    .endenum
    ; D7: the record's number. D5: its address. D6: 0 for the text and 1 for the template.
    link a6,#Frame::LOCALS
    movem.l d4-d7,-[a7]
    movea.l [ResourceNow],a0
    adda.l #ResourceHeader::TEXT_COUNT,a0
    move.w [a0],d7
    subq.w #1,d7
    bra.w TestIfDone
    NextRecord:
    move.w d7,[a7]
    move.w #EDITED_TEXT_RESOURCE,-[a7]
    CallNear GetResourceAddress
    addq.l #2,a7
    move.l d0,d5

    ; For each of the two texts it notes where its size goes, or 0 when there is no text.
    clr.l d0
    move.l d0,[Frame::TEMPLATE_BYTES,a6]
    move.l d0,[Frame::TEXT_BYTES,a6]
    move.w d7,[a7]
    move.w #TEXT_PLACE_RESOURCE,-[a7]
    CallNear FixOne
    addq.l #2,a7
    tst.w d0
    beq FixTemplate
    move.l d5,d0
    add.l #EditedText::TEXT_BYTES,d0
    move.l d0,[Frame::TEXT_BYTES,a6]
    move.l d5,[Frame::TEXT,a6]
    FixTemplate:
    move.w d7,[a7]
    move.w #TEMPLATE_PLACE_RESOURCE,-[a7]
    CallNear FixOne
    addq.l #2,a7
    tst.w d0
    beq MeasureThem
    move.l d5,d0
    add.l #EditedText::TEMPLATE_BYTES,d0
    move.l d0,[Frame::TEMPLATE_BYTES,a6]
    move.l d5,d0
    addq.l #EditedText::TEMPLATE,d0
    move.l d0,[Frame::TEMPLATE,a6]
    MeasureThem:
    clr.w d6
    bra TestIfMeasured
    NextText:
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    tst.l [Frame::TEXT_BYTES,a6,a0.l]
    beq GoOn
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l [Frame::TEXT,a6,a0.l],a0
    move.l [a0],[a7]
    .if TOS_VERSION < $104
    CallGem CountCharacters
    .else
    CallGem MeasureText
    .endif
    move.w d0,-[a7]
    addq.w #1,[a7]
    movea.w d6,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l [Frame::TEXT_BYTES,a6,a0.l],a0
    move.w [a7]+,[a0]
    GoOn:
    addq.w #1,d6
    TestIfMeasured:
    cmp.w #2,d6
    blt NextText
    move.w d7,[a7]
    move.w #ALLOWED_PLACE_RESOURCE,-[a7]
    CallNearest FixOne
    addq.l #2,a7
    subq.w #1,d7
    TestIfDone:
    tst.w d7
    bge.w NextRecord
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Makes addresses of all distances of a kind.
;; In: a7 = the stack, with the return address, the last number, and the kind of the places, two words
;; Uses: d0-d2, a0-a2
.proc FixKind
    .enum Frame
        LAST = 8
        KIND = $A
    .endenum
    ; D7: the index.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::LAST,a6],d7
    bra TestIfDone
    NextPlace:
    move.w d7,[a7]
    move.w [Frame::KIND,a6],-[a7]
    CallNear GetResourceAddress
    addq.l #2,a7
    move.l d0,[a7]
    CallNearest FixPlace
    subq.w #1,d7
    TestIfDone:
    tst.w d7
    bge NextPlace
    ReturnGem SAVED_D7
.endproc

;; Makes an address of a distance in the resource.
;; In: a7 = the stack, with the return address, the kind of the place, and its number, two words
;; Out: d0 = 1, or 0 when the place has -1, for nothing
;; Uses: d1-d2, a0-a2
.proc FixOne
    .enum Frame
        KIND = 8
        NUMBER = $A
    .endenum
    link a6,#-4
    .if TOS_VERSION < $102
    move.w [Frame::NUMBER,a6],[a7]
    move.w [Frame::KIND,a6],-[a7]
    .else
    move.l [Frame::KIND,a6],-[a7]
    .endif
    CallNear GetResourceAddress
    .if TOS_VERSION < $102
    addq.l #2,a7
    .else
    addq.l #4,a7
    .endif
    move.l d0,[a7]
    CallNearest FixPlace
    ReturnGem 0
.endproc

;; Makes an address of a distance from the start of <ResourceNow>.
;; In: a7 = the stack, with the return address, and the address of the long with the distance
;; Out: d0 = 1, or 0 when it is -1, for nothing
;; Uses: d1-d2, a0-a2
.proc FixPlace
    .enum Frame
        PLACE = 8
    .endenum
    ; D6: the distance. D7: the place.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.l [Frame::PLACE,a6],d7
    movea.l d7,a0
    move.l [a0],d6
    cmp.l #$FFFFFFFF,d6
    beq Nothing
    move.l d6,d0
    add.l [ResourceNow],d0
    movea.l d7,a1
    move.l d0,[a1]
    moveq #1,d0
    bra Return
    bra Return
    Nothing:
    clr.w d0
    Return:
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Has the routines here work on a program's resource.
;; In: a7 = the stack, with the return address, and the address of the program's <GlobalArray>
;; Uses: d0-d2, a0-a2
.proc ChooseOwner
    .enum Frame
        GLOBAL = 8
    .endenum
    link a6,#-4
    move.l [Frame::GLOBAL,a6],[ResourceOwner]
    movea.l [ResourceOwner],a0
    adda.l #GlobalArray::RESOURCE,a0
    move.l [a0],[ResourceNow]
    ReturnGem 0
.endproc

;; Gives back the memory of a program's resource: the AES's `rsrc_free`.
;; In: a7 = the stack, with the return address, and the address of the program's <GlobalArray>
;; Out: d0 = 1, or 0 when GEMDOS refuses
;; Uses: d1-d2, a0-a2
.proc FreeResource
    .enum Frame
        GLOBAL = 8
    .endenum
    link a6,#-4
    move.l [Frame::GLOBAL,a6],[ResourceOwner]
    movea.l #GlobalArray::RESOURCE,a0
    movea.l [ResourceOwner],a1
    move.l [0,a0,a1.l],[a7]
    CallGem CallMfree, CallMfree2
    tst.w [GemdosFailed]
    beq Done
    clr.w d0
    bra Return
    Done:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Tells the address of something in a program's resource: the AES's `rsrc_gaddr`.
;; In: a7 = the stack, with the return address, the address of the program's <GlobalArray>, the kind, from
;;   <TREE_RESOURCE> on, and the number, two words, and the address for the answer
;; Out: d0 = 1, or 0 for an unknown kind
;; Uses: d1-d2, a0-a2
.proc FindResource
    .enum Frame
        GLOBAL = 8
        KIND = $C
        ANSWER = $10
    .endenum
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::ANSWER,a6],a5
    move.l [Frame::GLOBAL,a6],[a7]
    CallNearest ChooseOwner
    .if TOS_VERSION < $102
    move.w [Frame::KIND + 2,a6],[a7]
    move.w [Frame::KIND,a6],-[a7]
    .else
    move.l [Frame::KIND,a6],-[a7]
    .endif
    CallNear GetResourceAddress
    .if TOS_VERSION < $102
    addq.l #2,a7
    .else
    addq.l #4,a7
    .endif
    move.l d0,[a5]
    cmpi.l #$FFFFFFFF,[a5]
    bne Found
    clr.w d0
    bra Return
    Found:
    moveq #1,d0
    Return:
    ReturnGem SAVED_A5
.endproc

;; Writes a long to a place in a program's resource: the AES's `rsrc_saddr`.
;; In: a7 = the stack, with the return address, the address of the program's <GlobalArray>, the kind of the place, from
;;   <TREE_RESOURCE> on, and its number, two words, and the long
;; Out: d0 = 1, or 0 for an unknown kind
;; Uses: d1-d2, a0-a2
.proc SetResource
    .enum Frame
        GLOBAL = 8
        KIND = $C
        VALUE = $10
    .endenum
    ; D7: the place.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.l [Frame::GLOBAL,a6],[a7]
    CallNear ChooseOwner
    .if TOS_VERSION < $102
    move.w [Frame::KIND + 2,a6],[a7]
    move.w [Frame::KIND,a6],-[a7]
    .else
    move.l [Frame::KIND,a6],-[a7]
    .endif
    CallNear GetResourceAddress
    .if TOS_VERSION < $102
    addq.l #2,a7
    .else
    addq.l #4,a7
    .endif
    move.l d0,d7
    cmp.l #$FFFFFFFF,d7
    beq NotFound
    movea.l d7,a0
    move.l [Frame::VALUE,a6],[a0]
    moveq #1,d0
    bra Return
    bra Return
    NotFound:
    clr.w d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Finds a resource file, takes memory for it, and reads it. Of a file that can't be read the memory isn't given back.
;; In: a7 = the stack, with the return address, the address of the program's <GlobalArray>, and that of the file's name
;; Out: d0 = 1, or 0 when it failed
;; Uses: d1-d2, a0-a2
.proc ReadResource
    .enum Frame
        LOCALS = -$80
        PATH = -$80
        GLOBAL = 8
        NAME = $C
    .endenum
    ; D5: the answer. D6: the handle. D7: the bytes.
    .if TOS_VERSION < $104
    link a6,#0
    .else
    link a6,#Frame::LOCALS
    .endif
    movem.l d4-d7,-[a7]
    move.l [Frame::NAME,a6],[a7]
    .if TOS_VERSION < $104
    move.l [ProgramPath],-[a7]
    .else
    pea [Frame::PATH,a6]
    .endif
    CallGem CopyText
    addq.l #4,a7
    clr.l [a7]
    .if TOS_VERSION < $104
    move.l [ProgramPath],-[a7]
    .else
    pea [Frame::PATH,a6]
    .endif
    CallGem FindProgramFile
    addq.l #4,a7
    tst.w d0
    bne OpenIt
    clr.w d0
    bra.w Return
    OpenIt:
    move.l [Frame::GLOBAL,a6],[ResourceOwner]
    clr.w [a7]
    .if TOS_VERSION < $104
    move.l [ProgramPath],-[a7]
    .else
    pea [Frame::PATH,a6]
    .endif
    CallGem CallFopen
    addq.l #4,a7
    move.w d0,d6
    tst.w [GemdosFailed]
    bne TakeMemory

    ; The header has the size, so it is read first, and then the whole file again.
    move.l #HeaderRoom,[a7]
    move.w #ResourceHeader::SIZE,-[a7]
    move.w d6,-[a7]
    CallGem CallFread
    addq.l #4,a7
    TakeMemory:
    tst.w [GemdosFailed]
    bne TestIfRead
    move.w [HeaderRoom + ResourceHeader::BYTES],d7
    clr.l d0
    move.w d7,d0
    move.l d0,[a7]
    CallGem CallMalloc
    move.l d0,[ResourceNow]
    tst.w [GemdosFailed]
    bne TestIfRead
    clr.l [a7]
    clr.w -[a7]
    move.w d6,-[a7]
    CallGem CallFseek
    addq.l #4,a7
    move.l [ResourceNow],[a7]
    move.w d7,-[a7]
    move.w d6,-[a7]
    CallGem CallFread
    addq.l #4,a7
    tst.w [GemdosFailed]
    bne TestIfRead
    move.w d7,[a7]
    move.l [ResourceNow],-[a7]
    CallNearest AttachResource
    addq.l #4,a7
    TestIfRead:
    tst.w [GemdosFailed]
    beq Worked
    clr.w d0
    bra CloseIt
    Worked:
    moveq #1,d0
    CloseIt:
    move.w d0,d5

    ; For a file that didn't open, 0 is closed, the handle of the standard input.
    move.w d6,[a7]
    CallGem CallFclose
    move.w d5,d0
    Return:
    ReturnGem SAVED_D5 | SAVED_D6 | SAVED_D7
.endproc

;; Gives a resource in memory to <ResourceOwner>, and makes addresses of its distances except for those in the objects.
;; In: a7 = the stack, with the return address, the resource's address, which <ResourceNow> has too, and its size, a
;;   word
;; Uses: d0-d2, a0-a2
.proc AttachResource
    .enum Frame
        RESOURCE = 8
        BYTES = $C
    .endenum
    ; D7: the last.
    link a6,#0
    movem.l d6-d7,-[a7]
    movea.l [ResourceOwner],a0
    adda.l #GlobalArray::RESOURCE,a0
    move.l [Frame::RESOURCE,a6],[a0]
    movea.l [ResourceOwner],a0
    adda.l #GlobalArray::RESOURCE_BYTES,a0
    move.w [Frame::BYTES,a6],[a0]
    CallNear FixTrees
    CallNear FixTexts
    movea.l [ResourceNow],a0
    adda.l #ResourceHeader::ICON_COUNT,a0
    move.w [a0],d7
    subq.w #1,d7
    move.w #MASK_PLACE_RESOURCE,[a7]
    move.w d7,-[a7]
    CallNear FixKind
    addq.l #2,a7
    move.w #ICON_PLACE_RESOURCE,[a7]
    move.w d7,-[a7]
    CallNear FixKind
    addq.l #2,a7
    move.w #LABEL_PLACE_RESOURCE,[a7]
    move.w d7,-[a7]
    CallNear FixKind
    addq.l #2,a7
    move.w #SHAPE_RESOURCE,[a7]
    movea.l #ResourceHeader::PICTURE_COUNT,a0
    movea.l [ResourceNow],a1
    move.w [0,a0,a1.l],-[a7]
    subq.w #1,[a7]
    CallNear FixKind
    addq.l #2,a7
    move.w #TEXTS_RESOURCE,[a7]
    movea.l #ResourceHeader::TEXT_PLACE_COUNT,a0
    movea.l [ResourceNow],a1
    move.w [0,a0,a1.l],-[a7]
    subq.w #1,[a7]
    CallNear FixKind
    addq.l #2,a7
    move.w #PICTURES_RESOURCE,[a7]
    movea.l #ResourceHeader::PICTURE_PLACE_COUNT,a0
    movea.l [ResourceNow],a1
    move.w [0,a0,a1.l],-[a7]
    subq.w #1,[a7]
    CallNear FixKind
    addq.l #2,a7
    ReturnGem SAVED_D7
.endproc

;; Does the rest for a program's resource: <FixObjects>.
;; In: a7 = the stack, with the return address, and the address of the program's <GlobalArray>
;; Uses: d0-d2, a0-a2
.proc FitResource
    .enum Frame
        GLOBAL = 8
    .endenum
    link a6,#-4
    move.l [Frame::GLOBAL,a6],[a7]
    CallNear ChooseOwner
    CallNear FixObjects
    ReturnGem 0
.endproc

;; Loads a resource file for a program: the AES's `rsrc_load`.
;; In: a7 = the stack, with the return address, the address of the program's <GlobalArray>, and that of the file's name
;; Out: d0 = 1, or 0 when it failed
;; Uses: d1-d2, a0-a2
.proc LoadResource
    .enum Frame
        GLOBAL = 8
        NAME = $C
    .endenum
    ; D7: the <GlobalArray>. D6: the answer.
    link a6,#0
    movem.l d5-d7,-[a7]
    move.l [Frame::GLOBAL,a6],d7
    move.l [Frame::NAME,a6],[a7]
    move.l d7,-[a7]
    CallNear ReadResource
    addq.l #4,a7
    move.w d0,d6
    tst.w d6
    beq Return
    move.l d7,[a7]
    CallNearest FitResource
    Return:
    move.w d6,d0
    ReturnGem SAVED_D6 | SAVED_D7
.endproc

;; Tells the folder of the clipboard: the AES's `scrp_read`.
;; In: a7 = the stack, with the return address, and the address for the path
;; Uses: d0-d2, a0-a2
.proc GetScrapPath
    .enum Frame
        ANSWER = 8
    .endenum
    link a6,#-4
    move.l #GemData + GemMemory::SCRAP_PATH,[a7]
    move.l [Frame::ANSWER,a6],-[a7]
    CallGem CopyText
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Sets the folder of the clipboard: the AES's `scrp_write`. The path isn't cut to the room of <GemMemory::SCRAP_PATH>.
;; In: a7 = the stack, with the return address, and the path's address
;; Uses: d0-d2, a0-a2
.proc SetScrapPath
    .enum Frame
        PATH = 8
    .endenum
    link a6,#-4
    move.l [Frame::PATH,a6],[a7]
    move.l #GemData + GemMemory::SCRAP_PATH,-[a7]
    CallGem CopyText
    addq.l #4,a7
    ReturnGem 0
.endproc
