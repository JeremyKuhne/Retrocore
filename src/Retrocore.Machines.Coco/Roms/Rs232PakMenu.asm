; retrocore: style=strict ignore=unlinked-name:CLEAR|MODEM|Menu -- keys, BASIC's commands and the menu's words
;; DELUXE RS-232 PROGRAM PAK: THE PROTOCOL MENU, THE REVIEW AND THE PRINTER
;;
;; Runs at $C801-$CBF6: the page put aside to forward, the review of the pages, printing through the serial I/O
;; port, the menu's fields and the menu itself, and starting the ACIA. Rs232Pak.asm describes the program as a
;; whole.

.using Work

;; Store and forward: shows page 3 for the user to write a message on, until BREAK, then copies it to page 6, where
;; the host can ask for it (<ReceivePacket>), and shows a cleared page 0. <Menu> then shows PLACE CALL,
;; unless a Modem II has a number to dial.
;; Keeps: A, B, X, Y, U
.proc StoreAndForward
    pshs a,b,x,u
    lda #3
    bsr ShowClearPage
    Type:
    lbsr ReadKey
    beq Type
    cmpa #KEY_MENU
    beq Store
    lbsr ShowCharacter
    bra Type

    Store:
    lda #SCREEN_BLANK
    sta [CURSOR,y]                  ; takes the cursor off
    ldu SCREEN_START,y
    lda #6
    lbsr SelectPage
    ldx SCREEN_START,y
    Copy:
    lda ,u+
    sta ,x+
    cmpx SCREEN_END,y
    bcs Copy
    clra
    bsr ShowClearPage
    dec PLACE_CALL,y
    puls a,b,x,u,pc
.endproc

;; Makes a page the one written to, shows it and clears it.
;; In: A = the page, 0 to 7
;; Out: A = the page's high byte, B = 0
;; Keeps: X, Y, U
.proc ShowClearPage
    lbsr SelectPage
    lbsr ShowPage
    lbsr ClearPage
    rts
.endproc

;; What <ShowPlaceCall> shows.
PlaceCallText:
    .byte "PLACE CALL", 0

;; Clears page 0 and shows PLACE CALL on it, once the page to forward is stored.
;; Keeps: A, B, X, Y, U
.proc ShowPlaceCall
    pshs a,b,x
    clra
    bsr ShowClearPage
    leax PlaceCallText,pcr
    Show:
    lda ,x+
    beq Done
    lbsr ShowCharacter
    bra Show
    Done:
    clr PLACE_CALL,y
    puls a,b,x,pc
.endproc

;; Reviews the eight pages, until BREAK: the down arrow shows the next page and the up arrow the one before, and
;; CLEAR prints the one shown (<PrintPage>). Page 0 is shown again at the end.
;; In: A = the key that started the review
;; Keeps: A, B, X, Y, U
.proc Review
    pshs a,b
    dec CURSOR_HELD,y
    dec REVIEWING,y
    Key:
    tfr a,b
    lda PAGE,y
    cmpb #Ascii::LF                 ; the down arrow
    bne Previous
    inca
    bra Show
    Previous:
    cmpb #Ascii::SUB                ; the up arrow
    bne Print
    deca
    Show:
    anda #7
    sta PAGE,y
    lbsr SelectAndShowPage

    Print:
    cmpb #Ascii::FF                 ; CLEAR
    bne Menu
    bsr PrintPage
    Menu:
    cmpb #KEY_MENU
    beq Done
    Wait:
    lbsr ReadKey
    beq Wait
    bra Key

    Done:
    clra
    lbsr SelectPage
    lbsr ShowPage
    clr REVIEWING,y
    clr CURSOR_HELD,y
    puls a,b,pc
.endproc

;; Turns a screen code into ASCII: the VDG's inverted letters into lower case, and semigraphics into spaces.
;; In: A = the screen code
;; Out: A = the character
;; Keeps: B, X, Y, U
.proc ScreenToAscii
    cmpa #$7F
    bls Text
    lda #SCREEN_BLANK               ; semigraphics: a space
    Text:
    cmpa #'_'
    bhi Flip                        ; $60 to $7F: space to ?
    cmpa #$1F
    bhi Done                        ; @ to _ are the same
    ora #$20                        ; the inverted letters: lower case
    Flip:
    eora #$40
    Done:
    rts
