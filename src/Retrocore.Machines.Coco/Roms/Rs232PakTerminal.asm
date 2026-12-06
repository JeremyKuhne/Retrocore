; retrocore: style=strict ignore=unlinked-name:CLEAR|GO|Menu -- keys, BASIC's commands and the menu's words
;; DELUXE RS-232 PROGRAM PAK: THE KEYBOARD, THE RECEIVE BUFFER AND THE TERMINAL
;;
;; Runs at $CD9E-$CFFF: the terminal's own keyboard scan, the receive buffer the interrupt handler fills, sending
;; through the ACIA, the start-up and the terminal's loop. Rs232Pak.asm describes the program as a whole.

.using Work

;; Reads the keys held with the one pressed into <Work::MODIFIERS>: 1 for SHIFT, or else 2 for the down arrow, the
;; terminal's control key; never both, so the value picks one of <KeyTable>'s three columns.
;; Keeps: A, B, X, Y, U
.proc ReadModifiers
    pshs a
    lda #$7F                        ; column 7
    sta PIA0+2
    lda PIA0
    anda #$40                       ; row 6: SHIFT
    bne Down
    inc MODIFIERS,y
    bra Done
    Down:
    lda #$EF                        ; column 4
    sta PIA0+2
    lda PIA0
    anda #$08                       ; row 3: the down arrow
    bne Done
    inc MODIFIERS,y
    inc MODIFIERS,y
    Done:
    puls a,pc
.endproc

;; Scans the keyboard for a key newly pressed, and gives its code from <KeyTable>, with SHIFT or the down arrow
;; (<ReadModifiers>) but not while the pages are reviewed.
;;
;; A key must read pressed ten times. SHIFT 0 changes the case, the control key with CLEAR turns printing on or off,
;; and the control key with BREAK sends a break while BREAK and the down arrow are held, after which the receiver's
;; interrupt stays off until the ACIA is started again; none of these gives a key. Letters are made upper case unless
;; <Work::LOWERCASE> allows lower case. When no key is pressed, the cursor blinks every 256 scans.
;; Out: A = the code and zero = clear for a key; zero = set for none, with A kept, or A = <KEY_NONE> for a key with no
;;   code
;; Keeps: B, X, Y, U
.proc ReadKey
    pshs a,b,x,u
    Scan:
    lda #$FE                        ; column 0
    leau MENU_CYCLE,y               ; above the columns' rows, which are stored down from it
    clr SCAN_COLUMN,y
    ldx #10
    Column:
    sta PIA0+2
    ldb PIA0
    andb #$7F
    pshs b
    eorb -1,u
    andb -1,u                       ; the rows up last time and down now
    stb SCAN_CHANGED,y
    puls b
    beq NextColumn
    leax -1,x
    bne Column
    pshu b

    ; The key: its column plus eight times its row.
    lda SCAN_COLUMN,y
    ldb SCAN_CHANGED,y
    Row:
    lsrb
    bcs Key
    adda #8
    bra Row

    Key:
    clr MODIFIERS,y
    ldb REVIEWING,y
    bne Look
    bsr ReadModifiers
    Look:
    leax KeyTable,pcr
    ldb #3
    mul
    cmpd #KEY_TABLE_SIZE
    bge None                        ; SHIFT and the keys after BREAK
    addb MODIFIERS,y
    leau d,x
    pulu a
    cmpa #KEY_CASE
    bne Printer
    com LOWERCASE,y
    bra None

    Printer:
    cmpa #KEY_PRINTER
    bne Break
    com PRINTING,y
    ldx BUFFER_IN,y
    stx PRINT_NEXT,y                ; prints from what comes next
    bra None

    Break:
    cmpa #KEY_BREAK
    bne Code
    lda #COMMAND_BREAK
    sta AciaCommand
    Hold:
    lda #$EB                        ; columns 2 and 4
    sta PIA0+2
    lda PIA0
    anda #$48                       ; BREAK and the down arrow
    beq Hold
    lda #COMMAND_AFTER_BREAK
    ora PARITY,y
    sta AciaCommand
    lbra Scan

    Code:
    lbsr Uppercase
    sta ,s
    cmpa #KEY_NONE
    bra Done

    NextColumn:
    pshu b
    inc SCAN_COLUMN,y
    asla
    ora #1
    lbcs Column
    dec BLINK_COUNT,y
    bne None
    bsr BlinkCursor

    None:
    clra
    Done:
    puls a,b,x,u,pc
.endproc

