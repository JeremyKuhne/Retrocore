; retrocore: style=strict
;; The later IIc ROMs' self-test, $C3C6-$C57F, or -$C571 in the IIc Plus, after its start (SelfTestStart.asm): the main
;; and auxiliary RAM and the soft switches, with a message in the middle of the text screen when a test fails and when
;; all pass. It is the Enhanced IIe's, with the IIc's switches.

;; The self-test, which never returns: <SelfTest::Run> starts it.
.scope SelfTest

; The memory tests.

;; What a pattern is exclusive-ored with between passes when vertical blanking has interrupted, to vary the next pass.
PATTERN_MIX = $A5

;; How many pattern increments <SelfTest::Patterns> holds, used in turn byte by byte.
PATTERN_COUNT = 5

;; How many passes <SelfTest::RamTest> makes over pages $01-$FF.
RAM_PASSES = 5

;; The bits of a page number that give its 4K block.
BLOCK_MASK = $F0

;; The 4K block of the I/O space, $C000-$CFFF, whose pages the test moves to the language card's bank 1.
IO_BLOCK = $C0

;; What a page of the I/O space is moved up by, to bank 1 of the language card's $D000-$DFFF.
BANK1_OFFSET = $10

; The messages.

;; The switches that <SelfTest::Failed> turns off, by their low bytes' distance: 80STORE, RAMRD and RAMWRT, and ALTZP,
;; SLOTC3ROM and 80COL.
RESET_SPAN = 6

;; The text line where the self-test shows its messages: line 11 of page one, the middle of the screen.
MessageLine = $05A8

;; The column of the "*" that marks a failure of auxiliary memory.
AUX_MARK_COLUMN = 8

;; The column of "RAM" or "RAM ZP".
NAME_COLUMN = 9

;; The column of the bad bits, and of a chip's name and "System OK".
RESULT_COLUMN = 16

;; The length of "RAM ", the start of <SelfTest::RamZeroPageText> that a RAM failure shows.
RAM_TEXT_LENGTH = 4

;; The bits of a byte, each shown in two columns.
BYTE_BITS = 8

; The IIc Plus's results, which it sends on the disk port.

;; The test passed.
RESULT_PASS = 0

;; The main RAM is bad.
RESULT_MAIN_RAM = 10

;; The auxiliary RAM is bad.
RESULT_AUX_RAM = 11

; The soft switch test.

;; The address the switch tables count from: one below the soft switches at $C000, so that 0 can end a group.
SwitchBase = Keyboard - 1

;; The first of <SelfTest::SwitchTest>'s patterns, which count down to 0: a bit for each switch of a
;; group of seven.
FIRST_PATTERN = $7F

;; The entry that ends a group of switches.
GROUP_END = 0

;; The <SelfTest::SwitchStates> entry for the IOUDIS switch in the first group, where it is always on and isn't checked:
;; the speaker clicks instead.
STATE_CLICK = $FF

; Page zero.

;; The page the RAM test is filling or checking, $01-$FF.
Page = LOC1

;; The RAM test's pointer to the page, or for the pages $C0-$CF to the one in bank 1 of the language card.
Pointer = $02

;; The high byte of <SelfTest::Pointer>.
PointerHigh = Pointer + 1

;; The number of passes the RAM test has left after this one.
PassesLeft = $04

;; The value that a pass starts with, to fill and to check.
PassStart = $05

;; A byte of page zero that <SelfTest::Passed> shifts right, repeating <SelfTest::SwitchTest> until it is 0; it holds
;; what the zero-page test left there.
SwitchPasses = $80

;; A count of <SelfTest::Passed>'s key checks, which starts the patterns when both Apple keys run the test again.
RerunSeed = $FF

