; retrocore: style=strict
;; The commands, and sending characters to the printer

;; Takes the next character of a command, a picture's option, or a character for the user's routine.
;; In: A = NEXT_*, <GivenCharacter>, X = $Cn, Y = $n0
.proc ContinueCommand
    cmp #NEXT_COMMAND
    beq NumberOrLetter
    cmp #NEXT_OPTION
    bne NotOption
    jmp TakeOption
    NotOption:
    cmp #NEXT_DENSITY
    beq Density

    ; The user's routine: <UserReturns> comes back as this would.
    cmp #NEXT_USER
    bne UserCard
    lda GivenCharacter
    jmp USER_ROUTINE

    UserCard:
    bit LanguageCardBank2ReadOnly
    lda GivenCharacter
    jmp USER_CARD_ROUTINE

    ; The digit after a picture's `*`, 0 to 7. The return, a letter or anything else counts as if there were no `*`.
    Density:
    dec TextFlags,x
    lda GivenCharacter
    and #$7F
    cmp #'0'
    bcc NoDigit
    cmp #'7' + 1
    bcc IsDensity
    NoDigit:
    jmp TakeOption
    IsDensity:
    eor MoreOptions
    and #MORE_DENSITY
    eor MoreOptions
    sta MoreOptions
    rts

    NumberOrLetter:
    lda GivenCharacter
    and #$7F
    cmp #'0'
    bcc NotDigit
    cmp #'9' + 1
    bcs NotDigit

    ; Ten times the number, and the digit.
    and #$0F
    pha
    lda CommandNumber
    asl a
    asl a
    clc
    adc CommandNumber
    asl a
    sta CommandNumber
    pla
    clc
    adc CommandNumber
    sta CommandNumber
    rts

    NotDigit:
    pha
    jsr EndCommand
    pla
    cmp #Ascii::SP
    bcs Letter

    ; A return is printed; any other control character starts commands from now on.
    cmp #Ascii::CR
    bne NewStart
    jmp EndLine
    NewStart:
    ora #$80
    sta CommandStart,x
    rts

    ; Small letters do as capitals, but for `e`.
    Letter:
    cmp #'e'
    beq Leave80
    cmp #'a'
    bcc Capital
    and #$DF
    Capital:
    sty TextColumn
    ldy #LETTERS - 1
    Look:
    cmp Letters,y
    beq Found
    dey
    bpl Look
    ; There is no such command.
    ldy TextColumn
    rts

    Found:
    lda HandlersHigh,y
    pha
    lda HandlersLow,y
    pha
    ldy TextColumn
    lda CommandNumber
    rts

    ; `e`: the output goes back to the 80-column firmware, or to the 40-column screen.
    Leave80:
    bit Caller
    bpl Left
    jsr CheckColumns80
    lda #<Columns80Out
    ldy #>Columns80Out
    bcs StoreHook
    lda #<ScreenOut
    ldy #>ScreenOut
    StoreHook:
    sta OutputHook
    sty OutputHookHigh
    Left:
    rts
.endproc

;; Has the next character be text again.
;; In: X = $Cn
;; Keeps: X, Y
.proc EndCommand
    lda TextFlags,x
    and #.lobyte(~NEXT_MASK)
    sta TextFlags,x
    rts
.endproc

;; Where the user's routine starts, which gets each character in A after `U`.
USER_ROUTINE = $0300

;; Where the user's routine starts in the language card, after `1U`.
USER_CARD_ROUTINE = $D000

;; The commands' letters.
Letters:
    .byte "ABCGHIKLNPRSTUVX"

;; How many there are.
LETTERS = * - Letters

;; Puts the addresses of the commands' routines, less 1, in the order of <Letters>, for <ContinueCommand> to reach
;; with an RTS.
;; Parameters:
;;   Part = `.lobyte` or `.hibyte`
.macro HandlerTable Part
    .byte Part(AddFeeds - 1), Part(PassBell - 1), Part(StopBell - 1), Part(StartPicture - 1)
    .byte Part(PassHighBit - 1), Part(ShowOutput - 1), Part(NoFeeds - 1), Part(SetLeftMargin - 1)
    .byte Part(SetLineLength - 1), Part(SetPageLength - 1), Part(SetRightMargin - 1), Part(PrintText - 1)
    .byte Part(BecomeTransparent - 1), Part(CallUser - 1), Part(PrintVersion - 1), Part(ClearHighBit - 1)
