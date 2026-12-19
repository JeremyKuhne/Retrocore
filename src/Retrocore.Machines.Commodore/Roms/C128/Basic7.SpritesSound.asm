; COMMODORE 128 BASIC 7.0: SPRITES, SOUND AND THE REST ($6BC9-$77D6)

; BANK, SLEEP, WAIT, SPRITE, MOVSPR, PLAY, FILTER, ENVELOPE, COLLISION, SPRCOLOR, WIDTH, VOL, SOUND, WINDOW, BOOT,
; SPRDEF, SPRSAV, FAST and SLOW.

;; Implements BANK n: sets the memory configuration (0-15) that PEEK, POKE, SYS, WAIT and friends use, by storing it
;; in CURRENT_BANK. Values of 16 or more give ILLEGAL QUANTITY.
BANK:
    JSR GETBYT
    CPX #16
    BCS BANK_ERROR
    STX CURRENT_BANK
    RTS
BANK_ERROR:
    JMP FCERR

;; Implements SLEEP n (n = 0-65535 seconds). Loads n * 60 into the 24-bit jiffy count-down _SLEEP_COUNTER, which the
;; Kernal IRQ decrements, then loops until it underflows, checking the STOP key (and TRAP) on each pass through
;; IS_STOP_KEY_DOWN. The multiplier assumes 60 interrupts per second.
SLEEP:
    JSR GETWRD
    LDX #0
    SEI
    STY _SLEEP_COUNTER
    STA _SLEEP_COUNTER+1
    STX _SLEEP_COUNTER+2
    JSR SLEEP_TIMES_2
    JSR ADD_XAY_TO_SLEEP
    JSR SLEEP_TIMES_4
    LDY _SLEEP_COUNTER
    LDA _SLEEP_COUNTER+1
    LDX _SLEEP_COUNTER+2
    JSR SLEEP_TIMES_4
    JSR ADD_XAY_TO_SLEEP
    CLI
SLEEP_WAIT_LOOP:
    JSR IS_STOP_KEY_DOWN
    LDX _SLEEP_COUNTER+2
    INX
    BNE SLEEP_WAIT_LOOP
    RTS

;; Shifts the 24-bit _SLEEP_COUNTER left twice (times 4).
;; Out: carry = last bit shifted out
SLEEP_TIMES_4:
    JSR SLEEP_TIMES_2

;; Shifts the 24-bit _SLEEP_COUNTER left once (times 2).
;; Out: carry = bit shifted out of the top byte
;; Keeps: X, Y
SLEEP_TIMES_2:
    ASL _SLEEP_COUNTER
    ROL _SLEEP_COUNTER+1
    ROL _SLEEP_COUNTER+2
    RTS

;; Adds the 24-bit value X:A:Y plus the carry to _SLEEP_COUNTER. It does no CLC: SLEEP relies on the preceding shift
;; leaving carry clear, which holds because 60 * 65535 fits in 24 bits.
;; In: Y = low byte, A = middle byte, X = high byte, carry = added in (clear)
;; Keeps: X, Y
ADD_XAY_TO_SLEEP:
    PHA
    TYA
    ADC _SLEEP_COUNTER
    STA _SLEEP_COUNTER
    PLA
    ADC _SLEEP_COUNTER+1
    STA _SLEEP_COUNTER+1
    TXA
    ADC _SLEEP_COUNTER+2
    STA _SLEEP_COUNTER+2
    RTS

; Implements WAIT address, and [, xor]: reads the byte at the address in the current BANK through _FETCH until (byte
; XOR xor) AND and is non-zero. The xor mask defaults to 0. There is no STOP-key check, so a condition that never
; comes true hangs the machine.
WAIT:
    JSR GETNUM
    STX ANDMSK
    LDX #0
    JSR CHRGOT
    BEQ WAIT_SET_XOR_MASK
    JSR COMBYT
WAIT_SET_XOR_MASK:
    STX EORMSK
WAIT_POLL:
    LDY #0
    LDX CURRENT_BANK
    LDA #POKER
    JSR _FETCH
    EOR EORMSK
    AND ANDMSK
    BEQ WAIT_POLL
    RTS

;; Implements SPRITE n [,on [,color [,priority [,xexpand [,yexpand [,mode]]]]]]. Each given argument changes one VIC
;; register for sprite n: enable ($D015), color 1-16 ($D027+n), priority ($D01B, 1 puts the sprite behind the
;; background), X expand ($D01D), Y expand ($D017) and multicolor ($D01C). Omitted arguments leave the setting alone.
SPRITE:
    JSR GET_SPRITE_NUMBER
    JSR OPTBYT
    BCC SPRITE_GET_COLOR
    LDY #21
    JSR SPRBIT
SPRITE_GET_COLOR:
    JSR OPTBYT
    BCC SPRITE_GET_PRIORITY
    DEX
    CPX #16
    BCS SPRITE_ERROR
    TXA
    LDX Z_P_TEMP_1
    JSR PUT_IO_IN_MAP
    STA VIC+39,X
SPRITE_GET_PRIORITY:
    JSR OPTBYT
    BCC SPRITE_GET_X_EXPAND
    LDY #27
    JSR SPRBIT
SPRITE_GET_X_EXPAND:
    JSR OPTBYT
    BCC SPRITE_GET_Y_EXPAND
    LDY #29
    JSR SPRBIT
SPRITE_GET_Y_EXPAND:
    JSR OPTBYT
    BCC SPRITE_GET_MODE
    LDY #23
    JSR SPRBIT
SPRITE_GET_MODE:
    JSR OPTBYT
    BCC SPRITE_DONE
    LDY #28
    JSR SPRBIT
SPRITE_DONE:
    RTS

;; Shared ILLEGAL QUANTITY exit for SPRITE, SPRBIT and GET_SPRITE_NUMBER.
SPRITE_ERROR:
    JMP FCERR

;; Sets or clears the bit for sprite Z_P_TEMP_1 in VIC register Y, after checking that X is 0 or 1 (ILLEGAL QUANTITY
;; otherwise). Maps I/O in.
;; In: X = 0 to clear, 1 to set, Y = VIC register offset, Z_P_TEMP_1 = sprite number 0-7
SPRBIT:
    TXA
    LSR
    BNE SPRITE_ERROR
    LDX Z_P_TEMP_1
    LDA SBITS,X
    JSR PUT_IO_IN_MAP
    ORA VIC,Y
    BCS SPRBIT_STORE
    EOR SBITS,X
SPRBIT_STORE:
    STA VIC,Y
    RTS

;; Bit masks $01-$80 for bits 0-7, indexed by sprite or voice number. SBITS+4 to SBITS+7 double as the SID waveform
;; bits (triangle, sawtooth, pulse, noise) for SOUND and ENVELOPE. Also read by the IRQ handler and the sprite
;; functions.
SBITS:
    .byte $01,$02,$04,$08,$10,$20,$40,$80

;; Evaluates a sprite number 1-8 and converts it to 0-7; anything else is ILLEGAL QUANTITY.
;; Out: X = sprite number 0-7, Z_P_TEMP_1 = same
GET_SPRITE_NUMBER:
    JSR GETBYT
    DEX
    CPX #8
    BCS SPRITE_ERROR
    STX Z_P_TEMP_1
    RTS

;; Implements MOVSPR n, x, y (absolute, or relative when a coordinate starts with + or -), MOVSPR n, distance ; angle
;; (move from the current position by distance in the given direction) and MOVSPR n, angle # speed (continuous motion
;; driven by the BASIC IRQ). Positions are written to the VIC shadow registers VIC_SAVE under SEI, and pass through
;; the SCALE transformation. The # form stores the halved sine and cosine of the angle and the speed (only its low 4
;; bits, so speeds above 15 wrap silently) in the 11-byte SPRITE_DATA slot for the sprite; speed 0 stops the motion. A
;; ; or # after the sprite number is a SYNTAX ERROR.
MOVSPR:
    JSR GET_SPRITE_NUMBER
    JSR SPRCOR
    BIT NUMCNT
    BVC MOVSPR_SAVE_FIRST
    JMP SNERR
