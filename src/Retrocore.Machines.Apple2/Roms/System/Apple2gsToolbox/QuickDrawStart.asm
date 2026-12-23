; retrocore: style=strict
;; QuickDraw II, tool set 4: its functions, its start and its end, and what a new port has ($06FD-$1134). A function
;; in progress has the set's work area as its direct page, and <StartCall> makes it so.

.if ROM_VERSION != 3
;; The functions of QuickDraw II: the count of entries with this one, and each function's address less one. Those of
;; pictures are vectors, which tool set 18 sets, the auxiliary part of QuickDraw II.
QuickDrawFunctions:
    .dword (QuickDrawFunctionsEnd - QuickDrawFunctions) / 4
    .dword FIRMWARE_BANK + QDBootInit - 1
    .dword FIRMWARE_BANK + QDStartUp - 1
    .dword FIRMWARE_BANK + QDShutDown - 1
    .dword FIRMWARE_BANK + QDVersion - 1
    .dword FIRMWARE_BANK + QDReset - 1
    .dword FIRMWARE_BANK + QDStatus - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + GetAddress - 1
    .dword FIRMWARE_BANK + GrafOn - 1
    .dword FIRMWARE_BANK + GrafOff - 1
    .dword FIRMWARE_BANK + GetStandardSCB - 1
    .dword FIRMWARE_BANK + InitColorTable - 1
    .dword FIRMWARE_BANK + SetColorTable - 1
    .dword FIRMWARE_BANK + GetColorTable - 1
    .dword FIRMWARE_BANK + SetColorEntry - 1
    .dword FIRMWARE_BANK + GetColorEntry - 1
    .dword FIRMWARE_BANK + SetSCB - 1
    .dword FIRMWARE_BANK + GetSCB - 1
    .dword FIRMWARE_BANK + SetAllSCBs - 1
    .dword FIRMWARE_BANK + ClearScreen - 1
    .dword FIRMWARE_BANK + SetMasterSCB - 1
    .dword FIRMWARE_BANK + GetMasterSCB - 1
    .dword FIRMWARE_BANK + OpenPort - 1
    .dword FIRMWARE_BANK + InitPort - 1
    .dword FIRMWARE_BANK + ClosePort - 1
    .dword FIRMWARE_BANK + SetPort - 1
    .dword FIRMWARE_BANK + GetPort - 1
    .dword FIRMWARE_BANK + SetPortLoc - 1
    .dword FIRMWARE_BANK + GetPortLoc - 1
    .dword FIRMWARE_BANK + SetPortRect - 1
    .dword FIRMWARE_BANK + GetPortRect - 1
    .dword FIRMWARE_BANK + SetPortSize - 1
    .dword FIRMWARE_BANK + MovePortTo - 1
    .dword FIRMWARE_BANK + SetOrigin - 1
    .dword FIRMWARE_BANK + SetClip - 1
    .dword FIRMWARE_BANK + GetClip - 1
    .dword FIRMWARE_BANK + ClipRect - 1
    .dword FIRMWARE_BANK + HidePen - 1
    .dword FIRMWARE_BANK + ShowPen - 1
    .dword FIRMWARE_BANK + GetPen - 1
    .dword FIRMWARE_BANK + SetPenState - 1
    .dword FIRMWARE_BANK + GetPenState - 1
    .dword FIRMWARE_BANK + SetPenSize - 1
    .dword FIRMWARE_BANK + GetPenSize - 1
    .dword FIRMWARE_BANK + SetPenMode - 1
    .dword FIRMWARE_BANK + GetPenMode - 1
    .dword FIRMWARE_BANK + SetPenPat - 1
    .dword FIRMWARE_BANK + GetPenPat - 1
    .dword FIRMWARE_BANK + SetPenMask - 1
    .dword FIRMWARE_BANK + GetPenMask - 1
    .dword FIRMWARE_BANK + SetBackPat - 1
    .dword FIRMWARE_BANK + GetBackPat - 1
    .dword FIRMWARE_BANK + PenNormal - 1
    .dword FIRMWARE_BANK + SetSolidPenPat - 1
    .dword FIRMWARE_BANK + SetSolidBackPat - 1
    .dword FIRMWARE_BANK + SolidPattern - 1
    .dword FIRMWARE_BANK + MoveTo - 1
    .dword FIRMWARE_BANK + Move - 1
    .dword FIRMWARE_BANK + LineTo - 1
    .dword FIRMWARE_BANK + Line - 1
    .dword FIRMWARE_BANK + SetPicSave - 1
    .dword FIRMWARE_BANK + GetPicSave - 1
    .dword FIRMWARE_BANK + SetRgnSave - 1
    .dword FIRMWARE_BANK + GetRgnSave - 1
    .dword FIRMWARE_BANK + SetPolySave - 1
    .dword FIRMWARE_BANK + GetPolySave - 1
    .dword FIRMWARE_BANK + SetGrafProcs - 1
    .dword FIRMWARE_BANK + GetGrafProcs - 1
    .dword FIRMWARE_BANK + SetUserField - 1
    .dword FIRMWARE_BANK + GetUserField - 1
    .dword FIRMWARE_BANK + SetSysField - 1
    .dword FIRMWARE_BANK + GetSysField - 1
    .dword FIRMWARE_BANK + SetRect - 1
    .dword FIRMWARE_BANK + OffsetRect - 1
    .dword FIRMWARE_BANK + InsetRect - 1
    .dword FIRMWARE_BANK + SectRect - 1
    .dword FIRMWARE_BANK + UnionRect - 1
    .dword FIRMWARE_BANK + PtInRect - 1
    .dword FIRMWARE_BANK + Pt2Rect - 1
    .dword FIRMWARE_BANK + EqualRect - 1
    .dword FIRMWARE_BANK + NotEmptyRect - 1
    .dword FIRMWARE_BANK + FrameRect - 1
    .dword FIRMWARE_BANK + PaintRect - 1
    .dword FIRMWARE_BANK + EraseRect - 1
    .dword FIRMWARE_BANK + InvertRect - 1
    .dword FIRMWARE_BANK + FillRect - 1
    .dword FIRMWARE_BANK + FrameOval - 1
    .dword FIRMWARE_BANK + PaintOval - 1
    .dword FIRMWARE_BANK + EraseOval - 1
    .dword FIRMWARE_BANK + InvertOval - 1
    .dword FIRMWARE_BANK + FillOval - 1
    .dword FIRMWARE_BANK + FrameRRect - 1
    .dword FIRMWARE_BANK + PaintRRect - 1
    .dword FIRMWARE_BANK + EraseRRect - 1
    .dword FIRMWARE_BANK + InvertRRect - 1
    .dword FIRMWARE_BANK + FillRRect - 1
    .dword FIRMWARE_BANK + FrameArc - 1
    .dword FIRMWARE_BANK + PaintArc - 1
    .dword FIRMWARE_BANK + EraseArc - 1
    .dword FIRMWARE_BANK + InvertArc - 1
    .dword FIRMWARE_BANK + FillArc - 1
    .dword FIRMWARE_BANK + NewRgn - 1
    .dword FIRMWARE_BANK + DisposeRgn - 1
    .dword FIRMWARE_BANK + CopyRgn - 1
    .dword FIRMWARE_BANK + SetEmptyRgn - 1
    .dword FIRMWARE_BANK + SetRectRgn - 1
    .dword FIRMWARE_BANK + RectRgn - 1
    .dword FIRMWARE_BANK + OpenRgn - 1
    .dword FIRMWARE_BANK + CloseRgn - 1
    .dword FIRMWARE_BANK + OffsetRgn - 1
    .dword FIRMWARE_BANK + InsetRgn - 1
    .dword FIRMWARE_BANK + SectRgn - 1
    .dword FIRMWARE_BANK + UnionRgn - 1
    .dword FIRMWARE_BANK + DiffRgn - 1
    .dword FIRMWARE_BANK + XorRgn - 1
    .dword FIRMWARE_BANK + PtInRgn - 1
    .dword FIRMWARE_BANK + RectInRgn - 1
    .dword FIRMWARE_BANK + EqualRgn - 1
    .dword FIRMWARE_BANK + EmptyRgn - 1
    .dword FIRMWARE_BANK + FrameRgn - 1
    .dword FIRMWARE_BANK + PaintRgn - 1
    .dword FIRMWARE_BANK + EraseRgn - 1
    .dword FIRMWARE_BANK + InvertRgn - 1
    .dword FIRMWARE_BANK + FillRgn - 1
    .dword FIRMWARE_BANK + ScrollRect - 1
    .dword FIRMWARE_BANK + PaintPixels - 1
    .dword FIRMWARE_BANK + AddPt - 1
    .dword FIRMWARE_BANK + SubPt - 1
    .dword FIRMWARE_BANK + SetPt - 1
    .dword FIRMWARE_BANK + EqualPt - 1
    .dword FIRMWARE_BANK + LocalToGlobal - 1
    .dword FIRMWARE_BANK + GlobalToLocal - 1
    .dword FIRMWARE_BANK + Random - 1
    .dword FIRMWARE_BANK + SetRandSeed - 1
    .dword FIRMWARE_BANK + GetPixel - 1
    .dword FIRMWARE_BANK + ScalePt - 1
    .dword FIRMWARE_BANK + MapPt - 1
    .dword FIRMWARE_BANK + MapRect - 1
    .dword FIRMWARE_BANK + MapRgn - 1
    .dword FIRMWARE_BANK + SetStdProcs - 1
    .dword FIRMWARE_BANK + SetCursor - 1
    .dword FIRMWARE_BANK + GetCursorAdr - 1
    .dword FIRMWARE_BANK + HideCursor - 1
    .dword FIRMWARE_BANK + ShowCursor - 1
    .dword FIRMWARE_BANK + ObscureCursor - 1
    .dword FIRMWARE_BANK + MoveCursor - 1
    .dword FIRMWARE_BANK + SetFont - 1
    .dword FIRMWARE_BANK + GetFont - 1
    .dword FIRMWARE_BANK + GetFontInfo - 1
    .dword FIRMWARE_BANK + GetFontGlobals - 1
    .dword FIRMWARE_BANK + SetFontFlags - 1
    .dword FIRMWARE_BANK + GetFontFlags - 1
    .dword FIRMWARE_BANK + SetTextFace - 1
    .dword FIRMWARE_BANK + GetTextFace - 1
    .dword FIRMWARE_BANK + SetTextMode - 1
    .dword FIRMWARE_BANK + GetTextMode - 1
    .dword FIRMWARE_BANK + SetSpaceExtra - 1
    .dword FIRMWARE_BANK + GetSpaceExtra - 1
    .dword FIRMWARE_BANK + SetForeColor - 1
    .dword FIRMWARE_BANK + GetForeColor - 1
    .dword FIRMWARE_BANK + SetBackColor - 1
    .dword FIRMWARE_BANK + GetBackColor - 1
    .dword FIRMWARE_BANK + DrawChar - 1
    .dword FIRMWARE_BANK + DrawString - 1
    .dword FIRMWARE_BANK + DrawCString - 1
    .dword FIRMWARE_BANK + DrawText - 1
    .dword FIRMWARE_BANK + CharWidth - 1
    .dword FIRMWARE_BANK + StringWidth - 1
    .dword FIRMWARE_BANK + CStringWidth - 1
    .dword FIRMWARE_BANK + TextWidth - 1
    .dword FIRMWARE_BANK + CharBounds - 1
    .dword FIRMWARE_BANK + StringBounds - 1
    .dword FIRMWARE_BANK + CStringBounds - 1
    .dword FIRMWARE_BANK + TextBounds - 1
    .dword FIRMWARE_BANK + SetArcRot - 1
    .dword FIRMWARE_BANK + GetArcRot - 1
    .dword FIRMWARE_BANK + SetSysFont - 1
    .dword FIRMWARE_BANK + GetSysFont - 1
    .dword FIRMWARE_BANK + SetVisRgn - 1
    .dword FIRMWARE_BANK + GetVisRgn - 1
    .dword FIRMWARE_BANK + SetIntUse - 1
    .dword OpenPictureVector - 1
    .dword PicCommentVector - 1
    .dword ClosePictureVector - 1
    .dword DrawPictureVector - 1
    .dword KillPictureVector - 1
    .dword FIRMWARE_BANK + FramePoly - 1
    .dword FIRMWARE_BANK + PaintPoly - 1
    .dword FIRMWARE_BANK + ErasePoly - 1
    .dword FIRMWARE_BANK + InvertPoly - 1
    .dword FIRMWARE_BANK + FillPoly - 1
    .dword FIRMWARE_BANK + OpenPoly - 1
    .dword FIRMWARE_BANK + ClosePoly - 1
    .dword FIRMWARE_BANK + KillPoly - 1
    .dword FIRMWARE_BANK + OffsetPoly - 1
    .dword FIRMWARE_BANK + MapPoly - 1
    .dword FIRMWARE_BANK + SetClipHandle - 1
    .dword FIRMWARE_BANK + GetClipHandle - 1
    .dword FIRMWARE_BANK + SetVisHandle - 1
    .dword FIRMWARE_BANK + GetVisHandle - 1
    .dword FIRMWARE_BANK + InitCursor - 1
    .dword FIRMWARE_BANK + SetBufDims - 1
    .dword FIRMWARE_BANK + ForceBufDims - 1
    .dword FIRMWARE_BANK + SaveBufDims - 1
    .dword FIRMWARE_BANK + RestoreBufDims - 1
    .dword FIRMWARE_BANK + GetFGSize - 1
    .dword FIRMWARE_BANK + SetFontID - 1
    .dword FIRMWARE_BANK + GetFontID - 1
    .dword FIRMWARE_BANK + SetTextSize - 1
    .dword FIRMWARE_BANK + GetTextSize - 1
    .dword FIRMWARE_BANK + SetCharExtra - 1
    .dword FIRMWARE_BANK + GetCharExtra - 1
    .dword FIRMWARE_BANK + PPToPort - 1
    .dword FIRMWARE_BANK + InflateTextBuffer - 1
    .dword FIRMWARE_BANK + GetROMFont - 1
    .dword FIRMWARE_BANK + GetFontLore - 1