.endmacro

;; The low bytes of the commands' routines less 1.
HandlersLow:
    HandlerTable .lobyte

;; The high bytes of the commands' routines less 1.
HandlersHigh:
    HandlerTable .hibyte

; The commands' routines. Each gets the number in A, X = $Cn and Y = $n0.

;; `A`: adds a line feed to each carriage return.
;; In: X = $Cn
.proc AddFeeds
    lda #FLAG_ADD_FEED
    bne SetFlag
.endproc

;; `B`: passes the bell on.
;; In: X = $Cn
.proc PassBell
    lda #FLAG_BELL
    bne SetFlag
.endproc

;; `H`: passes bit 7 on.
;; In: X = $Cn
.proc PassHighBit
    lda #FLAG_HIGH_BIT
    bne SetFlag
.endproc

;; `I`: shows the output on the screen.
;; In: X = $Cn
.proc ShowOutput
    lda #FLAG_SCREEN
    ; Falls into SetFlag.
.endproc

;; Sets text flags.
;; In: A = the flags, X = $Cn
;; Keeps: X, Y
.proc SetFlag
    ora TextFlags,x
    sta TextFlags,x
    rts
.endproc

;; `K`: adds no line feed.
;; In: X = $Cn
.proc NoFeeds
    lda #.lobyte(~FLAG_ADD_FEED)
    bne ClearFlag
.endproc

;; `C`: keeps the bell from the printer.
;; In: X = $Cn
.proc StopBell
    lda #.lobyte(~FLAG_BELL)
    bne ClearFlag
.endproc

;; `X`: clears bit 7.
;; In: X = $Cn
.proc ClearHighBit
    lda #.lobyte(~FLAG_HIGH_BIT)
    bne ClearFlag
.endproc

;; `nN`: ends a line after n columns, or never, and stops showing the output, whose lines the screen has no room for.
;; In: A = n, X = $Cn
.proc SetLineLength
    sta LineLength,x
    lda Caller
    bpl HideOutput
    lda #0
    sta CursorColumn
    HideOutput:
    lda #.lobyte(~FLAG_SCREEN)
    ; Falls into ClearFlag.
.endproc

;; Clears text flags.
;; In: A = the flags to keep, X = $Cn
;; Keeps: X, Y
.proc ClearFlag
    and TextFlags,x
    sta TextFlags,x
    rts
.endproc

;; `nL`: starts each line n columns in, this one too if it has not come that far.
;; In: A = n, X = $Cn, Y = $n0
.proc SetLeftMargin
    sta LeftMargin,x
    jmp SpaceToMargin
.endproc

;; `nR`: ends a line at the first space that brings it to column n. Pascal 1.0 and CP/M pass their characters in its
;; place.
;; In: A = n, X = $Cn
.proc SetRightMargin
    sta RightMargin,x
    rts
.endproc

;; `nP`: skips <PAGE_GAP> lines after every n.
;; In: A = n, X = $Cn
.proc SetPageLength
    sta PageLength,x
    lda #0
    sta PrintedLines,x
    rts
.endproc

;; `T`: passes everything on from here, without commands, line feeds or the screen.
;; In: X = $Cn
.proc BecomeTransparent
    lda #NEXT_TRANSPARENT
    sta TextFlags,x
    rts
.endproc

;; `U` and `1U`: sends each character to the user's routine.
;; In: A = 0 for the one at $0300, 1 for the one in the language card, X = $Cn
.proc CallUser
    lsr a
    lda #NEXT_USER
    adc #0
    bne SetFlag
.endproc

;; `V`: prints this firmware's name.
;; In: X = $Cn, Y = $n0
.proc PrintVersion
    sty TextColumn
    ldy #0
    Next:
    lda Version,y
    beq Done
    iny
    sty WantedColumn
    ldy TextColumn
    jsr SendByte
    jsr CountColumn
    ldy WantedColumn
    bne Next
    Done:
    ldy TextColumn
    jmp EndLine
.endproc