;; Tests pages $01-$FF with five passes of patterns, then goes on to the auxiliary memory or to <SelfTest::SwitchTest>.
;;
;; Each pass fills every page with a running sum, A plus one of <SelfTest::Patterns> for each byte in turn, then checks
;; it from the same start; a mismatch goes to <SelfTest::Failed> with the bad bits. Pages $C0-$CF, the I/O space, test
;; bank 1 of the language card's $D000-$DFFF instead, and $D000-$FFFF are tested with bank 2 selected. This bank's code
;; is below $D000 here, as the language card's RAM hides what is above.
;;
;; With main memory tested, it selects the auxiliary RAM and page zero, and tests again from
;; <SelfTest::Run::ZeroPage>. Then <SelfTest::SwitchTest> follows, with main's page zero.
;; In: A = the start of the patterns, X = 0
.proc RamTest
    .assert * = $C3C6, "SelfTest::RamTest must stay at $C3C6."
    stx Page
    stx Pointer
    stx PointerHigh
    ldx #RAM_PASSES - 1
    stx PassesLeft

    ;; The next pass, from page 1.
    NextPass:
    sta PassStart
    ldx #PATTERN_COUNT - 1
    stz Page
    inc Page

    ;; Fills a page.
    FillPage:
    tay
    sta LanguageCardBank2ReadWrite
    sta LanguageCardBank2ReadWrite
    lda Page
    and #BLOCK_MASK
    cmp #IO_BLOCK
    bne MainFillPage
    lda LanguageCardBank1ReadWrite
    lda LanguageCardBank1ReadWrite
    lda Page

    ; The carry is set, so this adds BANK1_OFFSET.
    adc #BANK1_OFFSET - 1
    bne SetFillPage

    ;; A page outside the I/O space.
    MainFillPage:
    lda Page

    ;; Points at the page.
    SetFillPage:
    sta PointerHigh
    tya
    ldy #0

    ;; Fills a byte, with the next increment each time.
    FillByte:
    clc
    adc Patterns,x
    sta (Pointer),y
    dex
    bpl NextFillByte
    ldx #PATTERN_COUNT - 1

    ;; Goes on to the next byte.
    NextFillByte:
    iny
    bne FillByte
    inc Page
    bne FillPage
    inc Page
    ldx #PATTERN_COUNT - 1
    lda PassStart

    ;; Checks a page, banked as it was filled.
    CheckPage:
    tay
    lda LanguageCardBank2ReadWrite
    lda LanguageCardBank2ReadWrite
    lda Page
    and #BLOCK_MASK
    cmp #IO_BLOCK
    bne MainCheckPage
    lda LanguageCardBank1ReadWrite
    lda Page

    ; The carry is set, so this adds BANK1_OFFSET.
    adc #BANK1_OFFSET - 1
    bne SetCheckPage

    ;; A page outside the I/O space.
    MainCheckPage:
    lda Page

    ;; Points at the page.
    SetCheckPage:
    sta PointerHigh
    tya
    ldy #0

    ;; Checks a byte against the pattern. A goes on from the byte read.
    CheckByte:
    clc
    adc Patterns,x
    eor (Pointer),y
    bne Failed
    lda (Pointer),y
    dex
    bpl NextCheckByte
    ldx #PATTERN_COUNT - 1

    ;; Goes on to the next byte.
    NextCheckByte:
    iny
    bne CheckByte
    inc Page
    bne CheckPage

    ; The next pass's start.
    ror a
    bit VerticalBlankInterrupt
    bpl CountPass
    eor #PATTERN_MIX

    ;; Counts the pass.
    CountPass:
    dec PassesLeft
    bmi AfterPasses
    jmp NextPass

    ;; Then auxiliary memory, unless this was it.
    AfterPasses:
    tax
    bit AuxReadState
    bmi AfterAux
    txa
    sta AuxWriteOn
    sta AuxReadOn
    sta AuxZeroPageOn
    sta LanguageCardRomWriteBank2
    jmp Run::ZeroPage

    ;; Then the switches.
    AfterAux:
    sta AuxZeroPageOff
    jmp SwitchTest
.endproc