.endproc

;; Prints the page written to, its 16 lines, then six carriage returns. A key pressed stops it.
;; Keeps: A, B, X, Y, U
.proc PrintPage
    pshs a,b,x
    ldx SCREEN_START,y
    Line:
    ldb #LINE_WIDTH
    Character:
    lda ,x+
    bsr ScreenToAscii
    bsr PrintCharacter
    bne Done
    decb
    bne Character
    lda #Ascii::CR
    bsr PrintCharacter
    cmpx SCREEN_END,y
    bcs Line
    ldb #6
    Feed:
    bsr PrintCharacter
    decb
    bne Feed
    Done:
    puls a,b,x,pc
.endproc

;; Prints a character once the printer is ready (<PrintReceived::Send>), or stops when a key is pressed. A key with no
;; code (<KEY_NONE>) does not stop it but takes the character's place, so $7F is printed.
;; In: A = the character
;; Out: zero = clear when a key stopped it, with A = the key
;; Keeps: B, X, Y, U
.proc PrintCharacter
    lbsr ReadKey
    bne ScreenToAscii::Done         ; an RTS
    bsr WaitForPrinter
    bcs PrintCharacter
    pshs cc,a,b,x,y,u
    bra PrintReceived::Send
.endproc

;; Checks that the printer is ready: its busy line, PIA 1's PB0, must read ready four times in a row, a bit time
;; apart.
;; Out: carry = set when it is busy
;; Keeps: A, B, X, Y, U
.proc WaitForPrinter
    pshs a,b,x
    lda #4
    Check:
    ldb PIA1+2
    lsrb
    bcs Done
    bsr BitDelay
    bsr BitDelay
    deca
    bne Check
    Done:
    puls a,b,x,pc
.endproc

;; Prints the next character received, when printing is on and the printer is ready.
;;
;; The character goes as seven bits: a zero and a line feed are not printed, and other control characters print as
;; carriage returns. It goes through the serial I/O port's PA1 as a start bit and eight bits, each two <BitDelay>s,
;; Color BASIC's printer rate, with interrupts off, then the stop bit, which stays until the next character. The COMB
;; that sets the carry also complements PIA 1's other bits, the DAC's, which stay so until the next character.
;; Entry:
;;   Send = prints the character in A; CC, A, B, X, Y and U are on the stack
;; Keeps: A, B, X, Y, U
.proc PrintReceived
    pshs cc,a,b,x,y,u
    ldb PRINTING,y
    beq Done
    ldu PRINT_NEXT,y
    cmpu BUFFER_IN,y
    beq Done
    bsr WaitForPrinter
    bcs Done
    lda ,u+
    lbsr WrapBuffer
    stu PRINT_NEXT,y

    Send:
    anda #MASK_SEVEN_BITS
    beq Done
    cmpa #Ascii::LF
    beq Done
    cmpa #' '
    bcc Bits
    lda #Ascii::CR
    Bits:
    ldy #9                          ; eight bits and the stop bit
    orcc #$50
    ldb PIA1
    andb #$FD                       ; the start bit, a space
    stb PIA1
    comb                            ; the carry, which comes out of A last as the stop bit
    Bit:
    bsr BitDelay
    bsr BitDelay
    rora
    bcs Mark
    andb #$FD
    bra Out
    Mark:
    orb #$02
    Out:
    stb PIA1
    leay -1,y
    bne Bit
    Done:
    puls cc,a,b,x,y,u,pc
.endproc

;; Waits half a bit time at Color BASIC's printer rate, <LPTBTD>.
;; Out: X = 0
;; Keeps: A, B, Y, U
.proc BitDelay
    ldx LPTBTD
    Wait:
    leax -1,x
    bne Wait
    rts
.endproc

;; Finds the next prompt on the menu, its question mark, and puts the cursor two places after it, where the field is
;; typed. The end of the menu's prompt line, where the cursor was left, is blanked first.
;; Out: U = Work::CURSOR = where the field starts, A = the question mark
;; Keeps: B, X, Y
.proc FindPrompt
    lda #SCREEN_BLANK
    sta MenuPromptEnd
    ldu SCREEN_START,y
    Find:
    lda ,u+
    cmpa #SCREEN_QUESTION
    bne Find
    leau 1,u
    stu CURSOR,y
    rts
