; retrocore: style=strict
;; QuickDraw II's functions that set or give a word or a long of the current port, in ROM 00 ($1AC6-$1BE5).

;; GetFont: gives the handle of the font of the current port.
;; Out: A = 0, carry = clear
.proc GetFont
    ldy #PORT_FONT
    jmp GetPortLong
.endproc

;; SetFontID: sets the ID of the font of the current port.
;; Out: A = 0, carry = clear
.proc SetFontID
    ldy #PORT_FONT_ID
    jmp SetPortLong
.endproc

;; Sets the low word of the font of the current port. It is no function, and nothing in the ROM comes here.
.proc SetFontWord
    ldy #PORT_FONT
    jmp SetPortWord
.endproc

;; GetFontID: gives the ID of the font of the current port.
;; Out: A = 0, carry = clear
.proc GetFontID
    ldy #PORT_FONT_ID
    jmp GetPortLong
.endproc

;; SetTextSize: sets the size of the text of the current port.
;; Out: A = 0, carry = clear
.proc SetTextSize
    ldy #PORT_TEXT_SIZE
    jmp SetPortWord
.endproc

;; GetTextSize: gives the size of the text of the current port.
;; Out: A = 0, carry = clear
.proc GetTextSize
    ldy #PORT_TEXT_SIZE
    jmp GetPortWord
.endproc

;; SetFontFlags: sets the font flags of the current port.
;; Out: A = 0, carry = clear
.proc SetFontFlags
    ldy #PORT_FONT_FLAGS
    jmp SetPortWord
.endproc

;; GetFontFlags: gives the font flags of the current port.
;; Out: A = 0, carry = clear
.proc GetFontFlags
    ldy #PORT_FONT_FLAGS
    jmp GetPortWord
.endproc

;; SetTextFace: sets the style of the text of the current port.
;; Out: A = 0, carry = clear
.proc SetTextFace
    ldy #PORT_TEXT_FACE
    jmp SetPortWord
.endproc

;; GetTextFace: gives the style of the text of the current port.
;; Out: A = 0, carry = clear
.proc GetTextFace
    ldy #PORT_TEXT_FACE
    jmp GetPortWord
.endproc

;; SetTextMode: sets the mode of the text of the current port.
;; Out: A = 0, carry = clear
.proc SetTextMode
    ldy #PORT_TEXT_MODE
    jmp SetPortWord
.endproc

;; GetTextMode: gives the mode of the text of the current port.
;; Out: A = 0, carry = clear
.proc GetTextMode
    ldy #PORT_TEXT_MODE
    jmp GetPortWord
.endproc

;; SetSpaceExtra: sets the extra width of a space, a fixed-point number.
;; Out: A = 0, carry = clear
.proc SetSpaceExtra
    ldy #PORT_SPACE_EXTRA
    jmp SetPortLong
.endproc

;; GetSpaceExtra: gives the extra width of a space, a fixed-point number.
;; Out: A = 0, carry = clear
.proc GetSpaceExtra
    ldy #PORT_SPACE_EXTRA
    jmp GetPortLong
.endproc

;; SetCharExtra: sets the extra width of a character, a fixed-point number.
;; Out: A = 0, carry = clear
.proc SetCharExtra
    ldy #PORT_CHARACTER_EXTRA
    jmp SetPortLong
.endproc

;; GetCharExtra: gives the extra width of a character, a fixed-point number.
;; Out: A = 0, carry = clear
.proc GetCharExtra
    ldy #PORT_CHARACTER_EXTRA
    jmp GetPortLong
.endproc

;; SetForeColor: sets the color of the text of the current port.
;; Out: A = 0, carry = clear
.proc SetForeColor
    ldy #PORT_TEXT_COLOR
    jmp SetPortWord
.endproc

;; GetForeColor: gives the color of the text of the current port.
;; Out: A = 0, carry = clear
.proc GetForeColor
    ldy #PORT_TEXT_COLOR
    jmp GetPortWord
.endproc

;; SetBackColor: sets the background color of the text of the current port.
;; Out: A = 0, carry = clear
.proc SetBackColor
    ldy #PORT_TEXT_BACK
    jmp SetPortWord
.endproc

;; GetBackColor: gives the background color of the text of the current port.
;; Out: A = 0, carry = clear
.proc GetBackColor
    ldy #PORT_TEXT_BACK
    jmp GetPortWord
.endproc

