; retrocore: style=strict
;; The self-test's start and its end, and the tests' table ($7140-$737A).

;; The self-test. The firmware's reset code jumps here, in native mode with 8-bit registers, when Open Apple and Option
;; are down, or when bit 7 of <MegaInterruptFlags> is set, for a burn-in.
.proc SelfTest
    bra StartSelfTest
.endproc

;; The self-test's tests, in their order: twice the count of those after the first, and their addresses.
;;
;; In ROM 01 `SelfTestPointer`, at the end of this code, has the table's address. Nothing in the ROM uses it, nor the
;; last word, which is an address in <StartSelfTest>.
SelfTestTable:
    .byte 2 * (TEST_COUNT - 1)
    .word RomTest, MemoryTest, SwitchTest, AddressTest, SpeedTest, SerialTest
.if ROM_VERSION = 0
    .word ClockTest, BatteryTest, AdbTest, ShadowTest, InterruptTest
.else
    .word ClockTest, BatteryTest, AdbTest, ShadowTest, InterruptTest, SoundTest
.endif

;; The count of tests.
TEST_COUNT = (* - SelfTestTable - 1) / 2
    .word StartSelfTest::SetMask

;; Fills banks $E0 and $E1 from $0800 to $C000 with what A has, sets the machine up, and chooses the tests to run: all
;; of them, or in a burn-in the ones that the battery RAM names. With Open Apple down, the first pass of ROM 00's
;; burn-in takes `BURN_IN_FIRST_TESTS`. ROM 00 does not fill the banks. Falls into <NextTest>.
;;
;; A burn-in is the factory's use of the self-test, with a machine that has bit 7 of <MegaInterruptFlags> set. It runs
;; the tests as many times as <BurnInWanted> says, does not stop for a failure, and keeps a record of the passes in the
;; battery RAM. Its two signals to the outside are annunciator 0 with phase 1 of slot 6, for a good pass, and
;; annunciator 1 with phase 2, for the end.
.proc StartSelfTest
    sei
    rep #%00110000
    .a16
    .i16
.if ROM_VERSION != 0
    ldx #$0800

    ;; The next byte of both banks.
    ClearNext:
    sta $E00000,x
    sta $E10000,x
    inx
    cpx #$C000
    bcc ClearNext
.endif

    ; A fatal error of the system ends the test.
    lda #FailOnSystemDeath
    sta SystemDeathVector + 1
    sep #%00110000
    .a8
    .i8
    lda #FIRMWARE_BANK >> 16
    sta SystemDeathVector + 3
    jsr SetBank0

    ; The border's color, the video, slot ROMs and the sound.
    stz ClockControl
    stz MonochromeSelect

    ; The next reset is a cold start.
    asl SoftEntryCheck
    stz SlotRomSelect
    lda #TEST_VOLUME
    sta SoundControl

    ; The two signals: no good pass, and no end.
    stz Annunciator0On
    stz Phase1Off + SLOT_6
    stz Annunciator1On
    stz Phase2Off + SLOT_6
    lda MegaInterruptFlags
    bpl AllTests
    jsr ReadBurnInRecord
    lda BurnInWanted
    sta PassesLeft
    sep #%00110000
    lda Button0
    bmi NoCheck

    ;; A pass of the burn-in. The record must have its mark, but for the first pass with Open Apple down.
    NextPass:
    rep #%00110000
    .a16
    .i16
    stz PassFailed

    ; The mark's three bytes, two at a time.
    lda BurnInMark
    cmp l:FIRMWARE_BANK + BurnInMarkBytes
    bne NoRecord
    lda BurnInMark + 1
    cmp l:FIRMWARE_BANK + BurnInMarkBytes + 1
    bne NoRecord
    lda BurnInTests
    bra SetMask

    ;; The record is not a burn-in's: shows a failure with the number and the first code $FF.
    NoRecord:
    lda #$FFFF
    sta TestNumber
    sep #%00110000
    .a8
    .i8
    brl NextTest::ShowFailure

.if ROM_VERSION = 0
    ; Nothing comes here.
    rep #%00110000
    .a16
    .i16
    lda #$FFFF
    bra SetMask

    ;; Open Apple is down: the tests but the clock's and the battery RAM's, with any mark.
    NoCheck:
    rep #%00110000
    stz PassFailed
    lda #BURN_IN_FIRST_TESTS
.else
    ;; Open Apple is down: the record's tests, with any mark.
    NoCheck:
    rep #%00110000
    .a16
    .i16
    stz PassFailed
    lda BurnInTests
.endif
    bra SetMask

    ;; All the tests.
    AllTests:
    rep #%00110000
    lda #$FFFF

    ;; Keeps the mask, and the count of tests after the first: half the table's first byte.
    SetMask:
    sta TestMask
    lda #SelfTestTable
    sta TestPointer
    lda l:FIRMWARE_BANK + SelfTestTable
    and #$00FF
    lsr a
    sta TestsLeft
    sta TestsAfterFirst