.endproc

;; Turns a digit into its value.
;; In: B = the character
;; Out: B = its value, carry = set when it is not a digit
;; Keeps: A, X, Y, U
.proc DigitValue
    cmpb #'9'
    bhi Not
    cmpb #'0'
    bcc Digit
    Not:
    comb
    rts
    Digit:
    andb #$0F
    rts
.endproc

;; Reads a decimal number, skipping any $60s first, the screen's blanks.
;;
;; A number past 65535 is not always caught: the tens of the high byte past 255 are added to the low byte instead,
;; and a digit added to 65535 wraps.
;; In: U = the text, ending with a zero
;; Out: X = the number when the carry is clear; carry = set when a character other than a digit, or a number too big,
;;   stopped it
;; Keeps: A, B, Y, U
.proc ParseNumber
    pshs a,b,u
    ldb #SCREEN_BLANK
    Skip:
    cmpb ,u+
    beq Skip
    leau -1,u
    ldx #0
    Digit:
    ldb ,u
    beq Done
    tfr x,d                         ; times 10: the low byte's product
    lda #10
    mul
    exg d,x
    ldb #10                         ; and the high byte's, moved up a byte
    mul
    exg a,b
    pshs x
    addd ,s++
    bcs Done
    tfr d,x
    ldb ,u+
    bsr DigitValue
    bcs Done
    abx
    bra Digit
    Done:
    puls a,b,u,pc
.endproc

;; Takes a field typed on the menu after its prompt (<FindPrompt>): digits, and a * for a pause where
;; <Work::STAR_ALLOWED> allows it, up to the line's end. ENTER ends it; the left arrow takes a digit back. Any other
;; key ends it and puts the cursor back at the field's start.
;; In: X = where the field goes
;; Out: carry = set when ENTER ended it after at least one character; the field ends with a zero
;; Keeps: A, B, X, Y, U
.proc InputDigits
    pshs a,b,x,u
    bsr FindPrompt
    ldu CURSOR,y
    Key:
    lbsr ReadKey
    beq Key
    cmpa #Ascii::CR
    beq Done
    cmpa #Ascii::BS
    bne Room
    cmpu CURSOR,y
    bcc Key                         ; at the field's start
    clr ,-x
    bra Show

    Room:
    ldb CURSOR_LOW,y
    incb
    andb #LINE_WIDTH-1
    beq Key                         ; at the line's end
    cmpa #'*'
    bne Number
    tst STAR_ALLOWED,y
    bne Store
    Number:
    cmpa #'9'
    bhi Other
    cmpa #'0'
    bcs Other
    Store:
    sta ,x+
    Show:
    lbsr ShowCharacter
    bra Key

    Other:
    stu CURSOR,y
    Done:
    clr ,x
    clr STAR_ALLOWED,y
    lbsr BlinkCursor
    leax ,u
    cmpx CURSOR,y                   ; the carry: the cursor moved past the field's start
    stu CURSOR,y
    puls a,b,x,u,pc
.endproc

;; Shows the Protocol Menu on the page written to: the title, each option whose field holds its value (<Options>),
;; a line at a time, then the prompt and the version at the foot.
;; Keeps: A, B, X, Y, U
.proc ShowMenu
    pshs a,b,x,y,u
    ldu SCREEN_START,y
    stu CURSOR,y
    leax Title,pcr
    bsr ShowText
    leax Options,pcr
    Option:
    ldb ,x+
    cmpb #OPTIONS_END
    beq Foot
    lda b,y
    cmpa ,x+
    bne Skip
    lda #Ascii::CR
    dec AUTO_LINE_FEED,y            ; nonzero: a carriage return moves down a line
    lbsr ShowCharacter
    inc AUTO_LINE_FEED,y
    sync                            ; waits for an interrupt, such as the field sync, between lines

    Text:
    lda ,x+
    beq Next
    cmpa #TEXT_LABEL
    bne Character
    ldb ,x+
    pshs x
    leax Labels,pcr
    leax b,x
    bra String

    Character:
    pshs x
    lbsr ShowCharacter
    puls x
    cmpa #TEXT_FIELD
    bne Text
    lda ,x+
    pshs x
    leax a,y
    String:
    lda ,x+
    beq Return
    pshs x
    lbsr ShowCharacter
    puls x
    bra String
    Return:
    puls x
    bra Text

    Skip:
    lda ,x+
    bne Skip
    Next:
    bra Option

    ; Blanks the lines down to the foot, then shows the version on the last line and the prompt above it.
    Foot:
    ldd SCREEN_END,y
    subd #2*LINE_WIDTH
    tfr d,u
    lda #SCREEN_BLANK
    Blank:
    sta ,-u
    cmpu CURSOR,y
    bhi Blank
    ldd SCREEN_START,y
    addd #15*LINE_WIDTH
    std CURSOR,y
    bsr ShowText
    ldd SCREEN_START,y
    addd #14*LINE_WIDTH
    std CURSOR,y
    leax MenuPrompt,pcr
    bsr ShowText
    puls a,b,x,y,u,pc
