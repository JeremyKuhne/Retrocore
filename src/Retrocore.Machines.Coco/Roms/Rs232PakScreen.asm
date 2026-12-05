; retrocore: style=strict ignore=unlinked-name:SCREEN -- keys, BASIC's commands and the menu's words
;; DELUXE RS-232 PROGRAM PAK: THE SCREEN AND THE HOST'S ESCAPE CODES
;;
;; Runs at $C3E4-$C633. Writes characters on the page in <Work::SCREEN_START> at the cursor, and carries out the
;; escape codes a host sends. Rs232Pak.asm describes the program as a whole.

.using Work

;; Fills the rest of a line with the blank in <Work::BLANK>.
;; In: U = where on the screen to start
;; Out: U = the start of the next line, A = the blank, B = 0
;; Keeps: X, Y
.proc ClearToLineEnd
    tfr u,d
    lda BLANK,y
    andb #LINE_WIDTH-1
    orb #$100-LINE_WIDTH            ; counts up from the column to the line's end
    Fill:
    sta ,u+
    incb
    bne Fill
    rts
.endproc

;; Writes a character at the cursor, moving it on and scrolling the page up when it passes the end.
;;
;; Form feed clears the page and homes the cursor (<ClearPage>). A tab moves to the next column that is a multiple of
;; 8, and a backspace moves back one, erasing that character with the one under the cursor, but not past the page's
;; start. A carriage return without <Work::AUTO_LINE_FEED> blanks the rest of the line and goes back to its
;; start; with it, it also moves down a line, as a line feed does. Right after a line filled to its end, which has
;; moved down already, the first carriage return or line feed does not move again. Other control characters are
;; ignored. Others are written in the VDG's codes: lower case as the inverted letters, and bytes from $80 as they
;; are, semigraphics.
;; In: A = the character
;; Out: Work::CURSOR = after it, Work::COLUMN = see <Work::COLUMN>
;; Keeps: A, B, X, Y, U
.proc ShowCharacter
    pshs a,b,u
    ldu CURSOR,y
    ldb ,u
    cmpb #SCREEN_CURSOR
    bne Control
    ldb UNDER_CURSOR,y              ; puts back what the cursor covers
    stb ,u

    Control:
    cmpa #Ascii::FF
    bne Tab
    puls a,b,u
    bra ClearPage

    Tab:
    cmpa #Ascii::HT
    bne Backspace
    tfr u,d
    andb #$100-8
    addd #8
    tfr d,u
    bra Scroll

    Backspace:
    cmpa #Ascii::BS
    bne Return
    cmpu SCREEN_START,y
    beq Done
    stb ,-u                         ; erases with the byte under the cursor
    bra Scroll

    Return:
    cmpa #Ascii::CR
    bne LineFeed
    ldb AUTO_LINE_FEED,y
    bne ReturnAndFeed
    ldb COLUMN,y
    ble Done                        ; at the line's start already
    bsr ClearToLineEnd
    leau -LINE_WIDTH,u              ; back to this line's start
    neg COLUMN,y                    ; a line feed is still to come
    bra Done

    ReturnAndFeed:
    ldb COLUMN,y
    beq Absorb
    bsr ClearToLineEnd
    bra Scroll

    Absorb:
    inc COLUMN,y                    ; the line moved when it filled; the next one moves
    bra Done

    LineFeed:
    cmpa #Ascii::LF
    bne Printable
    ldb COLUMN,y
    beq AbsorbFeed
    bpl Down
    neg COLUMN,y

    Down:
    leau LINE_WIDTH,u
    bra Scroll

    AbsorbFeed:
    inc COLUMN,y
    bra Done

    Printable:
    cmpa #' '
    bcs Done
    tsta
    bmi Store                       ; semigraphics
    cmpa #'@'
    bcs Flip                        ; space to ?: $60 to $7F
    cmpa #'`'
    bcs Store                       ; @ to _: the same codes
    anda #$DF                       ; lower case: the upper case letters, then inverted

    Flip:
    eora #$40

    Store:
    sta ,u+
    tfr u,d
    andb #LINE_WIDTH-1
    stb COLUMN,y

    Scroll:
    cmpu SCREEN_END,y
    bcs Done
    bsr ScrollUp
    leau -LINE_WIDTH,u

    Done:
    stu CURSOR,y
    puls a,b,u,pc
.endproc

;; Clears the page with the blank in <Work::BLANK> and puts the cursor at its start.
;; Entry:
;;   Fill = fills from the cursor to the page's end; A, X and U are on the stack
;; Out: Work::CURSOR = the page's start
;; Keeps: A, B, X, Y, U
.proc ClearPage
    pshs a,x,u
    ldu SCREEN_START,y
    stu CURSOR,y
    Fill:
    ldx SCREEN_END,y
    lda BLANK,y
    Blank:
    sta ,-x
    cmpx CURSOR,y
    bhi Blank
    puls a,x,u,pc
.endproc

;; Clears the page from the cursor to its end: ESC J.
;; Keeps: A, B, X, Y, U
.proc ClearToPageEnd
    pshs a,x,u
    bra ClearPage::Fill