;; SetPicSave: sets the handle of the open picture of the current port.
;; Out: A = 0, carry = clear
.proc SetPicSave
    ldy #PORT_PICTURE
    jmp SetPortLong
.endproc

;; GetPicSave: gives the handle of the open picture of the current port.
;; Out: A = 0, carry = clear
.proc GetPicSave
    ldy #PORT_PICTURE
    jmp GetPortLong
.endproc

;; SetRgnSave: sets the handle of the open region of the current port.
;; Out: A = 0, carry = clear
.proc SetRgnSave
    ldy #PORT_REGION
    jmp SetPortLong
.endproc

;; GetRgnSave: gives the handle of the open region of the current port.
;; Out: A = 0, carry = clear
.proc GetRgnSave
    ldy #PORT_REGION
    jmp GetPortLong
.endproc

;; SetPolySave: sets the handle of the open polygon of the current port.
;; Out: A = 0, carry = clear
.proc SetPolySave
    ldy #PORT_POLYGON
    jmp SetPortLong
.endproc

;; GetPolySave: gives the handle of the open polygon of the current port.
;; Out: A = 0, carry = clear
.proc GetPolySave
    ldy #PORT_POLYGON
    jmp GetPortLong
.endproc

;; SetGrafProcs: sets the address of the program's own standard procedures.
;; Out: A = 0, carry = clear
.proc SetGrafProcs
    ldy #PORT_PROCEDURES
    jmp SetPortLong
.endproc

;; GetGrafProcs: gives the address of the program's own standard procedures.
;; Out: A = 0, carry = clear
.proc GetGrafProcs
    ldy #PORT_PROCEDURES
    jmp GetPortLong
.endproc

;; SetUserField: sets the program's long.
;; Out: A = 0, carry = clear
.proc SetUserField
    ldy #PORT_USER
    jmp SetPortLong
.endproc

;; GetUserField: gives the program's long.
;; Out: A = 0, carry = clear
.proc GetUserField
    ldy #PORT_USER
    jmp GetPortLong
.endproc

;; SetSysField: sets the system's long.
;; Out: A = 0, carry = clear
.proc SetSysField
    ldy #PORT_SYSTEM
    jmp SetPortLong
.endproc

;; GetSysField: gives the system's long.
;; Out: A = 0, carry = clear
.proc GetSysField
    ldy #PORT_SYSTEM
    jmp GetPortLong
.endproc

;; SetClipHandle: sets the handle of the clipping region of the current port.
;; Out: A = 0, carry = clear
.proc SetClipHandle
    ldy #PORT_CLIP_REGION
    jmp SetPortLong
.endproc

;; GetClipHandle: gives the handle of the clipping region of the current port.
;; Out: A = 0, carry = clear
.proc GetClipHandle
    ldy #PORT_CLIP_REGION
    jmp GetPortLong
.endproc

;; SetVisHandle: sets the handle of the visible region of the current port.
;; Out: A = 0, carry = clear
.proc SetVisHandle
    ldy #PORT_VISIBLE_REGION
    jmp SetPortLong
.endproc

;; GetVisHandle: gives the handle of the visible region of the current port.
;; Out: A = 0, carry = clear
.proc GetVisHandle
    ldy #PORT_VISIBLE_REGION
    jmp GetPortLong
.endproc

;; Sets the word at Y of the port to the function's parameter, and ends the function.
.proc SetPortWord
    ;; The value.
    NewValue = $09

    StartQuickDrawCall 2
    lda NewValue,s
    sta [Port],y
    jmp ReturnBusy2::PullPage
.endproc

;; Gives the word at Y of the port as the function's result, and ends the function.
.proc GetPortWord
    ;; The value.
    Result = $09

    StartQuickDrawCall 0
    lda [Port],y
    sta Result,s
    jmp ReturnBusy0::PullPage
.endproc

;; Sets the long at Y of the port to the function's parameter, and ends the function.
.proc SetPortLong
    ;; The long.
    NewLong = $09

    StartQuickDrawCall 4
    lda NewLong,s
    sta [Port],y
    lda NewLong + 2,s
    iny
    iny
    sta [Port],y
    jmp ReturnBusy4::PullPage
.endproc

;; Gives the long at Y of the port as the function's result, and ends the function.
.proc GetPortLong
    ;; The long.
    Result = $09

    StartQuickDrawCall 0
    lda [Port],y
    sta Result,s
    iny
    iny
    lda [Port],y
    sta Result + 2,s
    jmp ReturnBusy0::PullPage
.endproc
