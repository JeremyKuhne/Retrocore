; retrocore: style=strict
;; The start of the later IIc ROMs' self-test, which a reset with both Apple keys held runs: page zero.

.scope SelfTest continued

;; Runs the self-test, which never returns: page zero tested with five patterns, then <SelfTest::RamTest>, which goes
;; on to <SelfTest::SwitchTest> and <SelfTest::Passed>. It destroys memory.
;;
;; A starts the patterns: each fills page zero with a running sum, A plus the pattern's increment from
;; <SelfTest::Patterns> for each byte, and checks it; between patterns A is rotated right, and exclusive-ored with
;; <SelfTest::PATTERN_MIX> when vertical blanking has interrupted. A mismatch goes to <SelfTest::Failed::ZeroPage> with
;; the bad bits.
;; Entry:
;;   ZeroPage = the test from page zero on, which <SelfTest::RamTest> runs again with the auxiliary zero page and RAM
;;     selected
.proc Run
    .assert * = SecondBank::SelfTest, "SelfTest::Run must stay where SecondBank has it."
    .if ROM_VERSION = 5

    ; The lines of the disk port where <SelfTest::SendResult> gives the result.
    bit Iwm::Phase1On
    bit Iwm::Phase0On
    .endif
    sta TextOff
    sta InterruptSwitchesOff
    sta Annunciator3On

    ;; The test from page zero on. Five patterns, from the last increment.
    ZeroPage:
    ldy #PATTERN_COUNT - 1
    ldx #0

    ;; Fills page zero with the pattern.
    FillZeroPage:
    clc
    adc Patterns,y
    sta SlotPointer,x
    inx
    bne FillZeroPage

    ;; Checks page zero against the pattern: the sum is back where it started after 256 bytes.
    CheckZeroPage:
    clc
    adc Patterns,y
    cmp SlotPointer,x
    bne ZeroPageFailed
    inx
    bne CheckZeroPage

    ; The next pattern's start.
    ror a
    bit VerticalBlankInterrupt
    bpl NextPattern
    eor #PATTERN_MIX

    ;; Goes on to the next pattern.
    NextPattern:
    dey
    bpl FillZeroPage

    ; Always taken: Y is $FF.
    bmi ToRamTest

    ;; A byte of page zero failed: the bad bits, with the carry clear.
    ZeroPageFailed:
    eor SlotPointer,x
    clc
    jmp Failed::ZeroPage

    ;; Goes on with the rest of the RAM.
    ToRamTest:
    jmp RamTest
.endproc

.endscope
