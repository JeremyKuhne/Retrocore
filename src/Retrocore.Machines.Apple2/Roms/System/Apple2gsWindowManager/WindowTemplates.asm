; retrocore: style=strict
;; The call that makes a window from a template, which can be a resource.

;; NewWindow2: makes a window from a template, and its controls. The caller's result is the pointer to the window.
;;
;; The title, the color table and the controls can be pointers, handles or resources. The call copies a title
;; or a color table from a pointer or a handle, or detaches the resource, and the window frees it. The reference to the
;; controls goes to <TOOL_NEW_CONTROL2>.
;; Out: A = 0, or an error, carry = set for an error
.proc NewWindow2
    ;; A reference: its low word.
    ReferenceLow = $01

    ;; Its high word.
    ReferenceHigh = $03

    ;; A handle.
    Block = $05

    ;; The pointer to the copy of the template, or its handle.
    Template = $0D

    ;; The program's user ID.
    User = $11

    ;; The template's resource type.
    ResourceType = $1C

    ;; The reference to the template: its low word.
    TemplateLow = $1E

    ;; Its high word.
    TemplateHigh = $20

    ;; Its kind.
    TemplateKind = $22

    ;; The pointer to the definition procedure.
    DefinitionParameter = $24

    ;; The pointer to the routine that draws the content.
    DrawParameter = $28

    ;; The long word for the program.
    LongParameter = $2C

    ;; The pointer to the title, or 0 for the one in the template.
    TitleParameter = $30

    ;; The caller's result: the low word of the pointer.
    ResultLow = $34

    ;; Its high word.
    ResultHigh = $36

    jsl IncrementBusyVector
    phd
    phb
    phk
    plb
    tcd
    tsc
    pei (ToolUser)
    sec
    sbc #18
    tcs
    tcd
    stz ResultLow
    stz ResultHigh
    lda TemplateKind
    cmp #REFERENCE_RESOURCE
    beq FromResource
    lda #TEMPLATE_BYTES
    ldy User
    ldx #MEMORY_LOCKED
    jsr NewBlock & $FFFF
    sta Block
    stx Block + 2
    lda [Block]
    tax
    ldy #2
    lda [Block],y
    sta Template + 2
    stx Template
    lda TemplateKind
    beq FromPointer
    pei (TemplateHigh)
    pei (TemplateLow)
    pei (Template + 2)
    pei (Template)
    pea 0
    pea TEMPLATE_BYTES
    ldx #TOOL_HAND_TO_PTR
    jsl ToolDispatcher
    brl HasTemplate

    ;; Copies the template from a pointer.
    FromPointer:
    pei (TemplateHigh)
    pei (TemplateLow)
    pei (Template + 2)
    pei (Template)
    pea 0
    pea TEMPLATE_BYTES
    ldx #TOOL_BLOCK_MOVE
    jsl ToolDispatcher
    bra HasTemplate

    ;; Loads it.
    FromResource:
    pha
    pha
    pei (ResourceType)
    pei (TemplateHigh)
    pei (TemplateLow)
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    tay
    plx
    stx Template
    plx
    stx Template + 2
    bcc LockIt
    brl End

    ;; Locks its block, and has the pointer to it.
    LockIt:
    ldy #HANDLE_ATTRIBUTES
    lda [Template],y
    ora #ATTRIBUTE_LOCKED
    sta [Template],y
    dey
    dey
    lda [Template],y
    tay
    lda [Template]
    sta Template
    sty Template + 2

    ;; A resource of another type than <RESOURCE_WINDOW> has only the pointer to the definition procedure.
    HasTemplate:
    lda ResourceType
    cmp #RESOURCE_WINDOW
    beq LoadParts
    jsr StoreDefinition
    bra MakeWindow

    ;; Loads the parts of it.
    LoadParts:
    jsr LoadWindowTemplate

    ;; Makes the window from it. The size is that of <NewWindow>'s parameters.
    MakeWindow:
    tya
    bcs Failed
    lda [Template]
    dec a
    dec a
    sta [Template]
    pha
    pha
    pei (Template + 2)
    pei (Template)
    ldx #TOOL_NEW_WINDOW
    jsl ToolDispatcher
    ply
    sty ResultLow
    ply
    sty ResultHigh
    bcc FreeTemplate

    ;; Frees what has been loaded.
    Failed:
    pha
    lda ResourceType
    cmp #RESOURCE_WINDOW
    bne HasError
    ldy #PARAMETERS_TITLE + 2
    jsr FreePart
    ldy #PARAMETERS_COLORS + 2
    jsr FreePart

    ;; A has the error.
    HasError:
    pla

    ;; Frees the copy, or the resource.
    FreeTemplate:
    pha
    lda TemplateKind
    cmp #REFERENCE_RESOURCE
    beq ReleaseTemplate
    pha
    pha
    pei (Template + 2)
    pei (Template)
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    bra MakeControls

    ;; It is a resource.
    ReleaseTemplate:
    pea $FFFF
    pei (ResourceType)
    pei (TemplateHigh)
    pei (TemplateLow)
    ldx #TOOL_RELEASE_RESOURCE
    jsl ToolDispatcher

    ;; Makes the controls, if the template has some and the window is there.
    MakeControls:
    lda ReferenceLow
    ora ReferenceHigh
    beq HasResult
    lda ResultLow
    ora ResultHigh
    beq HasResult
    pha
    pha
    pei (ResultHigh)
    pei (ResultLow)
    ldy #PARAMETERS_REFERENCE_KINDS
    lda [Template],y
    and #REFERENCE_CONTROLS_MASK
    pha
    pei (ReferenceHigh)
    pei (ReferenceLow)
    ldx #TOOL_NEW_CONTROL2
    jsl ToolDispatcher
    plx
    plx
    bcc HasResult
    sta 1,s

    ;; Y has the error or 0.
    HasResult:
    ply

    ;; Ends the call.
    End:
    tsc
    clc
    adc #18
    tcs
    ldx #24
    brl EndWithBytes & $FFFF