MOVSPR_SAVE_FIRST:
    STY XDEST
    STY XDEST+2
    STA XDEST+1
    STA XDEST+3
    JSR SPRCOR
    BIT NUMCNT
    BVC MOVSPR_CARTESIAN
    BMI MOVSPR_POLAR
    TYA
    PHA
    LDY #XDEST-VWORK
    JSR GETANG
    LDX Z_P_TEMP_1
    LDY SPROFF,X
    LDA #0
    STA SPRITE_DATA,Y
    INY
    LDX #3
MOVSPR_HALVE_TRIG:
    LSR SINVAL,X
    DEX
    ROR SINVAL,X
    DEX
    BPL MOVSPR_HALVE_TRIG
MOVSPR_COPY_ANGLE:
    INX
    LDA ANGSGN,X
    INY
    STA SPRITE_DATA,Y
    CPX #4
    BNE MOVSPR_COPY_ANGLE
    LDA #0
MOVSPR_CLEAR_COUNTS:
    INY
    STA SPRITE_DATA,Y
    DEX
    BNE MOVSPR_CLEAR_COUNTS
    PLA
    AND #$0F
    STA SPRITE_DATA-10,Y
    RTS
MOVSPR_POLAR:
    JSR SWAPXY
    TAY
    TXA
    JSR GTANG1
    LDX #XDEST-VWORK
    JSR SCALXY
    LDX #XDEST-VWORK
    CLC
MOVSPR_POLAR_AXIS:
    JSR ANGMLT
    STA VWORK,X
    TYA
    STA VWORK+1,X
    INX
    INX
    CPX #YDEST-VWORK
    BEQ MOVSPR_POLAR_AXIS
    ROR NUMCNT
    BMI MOVSPR_SET_POSITION
MOVSPR_CARTESIAN:
    STY XDEST+2
    STA XDEST+3
    LDX #XDEST-VWORK
    JSR SCALXY
MOVSPR_SET_POSITION:
    LDA Z_P_TEMP_1
    TAX
    ASL
    TAY
    LDA XDEST+2
    ASL NUMCNT
    BCC MOVSPR_STORE_Y
    CLC
    BPL MOVSPR_ADD_Y
    EOR #$FF
    SEC
MOVSPR_ADD_Y:
    ADC VIC_SAVE+1,Y
MOVSPR_STORE_Y:
    SEI
    STA VIC_SAVE+1,Y
    LDA XDEST
    ASL NUMCNT
    BPL MOVSPR_ABSOLUTE_X
    CLC
    ADC VIC_SAVE,Y
    STA VIC_SAVE,Y
    BCS MOVSPR_RELATIVE_X_MSB
    INC XDEST+1
MOVSPR_RELATIVE_X_MSB:
    LDA VIC_SAVE+16
    JMP MOVSPR_FIX_X_MSB
MOVSPR_ABSOLUTE_X:
    STA VIC_SAVE,Y
    LDA VIC_SAVE+16
    ORA SBITS,X
MOVSPR_FIX_X_MSB:
    LSR XDEST+1
    BCS MOVSPR_STORE_X_MSB
    EOR SBITS,X
MOVSPR_STORE_X_MSB:
    STA VIC_SAVE+16
    CLI
    RTS

