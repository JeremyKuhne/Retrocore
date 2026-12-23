; retrocore: style=strict
;; Alerts, with their icons for lines of 320 and of 640 pixels.

;; The icons for a window with 320 pixels in a line: to stop, for a note, and to be careful.
Icons320:
    .dword FIRMWARE_BANK + StopIcon320, FIRMWARE_BANK + NoteIcon320, FIRMWARE_BANK + CautionIcon320

;; The icons for 640 pixels.
Icons640:
    .dword FIRMWARE_BANK + StopIcon640, FIRMWARE_BANK + NoteIcon640, FIRMWARE_BANK + CautionIcon640

;; A person who speaks: its rectangle and its image, with 4 bits for a pixel.
NoteIcon320:
    .word 0, 0, 18, 24
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $FF, $F0, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $FF, $F0, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $0F, $F0, $00, $00, $FF, $FF, $FF, $F0, $00, $00
    .byte $0F, $FF, $0F, $F0, $00, $0F, $FF, $FF, $FF, $FF, $00, $00
    .byte $0F, $FF, $FF, $F0, $00, $FF, $FF, $FF, $FF, $FF, $F0, $00
    .byte $0F, $FF, $FF, $F0, $00, $FF, $00, $F0, $F0, $00, $F0, $00
    .byte $0F, $FF, $FF, $F0, $00, $FF, $FF, $FF, $FF, $FF, $F0, $00
    .byte $0F, $FF, $FF, $F0, $00, $FF, $0F, $0F, $00, $F0, $F0, $00
    .byte $0F, $FF, $FF, $F0, $00, $FF, $FF, $FF, $FF, $FF, $F0, $00
    .byte $0F, $FF, $FF, $F0, $00, $FF, $00, $F0, $0F, $0F, $F0, $00
    .byte $0F, $FF, $00, $00, $00, $FF, $FF, $FF, $FF, $FF, $F0, $00
    .byte $0F, $FF, $FF, $00, $00, $FF, $FF, $FF, $FF, $FF, $00, $00
    .byte $0F, $FF, $FF, $00, $0F, $FF, $FF, $FF, $FF, $F0, $00, $00
    .byte $0F, $F0, $00, $0F, $FF, $FF, $FF, $FF, $F0, $00, $00, $00
    .byte $0F, $FF, $FF, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $FF, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00

;; A warning triangle.
CautionIcon320:
    .word 0, 0, 18, 24
    .byte $FF, $FF, $FF, $FF, $FF, $00, $00, $FF, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $F0, $0F, $F0, $0F, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $00, $FF, $FF, $00, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $00, $FF, $FF, $00, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $F0, $0F, $F0, $0F, $F0, $0F, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $00, $FF, $00, $00, $FF, $00, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $00, $FF, $00, $00, $FF, $00, $FF, $FF, $FF
    .byte $FF, $FF, $F0, $0F, $FF, $00, $00, $FF, $F0, $0F, $FF, $FF
    .byte $FF, $FF, $F0, $0F, $FF, $00, $00, $FF, $F0, $0F, $FF, $FF
    .byte $FF, $FF, $00, $FF, $FF, $00, $00, $FF, $FF, $00, $FF, $FF
    .byte $FF, $F0, $0F, $FF, $FF, $F0, $0F, $FF, $FF, $F0, $0F, $FF
    .byte $FF, $F0, $0F, $FF, $FF, $F0, $0F, $FF, $FF, $F0, $0F, $FF
    .byte $FF, $00, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $00, $FF
    .byte $F0, $0F, $FF, $FF, $FF, $F0, $0F, $FF, $FF, $FF, $F0, $0F
    .byte $F0, $0F, $FF, $FF, $FF, $00, $00, $FF, $FF, $FF, $F0, $0F
    .byte $00, $FF, $FF, $FF, $FF, $F0, $0F, $FF, $FF, $FF, $FF, $00
    .byte $00, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $00
    .byte $F0, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $0F