.endproc

;; Shows text up to a zero; a carriage return in it also moves down a line.
;; In: X = the text
;; Out: X = after its zero, A = 0
;; Keeps: B, Y, U
.proc ShowText
    dec AUTO_LINE_FEED,y
    Show:
    lda ,x+
    beq Done
    lbsr ShowCharacter
    bra Show
    Done:
    inc AUTO_LINE_FEED,y
    rts
.endproc

;; Sets a field to the next option for a key: the option after the one the field holds, or the first for the key
;; after the last. A key no option has changes nothing.
;; In: A = the key
;; Keeps: A, B, X, Y, U
.proc CycleOption
    pshs a,b,x
    clr MENU_CYCLE,y
    Pass:
    leax Options,pcr
    ldb ,x+
    Option:
    cmpa 1,x                        ; the option's key, its text's first character
    bne Skip
    cmpa MENU_CYCLE,y
    bne Current
    lda ,x                          ; the option after the field's
    sta b,y
    bra Done

    Current:
    ldb b,y
    cmpb ,x
    bne Skip
    sta MENU_CYCLE,y                ; the field's option: the next for the key is the one

    Skip:
    leax 1,x
    Text:
    ldb ,x+
    bne Text
    ldb ,x+
    cmpb #OPTIONS_END
    bne Option
    ldb MENU_CYCLE,y
    bne Pass                        ; the field's was the last: the first for the key
    Done:
    puls a,b,x,pc
.endproc