;; The byte after <QuickDrawFunctions>.
QuickDrawFunctionsEnd:
.endif

;; QDBootInit: sets the vector of the cursor's update, and copies <VectorImage> to <QuickDrawVectors>.
;; Out: A = 0, carry = clear
.proc QDBootInit
    pea VECTOR_CURSOR
    pea FIRMWARE_BANK >> 16
    pea MoveCursorAtInterrupt
    ldx #TOOL_SET_VECTOR
    jsl ToolDispatcher
    pea FIRMWARE_BANK >> 16
    pea VectorImage
    pea QuickDrawVectors >> 16
    pea QuickDrawVectors & $FFFF
    pea 0
    pea VectorImageEnd - VectorImage
    ldx #TOOL_BLOCK_MOVE
    jsl ToolDispatcher
    jmp Return0
.endproc

;; QDStartUp: starts QuickDraw II for a program: takes the screen's memory, turns the super high-resolution screen on,
;; clears it, and makes the first port, the cursor and the memory for text and for masks.
;; Out: A = 0 or the error, carry = set for an error
.proc QDStartUp
    ;; The program's ID.
    ProgramId = $09

    ;; The bytes of the widest line, or 0 for the screen's.
    WidestImage = $0B

    ;; The mode of the machine's screen.
    NewMaster = $0D

    ;; The address of the three pages in bank 0.
    WorkArea = $0F

    jsl IncrementBusyVector
    cmp #0
    beq SetPage
    ldx #ERROR_QUICKDRAW_STARTED
    jmp ReturnBusy8::WithError

    ;; Makes the caller's three pages the work area.
    SetPage:
    phd

    ; The address of the work area is a parameter.
    lda WorkArea,s
    pea 0
    pea QUICKDRAW
    pea 0
    pha
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    lda WorkArea,s
    tcd
    ldx #0

    ;; Clears the pages. In ROM 01 the third one keeps what it has.
    NextWord:
    stz DrawTop,x
    inx
    inx