.endproc
.a8
.i8

;; Runs the next test of <SelfTestTable>, with an empty stack, and shows the failure when there is one: the message, the
;; test's number and its three codes. After a failure the self-test ends, but for a burn-in.
;; In: TestPointer = the byte before the test's address
.proc NextTest
    clc
    xce
    rep #%00110000
    .a16
    .i16

    ; The stack is empty for each test.
    ldx #$01FF
    txs
    stz PrintToo
    stz TestNumber
    stz TestDetail
    inc TestPointer
.if ROM_VERSION = 0
    jsr SetRomBank
.else
    phk
    plb
.endif
    lda (TestPointer)
    jsr SetBank0
    sta TestAddress
    inc TestPointer

    ; The number is the count of tests that have started.
    sec
    lda TestsAfterFirst
    sbc TestsLeft
    inc a
    sta TestNumber
    jsl FIRMWARE_BANK + RunTest
    sei

    ; A test may leave another data bank.
    jsr SetBank0
.if ROM_VERSION = 3
    bcs Failed
    brl TestPassed
.else
    bcc TestPassed
.endif

    ;; The test failed, or the system did.
    Failed:
    clc
    xce
    sep #%00110000
    .a8
    .i8

    ; Shadowing is on.
    lda #0
    sta $E00000 + ShadowRegister
.if ROM_VERSION = 3
    dec a
.else
    lda #$FF
.endif
    sta PassFailed
    jsr ClearTextPage

    ; The burn-in's record keeps the last failure: the number and its codes, a word at a time.
.if ROM_VERSION = 3
    ldx TestDetail
    stx BurnInFailure + 2
    ldx TestNumber
    stx BurnInFailure
.else
    ldx TestNumber
    stx BurnInFailure
    ldx TestDetail
    stx BurnInFailure + 2
.endif
    sep #%00010000
.if ROM_VERSION = 3

    ; It also has a bit for each test that has failed. X has the test's number.
    rep #%00100000
    .a16
    lda #0
    sec

    ;; Moves the bit to its place, test 1's to bit 0.
    NextBit:
    rol a
    dex
    bne NextBit
    tsb BurnInFailed
    sep #%00110000
    .a8
.endif
    jsr ShowTestNumber

    ; The first signal: the pass is bad.
    stz Annunciator0On
    stz Phase1Off + SLOT_6
    lda MegaInterruptFlags
    bmi TestPassed

    ;; Shows the failure, and prints it.
    ShowFailure:
    ldx #0
    stz ShowColumn

    ; The second signal: the self-test has ended.
    stz Annunciator1Off
    stz Phase2On + SLOT_6

    ;; The next character of <FailureMessage>.
    NextLetter:
    lda l:FIRMWARE_BANK + FailureMessage,x
    beq ShowCodes
    jsr ShowCharacter
    bra NextLetter

    ;; The codes come again with <TestFailed> set, for the first lines, and then once more for the printer.
    ShowCodes:
    lda #$FF
    sta TestFailed
    jsr ShowTestNumber
    jsr StartPrinter
    lda #$FF
    sta PrintToo
    jsr ShowTestNumber
    lda #$0D | TEXT_NORMAL
    jsr PrintCharacter
    lda #$0A | TEXT_NORMAL
    jsr PrintCharacter
    clc
    xce
    sep #%00110000
    rep #%00010000
    .i16
    ldx #BEEP_BAD_TURNS
    lda #BEEP_BAD_DELAY
    brl EndSelfTest::Beep
.endproc
.i8

;; The message for a failure, in characters with bit 7 set. The test's number and codes come after it.
FailureMessage:
    .byte ' ' | $80, 'S' | $80, 'y' | $80, 's' | $80, 't' | $80, 'e' | $80, 'm' | $80
    .byte ' ' | $80, 'B' | $80, 'a' | $80, 'd' | $80, ':' | $80, 0

;; Goes on after a test, to the next one or to the end. A burn-in counts its passes in the record, and saves it at the
;; end.
.proc TestPassed
    clc
    xce
    sep #%00110000
    lda #0
    sta $E00000 + ShadowRegister
    jsr ShowTestNumber
    dec TestsLeft
    bmi EndPass
    brl NextTest

    ;; The last test of the pass is done.
    EndPass:
    lda MegaInterruptFlags
    bpl AllPassed
    lda PassFailed
    bmi CountFailure

    ; The first signal: the pass is good.
    stz Annunciator0Off
    stz Phase1On + SLOT_6
    rep #%00110000
    .a16
    .i16
    inc BurnInGood

    ;; Counts the pass.
    CountPass:
    inc BurnInPasses
    dec PassesLeft
    beq EndBurnIn
    brl StartSelfTest::NextPass

    ;; The burn-in is done: saves the record, and gives the second signal. After ROM 00, Open Apple starts it again.
    EndBurnIn:
    jsr SaveBurnInRecord
    stz Annunciator1Off
    stz Phase2On + SLOT_6