;; Blinks the cursor: shows the cursor block, keeping the screen byte it covers, or puts the byte back. While
;; <Work::CURSOR_HELD> is nonzero, it only puts the byte back.
;; Keeps: A, B, X, Y, U, CC
.proc BlinkCursor
    pshs cc,b
    ldb [CURSOR,y]
    cmpb #SCREEN_CURSOR
    beq Hide
    ldb CURSOR_HELD,y
    bne Done
    ldb [CURSOR,y]
    stb UNDER_CURSOR,y
    ldb #SCREEN_CURSOR
    stb [CURSOR,y]
    bra Done
    Hide:
    ldb UNDER_CURSOR,y
    stb [CURSOR,y]
    Done:
    puls cc,b,pc
.endproc

;; Moves a pointer into the receive buffer back to its start when it has passed its end.
;; In: U = the pointer
;; Out: U = the pointer, inside the buffer
;; Keeps: A, B, X, Y
.proc WrapBuffer
    cmpu BUFFER_END,y
    bcs Done
    ldu BUFFER_START,y
    Done:
    rts
.endproc

;; Puts a character received into the receive buffer, for <InterruptHandler>. Nothing stops a full buffer from
;; going round onto characters not yet read.
;; In: A = the character
;; Keeps: A, B, X, Y, U
.proc BufferReceived
    pshs y,u
    ldy WorkPointer
    ldu BUFFER_IN,y
    sta ,u+
    bsr WrapBuffer
    stu BUFFER_IN,y
    puls y,u,pc
.endproc

;; Takes the next character from the receive buffer, masked with <Work::RECEIVE_MASK>. While <Work::WAITING> is
;; nonzero it waits a while for one; a character clears it.
;; Out: A = the character, zero and carry = clear; zero = set when there is none and it did not wait; carry = set
;;   when none came while it waited
;; Keeps: B, X, Y, U
.proc ReadReceived
    pshs b,x,u
    ldx #0
    Check:
    ldu BUFFER_OUT,y
    cmpu BUFFER_IN,y
    beq Empty
    stu LAST_READ,y
    lda ,u+
    bsr WrapBuffer
    stu BUFFER_OUT,y
    anda RECEIVE_MASK,y
    clr WAITING,y
    andcc #$F0
    bra Done

    Empty:
    ldb WAITING,y
    beq Done
    leax -1,x
    bne Check
    comb                            ; sets the carry
    Done:
    puls b,x,u,pc
.endproc

;; Makes a letter upper case, unless <Work::LOWERCASE> allows lower case.
;; In: A = the character
;; Out: A = the character
;; Keeps: B, X, Y, U, CC
.proc Uppercase
    pshs cc,b
    ldb LOWERCASE,y
    bne Done
    cmpa #'z'
    bhi Done
    cmpa #'a'
    bcs Done
    suba #'a'-'A'
    Done:
    puls cc,b,pc
.endproc

;; Puts a character into the receive buffer as though it had been received, with interrupts off: what is typed in
;; half duplex, and <SEND_FAILED>.
;; In: A = the character
;; Keeps: A, B, X, Y, U, CC
.proc BufferCharacter
    pshs cc,a,b,u
    orcc #$50
    ldu BUFFER_IN,y
    sta ,u+
    bsr WrapBuffer
    stu BUFFER_IN,y
    puls cc,a,b,u,pc
.endproc

;; Sends a character once the ACIA can take it, taking any character it has received meanwhile through SWI and
;; dropping an overrun. When it cannot send for a long while, the character is lost and a $ is put in the receive
;; buffer (<SEND_FAILED>).
;; In: A = the character
;; Keeps: A, B, X, Y, U
.proc SendCharacter
    pshs a,b,x
    ldx #0
    Check:
    ldb AciaStatus
    bpl Overrun
    swi                             ; takes what it has received
    Overrun:
    bitb #STATUS_OVERRUN
    beq Ready
    tst AciaData
    Ready:
    bitb #STATUS_TRANSMIT_EMPTY
    beq Wait
    sta AciaData
    bra Done
    Wait:
    leax -1,x
    bne Check
    lda #SEND_FAILED
    bsr BufferCharacter
    Done:
    puls a,b,x,pc
.endproc

;; Answers a host's enquiry, ENQ, with DLE and the sequence digit, and notes that it came
;; (<Work::ENQUIRY_ANSWERED>).
;; In: A = the character received
;; Out: zero = set and A = 0 when it was ENQ
;; Keeps: B, X, Y, U
.proc AnswerEnquiry
    cmpa #ENQUIRY
    bne Done
    lda #DATA_LINK_ESCAPE
    bsr SendCharacter
    dec ENQUIRY_ANSWERED,y
    lda SEQUENCE,y
    bsr SendCharacter
    clra
    Done:
    rts
.endproc