;; A hand.
StopIcon320:
    .word 0, 0, 18, 24
    .byte $FF, $FF, $FF, $00, $00, $00, $00, $00, $00, $FF, $FF, $FF
    .byte $FF, $FF, $F0, $00, $00, $00, $00, $00, $00, $0F, $FF, $FF
    .byte $FF, $FF, $00, $00, $00, $00, $FF, $00, $00, $00, $FF, $FF
    .byte $FF, $F0, $00, $00, $0F, $F0, $FF, $0F, $F0, $00, $0F, $FF
    .byte $FF, $00, $00, $FF, $0F, $F0, $FF, $0F, $F0, $00, $00, $FF
    .byte $F0, $00, $00, $FF, $0F, $F0, $FF, $0F, $F0, $00, $00, $0F
    .byte $F0, $00, $00, $FF, $0F, $F0, $FF, $0F, $F0, $00, $00, $0F
    .byte $00, $00, $00, $FF, $0F, $F0, $FF, $0F, $F0, $00, $00, $00
    .byte $00, $00, $00, $FF, $FF, $FF, $FF, $FF, $F0, $0F, $F0, $00
    .byte $00, $00, $00, $FF, $FF, $FF, $FF, $FF, $0F, $FF, $F0, $00
    .byte $00, $00, $00, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $00, $00
    .byte $00, $00, $00, $FF, $FF, $FF, $FF, $FF, $FF, $F0, $00, $00
    .byte $F0, $00, $00, $FF, $FF, $FF, $FF, $FF, $FF, $00, $00, $0F
    .byte $FF, $00, $00, $FF, $FF, $FF, $FF, $FF, $F0, $00, $00, $FF
    .byte $FF, $F0, $00, $0F, $FF, $FF, $FF, $FF, $00, $00, $0F, $FF
    .byte $FF, $FF, $00, $00, $00, $00, $00, $00, $00, $00, $FF, $FF
    .byte $FF, $FF, $F0, $00, $00, $00, $00, $00, $00, $0F, $FF, $FF
    .byte $FF, $FF, $FF, $00, $00, $00, $00, $00, $00, $FF, $FF, $FF

;; A person who speaks, with 2 bits for a pixel.
NoteIcon640:
    .word 0, 0, 18, 40
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $FF, $F0, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $FF, $F0, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $FF, $F0, $00, $0F, $FF, $FF, $00, $00
    .byte $0F, $FF, $0F, $F0, $00, $FF, $FF, $FF, $F0, $00
    .byte $0F, $FF, $0F, $F0, $00, $FF, $FF, $FF, $F0, $00
    .byte $0F, $FF, $FF, $F0, $03, $F0, $3C, $3C, $3C, $00
    .byte $0F, $FF, $FF, $F0, $03, $FF, $FF, $FF, $FC, $00
    .byte $0F, $FF, $FF, $F0, $03, $F0, $F0, $F0, $3C, $00
    .byte $0F, $FF, $FF, $F0, $03, $FF, $FF, $FF, $FC, $00
    .byte $0F, $FF, $FF, $F0, $03, $F0, $3C, $3C, $3C, $00
    .byte $0F, $FF, $C0, $00, $03, $FF, $FF, $FF, $FC, $00
    .byte $0F, $FF, $FF, $C0, $0F, $FF, $FF, $FF, $F0, $00
    .byte $0F, $FF, $FF, $C0, $3F, $FF, $FF, $FF, $00, $00
    .byte $0F, $FC, $00, $03, $FF, $FF, $FF, $F0, $00, $00
    .byte $0F, $FF, $FF, $C0, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $FF, $C0, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00

;; A warning triangle.
CautionIcon640:
    .word 0, 0, 18, 40
    .byte $FF, $FF, $FF, $FC, $00, $00, $3F, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $C0, $00, $00, $03, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $00, $3F, $FC, $00, $FF, $FF, $FF
    .byte $FF, $FF, $FC, $00, $FF, $FF, $00, $3F, $FF, $FF
    .byte $FF, $FF, $F0, $03, $F0, $0F, $C0, $0F, $FF, $FF
    .byte $FF, $FF, $C0, $0F, $C0, $03, $F0, $03, $FF, $FF
    .byte $FF, $FF, $00, $3F, $C0, $03, $FC, $00, $FF, $FF
    .byte $FF, $FC, $00, $FF, $C0, $03, $FF, $00, $3F, $FF
    .byte $FF, $F0, $03, $FF, $C0, $03, $FF, $C0, $0F, $FF
    .byte $FF, $C0, $0F, $FF, $F0, $0F, $FF, $F0, $03, $FF
    .byte $FF, $00, $3F, $FF, $F0, $0F, $FF, $FC, $00, $FF
    .byte $FC, $00, $FF, $FF, $FC, $3F, $FF, $FF, $00, $3F
    .byte $F0, $03, $FF, $FF, $FF, $FF, $FF, $FF, $C0, $0F
    .byte $C0, $0F, $FF, $FF, $F0, $0F, $FF, $FF, $F0, $03
    .byte $00, $3F, $FF, $FF, $F0, $0F, $FF, $FF, $FC, $00
    .byte $00, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $C0, $00, $00, $00, $00, $00, $00, $00, $00, $03