;; What <PrintVersion> prints.
Version:
    .byte "RETROCORE SDK GRAPPLER+ FIRMWARE", 0

;; `G`: starts a hi-res picture, whose options go on to a return.
;; In: X = $Cn
.proc StartPicture
    lda #0
    sta PictureOptions
    sta MoreOptions
    lda #NEXT_OPTION
    jmp SetFlag
.endproc

;; `S`, `2S` and `8S`: prints the text screen.
;; In: A = 2 for pages 1 and 2, 8 for the 80-column screen, X = $Cn, Y = $n0
.proc PrintText
    ldy #MORE_TEXT
    and #OPTION_BOTH | 8
    cmp #8
    bcc StoreOptions
    ldy #MORE_TEXT | MORE_AUXILIARY
    lda #0
    StoreOptions:
    sta PictureOptions
    sty MoreOptions
    jsr FindPort
    ; Falls into PrintNow.
.endproc

;; Prints the picture the options ask for, from the start of a line, and moves to the left margin.
;; In: <PictureOptions>, <MoreOptions>, X = $Cn, Y = $n0
.proc PrintNow
    lda PrintColumn,x
    beq AtStart

    ; A line with something on it ends; the left margin's spaces alone need no line feed.
    lda #Ascii::CR
    jsr SendByte
    lda LeftMargin,x
    cmp PrintColumn,x
    lda #0
    sta PrintColumn,x
    bcs AtStart
    lda #Ascii::LF
    jsr SendByte
    AtStart:
    jsr PrintPicture
    jmp SpaceToMargin
.endproc

;; Takes one of a picture's options, or, at a return, prints it.
;; In: <GivenCharacter>, X = $Cn, Y = $n0
.proc TakeOption
    lda GivenCharacter
    and #$7F
    cmp #Ascii::CR
    beq Print
    cmp #'e'
    beq Auxiliary
    cmp #'a'
    bcc Capital
    and #$DF
    Capital:
    cmp #'*'
    beq Density
    stx TextColumn
    ldx #OPTION_LETTERS - 1
    Look:
    cmp OptionLetters,x
    beq Found
    dex
    bpl Look
    ; There is no such option.
    ldx TextColumn
    rts

    Found:
    lda OptionBits,x
    ora PictureOptions
    sta PictureOptions
    ldx TextColumn
    rts

    ; `*`: a digit is next.
    Density:
    inc TextFlags,x
    rts

    Auxiliary:
    lda #MORE_AUXILIARY
    ora MoreOptions
    sta MoreOptions
    rts

    Print:
    jsr EndCommand
    jmp PrintNow
.endproc

;; The letters of a picture's options.
OptionLetters:
    .byte "2SDEIRML"

;; How many there are.
OPTION_LETTERS = * - OptionLetters

;; What each of <OptionLetters> sets.
OptionBits:
    .byte OPTION_PAGE_2, OPTION_BOTH, OPTION_DOUBLE, OPTION_EMPHASIZED
    .byte OPTION_INVERSE, OPTION_ROTATED, OPTION_MIXED, OPTION_LEFT

;; Sends <GivenCharacter>, with its bit 7 clear unless the text flags pass it on.
;; In: X = $Cn, Y = $n0
;; Keeps: X, Y
.proc SendText
    lda TextFlags,x
    asl a
    lda GivenCharacter
    bcs SendByte
    and #$7F
    ; Falls into SendByte.
.endproc

;; Sends a byte when the printer can take one: it has acknowledged the last, is selected, has paper and is not busy.
;; In: A = the byte, Y = $n0
;; Keeps: A, X, Y
.proc SendByte
    pha
    Wait:
    lda PrinterStatus,y
    and #STATUS_LINES
    cmp #STATUS_READY
    bne Wait
    pla
    sta PrinterData,y
    rts
.endproc

.assert * <= $CF00, "The user's routines return to $CF00."
    .res $CF00 - *, $FF

;; Where the user's routines come back: at $CF00 the one in the language card, which this puts away again, and at
;; $CF03 the one at $0300.
.proc UserReturns
    bit LanguageCardRomOnly
    .assert * = $CF03, "The routine at $0300 returns to $CF03."
    rts
.endproc