;; Reads one MOVSPR coordinate: consumes the separator in front of it (comma, ; or #), notes whether the value is
;; relative, and evaluates it as a signed 16-bit number. Two flag bits are rotated into NUMCNT (old bit 7 moves to bit
;; 6): after the second call bit 6 clear means a comma separator, with bit 7 = relative; bit 6 set with bit 7 set
;; means ; (angular), with bit 7 clear means # (speed). Any other separator is a SYNTAX ERROR.
;; Out: Y = low byte, A = high byte of the value, NUMCNT = flags as above
SPRCOR:
    JSR CHKCOM_1
    ROR NUMCNT
    BPL SPRCOR_AFTER_COMMA
    CMP #';'
    BEQ SPRCOR_SET_FLAG
    CMP #'#'
    BEQ SPRCOR_ABSOLUTE
    JMP SNERR
SPRCOR_AFTER_COMMA:
    JSR CHRGOT
    CMP #PLUSTK
    BEQ SPRCOR_SET_FLAG
    CMP #MINUTK
    BEQ SPRCOR_SET_FLAG
SPRCOR_ABSOLUTE:
    CLC
SPRCOR_SET_FLAG:
    ROR NUMCNT

;; Tail of SPRCOR that evaluates a numeric expression and converts it with GETSAD to a signed 16-bit value (any value
;; of magnitude below 65536 accepted). In -04 CORDSB (the graphics commands' coordinate reader) also calls it. In -02
;; CORDSB used GETWRD instead, so negative relative coordinates in LOCATE, DRAW, PAINT, BOX, CIRCLE, GSHAPE and SSHAPE
;; gave ILLEGAL QUANTITY (release note 15); MOVSPR already worked.
;; Out: Y = low byte, A = high byte, POKER = same
CORDSB_PATCH:
    JSR FRMNUM
    JMP GETSAD

;; Looks at the current text character and, unless it ends the statement, steps past it whatever it is.
;; Out: A = the character, carry clear = it was a comma, carry set and zero set = end of statement (nothing consumed),
;; carry set and zero clear = some other character
CHKCOM_1:
    JSR CHRGOT
    BEQ CHKCOM_1_DONE
    CMP #','
    CLC
    BEQ CHKCOM_1_SKIP
    SEC
CHKCOM_1_SKIP:
    PHP
    PHA
    JSR CHRGET
    PLA
    PLP
CHKCOM_1_DONE:
    RTS

;; Offsets 0, 11, 22, ... 77 of each sprite's 11-byte motion record in SPRITE_DATA. Also used by the BASIC IRQ and by
;; STOP_SPRITES.
SPROFF:
    .byte 0,11,22,33,44,55,66,77

; Implements PLAY string: evaluates the string and feeds its characters one at a time (read from bank 1) to
; PLAY_ONE_CHARACTER. The dot and sharp/flat flags are cleared first; voice, octave, length, envelope and volume
; settings carry over between PLAY statements.
PLAY:
    JSR FRMSTR
    STA SW_ROM_RAM0
    STA Z_P_TEMP_1
    JSR CLEAR_PLAY_FLAGS
    STA HULP
PLAY_NEXT_CHAR:
    LDY HULP
    CPY Z_P_TEMP_1
    BEQ PLAY_DONE
    JSR INDIN1_RAM1
    STA SW_ROM_RAM0
    JSR PLAY_ONE_CHARACTER
    INC HULP
    BNE PLAY_NEXT_CHAR
PLAY_DONE:
    RTS

;; Interprets one PLAY character: space is ignored, A-G play a note, W H Q I S set the note length, R rests, . dots
;; the next note, V O T X U M are commands, # and $ make the next note sharp or flat, and a digit supplies the value
;; for the pending V, O, T, X or U command. A digit with no command pending is taken as a volume (U). Any other
;; character is ILLEGAL QUANTITY.
;; In: A = character
PLAY_ONE_CHARACTER:
    CMP #' '
    BNE PLAY_CHAR_NOT_SPACE
    RTS
PLAY_CHAR_NOT_SPACE:
    CMP #'A'
    BCC PLAY_CHAR_TRY_LENGTH
    CMP #'H'
    BCS PLAY_CHAR_TRY_LENGTH
    JMP PLAY_NOTE
PLAY_CHAR_TRY_LENGTH:
    LDX #4
PLAY_CHAR_LENGTH_LOOP:
    CMP NOTES,X
    BNE PLAY_CHAR_LENGTH_NEXT
    JMP SET_NOTE_LENGTH
PLAY_CHAR_LENGTH_NEXT:
    DEX
    BPL PLAY_CHAR_LENGTH_LOOP
    CMP #'R'
    BNE PLAY_CHAR_TRY_DOT
    JMP PLAY_REST
PLAY_CHAR_TRY_DOT:
    CMP #'.'
    BNE PLAY_CHAR_TRY_COMMAND
    JMP PLAY_DOT
PLAY_CHAR_TRY_COMMAND:
    LDX #5
PLAY_CHAR_COMMAND_LOOP:
    CMP MUTABL,X
    BNE PLAY_CHAR_COMMAND_NEXT
    JMP PLAY_COMMAND
PLAY_CHAR_COMMAND_NEXT:
    DEX
    BPL PLAY_CHAR_COMMAND_LOOP
    CMP #'#'
    BNE PLAY_CHAR_TRY_FLAT
    JMP PLAY_SHARP
PLAY_CHAR_TRY_FLAT:
    CMP #'$'
    BNE PLAY_CHAR_TRY_DIGIT
    JMP PLAY_FLAT
PLAY_CHAR_TRY_DIGIT:
    SEC
    SBC #'0'
    CMP #10
    BCC PLAY_CHAR_DIGIT
    JMP PLAY_BAD_VALUE
PLAY_CHAR_DIGIT:
    ASL FLAG
    BCS SET_VOICE
    ASL FLAG
    BCS SET_OCTAVE
    ASL FLAG
    BCS SET_ENVELOPE
    ASL FLAG
    BCC SET_VOLUME

;; Digit handler for PLAY's X command: X1 routes the current voice through the filter and X0 takes it out. Waits until
;; the voice has finished its note, then writes all four filter registers ($D415-$D418) from the FILTERS shadow, which
;; also makes the latest FILTER statement settings take effect (FILTERS+3 is copied to FILTERS+4). Values above 1 are
;; ILLEGAL QUANTITY.
;; In: A = digit value 0-9
SET_FILTER:
    CMP #2
    BCC SET_FILTER_OK
    JMP PLAY_BAD_VALUE
SET_FILTER_OK:
    LSR
    LDY VOICE
    LDX TIMES2,Y
SET_FILTER_WAIT_VOICE:
    LDA VOICES+1,X
    BPL SET_FILTER_WAIT_VOICE
    LDA SBITS,Y
    ORA FILTERS+2
    BCS SET_FILTER_SAVE_ROUTING
    EOR SBITS,Y
SET_FILTER_SAVE_ROUTING:
    STA FILTERS+2
    LDA FILTERS+3
    STA FILTERS+4
    LDX #3
SET_FILTER_TO_SID:
    LDA FILTERS,X
    JSR PUT_IO_IN_MAP
    STA SID+21,X
    DEX
    BPL SET_FILTER_TO_SID
    BMI CLEAR_FLAG

;; Digit handler for PLAY's V command: selects voice 1-3 (stored as 0-2 in VOICE).
;; In: A = digit value 0-9
SET_VOICE:
    TAX
    DEX
    CPX #3
    BCS PLAY_BAD_VALUE
    STX VOICE
    BCC CLEAR_FLAG

;; Digit handler for PLAY's O command: sets OCTAVE to 0-6.
;; In: A = digit value 0-9
SET_OCTAVE:
    CMP #7
    BCS PLAY_BAD_VALUE
    STA OCTAVE
    BCC CLEAR_FLAG

;; Digit handler for PLAY's T command: loads envelope 0-9 into the current voice.
;; In: A = envelope number 0-9
SET_ENVELOPE:
    TAX

;; Programs the current voice with envelope X from the RAM tables: waveform into WAVE0 (used when the note is gated),
;; attack/decay, sustain/release and pulse width straight into the SID. Also called by INIT_VOICES at reset. Ends
;; through CLEAR_FLAG.
;; In: X = envelope number 0-9, VOICE = voice 0-2
;; Out: A = 0, FLAG = 0
SET_ENVELOPE_1:
    JSR PUT_IO_IN_MAP
    LDY VOICE
    LDA WAVTAB,X
    STA WAVE0,Y
    LDA OFFTAB,Y
    TAY
    LDA ATKTAB,X
    STA SID+5,Y
    LDA SUSTAB,X
    STA SID+6,Y
    LDA PULSLW,X
    STA SID+2,Y
    LDA PULSHI,X
    STA SID+3,Y
    JMP CLEAR_FLAG

;; Digit handler for PLAY's U command (and for a bare digit): converts 0-9 to a SID volume 0-15 through VOLTAB and
;; stores it in FILTERS+3 and, merged with the high nibble (filter bits) of FILTERS+4, in $D418; FILTERS+4 itself is
;; not written.
;; In: A = digit value 0-9
SET_VOLUME:
    TAX
    LDA FILTERS+3
    AND #$F0
    ORA VOLTAB,X
    STA FILTERS+3
    LDA FILTERS+4
    AND #$F0
    ORA VOLTAB,X
    JSR PUT_IO_IN_MAP
    STA SID+24

;; Clears FLAG so the next digit is not taken for a pending PLAY command.
;; Out: A = 0
CLEAR_FLAG:
    LDA #0
    STA FLAG
    RTS

;; Clears the pending PLAY command and exits with ILLEGAL QUANTITY.
PLAY_BAD_VALUE:
    JSR CLEAR_FLAG
    JMP FCERR

;; Handles . in PLAY: makes the next note or rest last one and a half times its length.
;; In: A = '.' (any non-zero value)
PLAY_DOT:
    STA DNOTE
    RTS

;; Handles W, H, Q, I and S in PLAY: sets NTIME to the whole-note length BEATS halved X times.
;; In: X = index into NOTES (0 = whole ... 4 = sixteenth)
SET_NOTE_LENGTH:
    LDY #<BEATS
    STY NTIME
    LDY #>BEATS
    STY NTIME+1
SET_NOTE_LENGTH_HALVE:
    DEX
    BMI SET_NOTE_LENGTH_DONE
    LSR NTIME+1
    ROR NTIME
    JMP SET_NOTE_LENGTH_HALVE
SET_NOTE_LENGTH_DONE:
    RTS

;; Handles A-G in PLAY: looks up the semitone through SCALEN, applies the sharp or flat (moving to the next octave
;; when it wraps past B or below C), fetches the top-octave frequency and halves it 6 - OCTAVE times, then starts the
;; note through PLAY_REST_1. B sharp in octave 6 has no higher octave to go to and plays C of octave 6 instead. In -04
;; the high byte comes from PLAY_PAL, which picks the NTSC or PAL table; -02 read SCALEH directly and had only one
;; table (release note 7).
;; In: A = note letter 'A'-'G'
PLAY_NOTE:
    SEC
    SBC #'A'
    TAX
    LDA SCALEN,X
    TAX
    LDA #6
    SEC
    SBC OCTAVE
    TAY
    TXA
    CLC
    ADC SHARP
    BPL PLAY_NOTE_CHECK_WRAP
    LDA #11
    INY
PLAY_NOTE_CHECK_WRAP:
    CMP #12
    BCC PLAY_NOTE_LOOKUP
    LDA #0
    DEY
PLAY_NOTE_LOOKUP:
    TAX
    LDA SCALEL,X
    STA PITCH
.if REVISION = 2
    LDA SCALEH,X
.else
    JSR PLAY_PAL
.endif
PLAY_NOTE_OCTAVE_SHIFT:
    DEY
    BMI PLAY_REST_1
    LSR
    ROR PITCH
    JMP PLAY_NOTE_OCTAVE_SHIFT

;; Handles V, O, T, X and U in PLAY by setting FLAG to the bit that tells the next digit which command it belongs to,
;; and M (measure) by waiting until all three voices have finished their notes.
;; In: A = character, X = its index in MUTABL
PLAY_COMMAND:
    CMP #'M'
    BEQ PLAY_MEASURE
    LDA RBITS,X
    STA FLAG
    RTS
PLAY_MEASURE:
    LDY #5
PLAY_MEASURE_WAIT:
    LDA VOICES,Y
    BPL PLAY_MEASURE_WAIT
    DEY
    DEY
    BPL PLAY_MEASURE_WAIT
    RTS

;; Handles # in PLAY: raises the next note by a semitone.
PLAY_SHARP:
    LDA #1
    .byte $2C

;; Handles $ in PLAY: lowers the next note by a semitone.
PLAY_FLAT:
    LDA #$FF
    STA SHARP
    RTS

;; Entry from PLAY_NOTE: stores the pitch high byte and plays a note on the current voice via the PLAY_REST code.
;; In: A = pitch high byte, PITCH = pitch low byte
PLAY_REST_1:
    STA PITCH+1
    LDA #0
    .byte $2C

;; Handles R in PLAY, and the common tail for notes: waits until the current voice's previous note has run out, loads
;; its duration counter with NTIME (times 1.5 when dotted), and for a note writes the frequency to the SID and
;; retriggers the gate with the voice's waveform. Clears the sharp and dot flags afterwards.
PLAY_REST:
    LDA #$FF
    PHA
    LDX VOICE
    LDY TIMES2,X
PLAY_REST_WAIT_VOICE:
    LDA VOICES+1,Y
    BPL PLAY_REST_WAIT_VOICE
    LDA NTIME
    STA VOICES,Y
    LDA NTIME+1
    STA VOICES+1,Y
    LDA DNOTE
    BEQ PLAY_REST_START
    LDA NTIME+1
    LSR
    PHA
    LDA NTIME
    ROR
    CLC
    ADC VOICES,Y
    STA VOICES,Y
    PLA
    ADC VOICES+1,Y
    STA VOICES+1,Y
PLAY_REST_START:
    PLA
    BMI CLEAR_PLAY_FLAGS
    JSR PUT_IO_IN_MAP
    LDY OFFTAB,X
    LDA PITCH
    STA SID,Y
    LDA PITCH+1
    STA SID+1,Y
    LDA #$08
    STA SID+4,Y
    LDA WAVE0,X
    STA SID+4,Y

;; Clears the sharp/flat and dot flags.
;; Out: A = 0
CLEAR_PLAY_FLAGS:
    LDA #0
    STA SHARP
    STA DNOTE
    RTS

;; Implements TEMPO n (1-255): sets TEMPO_RATE, the amount the IRQ subtracts from the PLAY duration counters each
;; jiffy. 0 is ILLEGAL QUANTITY.
TEMPO:
    JSR GETBYT
    TXA
    BEQ TEMPO_ERROR
    STX TEMPO_RATE
    RTS
TEMPO_ERROR:
    JMP FCERR

;; Voice number times 2 (0, 2, 4): index into the two-byte VOICES duration counters.
TIMES2:
    .byte 0,2,4

;; The PLAY note-length letters W H Q I S, whole to sixteenth.
NOTES:
    .byte "WHQIS"

;; The PLAY command letters V O T X U M. The index of V-U selects the FLAG bit from RBITS.
MUTABL:
    .byte "VOTXUM"

;; Semitone number (C = 0) of the notes A-G, indexed by letter - 'A'.
SCALEN:
    .byte 9,11,0,2,4,5,7

;; Low bytes of the NTSC SID frequencies of C to B in octave 6. -02 had different values throughout SCALEL and SCALEH:
;; its tuning was not at concert pitch (its A works out near 2000 Hz instead of 1760 Hz on NTSC), and there was no PAL
;; table (release note 7).
SCALEL:
.if REVISION = 2
    .byte $2F,$B6,$83,$99,$FC,$B1
    .byte $BD,$25,$EF,$20,$BE,$D1

;; High bytes of the NTSC SID frequencies of C to B in octave 6 (see SCALEL). In -04 the PAL equivalents are SCALELP
;; and SCALEHP, chosen by PLAY_PAL.
SCALEH:
    .byte $4C,$50,$55,$5A,$5F,$65
    .byte $6B,$72,$78,$80,$87,$8F
.else
    .byte $0F,$0C,$45,$BF,$7D,$83
    .byte $D6,$79,$73,$C7,$7C,$97

;; High bytes of the NTSC SID frequencies of C to B in octave 6 (see SCALEL). In -04 the PAL equivalents are SCALELP
;; and SCALEHP, chosen by PLAY_PAL.
SCALEH:
    .byte $43,$47,$4B,$4F,$54,$59
    .byte $5E,$64,$6A,$70,$77,$7E
.endif

;; Default attack/decay values of the ten PLAY envelopes (0 piano, 1 accordion, 2 calliope, 3 drum, 4 flute, 5 guitar,
;; 6 harpsichord, 7 organ, 8 trumpet, 9 xylophone). INIT_VOICES copies ATKMUS, SUSMUS and WAVMUS together, 30 bytes,
;; into ATKTAB, SUSTAB and WAVTAB.
ATKMUS:
    .byte $09,$C0,$00,$05,$94,$09,$09,$09,$89,$09

;; Default sustain/release values of the ten PLAY envelopes.
SUSMUS:
    .byte $00,$C0,$F0,$50,$40,$21,$00,$90,$41,$00

;; Default SID control values (waveform plus gate bit) of the ten PLAY envelopes.
WAVMUS:
    .byte $41,$21,$11,$81,$11,$21,$41,$41,$41,$11

;; Default pulse-width high bytes of the ten PLAY envelopes, copied to PULSHI at reset. There is no low-byte table;
;; PULSLW is not set here.
PWHMUS:
    .byte $06,$00,$00,$00,$00,$00,$02,$08,$02,$00

;; SID register offset (0, 7, 14) of each voice. Also used by the SOUND IRQ code.
OFFTAB:
    .byte 0,7,14

;; Maps the PLAY volume digits 0-9 to SID volumes 0-15.
VOLTAB:
    .byte 0,1,3,5,7,8,10,12,14,15

;; Implements FILTER [freq] [,lowpass [,bandpass [,highpass [,resonance]]]]: frequency 0-2047, pass flags 0 or 1,
;; resonance 0-15; omitted values keep their old setting. Only the FILTERS shadow is changed; nothing reaches the SID
;; until a PLAY X command writes it.
;; In: A = first character after the keyword
FILTER:
    PHA
    LDY #3
FILTER_COPY_IN:
    LDA FILTERS,Y
    STA FLTSAV,Y
    DEY
    BPL FILTER_COPY_IN
    PLA
    CMP #','
    BEQ FILTER_GET_TYPES
    JSR GETWRD
    CMP #8
    BCS FILTER_ERROR
    STY FLTSAV
    STY FLTSAV+1
    LSR
    ROR FLTSAV+1
    LSR
    ROR FLTSAV+1
    LSR
    ROR FLTSAV+1
FILTER_GET_TYPES:
    LDA #$10
    STA FLTFLG
FILTER_TYPE_LOOP:
    JSR OPTBYT
    BCC FILTER_TYPE_NEXT
    CPX #1
    BCC FILTER_TYPE_SET
    BEQ FILTER_TYPE_SET
    JMP FCERR
FILTER_TYPE_SET:
    LDA FLTSAV+3
    ORA FLTFLG
    BCS FILTER_TYPE_STORE
    EOR FLTFLG
FILTER_TYPE_STORE:
    STA FLTSAV+3
FILTER_TYPE_NEXT:
    ASL FLTFLG
    BPL FILTER_TYPE_LOOP
    JSR OPTBYT
    BCC FILTER_STORE
    CPX #16
    BCS FILTER_ERROR
    TXA
    ASL
    ASL
    ASL
    ASL
    STA NIBBLE
    LDA FLTSAV+2
    AND #$0F
    ORA NIBBLE
    STA FLTSAV+2
FILTER_STORE:
    LDY #3
FILTER_COPY_OUT:
    LDA FLTSAV,Y
    STA FILTERS,Y
    DEY
    BPL FILTER_COPY_OUT
    RTS
FILTER_ERROR:
    JMP FCERR

;; Implements ENVELOPE n [,attack [,decay [,sustain [,release [,waveform [,pulse]]]]]] for envelope n = 0-9, editing
;; the RAM tables that PLAY's T command loads. Waveform 0-3 is triangle, sawtooth, pulse or noise and 4 is triangle
;; with ring modulation; above 4 is ILLEGAL QUANTITY. The rate values are not range-checked: only their low 4 bits are
;; used. The pulse width is stored only when the envelope's waveform (new or old) is pulse.
ENVELOPE:
    JSR GETBYT
    CPX #10
    BCC TONE10

;; ILLEGAL QUANTITY exit for ENVELOPE.
TONERR:
    JMP FCERR

;; ENVELOPE after the number check: copies the envelope's current values into TONVAL for editing.
TONE10:
    STX TONNUM
    LDA ATKTAB,X
    STA TONVAL
    LDA SUSTAB,X
    STA TONVAL+1
    LDA WAVTAB,X
    STA TONVAL+2
    LDX #0

;; ENVELOPE loop over the two register pairs: reads the upper-nibble value (attack, then sustain).
TONE20:
    STX PARCNT
    JSR OPTBYT
    BCC TONE30
    TXA
    ASL
    ASL
    ASL
    ASL
    STA NIBBLE
    LDX PARCNT
    LDA TONVAL,X
    AND #$0F
    ORA NIBBLE
    STA TONVAL,X

;; ENVELOPE: reads the lower-nibble value (decay, then release).
TONE30:
    JSR OPTBYT
    BCC TONE40
    TXA
    AND #$0F
    STA NIBBLE
    LDX PARCNT
    LDA TONVAL,X
    AND #$F0
    ORA NIBBLE
    STA TONVAL,X

;; ENVELOPE: steps to the second register pair, then reads the waveform.
TONE40:
    LDX PARCNT
    INX
    CPX #1
    BEQ TONE20
    JSR OPTBYT
    BCC TONE90
    LDA #$15
    CPX #4
    BEQ TONE80
    BCS TONERR
    LDA SBITS+4,X
    ORA #1

;; ENVELOPE: stores the chosen waveform control value.
TONE80:
    STA TONVAL+2

;; ENVELOPE: reads the optional pulse width.
TONE90:
    JSR OPTWRD
    BCC TON110
    TAX
    LDA TONVAL+2
    AND #$40
    BEQ TON110
    TXA
    LDX TONNUM
    STA PULSHI,X
    TYA
    STA PULSLW,X

;; ENVELOPE: writes the edited values back to ATKTAB, SUSTAB and WAVTAB.
TON110:
    LDX TONNUM
    LDA TONVAL
    STA ATKTAB,X
    LDA TONVAL+1
    STA SUSTAB,X
    LDA TONVAL+2
    STA WAVTAB,X
    RTS

;; Implements COLLISION type [,line]: type 1 is sprite-sprite, 2 sprite-background, 3 light pen. With a line number it
;; records the line and enables the interrupt bit in INTVAL so the BASIC IRQ arranges a GOSUB to it; without one it
;; disables that type.
COLLISION:
    JSR GETBYT
    DEX
    CPX #3
    BCS COLLISION_ERROR
    STX COLTYP
    JSR OPTWRD
    PHP
    LDX COLTYP
    STA INT_ADR_HI,X
    TYA
    STA INT_ADR_LO,X
    LDA INTVAL
    ORA SBITS,X
    PLP
    BCS COLLISION_STORE
    EOR SBITS,X
COLLISION_STORE:
    STA INTVAL
    RTS
COLLISION_ERROR:
    JMP FCERR

;; Implements SPRCOLOR [mc1] [,mc2]: sets the shared sprite multicolor registers $D025 and $D026 to colors 1-16.
;; In: A = first character after the keyword
SPRCOLOR:
    CMP #','
    BEQ SPRCOLOR_SECOND
    JSR GETBYT
    DEX
    CPX #16
    BCS SPRCOLOR_ERROR
    JSR PUT_IO_IN_MAP
    STX VIC+37
SPRCOLOR_SECOND:
    JSR OPTBYT
    BCC SPRCOLOR_DONE
    DEX
    CPX #16
    BCS SPRCOLOR_ERROR
    JSR PUT_IO_IN_MAP
    STX VIC+38
SPRCOLOR_DONE:
    RTS
SPRCOLOR_ERROR:
    JMP FCERR

;; Implements WIDTH n: n = 1 draws single-width lines, 2 double-width; stored as 0 or 1 in WIDTH.
SET_WIDTH:
    JSR GETBYT
    DEX
    CPX #2
    BCS SET_WIDTH_ERROR
    STX WIDTH
    RTS
SET_WIDTH_ERROR:
    JMP FCERR

;; Implements VOL n (0-15): stores the volume in both FILTERS copies, so PLAY keeps it, and in SID register $D418. The
;; filter mode bits written with it come from FILTERS+4, so a pending FILTER change is not applied.
;; Also: VOL (M128)
VOLUME:
    JSR GETBYT
    CPX #16
    BCS VOLUME_ERROR
    STX Z_P_TEMP_1
    LDA FILTERS+3
    AND #$F0
    ORA Z_P_TEMP_1
    STA FILTERS+3
    LDA FILTERS+4
    AND #$F0
    ORA Z_P_TEMP_1
    STA FILTERS+4
    JSR PUT_IO_IN_MAP
    STA SID+24
    RTS
VOLUME_ERROR:
    JMP FCERR

;; Implements SOUND voice, freq, duration [,direction [,minimum [,step [,waveform [,pulse]]]]]. Duration is 0-32767
;; jiffies; direction 0 sweeps up, 1 down, 2 oscillates; waveform 0-3 (default 2, pulse); pulse 0-4095 (default 2048).
;; It waits until PLAY and any earlier SOUND are done with the voice, copies the sweep parameters into the per-voice
;; tables the IRQ uses, programs the SID voice and starts its timer. A duration of 0 skips the setup and only zeroes
;; the timer, so the IRQ silences the voice on its next pass.
SOUND:
    JSR GETBYT
    DEX
    CPX #3
    BCC SOUND_GET_FREQ
SOUND_ERROR:
    JMP FCERR
SOUND_GET_FREQ:
    STX SOUND_VOICE
    JSR COMWRD
    STY TEMP_MAX_LO
    STA TEMP_MAX_HI
    STY TEMP_FREQ_LO
    STA TEMP_FREQ_HI
    JSR COMWRD
    CMP #$80
    BCS SOUND_ERROR
    STY TEMP_TIME_LO
    STA TEMP_TIME_HI
    JSR OPTZER
    CPX #3
SOUND_ERROR_IF_CARRY:
    BCS SOUND_ERROR
    TXA
    STA TEMP_DIRECTION
    AND #1
    PHP
    JSR OPTWRD
    STY TEMP_MIN_LO
    STA TEMP_MIN_HI
    JSR OPTWRD
    PLP
    BEQ SOUND_SAVE_STEP
    PHA
    TYA
    EOR #$FF
    CLC
    ADC #1
    TAY
    PLA
    EOR #$FF
    ADC #0
SOUND_SAVE_STEP:
    STA TEMP_STEP_HI
    TYA
    STA TEMP_STEP_LO
    LDX #2
    JSR OPTBYT
    CPX #4
    BCS SOUND_ERROR_IF_CARRY
    LDA SBITS+4,X
    ORA #1
    STA TEMP_WAVEFORM
    JSR OPTWRD
    BCS SOUND_CHECK_PULSE
    LDA #8
    LDY #0
SOUND_CHECK_PULSE:
    CMP #16
    BCS SOUND_ERROR
    STY TEMP_PULSE_LO
    STA TEMP_PULSE_HI
    LDA TEMP_TIME_LO
    ORA TEMP_TIME_HI
    BEQ SOUND_SET_TIME
    LDX SOUND_VOICE
    TXA
    ASL
    TAY
SOUND_WAIT_PLAY:
    LDA VOICES+1,Y
    BPL SOUND_WAIT_PLAY
SOUND_WAIT_SOUND:
    LDA SOUND_TIME_HI,X
    BPL SOUND_WAIT_SOUND
    LDY #0
SOUND_COPY_PARAMS:
    LDA TEMP_MAX_LO,Y
    STA SOUND_MAX_LO,X
    INX
    INX
    INX
    INY
    CPY #9
    BNE SOUND_COPY_PARAMS
    LDX SOUND_VOICE
    LDY OFFTAB,X
    JSR PUT_IO_IN_MAP
    LDA #$08
    STA SID+4,Y
    LDA #0
    STA SID+5,Y
    LDA #$F0
    STA SID+6,Y
    LDX #0
SOUND_SET_SID:
    LDA TEMP_FREQ_LO,X
    STA SID,Y
    INY
    INX
    CPX #5
    BNE SOUND_SET_SID
SOUND_SET_TIME:
    LDX SOUND_VOICE
    LDY TEMP_TIME_LO
    LDA TEMP_TIME_HI
    SEI
    STA SOUND_TIME_HI,X
    TYA
    STA SOUND_TIME_LO,X
    CLI
    RTS

;; Implements WINDOW left, top, right, bottom [,clear]: checks the corners against the current screen (columns 0-39 or
;; 0-79, rows 0-24, right >= left, bottom >= top), sets them through the editor's _SET_WINDOW and then prints HOME, or
;; CLR when clear is 1.
WINDOW:
    JSR GETBYT
    CPX #40
    BIT _MODE
    BPL WINDOW_CHECK_LEFT
    CPX #80
WINDOW_CHECK_LEFT:
    BCS WINDOW_ERROR
    STX WINDOW_TEMP
    JSR COMBYT
    CPX #25
    BCS WINDOW_ERROR
    STX WINDOW_TEMP+1
    JSR COMBYT
    CPX #40
    BIT _MODE
    BPL WINDOW_CHECK_RIGHT
    CPX #80
WINDOW_CHECK_RIGHT:
    BCS WINDOW_ERROR
    STX WINDOW_TEMP+2
    CPX WINDOW_TEMP
    BCC WINDOW_ERROR
    JSR COMBYT
    CPX #25
    BCS WINDOW_ERROR
    STX WINDOW_TEMP+3
    CPX WINDOW_TEMP+1
    BCC WINDOW_ERROR
    JSR OPTZER
    CPX #2
    BCS WINDOW_ERROR
    TXA
    PHA
    LDX WINDOW_TEMP
    LDA WINDOW_TEMP+1
    CLC
    JSR _SET_WINDOW
    LDX WINDOW_TEMP+2
    LDA WINDOW_TEMP+3
    SEC
    JSR _SET_WINDOW
    LDX #19
    PLA
    BEQ WINDOW_PRINT_CODE
    LDX #147
WINDOW_PRINT_CODE:
    TXA
    JMP K_BSOUT
WINDOW_ERROR:
    JMP FCERR

;; Implements BOOT. With a file name it works like BLOAD and then calls the loaded file at its load address, in the
;; bank given with B or else the current BANK. Without one it calls the Kernal BOOT routine for the given drive and
;; unit. Load errors are reported through EREXIT.
BOOT:
    LDA #$E6
    LDX #$FC
    JSR DOSPRX
    LDA PARSTS
    LSR
    BCC BOOT_DISK
    JSR BLOAD_1
    BCS BOOT_ERROR
    LDX CURRENT_BANK
    LDA PARSTX
    LSR
    BCC BOOT_SET_BANK
    LDX DOSBNK
BOOT_SET_BANK:
    STX _BANK
    LDA _STARTING_ADDR
    STA _PCLO
    LDA _STARTING_ADDR+1
    STA _PCHI
    JMP _JJSR
BOOT_DISK:
    LDA DOSDS1
    ORA #'0'
    LDX DOSFA
    JSR PUT_IO_IN_MAP
    JSR _BOOT_CALL
    BCS BOOT_ERROR
    RTS
BOOT_ERROR:
    JMP EREXIT

;; Implements SPRDEF, the sprite editor. Sets up the bitmap screen, draws a 24 x 21 grid with a border, and then runs
;; the editor loop (DEFBEG). The grid cells are coloured through the bitmap's video matrix, so each cell shows a
;; pixel.
SPRDEF:
    JSR SETHIR
    JSR PUT_IO_IN_MAP
    LDA #$D0
    STA CHARACTER_ROM
    LDA #%00100000
    STA _GRAPHM
    JSR CLEAR_GRAPHICS
    LDY #$80
    STY XYSGN
    LDY #24
    LDA #' '
    LDX #0
SPRDEF_RIGHT_EDGE:
    JSR CHRDSP
    INX
    CPX #21
    BCC SPRDEF_RIGHT_EDGE
SPRDEF_BOTTOM_EDGE:
    JSR CHRDSP
    DEY
    BPL SPRDEF_BOTTOM_EDGE
    JSR PUT_IO_IN_MAP
    LDA _TEXT_COLOR
    PHA
    LDA VIC+33
    STA _TEXT_COLOR
    LDA #'+'
    LDX #0
    STX XYSGN
SPRDEF_GRID_ROW:
    LDY #0
SPRDEF_GRID_COLUMN:
    JSR CHRDSP
    INY
    CPY #24
    BCC SPRDEF_GRID_COLUMN
    INX
    CPX #21
    BCC SPRDEF_GRID_ROW
    PLA
    STA _TEXT_COLOR
    JSR DEF_CLEAR

;; SPRDEF: prompts for a sprite number. RETURN leaves the editor and restores the text screen. A key 1-8 selects the
;; sprite: shows it beside the grid at x = 264, y = 74, stops any MOVSPR motion, draws it in the grid and saves a copy
;; in SAVRAM for cancelling.
DEFBEG:
    LDY #2
    LDX #23
DEFBEG_PROMPT:
    LDA STLINE-2,Y
    BEQ DEFBEG_PROMPT_DONE
    JSR CHRDSP
    INY
    BNE DEFBEG_PROMPT
DEFBEG_PROMPT_DONE:
    JSR PUT_IO_IN_MAP
DEFBEG_GET_KEY:
    JSR _GETIN
    BEQ DEFBEG_GET_KEY
    CMP #$0D
    BNE DEFBEG_CHECK_NUMBER
    JSR CLEAR_GRAPHICS
    LDA #0
    STA _GRAPHM
    RTS
DEFBEG_CHECK_NUMBER:
    SEC
    SBC #$31
    STA SPRITE_NUMBER
    CMP #8
    BCS DEFBEG_GET_KEY
    TAX
    ASL
    TAY
    LDA SBITS,X
    STA BITMSK
    AND VIC+28
    BEQ DEFBEG_SET_MODE
    LDA #$80
DEFBEG_SET_MODE:
    STA DEFMOD
    LDA #8
    STA VIC_SAVE+0,Y
    LDA #74
    STA VIC_SAVE+1,Y
    LDA BITMSK
    ORA VIC_SAVE+16
    STA VIC_SAVE+16
    LDA BITMSK
    STA VIC+21
    LDX SPRITE_NUMBER
    LDY SPROFF,X
    LDA #0
    STA SPRITE_DATA,Y
    TXA
    LDY #15+2
    LDX #23
    CLC
    ADC #$31
    JSR CHRDSP
    JSR PUT_IO_IN_MAP
    LDA SPRITE_NUMBER
    LSR
    ROR
    ROR
    STA FORPNT
    LDY #>SPRITE_BASE
    BCC DEFBEG_SET_POINTER
    INY
DEFBEG_SET_POINTER:
    STY FORPNT+1
    JSR SHOW_SPRITE
    LDY #63
DEFBEG_SAVE_COPY:
    LDA (FORPNT),Y
    STA SAVRAM,Y
    DEY
    BPL DEFBEG_SAVE_COPY

;; SPRDEF: moves the cursor to the top-left cell (the HOME key).
DOHOME:
    LDX #0
    STX ROWCNT
    STX COLCNT

;; SPRDEF main loop: shows the cursor, waits for a key and dispatches it. CTRL and Commodore color keys set the sprite
;; color; the keys in CMDSTR run commands; anything else is ignored.
DFLOOP:
    JSR TOGCUR
DFLOOP_GET_KEY:
    JSR _GETIN
    BEQ DFLOOP_GET_KEY
    PHA
    JSR TOGCUR
    PLA
    LDX #COLEND-COLNUM

;; SPRDEF: searches COLNUM for a color key.
DLOOP1:
    CMP COLNUM-1,X
    BNE DLOOP1_NEXT
    DEX
    TXA
    LDX SPRITE_NUMBER
    STA VIC+39,X
    JSR SHOW_SPRITE
    BCS DFLOOP
DLOOP1_NEXT:
    DEX
    BNE DLOOP1
    LDX #CMDEND-CMDSTR-1
DLOOP1_COMMAND_LOOP:
    CMP CMDSTR,X
    BEQ DLOOP1_DISPATCH
    DEX
    BPL DLOOP1_COMMAND_LOOP
    BMI DFLOOP
DLOOP1_DISPATCH:
    TXA
    TAY
    ASL
    TAX
    LDA DEFJMP,X
    PHA
    LDA DEFJMP+1,X
    PHA
    RTS

;; SPRDEF keys 1-4: sets the pixel (pair) under the cursor to background, multicolor 1, sprite color or multicolor 2
;; (in hi-res mode 1 clears and 2-4 set), then advances the cursor unless auto-advance is off.
;; In: Y = key index 0-3
DEF040:
    TYA
    STA VTEMP2
    JSR COLBYT
    PHA
    LDY COLCNT
    LDX ROWCNT
    JSR GETVM
    PLA
    JSR SETCOL
    LDY COLCNT
    TYA
    AND #7
    TAX
    TYA
    LSR
    LSR
    LSR
    CLC
    ADC ROWCNT
    ADC ROWCNT
    ADC ROWCNT
    TAY
    LDA (FORPNT),Y
    BIT DEFMOD
    BPL DEF044
    STA VTEMP1
    LDA RBITS,X
    ORA RBITS+1,X
    PHA
    ORA VTEMP1
    STA VTEMP1
    PLA
    LDX VTEMP2
    AND COLVAL,X
    EOR VTEMP1
    JMP DEF046

;; SPRDEF: sets or clears a single hi-res pixel.
DEF044:
    ORA RBITS,X
    ASL VTEMP2
    BNE DEF046
    EOR RBITS,X

;; SPRDEF: stores the changed sprite byte and handles auto-advance.
DEF046:
    STA (FORPNT),Y
    BIT DEFMOD
    BVC DEF110
    JMP DFLOOP

;; SPRDEF RUN/STOP: restores the sprite from SAVRAM and returns to the sprite-number prompt.
DEF050:
    LDY #63
DEF050_RESTORE:
    LDA SAVRAM,Y
    STA (FORPNT),Y
    DEY
    BPL DEF050_RESTORE

;; SPRDEF SHIFT+RETURN: keeps the edited sprite, turns sprites off and returns to the sprite-number prompt.
DEF060:
    LDA #0
    STA VIC+21
    JMP DEFBEG

;; SPRDEF M key: toggles multicolor mode for the sprite and redraws it.
DEF070:
    LDA DEFMOD
    EOR #$80
    STA DEFMOD
    JSR SHOW_SPRITE
    LDA COLCNT
    AND #$FE
    STA COLCNT
    LDY #28
    .byte $2C

;; SPRDEF Y key: toggles the sprite's Y expansion.
DEF080:
    LDY #23
    .byte $2C

;; SPRDEF X key: toggles the sprite's X expansion.
DEF090:
    LDY #29
    LDA VIC,Y
    LDX SPRITE_NUMBER
    EOR SBITS,X
    STA VIC,Y
    JMP DFLOOP

;; SPRDEF CLR key: erases the sprite and the grid and homes the cursor.
DEF100:
    LDY #63
    LDA #0

;; SPRDEF: loop that zeroes the sprite's 64 bytes.
DEF102:
    STA (FORPNT),Y
    DEY
    BPL DEF102
    JSR DEF_CLEAR
    JMP DOHOME

;; SPRDEF cursor right (two cells in multicolor mode); past the right edge moves to the next row.
DEF110:
    LDA #1
    .byte $2C

;; SPRDEF cursor left; past the left edge wraps to the end of the row above.
DEF120:
    LDA #$FF
    BIT DEFMOD
    BPL DEF120_ADD
    ASL
DEF120_ADD:
    CLC
    ADC COLCNT
    BMI DEF120_WRAP_LEFT
    CMP #24
    BCS DEF160
    STA COLCNT
    BCC DEF155
DEF120_WRAP_LEFT:
    LDX #23
    BIT DEFMOD
    BPL DEF120_SET_COLUMN
    DEX
DEF120_SET_COLUMN:
    STX COLCNT

;; SPRDEF cursor up.
DEF140:
    LDA #$FF
    .byte $2C

;; SPRDEF cursor down.
DEF130:
    LDA #1
    CLC
    ADC ROWCNT
    CMP #21
    BCS DEF155
    STA ROWCNT
    BCC DEF155

;; SPRDEF A key: toggles auto-advance (on when SPRDEF starts).
DEF150:
    LDA DEFMOD
    EOR #$40
    STA DEFMOD

;; SPRDEF: back to the key loop.
DEF155:
    JMP DFLOOP

;; SPRDEF RETURN: moves the cursor to the start of the next row.
DEF160:
    LDA #0
    STA COLCNT
    BEQ DEF130

;; SPRDEF C key: asks COPY FROM?, copies sprite 1-8 over the one being edited and redraws it; RETURN cancels. Then
;; wipes the prompt by zeroing $3E00-$3EFF of the bitmap (the first 32 columns of the bottom text row).
DEF_COPY:
    LDY #2
    LDX #24
DEF_COPY_PROMPT:
    LDA COPY_LINE-2,Y
    BEQ DEF_COPY_PROMPT_DONE
    JSR CHRDSP
    INY
    BNE DEF_COPY_PROMPT
DEF_COPY_PROMPT_DONE:
    JSR PUT_IO_IN_MAP
DEF_COPY_GET_KEY:
    JSR _GETIN
    BEQ DEF_COPY_GET_KEY
    CMP #$0D
    BEQ DEF_COPY_ERASE_PROMPT
    SEC
    SBC #$31
    CMP #8
    BCS DEF_COPY_GET_KEY
    LSR
    ROR
    ROR
    STA VTEMP1
    LDY #>SPRITE_BASE
    BCC DEF_COPY_SET_POINTER
    INY
DEF_COPY_SET_POINTER:
    STY VTEMP1+1
    LDY #63
DEF_COPY_LOOP:
    LDA (VTEMP1),Y
    STA (FORPNT),Y
    DEY
    BPL DEF_COPY_LOOP
    JSR SHOW_SPRITE
DEF_COPY_ERASE_PROMPT:
    LDA #0
    TAY
DEF_COPY_ERASE_LOOP:
    STA $3E00,Y
    DEY
    BNE DEF_COPY_ERASE_LOOP
    JMP DFLOOP
    .byte $FF,$FF,$FF

;; SPRDEF: draws the 63 bytes at FORPNT into the 24 x 21 grid, one cell per pixel (two per pixel pair in multicolor
;; mode). On exit: Carry set.
SHOW_SPRITE:
    LDX #0
    STX STRCNT
SHOW_SPRITE_ROW:
    STX LINCNT
    JSR GETVM
    LDY #0
SHOW_SPRITE_BYTE:
    LDX #8
    STY NUMCNT
    LDY STRCNT
    LDA (FORPNT),Y
    INC STRCNT
    LDY NUMCNT
SHOW_SPRITE_PIXEL:
    ASL
    BIT DEFMOD
    BPL SHOW_SPRITE_PLOT
    ROL
    DEX
SHOW_SPRITE_PLOT:
    PHA
    ROL
    JSR COLBYT
    JSR SETCOL
    INY
    PLA
    DEX
    BNE SHOW_SPRITE_PIXEL
    CPY #24
    BCC SHOW_SPRITE_BYTE
    LDX LINCNT
    INX
    CPX #21
    BCC SHOW_SPRITE_ROW
    RTS

;; SPRDEF: returns the video-matrix byte (same color in both nybbles) for a pixel value: in multicolor mode 0
;; background, 1 multicolor 1, 2 sprite color, 3 multicolor 2; in hi-res mode 0 gives the background and 1-3 the
;; sprite color.
;; In: A = pixel value in bits 0-1
;; Out: A = color byte
;; Keeps: X, Y
COLBYT:
    AND #3
    LSR
    ROR
    BEQ COLBYT_BACKGROUND
    BIT DEFMOD
    BPL COLBYT_SPRITE_COLOR
    LDA VIC+37
    BCC COLBYT_1
    LDA VIC+38
    BCS COLBYT_1
COLBYT_BACKGROUND:
    LDA VIC+33
    BCC COLBYT_1
COLBYT_SPRITE_COLOR:
    STX VTEMP1
    LDX SPRITE_NUMBER
    LDA VIC+39,X
    LDX VTEMP1

;; Copies the low nybble of A into the high nybble.
;; In: A = color
;; Out: A = color in both nybbles, VTEMP1 = color
;; Keeps: X, Y
COLBYT_1:
    AND #$0F
    STA VTEMP1
    ASL
    ASL
    ASL
    ASL
    ORA VTEMP1
    RTS

;; SPRDEF: stores a color byte at (GRAPNT),Y, and at the next cell too in multicolor mode, advancing Y past it.
;; In: A = color byte, Y = column
SETCOL:
    STA (GRAPNT),Y
    BIT DEFMOD
    BPL SETCOL_DONE
    INY
    STA (GRAPNT),Y
SETCOL_DONE:
    RTS

;; SPRDEF: shows or hides the cursor by inverting bit 7 of the cell (two cells in multicolor mode) at ROWCNT, COLCNT.
TOGCUR:
    LDX ROWCNT
    JSR GETVM
    LDY COLCNT
    BIT DEFMOD
    BPL MAKCR1
    JSR MAKCR1

;; SPRDEF: inverts bit 7 of the video-matrix byte at (GRAPNT),Y and advances Y.
MAKCR1:
    LDA (GRAPNT),Y
    EOR #$80
    STA (GRAPNT),Y
    INY
    RTS

;; SPRDEF prompt text COPY FROM?, zero-terminated.
COPY_LINE:
    .byte "COPY FROM?",0

;; SPRDEF prompt text SPRITE NUMBER?, zero-terminated.
STLINE:
    .byte "SPRITE NUMBER?  ",0

;; SPRDEF command keys, matched with DEFJMP: 1-4, RUN/STOP, SHIFT+RETURN, X, Y, M, cursor left, right, up, down, CLR,
;; HOME, A, RETURN, C.
CMDSTR:
    .byte "1234",$03,$8D,"XY"
    .byte "M",$9D,$1D,$91,$11
    .byte $93,$13,"A",CR,"C"

;; End of CMDSTR, used for its length.
CMDEND:

;; SPRDEF command addresses minus 1, high byte first, pushed for an RTS dispatch; one per CMDSTR key.
DEFJMP:
    .dbyt DEF040-1, DEF040-1, DEF040-1, DEF040-1
    .dbyt DEF050-1, DEF060-1
    .dbyt DEF090-1, DEF080-1, DEF070-1
    .dbyt DEF120-1, DEF110-1
    .dbyt DEF140-1, DEF130-1
    .dbyt DEF100-1, DOHOME-1
    .dbyt DEF150-1, DEF160-1
    .dbyt DEF_COPY-1

;; The 16 color-key codes (CTRL 1-8, Commodore 1-8) in color order; the matching index is the new sprite color.
COLNUM:
    .byte $90,$05,$1C,$9F
    .byte $9C,$1E,$1F,$9E
    .byte $81,$95,$96,$97
    .byte $98,$99,$9A,$9B

;; End of COLNUM, used for its length.
COLEND:

;; SPRDEF: points GRAPNT at row X of the bitmap video matrix at $1C00.
;; In: X = text row
;; Keeps: X, Y
GETVM:
    LDA _LDTB2,X
    STA GRAPNT
    LDA _LDTB1,X
    AND #3
    ORA #>COLOR_RAM_LO
    STA GRAPNT+1
    RTS

;; SPRDEF: fills the 24 x 21 grid area with the background color.
DEF_CLEAR:
    LDA VIC+33
    JSR COLBYT_1
    LDX #20
DEF_CLEAR_ROW:
    PHA
    JSR GETVM
    PLA
    LDY #23
DEF_CLEAR_COLUMN:
    STA (GRAPNT),Y
    DEY
    BPL DEF_CLEAR_COLUMN
    DEX
    BPL DEF_CLEAR_ROW
    RTS

;; Implements SPRSAV source, destination, where each side is a sprite number 1-8 or a string (the destination string
;; must be a variable). A sprite source is first turned into a 67-byte string: the 63 data bytes followed by an
;; SSHAPE-style size header (23, 0, 20, 0) so GSHAPE can draw it. A string source is copied into the sprite, at most
;; 63 bytes, from bank 1; a string destination gets the string through INPCOM.
SPRSAV:
    JSR SAVINP
    BCS SPRSAV_SOURCE_READY
    STA FORPNT
    STY FORPNT+1
    LDY #62
SPRSAV_COPY_SPRITE:
    LDA (FORPNT),Y
    STA SAVRAM,Y
    DEY
    BPL SPRSAV_COPY_SPRITE
    INY
    STY SAVRAM+64
    STY SAVRAM+66
    LDA #23
    STA SAVRAM+63
    LDA #20
    STA SAVRAM+65
    LDX #<SAVRAM
    LDY #>SAVRAM
    STX STRNG1
    STY STRNG1+1
    LDA #67
    JSR STRLIT_1
    JSR DESC_FREE
SPRSAV_SOURCE_READY:
    STX SAVSIZ
    STA SAVSIZ+1
    STY SAVSIZ+2
    JSR CHKCOM
    LDA TXTPTR
    STA SPRTMP_1
    LDA TXTPTR+1
    STA SPRTMP_2
    JSR SAVINP
    BCS SAVS50
    STA GRAPNT
    STY GRAPNT+1
    LDA SAVSIZ+1
    STA FORPNT
    LDA SAVSIZ+2
    STA FORPNT+1
    LDY #0
SPRSAV_TO_SPRITE:
    CPY SAVSIZ
    BEQ SPRSAV_DONE
    LDA #FORPNT
    JSR INDSUB_RAM1
    STA SW_ROM_RAM0
    STA (GRAPNT),Y
    INY
    CPY #63
    BNE SPRSAV_TO_SPRITE
SPRSAV_DONE:
    RTS

;; SPRSAV with a string destination: rereads the variable name and assigns the source string to it.
SAVS50:
    LDA SPRTMP_1
    STA TXTPTR
    LDA SPRTMP_2
    STA TXTPTR+1
    JSR PTRGET
    STA FORPNT
    STY FORPNT+1
    LDA #<SAVSIZ
    STA FACMO
    LDA #>SAVSIZ
    STA FACMO+1
    JMP INPCOM

;; Evaluates one SPRSAV argument.
;; Out: carry clear = sprite (A = low, Y = high byte of its 64-byte data block at SPRITE_BASE), carry set = string (as
;; DESC_FREE)
SAVINP:
    JSR FRMEVL
    BIT VALTYP
    BMI DESC_FREE
    JSR CONINT
    DEX
    CPX #8
    BCS SAVINP_ERROR
    TXA
    LSR
    ROR
    ROR
    LDY #>SPRITE_BASE
    BCC SAVINP_SPRITE
    INY
SAVINP_SPRITE:
    CLC
    RTS
SAVINP_ERROR:
    JMP FCERR

;; Releases the temporary string descriptor at FACMO and returns the string it describes.
;; Out: X = length, A = address low byte, Y = address high byte, carry set
DESC_FREE:
    LDA FACMO
    LDY FACMO+1
    JSR FRETMS
    LDY #0
    JSR INDFMO
    TAX
    INY
    JSR INDFMO
    PHA
    INY
    JSR INDFMO
    TAY
    PLA
    SEC
    RTS

;; Implements FAST: blanks the 40-column (VIC) screen and switches the processor to 2 MHz.
FAST:
    JSR PUT_IO_IN_MAP
    LDA VIC+17
    AND #$6F
    STA VIC+17
    LDA #1
    STA VIC+48
    RTS

;; Implements SLOW: switches the processor back to 1 MHz and unblanks the VIC screen.
SLOW:
    JSR PUT_IO_IN_MAP
    LDA #0
    STA VIC+48
    LDA VIC+17
    AND #$7F
    ORA #$10
    STA VIC+17
    RTS