;; A hand.
StopIcon640:
    .word 0, 0, 18, 40
    .byte $FF, $FF, $FF, $00, $00, $00, $00, $FF, $FF, $FF
    .byte $FF, $FF, $F0, $00, $00, $00, $00, $0F, $FF, $FF
    .byte $FF, $FF, $00, $00, $00, $FC, $00, $00, $FF, $FF
    .byte $FF, $F0, $00, $03, $F0, $FC, $3F, $00, $0F, $FF
    .byte $FF, $00, $0F, $C3, $F0, $FC, $3F, $00, $00, $FF
    .byte $F0, $00, $0F, $C3, $F0, $FC, $3F, $00, $00, $0F
    .byte $00, $00, $0F, $C3, $F0, $FC, $3F, $00, $00, $00
    .byte $00, $00, $0F, $C3, $F0, $FC, $3F, $00, $00, $00
    .byte $00, $00, $0F, $FF, $FF, $FF, $FF, $00, $00, $00
    .byte $00, $00, $0F, $FF, $FF, $FF, $FF, $03, $F0, $00
    .byte $00, $00, $0F, $FF, $FF, $FF, $FF, $FF, $F0, $00
    .byte $00, $00, $0F, $FF, $FF, $FF, $FF, $FF, $00, $00
    .byte $F0, $00, $0F, $FF, $FF, $FF, $FF, $F0, $00, $0F
    .byte $FF, $00, $0F, $FF, $FF, $FF, $FF, $00, $00, $FF
    .byte $FF, $F0, $00, $FF, $FF, $FF, $F0, $00, $0F, $FF
    .byte $FF, $FF, $00, $0F, $FF, $FF, $00, $00, $FF, $FF
    .byte $FF, $FF, $F0, $00, $00, $00, $00, $0F, $FF, $FF
    .byte $FF, $FF, $FF, $00, $00, $00, $00, $FF, $FF, $FF

;; StopAlert: shows an alert with a hand as its icon.
.proc StopAlert
    ldx #1
    bra Alert::Start
.endproc

;; NoteAlert: shows an alert with a person who speaks as its icon.
.proc NoteAlert
    ldx #2
    bra Alert::Start
.endproc

;; CautionAlert: shows an alert with a warning triangle as its icon.
.proc CautionAlert
    ldx #3
    bra Alert::Start
.endproc

