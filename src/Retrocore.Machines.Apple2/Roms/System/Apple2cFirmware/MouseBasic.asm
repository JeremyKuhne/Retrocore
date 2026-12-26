; retrocore: style=strict
;; The mouse for `BASIC`: what `PR#` and `IN#` of its port call.

;; The mouse for `BASIC`: `PR#` and printing a character with the code 0 or 1 turns it off or on, and `IN#` gives
;; INPUT its position and button.
;;
;; The first read after `IN#` comes as a character to print. The routine knows it by the hook, whose low byte, 0, it
;; then passes to <ReadMouseLine> as the column.
;; In: carry = set to read, clear to print, A = the character to print or the one under the cursor, Y = <CursorColumn>
;;   to read
;; Out: A = a Return, X = its place in <InputBuffer>, when it reads
;; Keeps: Y
;; Also: XMBASIC (IICREF84)
.proc MouseBasic
    phy
    bcs ReadMouseLine

    ; IN# makes its first call at the page's start, where the hook then still points.
    ldy #>Mouse::FirstEntry
    cpy InputHookHigh
    bne Print
    ldy InputHook
    beq ReadMouseLine

    ;; Prints: Control-@ turns the mouse off and Control-A on, and other characters do nothing.
    ;; Also: XMBOUT (IICREF84)
    Print:
    phx
    pha
    and #ASCII_BITS
    cmp #Mouse::MODE_ON + 1
    bcs Done
    jsr Mouse::SetMouse
    jsr Mouse::HomeMouse

    ;; Also: MBBAD (IICREF84)
    Done:
    pla
    plx
    ply
    rts
.endproc