;; Shows a failure in the middle of the text screen and hangs: "RAM" or "RAM ZP" with the bad bits, or with no bad
;; bits "MMU", "IOU" or "GLU".
;;
;; It first selects main memory and 40 columns, text and page one, and clears the text page. A failure of the RAM shows
;; "RAM" (the start of <SelfTest::RamZeroPageText>), one of page zero "RAM ZP", after a "*" when auxiliary memory was
;; being tested, then the bits from 7 down to 0 as "0" or "1", 1 for a bad bit. A failure of a switch shows its chip.
;;
;; The IIc Plus only clears the page of the screen that has the messages. It doesn't hang but sends the result to the
;; disk port, and both Apple keys run the test again.
;; In: A = the bad bits
;; Entry:
;;   ZeroPage = a failure of page zero: A = the bad bits, carry = clear
;;   Switches = a failure of a switch: X = 0, carry = clear for an MMU switch, set for an IOU switch, and the switch's
;;     index pushed
.proc Failed
    sec

    ;; A failure of page zero, with the carry clear. Overflow becomes set when auxiliary memory was being tested.
    ZeroPage:
    tax
    lda AuxReadState
    clv
    bpl Switches

    ; The first pattern, $53, has bit 6 set.
    bit Patterns

    ;; A failure of a switch, from <SelfTest::SwitchTest>. A blank is in A while the switches turn off.
    Switches:
    .if ROM_VERSION = 5
    jmp ClearFailureText

    ;; <SelfTest::ClearFailureText> comes back here.
    Cleared:
    .else
    lda #' '
    ldy #RESET_SPAN

    ;; Turns a pair of switches off.
    SwitchOff:
    sta Store80Off - 2,y
    sta AuxZeroPageOff - 2,y
    dey
    dey
    bne SwitchOff
    sta TextOn
    sta Page2Off

    ;; Clears the text page.
    ClearText:
    sta TextPage1,y
    sta TextPage1 + $100,y
    sta TextPage1 + $200,y
    sta TextPage1 + $300,y
    iny
    bne ClearText
    .endif

    ; "RAM" or "RAM ZP", after a "*" for auxiliary memory.
    txa
    beq ShowChip
    .if ROM_VERSION = 5

    ; X counts the result to send, from the "RAM" of main memory.
    phx
    ldx #RESULT_MAIN_RAM - 2
    .endif
    ldy #RAM_TEXT_LENGTH - 1
    bcs MarkAux
    ldy #MmuText - RamZeroPageText - 1

    ;; Marks a failure of auxiliary memory.
    MarkAux:
    lda #'*'
    .if ROM_VERSION = 5
    inx
    inx
    .endif
    bvc ShowRam
    sta MessageLine + AUX_MARK_COLUMN
    .if ROM_VERSION = 5
    inx
    .endif

    ;; Shows "RAM" or "RAM ZP".
    ShowRam:
    lda RamZeroPageText,y
    sta MessageLine + NAME_COLUMN,y
    dey
    bpl ShowRam

    ; The bits, from bit 0 in the last column, every other column.
    ldy #BYTE_BITS * 2
    .if ROM_VERSION = 5
    pla
    phx
    tax
    .endif

    ;; Shows a bit.
    ShowBit:
    txa
    lsr a
    tax
    lda #'0' >> 1
    rol a
    sta MessageLine + RESULT_COLUMN - 2,y
    dey
    dey
    bne ShowBit
    .if ROM_VERSION = 5
    pla
    bra End
    .else

    ;; Hangs.
    Hang:
    beq Hang
    .endif

    ;; Shows the chip of a failing switch, by its index and the carry.
    ShowChip:
    ldx #IouText - MmuText - 1
    ply
    php

    ;; Shows a letter.
    ShowLetter:
    lda MmuText,x
    plp
    php
    bcc CheckGlu
    lda IouText,x

    ;; Double hi-res and the IOUDIS switch are the GLU's.
    CheckGlu:
    cpy #DOUBLE_HIRES_SWITCH - 1
    bcc StoreLetter
    cpy #DOUBLE_HIRES_SWITCH + 1
    bcc Glu
    cpy #THIRD_GROUP
    bcc StoreLetter

    ;; A letter of the GLU's.
    Glu:
    lda GluText,x

    ;; Stores the letter.
    StoreLetter:
    sta MessageLine + RESULT_COLUMN,x
    dex
    bpl ShowLetter
    .if ROM_VERSION = 5

    ; This gives 0, the result of a pass, for a bad switch: the loop has left X at $FF.
    inx
    txa

    ;; Sends the result in A, and waits.
    End:
    jsr SendResult
    jmp ShowOk::WaitKeys
    .else

    ;; Hangs.
    HangChip:
    bmi HangChip
    .endif
.endproc