.if ROM_VERSION != 0
    lda Button0
    bpl Halt
    brl StartSelfTest
.endif

    ;; Stops until the next reset.
    Halt:
    stp

    ;; A pass with a failure, whose number the record keeps.
    CountFailure:
    rep #%00110000
.if ROM_VERSION = 3
    lda BurnInPasses
    sta BurnInLastBad
    ldx BurnInFirstBad
    bne ToCountPass
    sta BurnInFirstBad

    ;; Goes on to the next pass.
    ToCountPass:
.else
    inc BurnInBad
    lda BurnInPasses
    sta BurnInLastBad
.endif
    bra CountPass
.endproc
.a8
.i8

.if ROM_VERSION = 3
;; Goes back for a test that is not to run, with the carry clear.
.proc SkipTest
    .a16
    .i16
    rtl
.endproc
.else
;; Goes back for a test that is not to run, with the carry clear. The caller used a JSL, and its bank stays on the
;; stack, which <NextTest> empties.
.proc SkipTest
    .a16
    .i16
    rts
.endproc
.endif
.a8
.i8

;; Shows a test's number and runs it, when its bit of <TestMask> is set. The border's color changes.
;;
;; A test starts with 8-bit registers. It ends with RTL (ROM 00's and ROM 01's <ShadowTest> with RTS), in native mode,
;; with the carry set when it fails.
;; In: TestAddress = the test, A, X, Y = 16 bits wide
;; Out: carry = set when the test failed
;; Out: TestCode, TestDetail, TestDetail2 = the failure's codes
.proc RunTest
    .a16
    .i16
    stz TestFailed
    ror TestMask
    bcc SkipTest
    sep #%00110000
    .a8
    .i8
    inc ClockControl
    jsr ClearTextPage
    sep #%00110000
    jsr ShowTestNumber
    lda #SPEED_FAST
    sta SpeedRegister
    jmp (TestAddress)
.endproc

;; Shows "System Good", and goes on to <EndSelfTest>.
.proc AllPassed
    jsr ClearTextPage
    sep #%00110000
    stz Annunciator0Off
    stz Phase1On + SLOT_6
    stz Annunciator1Off
    stz Phase2On + SLOT_6
    ldx #0
    stz ShowColumn

    ;; The next character of <PassedMessage>.
    NextLetter:
    lda l:FIRMWARE_BANK + PassedMessage,x
    beq EndSelfTest
    jsr ShowCharacter
    bra NextLetter
.endproc

;; The message for no failure, in characters with bit 7 set.
PassedMessage:
    .byte ' ' | $80, 'S' | $80, 'y' | $80, 's' | $80, 't' | $80, 'e' | $80, 'm' | $80
    .byte ' ' | $80, 'G' | $80, 'o' | $80, 'o' | $80, 'd' | $80, 0

;; The mark of a burn-in's record.
BurnInMarkBytes:
    .byte 'K' | $80, 'R' | $80, 'G' | $80

;; Beeps for the end, and stops the processor after a failure. Otherwise waits for Open Apple and Option, and starts the
;; self-test again.
.proc EndSelfTest
    rep #%00010000
    .i16
    ldx #BEEP_GOOD_TURNS
    lda #BEEP_GOOD_DELAY

    ;; Beeps with the count in X and the delay in A.
    Beep:
.if ROM_VERSION = 0

    ; The slow speed. The delay is counted here, as <Delay> does it.
    stz SpeedRegister
    pha

    ;; A half cycle.
    Turn:
    pla
    pha
    sec

    ;; Counts down from A, then from A - 1 and so on.
    NextCount:
    pha

    ;; Counts down to 0.
    CountDown:
    sbc #1
    bne CountDown
    pla
    sbc #1
    bne NextCount
.else
    tay

    ;; A half cycle.
    Turn:
    tya
    jsr Delay
.endif

    ; Toggles the speaker.
    bit Speaker
    dex
    bne Turn
.if ROM_VERSION = 0
    pla
.endif
    lda TestFailed
    beq Wait
    stp

    ;; Bit 7 of <MegaInterruptFlags> goes to the carry. When it is set, Open Apple is enough.
    Wait:
    asl MegaInterruptFlags
    lda Button0
    bcs Check
    and Button1

    ;; Starts again once the button or both are down.
    Check:
    bpl Wait
    brl StartSelfTest
.endproc
.i8
