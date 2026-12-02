; retrocore: style=strict ignore=unlinked-name:PAL -- the television standard in prose
; COMMODORE 64 KERNAL: THE PATCH AREA ($E4D3-$E4FF IN 901227-03, $E4DA-$E4FF IN -02, NONE IN -01)
;
; Commodore fixed the kernal late by moving code here, below the screen editor at $E500, and calling it: in 901227-02
; and -03, the RS-232 baud rates for a PAL 64, the tape's wait after FOUND and the colour a cleared character gets;
; in -03, a fix to RS-232's received parity too. Commodore's listing places each patch by counting down from $E500.
; The chip is filled with $AA from the end of BASIC's part to the first patch (Kernal.asm); 901227-01 has no patches,
; and its fill goes on to $E500.

.if REVISION = 3
; RS-232's part here: the parity patch.
.scope Rs232 continued

;; Takes a good start bit, in 901227-03: stops waiting for start bits, and starts the byte's parity at 1.
;;
;; <Rs232::ReceiveBit::StartBit>, which takes a start bit, jumps here in -03, where -01 and -02 only clear
;; <Rs232::WaitingForStart> and return. Those never set <Rs232::ReceivedParity>, the parity worked out from the bits
;; received, so each byte's was worked out on top of what the bytes before it left there; -03 starts each byte's at 1.
;; In: A = 0, the start bit's level
;; Out: Rs232::WaitingForStart = 0, Rs232::ReceivedParity = 1, A = 1
;; Keeps: X, Y
;; Also: PRTYP (K64R3)
.proc BeginByte
    sta Rs232::WaitingForStart
    lda #1
    sta Rs232::ReceivedParity
    rts
.endproc

.endscope
.endif

.if REVISION >= 2
; The screen editor's part here: the colour of a cleared character.
.scope Editor continued

;; Gives a cleared character its colour in the colour RAM, in 901227-02 and -03: <Editor::ClearRow>, which clears a
;; screen line, calls it for each column.
;;
;; In 901227-02 the colour is the background's, from the VIC-II's background colour register ($D021), so that a
;; character poked into a cleared line stays invisible until it is given a colour. 901227-03 uses the cursor's colour,
;; <TextColour>, which Commodore's listing says prevents a white flash; 901227-01 stores white in <Editor::ClearRow>
;; itself.
;; In: Y = the column, Editor::ColourLine = the line's address in the colour RAM
;; Out: A = the colour, (USER),Y = A
;; Keeps: X, Y
;; Also: CPATCH (K64R2, K64R3)
.proc ClearCharacterColour
.if REVISION = 2
    lda VicRegisters + 33                 ; the background colour register
.endif
.if REVISION = 3
    lda TextColour
.endif
    sta (Editor::ColourLine),y
    rts
.endproc

.endscope

; The tape's part here: the wait after FOUND.
.scope Tape continued

;; Waits, in 901227-02 and -03, after the tape's FOUND message has shown a file's name: until a key on the STOP key's
;; row is down (the space bar, C=, CTRL, Q, 1, 2, the left arrow or STOP) or the jiffy clock's middle byte reaches
;; A + 2 + carry.
;;
;; The middle byte, <JiffyClock> + 1, counts once every 256 jiffies, about 4.3 seconds. The tape calls this with that
;; byte in A and carry set, so the wait is between 8.5 and 12.8 seconds, the listing's "8 to 13 sec". 901227-01 waits
;; for the key with no time limit.
;; In: A = the clock's middle byte now, carry = set to wait one count more, StopKeyRow = the STOP key's row, as the IRQ
;;   reads it
;; Out: zero = clear for a key, set for the time, Y = <StopKeyRow> plus 1 (0 for the time)
;; Keeps: X
;; Also: FPATCH (K64R2, K64R3)
.proc WaitForKeyOrTimeout
    adc #2

;; Until a key or the time.
;; Also: FPAT00 (K64R2, K64R3)
Wait:
    ldy StopKeyRow
    iny
    bne Done                        ; STKEY is $FF while no key on the row is down
    cmp JiffyClock + 1
    bne Wait

;; Returns.
;; Also: FPAT01 (K64R2, K64R3)
Done:
    rts
.endproc

.endscope

; RS-232's part here: the PAL baud rates.
.scope Rs232 continued

;; Half a bit's time, in clock cycles, for each of the baud rates <Rs232::Control> can ask for, 50 to 2400 (codes 1 to
;; 10), on a PAL 64, in 901227-02 and -03, less <START_BIT_LATENCY>; <Rs232::BaudRates> has the NTSC ones. RS-232's OPEN
;; copies the entry for the standard <PalSystem> gives into <Rs232::HalfBitTime>, and <Rs232::SetBitTime> works the bit
;; time out from it.
;;
;; The PAL 64's processor runs at 985248 Hz, and each entry is that clock over twice the baud rate, as Commodore's
;; listing rounds it. A code of 11 to 15 reads the code after the table, the screen editor's first routines.
;; Also: BAUDOP (K64R2, K64R3)
PalBaudRates:
    .word 9853 - START_BIT_LATENCY               ; 50 baud
    .word 6568 - START_BIT_LATENCY               ; 75
    .word 4478 - START_BIT_LATENCY               ; 110
    .word 3660 - START_BIT_LATENCY               ; 134.5
    .word 3284 - START_BIT_LATENCY               ; 150
    .word 1642 - START_BIT_LATENCY               ; 300
    .word 821 - START_BIT_LATENCY                ; 600
    .word 411 - START_BIT_LATENCY                ; 1200
    .word 274 - START_BIT_LATENCY                ; 1800
    .word 205 - START_BIT_LATENCY                ; 2400

.endscope
.endif

.assert * = $E500, "The patch area ends where the screen editor starts."