;; Alert: shows an alert from a template, and has the user answer. An alert has four stages, for the first time it is
;; asked for in a row to the fourth, and each has a number of beeps, whether the alert shows at all, and which button
;; Return is for.
;; In: A = the direct page
;; Out: A = the error or 0, carry = set for an error
.proc Alert
    ;; The item's template on the stack: its number.
    IconNumber = $01

    ;; Its rectangle.
    IconRectangle = $03

    ;; Its type.
    IconType = $0B

    ;; Its handle.
    IconDescription = $0D

    ;; Its value.
    IconValue = $11

    ;; Its flags.
    IconFlags = $13

    ;; Its color table.
    IconColors = $15

    ;; The pointer to the dialog.
    Dialog = $00

    ;; The pointer to the tool set's direct page.
    Page = $0C

    ;; The stage's byte.
    Stage = $10

    ;; The number of the icon, or 0.
    Icon = $12

    ;; The pointer to what the icon's item has as a handle.
    IconPlace = $14

    ;; The pointer to the program's routine for events, or 0.
    Filter = $1E

    ;; The pointer to the template.
    Template = $22

    ;; The number of the item that ended the alert.
    Result = $26

    ldx #0

    ;; X has the number of the icon.
    Start:
    tay
    tsc
    sec
    sbc #24
    tcs
    phd
    inc a
    tcd
    stx Icon
    sty Page
    stz Page + 2
    ldy #PAGE_ICON_PLACE
    lda [Page],y
    sta IconPlace
    iny
    iny
    lda [Page],y
    sta IconPlace + 2
    ldy #ALERT_TEMPLATE_NUMBER
    lda [Template],y
    ldy #PAGE_ALERT
    cmp [Page],y
    beq GetStage
    sta [Page],y
    lda #0
    ldy #PAGE_STAGE
    sta [Page],y

    ;; Takes the stage's byte, and beeps.
    GetStage:
    ldy #PAGE_STAGE
    lda [Page],y
    clc
    adc #ALERT_TEMPLATE_STAGES
    tay
    lda [Template],y
    and #$00FF
    sta Stage
    and #STAGE_SOUND_MASK
    pha
    ldy #PAGE_SOUND
    lda [Page],y
    dey
    tax
    bne BeepOwn
    lda [Page],y
    bne BeepOwn
    jsl FIRMWARE_BANK + Beep
    bra Show

    ;; Has the program's routine beep.
    BeepOwn:
    lda [Page],y
    jsl FIRMWARE_BANK + CallPointer

    ;; Does the alert show in this stage?
    Show:
    lda Stage
    and #STAGE_SHOWS
    bne Make
    brl NextStage

    ;; Makes the dialog.
    Make:
    pea 0
    tdc
    clc
    adc #Dialog
    pha
    lda Template + 2
    pha
    lda Template
    pha
    pea 1
    lda #0
    pha
    pha
    lda #TEMPLATE_ITEMS
    pha
    jsl FIRMWARE_BANK + MakeFromTemplate
    bcc AddIcon
    brl End

    ;; Is there an icon?
    AddIcon:
    lda Icon
    beq SetButton
    dec a
    asl a
    asl a
    tax
    lda FIRMWARE_BANK + Icons640,x
    sta [IconPlace]
    lda FIRMWARE_BANK + Icons640 + 2,x
    ldy #2
    sta [IconPlace],y

    ; The window's port starts with its image, whose first word has the line's control byte.
    lda [Dialog]
    and #MODE_640
    bne MakeIcon
    lda FIRMWARE_BANK + Icons320,x
    sta [IconPlace]
    lda FIRMWARE_BANK + Icons320 + 2,x
    ldy #2
    sta [IconPlace],y

    ;; Makes an item for the icon.
    MakeIcon:
    tsc
    sec
    sbc #24
    tcs
    inc a
    tax
    lda #ICON_ITEM
    sta IconNumber,s
    lda #5
    sta IconRectangle,s
    lda #20
    sta IconRectangle + 2,s
    lda #23
    sta IconRectangle + 4,s
    lda #60
    sta IconRectangle + 6,s
    lda #ITEM_DISABLED + ITEM_ICON
    sta IconType,s
    lda IconPlace
    sta IconDescription,s
    lda IconPlace + 2
    sta IconDescription + 2,s
    lda #0
    sta IconValue,s
    sta IconFlags,s
    sta IconColors,s
    sta IconColors + 2,s
    lda Dialog + 2
    pha
    lda Dialog
    pha
    pea 0
    txa
    pha
    ldx #TOOL_GET_NEW_D_ITEM
    jsl ToolDispatcher
    tsc
    clc
    adc #24
    tcs

    ;; Is Return for the second button?
    SetButton:
    lda Stage
    and #STAGE_DEFAULT_CANCEL
    beq Ask
    pea 2
    lda Dialog + 2
    pha
    lda Dialog
    pha
    ldx #TOOL_SET_DEF_BUTTON
    jsl ToolDispatcher

    ;; Has the user answer.
    Ask:
    pha
    lda Filter + 2
    pha
    lda Filter
    pha
    ldx #TOOL_MODAL_DIALOG
    jsl ToolDispatcher
    pla
    sta Result
    lda Dialog + 2
    pha
    lda Dialog
    pha
    ldx #TOOL_CLOSE_DIALOG
    jsl ToolDispatcher

    ;; The next time is the next stage.
    NextStage:
    ldy #PAGE_STAGE
    lda [Page],y
    cmp #LAST_STAGE
    bcs EndWell
    inc a
    sta [Page],y

    ;; Ends without an error.
    EndWell:
    lda #0

    ;; Takes the parameters away under the two return addresses.
    End:
    pld
    tay
    lda 29,s
    sta 37,s
    lda 27,s
    sta 35,s
    lda 25,s
    sta 33,s
    tsc
    clc
    adc #24 + 8
    tcs
    tya
    cmp #1
    rtl
.endproc

;; GetAlertStage: puts the stage of the next alert, if it is the same, in the caller's result.
;; In: A = the direct page
;; Out: A = 0, carry = clear
.proc GetAlertStage
    ldy #PageStage
    jmp GetPageWord
.endproc

;; ResetAlertStage: has the next alert start with its first stage.
;; In: A = the direct page
;; Out: A = 0, carry = clear
.proc ResetAlertStage
    phd
    tcd
    stz PageStage
    pld
    lda #0
    clc
    rtl
.endproc
