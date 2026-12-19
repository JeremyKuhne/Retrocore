; retrocore: style=strict
;; The portable macros' routines on the Color Computer: Color BASIC's keyboard and screen
;;
;; `rc/6809.inc` includes it inside <Rc> on a Color Computer target, under `colorbasic` or `diskbasic`. The routines
;; use Color BASIC's documented calls, through the table at $A000, so they serve the Color Computer 1, 2 and 3. Its
;; 32-column screen shows a lowercase letter as an inverse capital, so <PutChar> writes it as a capital. A line is
;; edited as Color BASIC's own line input edits one: the left arrow rubs out, SHIFT-left arrow the whole line, and
;; <BREAK> gives an empty line. Color BASIC documents no call that clears the screen, so <Clear> fills the text screen
;; with spaces and puts the cursor at its top left through Color BASIC's cursor address.

;; Inherit: <ColorBasic:CURPOS>
;; Also: CURPOS (UNKN)
CursorAddress = $0088

;; A space on the text screen, as the screen's character code.
SCREEN_SPACE = $60

;; The left arrow, which rubs out the last character.
RUB_OUT = Ascii::BS

;; SHIFT-left arrow, which rubs out the whole line.
RUB_OUT_LINE = Ascii::NAK

;; BREAK, which ends the line empty.
BREAK = Ascii::ETX

;; The last character a line takes, as Color BASIC's line input takes it.
LAST_CHARACTER = 'z'

;; What a lowercase letter loses to become a capital.
CASE_BIT = $20

.section BSS

;; The characters the line holds so far.
LineCount:
    .res 1

.section CODE

;; Writes a character at the cursor, through Color BASIC's character output; a lowercase letter as its capital.
;; In: A = the character, in ASCII
;; Keeps: A, B, X, Y, U
.proc PutChar
    pshs a,b,x,y,u
    cmpa #'a'
    blo Write
    cmpa #'z'
    bhi Write
    suba #CASE_BIT

    Write:
    jsr [CharacterOutVector]
    puls a,b,x,y,u,pc
.endproc

;; Waits for a key, without showing it, through Color BASIC's keyboard poll.
;; Out: A = its character, in ASCII; <RC_NEWLINE> for ENTER
;; Keeps: B, X, Y, U
.proc GetKey
    pshs b,x,y,u

    NotYet:
    jsr [KeyboardPollVector]
    beq NotYet
    puls b,x,y,u,pc
.endproc

;; Reads a line the user edits on the screen into the program's buffer, then ends it with its 0 and starts a new
;; line.
;; Out: A = the line's characters, without the 0
;; Keeps: B, X, Y, U
.proc GetLine
    pshs b,x
    ldx LineBuffer
    clr LineCount

    NextKey:
    bsr GetKey
    cmpa #RC_NEWLINE
    beq Ended
    cmpa #BREAK
    beq Broken
    cmpa #RUB_OUT
    beq RubOut
    cmpa #RUB_OUT_LINE
    beq RubOutLine
    cmpa #' '
    blo NextKey
    cmpa #LAST_CHARACTER
    bhi NextKey
    ldb LineCount
    cmpb LineRoom
    bhs NextKey
    pshs x
    abx
    sta ,x
    puls x
    inc LineCount
    bsr PutChar
    bra NextKey

    ; The left arrow takes back the last character, if there is one.
    RubOut:
    tst LineCount
    beq NextKey
    dec LineCount
    bsr PutChar
    bra NextKey

    ; SHIFT-left arrow takes back every character.
    RubOutLine:
    lda #RUB_OUT
    RubOutNext:
    tst LineCount
    beq NextKey
    dec LineCount
    bsr PutChar
    bra RubOutNext

    ; BREAK leaves an empty line.
    Broken:
    clr LineCount

    Ended:
    lda #RC_NEWLINE
    bsr PutChar
    ldb LineCount
    abx
    clr ,x
    tfr b,a
    puls b,x,pc
.endproc

;; Clears the text screen to spaces and puts the cursor at its top left.
;; Keeps: B, X, Y, U
.proc Clear
    pshs b,x
    ldx #TextScreen
    lda #SCREEN_SPACE

    NextCell:
    sta ,x+
    cmpx #TextScreen + SCREEN_COLUMNS * SCREEN_ROWS
    blo NextCell
    ldx #TextScreen
    stx CursorAddress
    puls b,x,pc
.endproc

;; Goes back to Color BASIC, which `EXEC` called the program from, and its OK prompt. It never comes back to the
;; program.
.proc Exit
    rts
.endproc