.endproc

;; The places in the template of three parameters of the call, and then where they are in the direct page.
ParameterPlaces:
    .word PARAMETERS_REFERENCE, PARAMETERS_DEFINITION, PARAMETERS_CONTENT_DRAW
    .word NewWindow2::LongParameter, NewWindow2::DefinitionParameter, NewWindow2::DrawParameter

;; Frees a part of the template if it is a handle.
;; In: Y = the place of its high word
.proc FreePart
    lda [NewWindow2::Template],y
    bpl Exit
    and #$00FF
    pha
    dey
    dey
    lda [NewWindow2::Template],y
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; Has the title and the color table be handles of their own, and puts the call's parameters in the template. The two
;; variables of the reference get the one to the controls' templates.
;; Out: carry = set for an error, Y = the error
.proc LoadWindowTemplate
    ;; The pointer to the title.
    Title = $30

    stz NewWindow2::ReferenceLow
    stz NewWindow2::ReferenceHigh
    lda Title
    ora Title + 2
    beq FromTemplate

    ;; Copies the title.
    CopyTitle:
    lda [Title]
    and #$00FF
    inc a
    pha
    ldy NewWindow2::User
    jsr NewPlainBlock & $FFFF
    sta NewWindow2::Block
    stx NewWindow2::Block + 2
    ply
    pei (Title + 2)
    pei (Title)
    phx
    pha
    pea 0
    phy
    ldx #TOOL_PTR_TO_HAND
    jsl ToolDispatcher
    ldy #PARAMETERS_TITLE
    lda NewWindow2::Block
    sta [NewWindow2::Template],y
    iny
    iny
    lda NewWindow2::Block + 2
    ora #HANDLE_FLAG
    sta [NewWindow2::Template],y
    brl DoColors

    ;; The call has none. Has the template one?
    FromTemplate:
    ldy #PARAMETERS_TITLE + 2
    lda [NewWindow2::Template],y
    tax
    dey
    dey
    ora [NewWindow2::Template],y
    beq DoColors
    ldy #PARAMETERS_REFERENCE_KINDS
    lda [NewWindow2::Template],y
    tay
    and #REFERENCE_TITLE_RESOURCE
    bne LoadTitle
    tya
    and #REFERENCE_TITLE_HANDLE
    bne TitleIsHandle
    ldy #PARAMETERS_TITLE + 2
    lda [NewWindow2::Template],y
    sta Title + 2
    dey
    dey
    lda [NewWindow2::Template],y
    sta Title
    brl CopyTitle

    ;; It is a handle: copies the title from it.
    TitleIsHandle:
    ldy #PARAMETERS_TITLE + 2
    lda [NewWindow2::Template],y
    sta Title + 2
    dey
    dey
    lda [NewWindow2::Template],y
    sta Title
    ldy #2
    lda [Title],y
    tay
    lda [Title]
    sta Title
    sty Title + 2
    brl CopyTitle

    ;; It is a resource: loads it, and takes it out of the resource file's list.
    LoadTitle:
    ldy #PARAMETERS_TITLE
    pha
    pha
    pea RESOURCE_STRING
    phx
    lda [NewWindow2::Template],y
    pha
    sta NewWindow2::ReferenceLow
    stx NewWindow2::ReferenceHigh
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    tay
    pla
    plx
    bcc HasTitle

    ;; Returns with an error.
    Exit:
    rts

    ;; The title is there.
    HasTitle:
    ldy #PARAMETERS_TITLE
    sta [NewWindow2::Template],y
    iny
    iny
    txa
    ora #HANDLE_FLAG
    sta [NewWindow2::Template],y
    pea RESOURCE_STRING
    pei (NewWindow2::ReferenceHigh)
    pei (NewWindow2::ReferenceLow)
    ldx #TOOL_DETACH_RESOURCE
    jsl ToolDispatcher

    ;; Has the template a color table?
    DoColors:
    ldy #PARAMETERS_COLORS + 2
    lda [NewWindow2::Template],y
    tax
    dey
    dey
    ora [NewWindow2::Template],y
    bne HasColors
    brl StoreParameters

    ;; It has.
    HasColors:
    ldy #PARAMETERS_REFERENCE_KINDS
    lda [NewWindow2::Template],y
    and #REFERENCE_COLORS_RESOURCE
    bne LoadColors
    lda #0
    pha
    pha
    pha
    pea WINDOW_COLORS_BYTES
    pei (NewWindow2::User)
    pha
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    tay
    pla
    sta NewWindow2::ReferenceLow
    pla
    sta NewWindow2::ReferenceHigh
    bcs Exit
    ldy #PARAMETERS_COLORS + 2
    lda [NewWindow2::Template],y
    pha
    dey
    dey
    lda [NewWindow2::Template],y
    pha
    pei (NewWindow2::ReferenceHigh)
    pei (NewWindow2::ReferenceLow)
    pea 0
    pea WINDOW_COLORS_BYTES
    ldy #PARAMETERS_REFERENCE_KINDS
    lda [NewWindow2::Template],y
    and #REFERENCE_COLORS_HANDLE
    bne ColorsAreHandle
    ldx #TOOL_PTR_TO_HAND
    jsl ToolDispatcher
    bra StoreColors

    ;; It is a handle.
    ColorsAreHandle:
    ldx #TOOL_HAND_TO_HAND
    jsl ToolDispatcher

    ;; Stores the handle of the copy.
    StoreColors:
    ldy #PARAMETERS_COLORS + 2
    lda NewWindow2::ReferenceHigh
    ora #HANDLE_FLAG
    sta [NewWindow2::Template],y
    dey
    dey
    lda NewWindow2::ReferenceLow
    sta [NewWindow2::Template],y
    bra StoreParameters

    ;; It is a resource.
    LoadColors:
    ldy #PARAMETERS_COLORS
    pha
    pha
    pea RESOURCE_COLORS
    phx
    lda [NewWindow2::Template],y
    pha
    sta NewWindow2::ReferenceLow
    stx NewWindow2::ReferenceHigh
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    tay
    pla
    plx
    bcc HasLoadedColors
    brl Exit

    ;; It is there.
    HasLoadedColors:
    ldy #PARAMETERS_COLORS
    sta [NewWindow2::Template],y
    iny
    iny
    txa
    ora #HANDLE_FLAG
    sta [NewWindow2::Template],y
    pea RESOURCE_COLORS
    pei (NewWindow2::ReferenceHigh)
    pei (NewWindow2::ReferenceLow)
    ldx #TOOL_DETACH_RESOURCE
    jsl ToolDispatcher

    ;; Stores the three parameters of the call.
    StoreParameters:
    ldx #4

    ;; The next one.
    NextParameter:
    phx
    ldy a:ParameterPlaces,x
    lda a:ParameterPlaces + 6,x
    tax
    lda 0,x
    sta [NewWindow2::Template],y
    iny
    iny
    lda 2,x
    sta [NewWindow2::Template],y
    plx
    dex
    dex
    bpl NextParameter
    ldx #0
    ldy #PARAMETERS_STORAGE
    lda [NewWindow2::Template],y
    sta NewWindow2::ReferenceLow
    txa
    sta [NewWindow2::Template],y
    iny
    iny
    lda [NewWindow2::Template],y
    sta NewWindow2::ReferenceHigh
    txa
    sta [NewWindow2::Template],y
    clc
    rts
.endproc

;; Has the template be one with only a definition procedure: the call's.
.proc StoreDefinition
    stz NewWindow2::ReferenceLow
    stz NewWindow2::ReferenceHigh
    ldy #2
    lda NewWindow2::DefinitionParameter
    sta [NewWindow2::Template],y
    iny
    iny
    lda NewWindow2::DefinitionParameter + 2
    sta [NewWindow2::Template],y
    clc
    rts
.endproc

;; Frees the region in <WorkRegion>.
.proc DisposeWorkRegion
    pei (WorkRegion + 2)
    pei (WorkRegion)
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    rts
.endproc