.endproc

;; Moves the page up a line and blanks its last line with text blanks.
;; Keeps: A, B, X, Y, U
.proc ScrollUp
    pshs a,b,x,u
    ldx SCREEN_START,y
    leau LINE_WIDTH,x
    Move:
    pulu a,b
    std ,x++
    pulu a,b
    std ,x++
    cmpu SCREEN_END,y
    bcs Move
    ldd #(SCREEN_BLANK << 8) | SCREEN_BLANK
    Blank:
    std ,x++
    cmpx SCREEN_END,y
    bcs Blank
    puls a,b,x,u,pc
.endproc

;; Moves a word cut off at the end of a line onto the next, before a character after it is written there.
;;
;; When a printable character is to go at a line's start, below a line that filled to its end, the characters after
;; that line's last blank are blanked out and written again at the cursor. A line with no blank is left as it is.
;; In: A = the character about to be written
;; Keeps: A, B, X, Y, U
.proc WrapWord
    pshs a,b,x,u
    cmpa #' '
    bls Done
    ldb COLUMN,y
    bne Done                        ; not at a line's start
    ldx CURSOR,y
    cmpx SCREEN_START,y
    beq Done

    ; The line above's start, and a zero below the characters to move.
    leau -LINE_WIDTH,x
    clrb
    pshs b,u
    leau 1,s
    ldb #SCREEN_BLANK
    Gather:
    cmpx ,u
    beq Drop                        ; no blank: the line stays as it is
    cmpb -1,x
    beq Move
    lda ,-x
    pshs a
    bra Gather

    Move:
    lda ,s+
    beq Drop
    stb ,x+
    lbsr ScreenToAscii
    lbsr ShowCharacter
    bra Move

    Drop:
    leas 2,u
    Done:
    puls a,b,x,u,pc
.endproc

;; Draws a picture on a two-color graphics page from run lengths: ESC G M, after <Escape> has set the 128 by 96 mode
;; on page 1.
;;
;; The page grows to the 1,536 bytes the mode shows. Each pair of characters is a run of black dots, then a run of
;; green ones, each its length plus 32 (a space is 0); the dots fill each byte from its top bit and each row of 16
;; bytes in turn. Two spaces end a row: the byte being built is stored as it is, its marker bit with it, and drawing
;; goes on at the next row's start. Form feed clears the picture and starts again at the top. Any other control
;; character ends the picture.
;; Out: zero = set when ESC ended it
;; Keeps: A, B, X, Y, U
.proc ShowGraphics
    pshs a,b,u
    ldb SCREEN_END,y
    addb #4                         ; the page's end: 1,536 bytes after its start
    stb SCREEN_END,y
    ldu SCREEN_START,y

    Row:
    ldb #1                          ; the marker bit, which comes out when eight dots are in
    Pair:
    lbsr Escape::ReadCharacter
    suba #' '
    bcs Control
    beq Space
    Black:
    bsr ShiftBit
    bne Black
    lbsr Escape::ReadCharacter
    suba #' '
    Green:
    bcs Control
    GreenRun:
    beq Pair
    comb                            ; sets the carry, keeping B
    comb
    bsr ShiftBit
    bra GreenRun

    Space:
    bsr Escape::ReadCharacter
    suba #' '
    bne Green
    bsr StoreBits
    tfr u,d
    negb
    andb #$0F
    leau b,u                        ; to the next row
    bra Row

    Control:
    cmpa #(Ascii::FF-' ') & $FF
    bne Ending
    ldu SCREEN_END,y
    clra
    clrb
    Clear:
    pshu a,b
    cmpu SCREEN_START,y
    bhi Clear
    bra Row

    Ending:
    cmpa #(Ascii::ESC-' ') & $FF
    puls a,b,u,pc

    ; Shifts the carry, a dot, into the byte being built in B, storing it once the marker bit comes out, and counts
    ; the run in A down, setting Z at its end.
    ShiftBit:
    rolb
    bcc Count

    ; Stores the byte being built, unless it is past the page's end, and starts the next.
    StoreBits:
    cmpu SCREEN_END,y
    bcc Count
    stb ,u+
    ldb #1
    Count:
    suba #1
    rts
.endproc

;; The escape codes <Escape> knows: each is the character after ESC and its handler, as an offset from
;; <Escape::Identify>. The last is for any other character.
EscapeKeys:
    .byte 'I', <(Escape::Identify - Escape::Identify)
    .byte 'K', <(Escape::ClearLine - Escape::Identify)
    .byte 'J', <(Escape::ClearToEnd - Escape::Identify)
    .byte 'j', <(Escape::ClearScreen - Escape::Identify)
    .byte 'H', <(Escape::ClearScreen - Escape::Identify)
    .byte 'G', <(Escape::Graphics - Escape::Identify)
    .byte 'A', <(Escape::Up - Escape::Identify)
    .byte 'B', <(Escape::Down - Escape::Identify)
    .byte 'C', <(Escape::Right - Escape::Identify)
    .byte 'D', <(Escape::Left - Escape::Identify)
    .byte 'Y', <(Escape::Position - Escape::Identify)
    .byte 0, <(Escape::Ignore - Escape::Identify)