.if ROM_VERSION = 3
    cpx #QUICKDRAW_WORK_SIZE
.else
    cpx #$0200
.endif
    bcc NextWord

    ; The width, the mode and the ID are parameters. 0 is the screen's width.
    lda WidestImage,s
    cmp #0
    bne HaveWidth
    lda #SCREEN_ROW_BYTES

    ;; Keeps the parameters.
    HaveWidth:
    sta MaximumWidth
    lda NewMaster,s
    sta MasterScb
    lda ProgramId,s
    sta QuickDrawOwner

    ; Room for a handle.
    pha
    pha
    pea 0
    pea SCREEN_SIZE
    pei (QuickDrawOwner)
    pea ATTRIBUTE_SCREEN
    pea Screen >> 16
    pea Screen & $FFFF
    jsl FIRMWARE_BANK + NewHandleFromRom
    bcc KeepScreen
    pla
    pla
    lda #ERROR_SCREEN_RESERVED
    jmp Failed

    ;; Keeps the handle of the screen's memory.
    KeepScreen:
    ldx #QUICKDRAW_PAGE_1
    pla
    sta <ScreenHandle,x
    pla
    sta <ScreenHandle + 2,x

.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda MasterScb
    and #FAST_PORT_AWARE
    beq SetKnown
    lda #PORT_FAST

    ;; Nothing of the port is known yet.
    SetKnown:
    sta <PortKnown,x
    lda MasterScb
    bpl TurnOn

    ; Takes the memory that the hardware copies to the screen.
    pha
    pha
    pea 0
    pea SCREEN_SIZE
    pei (QuickDrawOwner)
    pea ATTRIBUTE_SCREEN
    pea SHADOWED_BANK
    pea Screen & $FFFF
    jsl FIRMWARE_BANK + NewHandleFromRom
    pla
    plx
    bcs NoShadowing
    sep #%00100000
    .a8
    lda ShadowRegister
    and #$FF - SHADOW_NO_SUPER_HI_RES
    sta ShadowRegister
    rep #%00100000
    .a16
    bra TurnOn

    ;; The memory is in use, so the screen is drawn on itself.
    NoShadowing:
    lda MasterScb
    and #$FFFF - USE_SHADOWING
    sta MasterScb

    ;; Turns the screen on.
    TurnOn:
.endif
    ; The screen's memory goes from line to line.
    sep #%00100000
    .a8
    lda l:VideoMode
    ora #$40
    sta l:VideoMode
    rep #%00100000
    .a16
    jsl NewTextBufferVector
    bcc SetScreen
    jmp Failed

    ;; Sets the screen's lines and colors, and starts the cursor.
    SetScreen:
.if ROM_VERSION = 3
    lda MasterScb
    and #$00FF
    pha
.else
    pei (MasterScb)
.endif
    ldx #TOOL_SET_ALL_SCBS
    jsl ToolDispatcher
    pea ColorTables >> 16
    pea ColorTables & $FFFF
    ldx #TOOL_INIT_COLOR_TABLE
    jsl ToolDispatcher
    jsl FIRMWARE_BANK + StartCursor
    cmp #0
    beq MakePort
    jmp Failed

    ;; Makes the first port, with the ROM's font.
    MakePort:
    pea 0
    ldx #TOOL_CLEAR_SCREEN
    jsl ToolDispatcher
    ldx #QUICKDRAW_PAGE_1
.if ROM_VERSION = 3
    lda #SystemFontPointer & $FFFF
    sta <SystemFont,x
    lda #SystemFontPointer >> 16
.else
    lda #SystemFontPointer
    sta <SystemFont,x
    lda #FIRMWARE_BANK >> 16
.endif
    sta <SystemFont + 2,x
.if ROM_VERSION = 3
    lda #REGION_WORK_SIZE
    ldx QuickDrawOwner
    ldy #ATTRIBUTE_PURGE_FIRST
    jsr MakeHandle
    bcc KeepRegionWork
    jmp Failed

    ;; Keeps the memory for regions, and looks for the fast font.
    KeepRegionWork:
    txa
    ldx #RegionWorkHandle
    sta 0,x
    sty 2,x
    tdc
    pha
    pha
    jsl FIRMWARE_BANK + LoadFastFont
    pla
    ply
    bcs MakeDefaultPort

    ; Bit 31 of the font's address says that it is a handle.
    ldx #QUICKDRAW_PAGE_1
    sta <SystemFont,x
    sty <SystemFont + 2,x
    ldx #QUICKDRAW_PAGE_2
    sta <FastFontHandle,x
    sty <FastFontHandle + 2,x

    ;; Makes the port.
    MakeDefaultPort:
.endif
    lda #PORT_SIZE
    ldx QuickDrawOwner
.if ROM_VERSION = 3
    ldy #ATTRIBUTE_FIXED
.else
    ldy #ATTRIBUTE_LOCKED
.endif
    jsr MakeHandle
    bcc KeepPort
    jmp Failed

    ;; Keeps the port's handle.
    KeepPort:
    stx Work
    sty Work + 2
    txa
    ldx #QUICKDRAW_PAGE_1
    sta <DefaultPortHandle,x
    tya
    sta <DefaultPortHandle + 2,x

    ; The address in the handle is the port's.
    ldy #2
    lda [Work],y
    pha
    lda [Work]
    pha
    ldx #TOOL_OPEN_PORT
    jsl ToolDispatcher
    bcc SizeText
    jmp Failed

    ;; The text buffer is made for characters of 40 pixels and 20 lines at first.
    SizeText:
    lda #40
    sta NewBufferWidth
    lda #20
    sta NewBufferLines
    stz NewBufferForced
    jsl SizeTextBufferVector
    bcc MakeMasks
    jmp Failed

    ;; Makes the memory for the masks and the scans.
    MakeMasks:
    lda MaximumWidth
    jsr FindMaskSize
    ldx QuickDrawOwner
    ldy #0
    jsr MakeHandle
    bcc Finish
    jmp Failed

    ;; The seed of <Random> is 1.
    Finish:
    stx MaskHandle
    sty MaskHandle + 2
    ldx #QUICKDRAW_PAGE_1
    lda #1
    sta <RandomSeed,x
    stz <RandomSeed + 2,x
    ldx #TOOL_GRAF_ON
    jsl ToolDispatcher
    jmp ReturnBusy8::PullPage

    ;; Shuts QuickDraw II down again, and gives the error.
    Failed:
    sta QuickDrawOwner
    ldx #TOOL_QD_SHUT_DOWN
    jsl ToolDispatcher
    ldx QuickDrawOwner
    jmp ReturnBusy8::PullPageWithError
.endproc

;; Finds the size of the memory for the masks: three masks with a bit for each pixel, which have half the bytes of the
;; image's line, a mask of the pixels as wide as the line, and three scans.
;; In: A = the bytes of the widest image
;; Out: A = the size
.proc FindMaskSize
    pha

    ; Two and a half times the width.
    clc
    adc 1,s
    adc 1,s
    lsr a
    clc
    adc 1,s
    clc
    adc #3 * SCAN_SIZE
    plx
    rts
.endproc

;; QDShutDown: disposes of all that <QDStartUp> made, and turns the super high-resolution screen off. In ROM
;; 03 the fast font stays for the next start, but it may be purged.
;; Out: A = 0, carry = clear
.proc QDShutDown
    cmp #0
    bne Stop
    jmp Return0

    ;; Closes the first port.
    Stop:
    jsr StartCall