;; The Protocol Menu: shows the options and takes keys until BREAK, then starts the mode chosen.
;;
;; The page shown is kept on the stack meanwhile, and printing stops. With a MODEM II, it asks for the phone number
;; the first time, which it dials when the menu is left. Machine code's modes ask for their addresses on the menu;
;; leaving an address out moves on to the next mode, as Z would. On BREAK, store and forward is done and its page put
;; aside, transfers of machine code are made and the menu comes back, and a BASIC program's transfer starts BASIC.
;; Otherwise the page comes back, and a Modem II dials a number just given; when it does not, PLACE CALL shows when a
;; page is waiting to be forwarded.
;; Keeps: A, B, X, Y, U
.proc Menu
    pshs a,b,x,u
    clr PRINTING,y
    clr DEVNUM
    ldd #(SCREEN_BLANK << 8) | '0'
    sta BLANK,y
    stb SEQUENCE,y

    ; The page shown, onto the stack.
    ldu CURSOR,y
    pshs u
    ldu SCREEN_START,y
    Save:
    pulu a,b,x
    pshs a,b,x
    cmpu SCREEN_END,y
    bcs Save
    lbsr ClearPage

    Show:
    lda #MASK_SEVEN_BITS
    sta RECEIVE_MASK,y
    lda #SCREEN_BLANK
    sta UNDER_CURSOR,y
    sta [CURSOR,y]
    lda MODEM,y
    beq ModemI
    lda PHONE_STATE,y
    bne Wait
    inc PHONE_STATE,y               ; asks for the number
    lbsr ShowMenu
    leax PHONE_NUMBER,y
    dec STAR_ALLOWED,y
    lbsr InputDigits
    bcc NoNumber
    inc PHONE_STATE,y
    inc DIAL_PENDING,y
    bra Wait

    NoNumber:
    com PHONE_STATE,y
    lbsr ShowMenu
    bra Choose

    ModemI:
    clr DIAL_PENDING,y
    clr PHONE_STATE,y

    Wait:
    lbsr ShowMenu
    ldb LOWERCASE,y
    clr LOWERCASE,y                 ; the keys in upper case
    Key:
    lbsr ReadKey
    beq Key
    stb LOWERCASE,y
    clr <<CHECKSUM,y                ; the data error goes

    Choose:
    cmpa #KEY_MENU
    beq Leave
    lbsr CycleOption

    ; Machine code's addresses.
    Addresses:
    lda MODE,y
    cmpa #MODE_RECEIVE_CODE_ASK
    bne Transmit
    lbsr ShowMenu
    leax START_ADDRESS,y
    lbsr InputDigits
    inc MODE,y
    bcs Transmit
    inc MODE,y

    Transmit:
    lda MODE,y
    cmpa #MODE_TRANSMIT_CODE_ASK
    bne Again
    lbsr ShowMenu
    leax START_ADDRESS,y
    lbsr InputDigits
    bcc NoEnd
    lda #'=' ^ $40                  ; the starting address's prompt becomes an =, so the ending address's is next
    ldx CURSOR,y
    sta -2,x
    leax END_ADDRESS,y
    lbsr InputDigits
    bcs Given
    NoEnd:
    inc MODE,y
    Given:
    inc MODE,y
    bra Addresses

    Again:
    lbra Show

    ; BREAK: the mode chosen.
    Leave:
    bsr StartAcia
    lda MODE,y
    cmpa #MODE_STORE_AND_FORWARD
    bne TransmitBasic
    lbsr StoreAndForward
    clr MODE,y
    lbra Restore

    TransmitBasic:
    cmpa #MODE_TRANSMIT_BASIC
    bne ReceiveBasic
    lbsr ::TransmitBasic
    lbra Show

    ReceiveBasic:
    cmpa #MODE_RECEIVE_BASIC
    bne TransmitCode
    lbsr ::ReceiveBasic
    lbra Show

    TransmitCode:
    cmpa #MODE_TRANSMIT_CODE
    bne ReceiveCode
    lbsr ::TransmitCode
    lbra Show

    ReceiveCode:
    cmpa #MODE_RECEIVE_CODE
    bne Restore
    lbsr ::ReceiveCode
    lbra Show

    ; The page that was shown, back from the stack.
    Restore:
    ldu SCREEN_END,y
    Load:
    puls a,b,x
    pshu a,b,x
    cmpu SCREEN_START,y
    bhi Load
    puls u
    stu CURSOR,y
    ldb DIAL_PENDING,y
    beq Placed
    lbsr Dial
    clr PLACE_CALL,y
    Placed:
    ldb PLACE_CALL,y
    beq Done
    lbsr ShowPlaceCall
    Done:
    puls a,b,x,u,pc
.endproc

;; Starts the ACIA with the menu's settings and the terminal's interrupt handler.
;;
;; FIRQ and SWI go to <InterruptHandler>, PIA 1 lets CART interrupt on its falling edge, as the ACIA's active-low IRQ
;; pulls it down, and the ACIA is reset and set to the baud rate, word length, stop bits and parity, with DTR on and
;; its receiver interrupting. <TerminalActive> then lets the handler take characters, a SWI takes one already
;; waiting, and FIRQ is allowed; IRQ stays off.
;; Out: A = $34, B = <TERMINAL_ACTIVE>, X = <InterruptHandler>
;; Keeps: Y, U
.proc StartAcia
    orcc #$50
    leax InterruptHandler,pcr
    stx FRQVEC+1
    stx SWIVEC+1
    lda #JMP_OPCODE
    sta FRQVEC
    sta SWIVEC
    ldd #$3435                      ; PIA 1's controls: CA1's interrupt off, CB1's on, on a falling edge
    sta PIA1+1
    stb PIA1+3
    sta AciaStatus                  ; a write resets the ACIA
    ldb #CONTROL_INTERNAL_CLOCK
    orb STOP_BITS,y
    orb WORD_LENGTH,y
    orb BAUD_RATE,y
    stb AciaControl
    ldb #COMMAND_RUN
    orb PARITY,y
    stb AciaCommand
    ldb #TERMINAL_ACTIVE
    stb TerminalActive
    swi
    andcc #$BF                      ; FIRQ on
    rts
.endproc