;; The number of codes in <EscapeKeys>, the last included.
ESCAPE_KEYS = (* - EscapeKeys) / 2

;; Carries out a host's escape code, the characters after ESC: VIDTEX's codes, which CompuServe's hosts send.
;;
;; ESC I sends <TerminalId>. ESC K clears to the line's end and ESC J to the page's end; ESC H and ESC j clear the
;; page. ESC A, B, C and D move the cursor up, down, right and left, and ESC Y, then the row and the column each plus
;; 32, puts it there: the column is added to the row's start as a signed byte, so a large one reaches into the next row
;; or back, and only a place off the page is ignored. ESC G, then N, 4 or M, chooses text, semigraphics (where a
;; blank is a black block, and eight bits are kept), or a run-length picture (<ShowGraphics>); any other letter is
;; text. A picture ended by ESC goes on with the next escape code; one ended by another control character leaves
;; the terminal in semigraphics, since A then holds the '4' <StartAcia> leaves in it. Other codes are ignored.
;;
;; The characters read are not made upper case, and the cursor does not blink meanwhile. Each character read also
;; goes into the packet checksum, and is cleared from the receive buffer.
;; Entry:
;;   ReadCharacter = reads a character of the code into A; keeps B, X, Y, U
;;   Next = carries out the next code; B, X and U are on the stack and <Work::LOWERCASE> is lowered
;; Keeps: B, X, Y, U
.proc Escape
    pshs b,x,u
    dec LOWERCASE,y
    Next:
    bsr ReadCharacter
    dec CURSOR_HELD,y
    ldu CURSOR,y
    ldb ,u
    cmpb #SCREEN_CURSOR
    bne Find
    ldb UNDER_CURSOR,y
    stb ,u

    Find:
    leax EscapeKeys,pcr
    ldb #ESCAPE_KEYS
    Search:
    cmpa ,x++
    beq Found
    decb
    bne Search
    Found:
    ldb ,-x                         ; the handler's offset, or the last code's when none matched
    leax >Identify,pcr
    jmp b,x

    ReadCharacter:
    lbsr ReadPacketCharacter
    clr [LAST_READ,y]               ; and from the receive buffer
    rts

    ; ESC I: the terminal's identification.
    Identify:
    leax TerminalId,pcr
    Send:
    lda ,x+
    beq Exit
    lbsr SendCharacter
    bra Send

    ClearLine:
    lbsr ClearToLineEnd
    Ignore:
    bra Exit

    ClearToEnd:
    lbsr ClearToPageEnd
    bra Exit

    ClearScreen:
    lda #Ascii::FF
    lbsr ShowCharacter
    bra Done

    ; ESC G: text, semigraphics or a picture.
    Graphics:
    bsr ReadCharacter
    TextMode:
    clr PIA1+2                      ; the VDG's text mode
    sta SAMREG                      ; and the SAM's
    sta SAMREG+2
    cmpa #'N'
    bne Semigraphics
    Text:
    ldb #MASK_SEVEN_BITS
    lda #SCREEN_BLANK
    sta BLANK,y
    clra
    bsr SelectMode
    bra Done

    Semigraphics:
    ldb #$FF
    cmpa #'4'
    bne Picture
    lda #GRAPHICS_BLANK
    sta BLANK,y
    clra
    bsr SelectMode
    Exit:
    bra Done

    Picture:
    cmpa #'M'
    bne Text
    lda #$B0                        ; the VDG's 128 by 96 two-color graphics
    sta PIA1+2
    sta SAMREG+1                    ; and the SAM's mode 3, 1,536 bytes
    sta SAMREG+3
    lda #1
    bsr SelectMode
    lbsr ShowGraphics
    bne TextMode                    ; A holds StartAcia's '4'
    lbra Next

    ; ESC A, B, C and D fall through each other to add up to a line up or down, or a character right or left.
    Up:
    leau -2*LINE_WIDTH,u
    Down:
    leau LINE_WIDTH-1,u
    Right:
    leau 2,u
    Left:
    leau -1,u
    bra Place

    ; ESC Y: the row and the column, each plus 32.
    Position:
    ldu SCREEN_START,y
    bsr ReadCharacter
    suba #' '
    ldb #LINE_WIDTH
    mul
    leau d,u
    lbsr ReadCharacter
    suba #' '
    leau a,u

    Place:
    cmpu SCREEN_START,y
    bcs Done
    cmpu SCREEN_END,y
    bcc Done
    stu CURSOR,y

    Done:
    clr CURSOR_HELD,y
    inc LOWERCASE,y
    puls b,x,u,pc
.endproc

;; Sets what characters received are masked with, shows a page and starts the ACIA again: an ESC G mode.
;; In: A = the page, 0 to 7, B = the mask
;; Out: A = '4' (<StartAcia>'s value), B = <TERMINAL_ACTIVE>, X = <InterruptHandler>
;; Keeps: Y, U
.proc SelectMode
    stb RECEIVE_MASK,y
    lbsr SelectPage
    lbsr ShowPage
    lbsr StartAcia
    rts
.endproc