;; Starts the terminal: takes its work area and receive buffer from BASIC's string space, the first time, then
;; shows the Protocol Menu and runs the mode chosen.
;;
;; The receive buffer is the string space below the work area, made at least 512 bytes by moving <FRETOP> down, with
;; the stack below it; the work area is <WORK_SIZE> bytes below the strings in use, which <MEMSIZ> then leaves out,
;; above BASIC's string space.
;; With too little room above the arrays it returns to BASIC. When <WorkPointer> already points just above
;; <STRTAB>, the terminal is starting again and keeps its place.
.proc Initialize
    orcc #$50
    lds FRETOP
    ldd WorkPointer
    subd STRTAB
    cmpd #WORK_BASE
    beq Ready
    ldd STRTAB
    subd FRETOP
    subd #512
    bge Room
    leas d,s                        ; 512 bytes below the strings
    Room:
    leas -WORK_SIZE,s
    cmps ARYEND
    lbls ExitToBasic
    sts FRETOP
    ldx STRTAB
    leax -WORK_SIZE,x
    stx STRTAB
    stx MEMSIZ
    leax WORK_BASE,x
    stx WorkPointer
    ldd #$FF00
    sta AUTO_LINE_FEED,x            ; ON
    stb WORD_LENGTH,x               ; eight bits
    lda #$06
    sta BAUD_RATE,x                 ; 300 baud

    Ready:
    ldy WorkPointer
    leau SCREEN_START,y
    clra
    ldx #$0060                      ; the rest of the work area
    Clear:
    sta ,u+
    leax -1,x
    bne Clear
    leax ,s
    stx BUFFER_START,y
    stx BUFFER_IN,y
    stx BUFFER_OUT,y
    ldx STRTAB
    stx BUFFER_END,y
    clra
    lbsr SelectPage
    lbsr Menu
    lbsr ClearPage
    bra Terminal::CheckMode
.endproc

;; The terminal: shows what is received and sends what is typed, and prints what is received when printing is on.
;;
;; ESC starts an escape code (<Escape>), DLE a packet (<ReceivePacket>) and ENQ is answered (<AnswerEnquiry>);
;; other characters are shown, wrapping words at the line's end. A key is sent, and shown too in half duplex; BREAK
;; brings up the Protocol Menu, and the control key with ; reviews the pages, as does any key once a host's enquiry
;; has come and the carrier is lost. GO TO "BASIC" leaves it.
;; Entry:
;;   CheckMode = leaves for BASIC when the mode is GO TO "BASIC", and otherwise runs the terminal
.proc Terminal
    ldb #16                         ; between SWIs, which take a character the interrupt has not
    Poll:
    lbsr ReadReceived
    bne Received
    lbsr ReadKey
    bne Key
    lbsr PrintReceived
    decb
    bne Poll
    swi
    bra Terminal

    Key:
    cmpa #KEY_MENU
    bne Review
    lbsr Menu
    CheckMode:
    lda MODE,y
    cmpa #MODE_BASIC
    beq ExitToBasic
    bra Next

    Review:
    cmpa #KEY_REVIEW
    beq Reviewing
    ldb ENQUIRY_ANSWERED,y
    beq Send
    ldb AciaStatus
    andb #STATUS_NO_CARRIER
    beq Send
    Reviewing:
    lbsr ::Review
    bra Next

    Send:
    lbsr SendCharacter
    ldb DUPLEX,y
    bne Full
    lbsr BufferCharacter            ; half duplex: shown as though it came back
    Full:
    bra Next

    Received:
    cmpa #Ascii::ESC
    bne Packet
    lbsr Escape
    bra Next

    Packet:
    cmpa #DATA_LINK_ESCAPE
    bne Enquiry
    lbsr ReceivePacket
    bra Next

    Enquiry:
    cmpa #ENQUIRY
    bne Show
    lbsr AnswerEnquiry
    beq Next
    Show:
    lbsr Uppercase
    lbsr WrapWord
    lbsr ShowCharacter
    Next:
    bra Terminal
.endproc

;; Turns the ACIA's DTR off and returns to BASIC (<ResetToBasic>).
.proc ExitToBasic
    clr AciaCommand
    ; Falls into ResetToBasic.
.endproc

;; Returns to BASIC through the reset vector, so BASIC starts warm with its program kept. The interrupt handler lets
;; the ACIA be from then on (<TerminalActive>).
.proc ResetToBasic
    orcc #$50
    clr TerminalActive
    jmp [ResetVector]
.endproc

;; Two bytes after the code, which nothing reads.
Unused:
    .byte $2E, $00

.assert * = $D000, "The ROM is 4K."