.if ROM_VERSION = 3
    pea 2
    ldx #QUICKDRAW_PAGE_2
    lda <FastFontHandle + 2,x
    and #$00FF
    pha
    lda <FastFontHandle,x
    pha
    ldx #TOOL_SET_PURGE
    jsl ToolDispatcher
    ldx #RegionWorkHandle
    lda 2,x
    pha
    lda 0,x
    pha
    jsl FIRMWARE_BANK + DisposeHandleFromRom
.endif
    ldx #QUICKDRAW_PAGE_1
    lda <DefaultPortHandle + 2,x
    pha
    sta Work + 2
    lda <DefaultPortHandle,x
    pha
    sta Work
    lda [Work]
    tax
    ldy #2
    lda [Work],y
    pha
    phx
    ldx #TOOL_CLOSE_PORT
    jsl ToolDispatcher
    jsl FIRMWARE_BANK + DisposeHandleFromRom
    lda TextBufferHandle + 2
    pha
    lda TextBufferHandle
    pha

    ; The text buffer, the masks and the screen.
    jsl FIRMWARE_BANK + DisposeHandleFromRom
    pei (MaskHandle + 2)
    pei (MaskHandle)
    jsl FIRMWARE_BANK + DisposeHandleFromRom
.if ROM_VERSION = 3
    sep #%00100000
    .a8
    lda ShadowRegister
    and #SHADOW_NO_SUPER_HI_RES
    bne FreeScreen
    rep #%00100000
    .a16

    ; Frees the memory that the hardware copies to the screen.
    pha
    pha
    pea SHADOWED_BANK
    pea Screen & $FFFF
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Frees the screen's memory.
    FreeScreen:
    rep #%00100000
    .a16
.endif
    ldx #QUICKDRAW_PAGE_1
    lda <ScreenHandle + 2,x
    pha
    lda <ScreenHandle,x
    pha
    jsl FIRMWARE_BANK + DisposeHandleFromRom
    jsr StopCursor

    ; The set has no work area.
    lda #0
    pha
    pea QUICKDRAW
    pha
    pha
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    lda l:VideoMode
    and #$FF - VIDEO_SUPER_HI_RES - VIDEO_LINEAR
    sta l:VideoMode
    rep #%00110000
    .a16
    .i16
.if ROM_VERSION = 3
    sep #%00100000
    .a8
    lda ShadowRegister
    ora #SHADOW_NO_SUPER_HI_RES
    sta ShadowRegister
    rep #%00100000
    .a16
.endif
    jmp ReturnBusy0::PullPage
.endproc

;; QDVersion: puts the version in the caller's result.
;; Out: A = 0, carry = clear
.proc QDVersion
    ;; The version.
    Result = $07

.if ROM_VERSION = 3
    jsl CheckPatches
.endif
    jsl ReadVersionVector
    sta Result,s
    jmp Return0
.endproc

;; Gives QuickDraw II's version, through <ReadVersionVector>.
;; Out: A = the version
.proc ReadVersion
    lda #QUICKDRAW_VERSION
    rtl
.endproc

;; QDReset: shuts QuickDraw II down.
;; Out: A = 0, carry = clear
.proc QDReset
    ldx #TOOL_QD_SHUT_DOWN
    jsl ToolDispatcher
    jmp Return0
.endproc

;; QDStatus: whether QuickDraw II has started.
;; Out: A = 0, carry = clear
.proc QDStatus
    ;; $FFFF when QuickDraw II has started, or 0.
    Result = $07

    cmp #0
    beq NotStarted
    lda #$FFFF

    ;; Puts the answer in the caller's result.
    SetResult:
    sta Result,s
    jmp Return0

    ;; It has not.
    NotStarted:
    lda #0
    bra SetResult
.endproc

;; A new port for a screen with 320 pixels a line, as <InitPort> makes it. The image is the screen, the pen is one
;; pixel and black, the background is white, the clipping region is the largest rectangle and the visible region is
;; the image's.
NewPort320:
    .word 0
    .dword Screen
    .word SCREEN_ROW_BYTES, 0, 0, SCREEN_LINES, 320
    .word 0, 0, SCREEN_LINES, 320
    .dword 0, 0
    .res 32, $FF
    .word 0, 0, 1, 1, MODE_COPY
    .res 32, 0
    .res 8, $FF
    .word 0
.if ROM_VERSION = 3
    .dword SystemFontPointer
.else
    .dword FIRMWARE_BANK + SystemFontPointer
.endif
    .res 20, 0
    .word 0, $FFFF
    .res 26, 0

;; The start of a new port for a screen with 640 pixels a line. The rest is that of <NewPort320>.
NewPort640:
    .word CONTROL_640
    .dword Screen
    .word SCREEN_ROW_BYTES, 0, 0, SCREEN_LINES, 640
    .word 0, 0, SCREEN_LINES, 640

;; The standard colors for 320 pixels a line, four bits each of red, green and blue.
Colors320:
    .word $0000, $0777, $0841, $072C, $000F, $0080, $0F70, $0D00
    .word $0FA9, $0FF0, $00E0, $04DF, $0DAF, $078F, $0CCC, $0FFF

;; The standard colors for 640 pixels a line. A pixel's column gives the group of four colors that it has.
Colors640:
    .word $0000, $0F00, $00F0, $0FFF, $0000, $000F, $0FF0, $0FFF
    .word $0000, $0F00, $00F0, $0FFF, $0000, $000F, $0FF0, $0FFF

;; The standard procedures of <SetStdProcs>, addresses less one: the vectors of text, lines, rectangles, rounded
;; rectangles, ovals, arcs, polygons, regions, pixels, comments, the width and the bounds of text, and pictures.
StandardProcedures:
    .dword StdTextVector - 1, StdLineVector - 1, StdRectVector - 1, StdRRectVector - 1
    .dword StdOvalVector - 1, StdArcVector - 1, StdPolyVector - 1, StdRgnVector - 1
    .dword StdPixelsVector - 1, StdCommentVector - 1, StdTxMeasVector - 1, StdTxBndsVector - 1
    .dword StdGetPicVector - 1, StdPutPicVector - 1