;; Tests the soft switches, then goes on to <SelfTest::Passed>: for each pattern from $7F down to $00, sets each switch
;; of a group by one bit of the pattern, then checks each switch's state.
;;
;; A 0 bit sets the switch in <SelfTest::SwitchesOff> and a 1 the one in <SelfTest::SwitchesOn>;
;; <SelfTest::SwitchStates> gives the status read that must follow. The pattern is rotated right through the carry to
;; set the switches, from the group's first, and back left to check them, from its last. A mismatch goes to
;; <SelfTest::Failed::Switches>.
.proc SwitchTest
    ldy #FIRST_GROUP

    ;; Starts a group, from the first pattern.
    Group:
    lda #FIRST_PATTERN

    ;; Sets the next switch by the next bit, to the group's end.
    SetSwitch:
    ror a
    ldx SwitchesOff,y
    beq Verify
    bcc Hit
    ldx SwitchesOn,y

    ;; Sets the switch.
    Hit:
    sta SwitchBase,x
    iny
    bne SetSwitch

    ;; Clicks the speaker for <SelfTest::STATE_CLICK>, and takes the switch's bit back.
    Click:
    ldx Speaker
    rol a

    ;; Checks the next switch's state by its bit, back to the group's start.
    Verify:
    dey
    ldx SwitchStates,y
    beq NextPattern
    bmi Click
    rol a
    bcc ExpectOff
    asl Keyboard,x
    bcc Mismatch
    bcs Verify

    ;; The switch must be off.
    ExpectOff:
    asl Keyboard,x
    bcs Mismatch
    bcc Verify

    ;; Goes on to the next pattern; after $00, to the next group, and then to <SelfTest::Passed>.
    NextPattern:
    rol a
    iny
    sec
    sbc #1
    bcs SetSwitch
    dey
    beq Second
    cpy #SECOND_GROUP - 1
    bne Passed
    ldy #THIRD_GROUP
    bne Group

    ;; The second group.
    Second:
    ldy #SECOND_GROUP
    bne Group

    ;; A switch's state is wrong.
    Mismatch:
    phy
    ldx #0
    cpy #FIRST_IOU_SWITCH
    jmp Failed::Switches
.endproc

;; Ends a self-test that passed: repeats <SelfTest::SwitchTest> while shifting <SelfTest::SwitchPasses> right leaves
;; bits, clears the text page, then waits: both Apple keys held run <SelfTest::Run> again, otherwise <SelfTest::ShowOk>
;; shows "System OK".
;;
;; The IIc Plus only clears the page of the screen that has the messages, and then tests the ROM. When that is wrong it
;; shows "ROM" instead, and either way waits for both Apple keys after it.
;; Entry:
;;   CheckKeys = the key check, which <SelfTest::ShowOk> goes back to
.proc Passed
    lsr SwitchPasses
    bne SwitchTest
    lda #' '
    ldy #0
    .if ROM_VERSION = 5

    ;; Clears the page of the text screen that has the messages, and tests the ROM.
    ClearScreen:
    sta TextPage1 + $100,y
    iny
    bne ClearScreen
    jsr TestRom
    bcc ShowOk
    jmp ShowRomFailed
    .else

    ;; Clears the text page.
    ClearScreen:
    sta TextPage1,y
    sta TextPage1 + $100,y
    sta TextPage1 + $200,y
    sta TextPage1 + $300,y
    iny
    bne ClearScreen
    .endif

    ;; The key check, which <SelfTest::ShowOk> goes back to. Both Apple keys run the test again, from the next
    ;; <SelfTest::RerunSeed>.
    CheckKeys:
    lda Button0
    and Button1
    asl a
    inc RerunSeed
    lda RerunSeed
    bcc ShowOk
    jmp Run
.endproc

;; Shows "System OK" (<SelfTest::SystemOkText>) on the text page and goes back to <SelfTest::Passed::CheckKeys>.
.proc ShowOk
    .if ROM_VERSION = 5
    lda #RESULT_PASS
    jsr SendResult
    .endif
    lda TextOn
    ldy #SYSTEM_OK_LENGTH - 1

    ;; Shows a letter.
    NextLetter:
    lda SystemOkText,y
    sta MessageLine + RESULT_COLUMN,y
    dey
    bpl NextLetter
    .if ROM_VERSION = 5

    ;; Waits until both Apple keys are down.
    WaitKeys:
    lda Button0
    and Button1
    bpl WaitKeys
    bra Passed::CheckKeys
    .else
    bmi Passed::CheckKeys
    .endif
.endproc

.endscope