;; Starts a function: the system is busy, and the direct page is the work area. The caller's D goes under the return
;; address of this call, so the function's parameters start at 9,s.
;; In: A = the address of the work area
;; Out: A = the address of the work area, D = the address of the work area
.proc StartCall
.if ROM_VERSION = 3
    pha
    lda BusyWord
    inc a
    sta BusyWord
    pla
.else
    jsl IncrementBusyVector
.endif
    phd
    tcd
    lda 3,s
    pha
    lda 3,s
    sta 5,s
    pla
    sta 1,s
    tdc
    rts
.endproc

.if ROM_VERSION = 3
;; Finds the program's own standard procedures. When there are none <PortKnown> says so.
;; Out: carry = set when the port has some, Work = their address
.proc FindProcedures
    phx
    ldy #PORT_PROCEDURES
    lda [Port],y
    tax
    ldy #PORT_PROCEDURES + 2
    ora [Port],y
    beq None
    stx Work
    lda [Port],y
    sta Work + 2
    sec
    plx
    rts

    ;; The port has none.
    None:
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    ora #PORT_PLAIN_PROCEDURES
    sta <PortKnown,x
    plx
    clc
    rts
.endproc
.else
;; Finds the program's own standard procedures.
;; Out: carry = set when the port has some, Work = their address
.proc FindProcedures
    ldy #PORT_PROCEDURES
    lda [Port],y
    sta Work
    iny
    iny
    lda [Port],y
    sta Work + 2
    beq LowWord

    ;; The program has its own.
    HaveSome:
    sec
    rts

    ;; The high word is 0.
    LowWord:
    lda Work
    bne HaveSome
    clc
    rts
.endproc
.endif

;; Lets the drawing of a shape go on. Tool set 18 replaces <ShapeHookVector> to put the shape in a picture.
;; In: A = the shape's kind
;; Out: A = 0, carry = clear to go on
.proc ShapeHook
.if ROM_VERSION = 3
    phx
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    ora #PORT_NO_SHAPE_HOOK
    sta <PortKnown,x
    plx
.endif
    clc
    lda #0
    rtl
.endproc

;; SetStdProcs: fills a record with <StandardProcedures>.
;; Out: A = 0, carry = clear
.proc SetStdProcs
    ;; The address of the record.
    Record = $07

    tsc
    phd
    tcd
    ldy #$36

    ;; Copies a word.
    NextWord:
    tyx
    lda l:FIRMWARE_BANK + StandardProcedures,x
    sta [Record],y
    dey
    dey
    bpl NextWord
    jmp Return4::PullPage
.endproc

;; A pointer that stands in for a region's handle, and the handle's attributes: the largest rectangle.
EverywhereRegion:
    .dword FIRMWARE_BANK + EverywhereData
    .word 0

;; The region that is the largest rectangle.
EverywhereData:
    .word REGION_RECTANGLE_SIZE, LOWEST_COORDINATE, LOWEST_COORDINATE, HIGHEST_COORDINATE, HIGHEST_COORDINATE

;; GetAddress: gives the address of a table of QuickDraw II: 1 for the addresses of the screen's lines, 2 for
;; <PixelMasks320> and 3 for <PixelMasks640>. The number is not checked.
;; Out: A = 0, carry = clear
.proc GetAddress
    ;; The number of the address.
    Number = $07

    ;; The address.
    Result = $09

    lda Number,s
    and #$00FF
    asl a
    asl a
    tax
    lda l:FIRMWARE_BANK + TableAddresses - 4,x
    sta Result,s
    lda l:FIRMWARE_BANK + TableAddresses - 2,x
    sta Result + 2,s
    jmp Return2
.endproc

;; The tables of <GetAddress>.
TableAddresses:
    .dword SuperHiResLines, FIRMWARE_BANK + PixelMasks320, FIRMWARE_BANK + PixelMasks640

;; SetSysFont: sets the font of new ports.
;; Out: A = 0, carry = clear
.proc SetSysFont
    ;; The handle of the font.
    NewFont = $09

    jsr StartCall
    ldx #QUICKDRAW_PAGE_1
    lda NewFont,s
    sta <SystemFont,x
    lda NewFont + 2,s
    sta <SystemFont + 2,x
    jmp ReturnBusy4::PullPage
.endproc

;; GetSysFont: gives the font of new ports.
;; Out: A = 0, carry = clear
.proc GetSysFont
    ;; The handle of the font.
    Result = $09

    jsr StartCall
    ldx #QUICKDRAW_PAGE_1
    lda <SystemFont,x
    sta Result,s
    lda <SystemFont + 2,x
    sta Result + 2,s
    jmp ReturnBusy0::PullPage
.endproc

;; SetBufDims: gives the masks and the text buffer other sizes.
;; Out: A = 0 or the error, carry = set for an error
.proc SetBufDims
    ;; The widest character of the largest font, with what reaches over its box, in pixels.
    NewExtra = $09

    ;; The lines of the highest font.
    NewHeight = $0B

    ;; The bytes of the widest line of an image.
    NewWidth = $0D

    jsr StartCall
    stz NewBufferForced

    ;; Gives the masks room for the widest image.
    SetSizes:
    lda NewWidth,s
    jsr FindMaskSize
    pea 0
    pha
    pei (MaskHandle + 2)
    pei (MaskHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc SizeText

    ;; Gives the error.
    Failed:
    tax
    jmp ReturnBusy6::PullPageWithError

    ;; Gives the text buffer its size.
    SizeText:
    lda NewWidth,s
    sta MaximumWidth
    lda NewExtra,s
    sta NewBufferWidth
    lda NewHeight,s
    sta NewBufferLines
    jsl SizeTextBufferVector
    bcs Failed

    ; The width again, which has not changed.
    lda NewWidth,s
    sta MaximumWidth
    jmp ReturnBusy6::PullPage
.endproc

;; ForceBufDims: is <SetBufDims> for a text buffer whose width is the parameter as it is, without room for a character
;; that reaches out.
;; Out: A = 0 or the error, carry = set for an error
.proc ForceBufDims
    jsr StartCall
    lda #$8000
    sta NewBufferForced
    bra SetBufDims::SetSizes
.endproc

;; SaveBufDims: writes the sizes of the masks and the text buffer to an eight-byte record.
;; Out: A = 0, carry = clear
.proc SaveBufDims
    ;; The address of the caller's record.
    Record = $09

    jsr StartCall
    lda Record,s
    sta Work
    lda Record + 2,s
    sta Work + 2
    lda MaximumWidth
    sta [Work]
    lda TextBufferLines
    ldy #2
    sta [Work],y
    lda TextBufferWords
    iny
    iny
    sta [Work],y
    ldx #QUICKDRAW_PAGE_1
    lda <TextBufferForced,x
    iny
    iny
    sta [Work],y
    jmp ReturnBusy4::PullPage
.endproc

;; RestoreBufDims: gives the masks and the text buffer the sizes of a record of <SaveBufDims>.
;; Out: A = 0 or the error, carry = set for an error
.proc RestoreBufDims
    ;; The address of the caller's record.
    Record = $09

    jsr StartCall
    lda Record,s
    sta Work
    lda Record + 2,s
    sta Work + 2
    lda [Work]
    jsr FindMaskSize
    pea 0
    pha
    pei (MaskHandle + 2)
    pei (MaskHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc SizeText
    tax
    jmp ReturnBusy4::PullPageWithError

    ;; The text buffer's sizes.
    SizeText:
    lda [Work]
    sta MaximumWidth
    ldy #2
    lda [Work],y
    sta NewBufferLines
    iny
    iny
    lda [Work],y
    sta NewBufferWords
    iny
    iny
    lda [Work],y
    sta NewBufferForced
    jsl SetTextBufferVector
    bcc Done
    tax
    jmp ReturnBusy4::PullPageWithError

    ;; There is no error.
    Done:
    jmp ReturnBusy4::PullPage
.endproc

;; What <QDBootInit> copies to <QuickDrawVectors>. The first jump gets its address for each shape.
VectorImage:
    jml 0
    jml FIRMWARE_BANK + StdText
    jml FIRMWARE_BANK + StdLine
    jml FIRMWARE_BANK + StdRect
    jml FIRMWARE_BANK + StdRRect
    jml FIRMWARE_BANK + StdOval
    jml FIRMWARE_BANK + StdArc
    jml FIRMWARE_BANK + StdPoly
    jml FIRMWARE_BANK + StdRgn
    jml FIRMWARE_BANK + StdPixels
    jml FIRMWARE_BANK + IgnoreCall
    jml FIRMWARE_BANK + StdTxMeas
    jml FIRMWARE_BANK + StdTxBnds
    jml FIRMWARE_BANK + IgnoreCall
    jml FIRMWARE_BANK + IgnoreCall
    jml FIRMWARE_BANK + CopyPortHead
    jml FIRMWARE_BANK + ReadPattern
    jml FIRMWARE_BANK + PreparePenPattern
    jml FIRMWARE_BANK + PrepareBackPattern
    jml FIRMWARE_BANK + CopyPenPattern
    jml FIRMWARE_BANK + CopyBackPattern
    jml FIRMWARE_BANK + ShiftPattern
    jml FIRMWARE_BANK + PreparePenMask
    jml FIRMWARE_BANK + CopyPenMask
    jml FIRMWARE_BANK + ExpandPenMask
    jml FIRMWARE_BANK + ShiftPenMask
    jml FIRMWARE_BANK + RotateBits
    jml FIRMWARE_BANK + PreparePen
    jml FIRMWARE_BANK + FindEdges
    jml FIRMWARE_BANK + FillBox
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + FillBox::Visible
.else
    jml FIRMWARE_BANK + FillBox
.endif
    jml FIRMWARE_BANK + FindPixelBytes
    jml FIRMWARE_BANK + ShiftWord
    jml FIRMWARE_BANK + ShiftWordBy
    jml FIRMWARE_BANK + ShiftCarry
    jml FIRMWARE_BANK + ShiftCarryBy
    jml FIRMWARE_BANK + ClipShape
    jml FIRMWARE_BANK + ClipDrawBounds
    jml FIRMWARE_BANK + ShieldCursor
    jml FIRMWARE_BANK + UnshieldCursor
    jml FIRMWARE_BANK + LockPortRegions
    jml FIRMWARE_BANK + PlaceScans
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + UnlockClippingRegions
.else
    jml FIRMWARE_BANK + UnlockAllRegions::PortRegions
.endif
    jml FIRMWARE_BANK + UnlockAllRegions::ClipRegion
    jml FIRMWARE_BANK + UnlockAllRegions::PortRegions
    jml FIRMWARE_BANK + UnlockAllRegions
    jml FIRMWARE_BANK + FontGlobalsSize
    jml FIRMWARE_BANK + StartScan
    jml FIRMWARE_BANK + StartTwoScans
    jml FIRMWARE_BANK + StartThreeScans
    jml FIRMWARE_BANK + NextScan
    jml FIRMWARE_BANK + NextTwoScans
    jml FIRMWARE_BANK + NextThreeScans
    jml FIRMWARE_BANK + StartRegionScan
    jml FIRMWARE_BANK + NextRegionLine
    jml FIRMWARE_BANK + ExpandMask
    jml FIRMWARE_BANK + ExpandTwoMasks
    jml FIRMWARE_BANK + ExpandThreeMasks
    jml FIRMWARE_BANK + ChooseSlab
    jml FIRMWARE_BANK + ChoosePixelSlab
    jml FIRMWARE_BANK + ChooseTextSlab
    jml FIRMWARE_BANK + DrawTextBuffer
    jml FIRMWARE_BANK + ShapeHook
    jml FIRMWARE_BANK + AddToPolygon
    jml FIRMWARE_BANK + OpenPicture
    jml FIRMWARE_BANK + PicComment
    jml FIRMWARE_BANK + ClosePicture
    jml FIRMWARE_BANK + DrawPicture
    jml FIRMWARE_BANK + KillPicture
    jml FIRMWARE_BANK + ReadVersion
    jml FIRMWARE_BANK + FrameRegion
    jml FIRMWARE_BANK + FillOneRegion
    jml FIRMWARE_BANK + FillOneRegion
    jml FIRMWARE_BANK + FillOneRegion
    jml FIRMWARE_BANK + FillOneRegion
    jml FIRMWARE_BANK + FrameRectangle
    jml FIRMWARE_BANK + FillOneRectangle
    jml FIRMWARE_BANK + FillOneRectangle
    jml FIRMWARE_BANK + FillOneRectangle
    jml FIRMWARE_BANK + FillOneRectangle
    jml FIRMWARE_BANK + DrawOneCharacter
    jml FIRMWARE_BANK + DrawCharacters
    jml FIRMWARE_BANK + OneCharacterBounds
    jml FIRMWARE_BANK + CharactersBounds
    jml FIRMWARE_BANK + FindCharacter
    jml FIRMWARE_BANK + NextCharacter
    jml FIRMWARE_BANK + ClipText
    jml FIRMWARE_BANK + ClipTextBuffer
    jml FIRMWARE_BANK + PlaceTextBuffer
    jml FIRMWARE_BANK + ReadFont
    jml FIRMWARE_BANK + StartTextBuffer
    jml FIRMWARE_BANK + NewTextBuffer
    jml FIRMWARE_BANK + ClearTextBuffer
    jml FIRMWARE_BANK + AddCharacter
    jml FIRMWARE_BANK + SkipCharacters
    jml FIRMWARE_BANK + ClearUsedText
    jml FIRMWARE_BANK + AddLineToRegion
    jml FIRMWARE_BANK + AddRegionToRegion
    jml FIRMWARE_BANK + AddRectToRegion
    jml FIRMWARE_BANK + DropPairs
    jml FIRMWARE_BANK + SortPoints
    jml FIRMWARE_BANK + PointsToRegion
    jml FIRMWARE_BANK + CombineRegions
    jml FIRMWARE_BANK + AddOvalToRegion
    jml FIRMWARE_BANK + StepOval
    jml FIRMWARE_BANK + StartOval
    jml FIRMWARE_BANK + SizeTextBuffer
    jml FIRMWARE_BANK + SetTextBuffer
    jml FIRMWARE_BANK + StyleText
    jml FIRMWARE_BANK + StyleBounds
    jml FIRMWARE_BANK + EmboldenText
    jml FIRMWARE_BANK + UnderlineText
    jml FIRMWARE_BANK + DrawArcShape
    jml FIRMWARE_BANK + FillArcShape
    jml FIRMWARE_BANK + FindMapSizes
    jml FIRMWARE_BANK + PutCursor
    jml FIRMWARE_BANK + TakeCursorAway
    jml FIRMWARE_BANK + SlopeToAngle
    jml FIRMWARE_BANK + AngleToSlope
    jml FIRMWARE_BANK + CopyPixels
    jml FIRMWARE_BANK + ClipPixels
    jml FIRMWARE_BANK + JoinRectangles
    jml FIRMWARE_BANK + CharacterEntry
    jml FIRMWARE_BANK + StyleWidth
    jml FIRMWARE_BANK + AddExtraWidth
    jml FIRMWARE_BANK + FindTextReach
    jml FIRMWARE_BANK + ReadFontInfo

;; The byte after <VectorImage>.
VectorImageEnd:

;; OpenPicture: does nothing in the ROM. Tool set 18 has the function, and sets its vector.
;; Out: A = 0, carry = clear
.proc OpenPicture
    jmp Return4
.endproc

;; PicComment: does nothing in the ROM.
;; Out: A = 0, carry = clear
.proc PicComment
    jmp Return8
.endproc

;; ClosePicture: does nothing in the ROM.
;; Out: A = 0, carry = clear
.proc ClosePicture
    jmp Return0
.endproc

;; DrawPicture: does nothing in the ROM.
;; Out: A = 0, carry = clear
.proc DrawPicture
    jmp Return8
.endproc

;; KillPicture: does nothing in the ROM.
;; Out: A = 0, carry = clear
.proc KillPicture
    jmp Return4
.endproc

;; Calls NewHandle with the dispatcher's entry for a caller that has its return address on the stack too.
;; Out: A = 0 or the error, carry = set for an error
.proc NewHandleFromRom
    ldx #2306

    ;; Calls the function.
    Dispatch:
    jsl ToolDispatcherFromGlue
    rtl
.endproc

;; Calls DisposeHandle the same way.
;; Out: A = 0 or the error, carry = set for an error
.proc DisposeHandleFromRom
    ldx #4098
    bra NewHandleFromRom::Dispatch
.endproc

;; Calls <CopyRgn> the same way. Nothing in the ROM runs this.
;; Out: A = 0 or the error, carry = set for an error
.proc CopyRegionFromRom
    ldx #26884
    bra NewHandleFromRom::Dispatch
.endproc

;; Calls <SetVector> the same way.
;; Out: A = 0 or the error, carry = set for an error
.proc SetVectorFromRom
    ldx #4099
    bra NewHandleFromRom::Dispatch
.endproc

;; Calls <GetVector> the same way.
;; Out: A = 0 or the error, carry = set for an error
.proc GetVectorFromRom
    ldx #4355
    bra NewHandleFromRom::Dispatch
.endproc

;; Asks for memory.
;; In: A = the size, X = the owner's ID, Y = the attributes
;; Out: X = the low word of the handle, Y = the high word of the handle, A = the error, carry = set for an error
.proc MakeHandle
    pha
    pha
    pea 0
    pha
    phx
    phy
    pha
    pha
    jsl FIRMWARE_BANK + NewHandleFromRom
    plx
    ply
    rts
.endproc
