; retrocore: style=strict
;; The Ad Lib Music Synthesizer Card, for the IBM PC, the PC XT, the PC AT and the Tandy 1000
;;
;; A program that plays the card includes it as `<machines/ibmpc/adlib.inc>`. The card has Yamaha's YM3812, which makes
;; nine voices of two operators each, or six voices and five drums. A program writes the number of a register to
;; <ADLIB_ADDRESS>, waits for <ADLIB_ADDRESS_READS>, writes the register's value to <ADLIB_DATA>, and waits for
;; <ADLIB_DATA_READS>. The registers can't be read.
;;
;; A register of a voice is its first one's number and the voice, 0 to 8. A register of an operator is its first one's
;; number and the operator's offset. The offsets of voice 0 are 0 and 3, of voice 1 are 1 and 4, and of voice 2 are 2
;; and 5. Voices 3 to 5 have those and 8, and voices 6 to 8 those and 16. The first operator of a voice bends the
;; second, which is heard, unless <ADLIB_VOICE_MIX> has both heard.

.ifndef RC_ADLIB_INC

;; Set once a build has included this header, so its body is assembled once.
RC_ADLIB_INC = 1

.assert .defined(RC_MACHINE_IBMPC) || .defined(RC_MACHINE_TANDY1000), "adlib.inc is for the PC, AT and Tandy 1000."

; The ports.

;; The port that chooses the register that <ADLIB_DATA> writes. Reading it gives the status: <ADLIB_TIMER_1_DONE>,
;; <ADLIB_TIMER_2_DONE> and <ADLIB_TIMER_DONE>.
ADLIB_ADDRESS = $0388

;; The port that writes the register that <ADLIB_ADDRESS> chose.
ADLIB_DATA = $0389

;; How often a program reads <ADLIB_ADDRESS> after writing it, to give the chip the 3.4 microseconds it needs, as Ad
;; Lib's driver does.
ADLIB_ADDRESS_READS = 6

;; How often a program reads <ADLIB_ADDRESS> after writing <ADLIB_DATA>, to give the chip the 23.5 microseconds it
;; needs, as Ad Lib's driver does.
ADLIB_DATA_READS = 35

; The status.

;; Timer 2 has run out.
ADLIB_TIMER_2_DONE = $20

;; Timer 1 has run out.
ADLIB_TIMER_1_DONE = $40

;; Either timer has run out.
ADLIB_TIMER_DONE = $80

; The registers of the whole chip.

;; The register that lets <ADLIB_OPERATOR_WAVE> choose waves, with <ADLIB_WAVES_ON>. 0 leaves every wave a sine.
ADLIB_WAVES = $01

;; What lets <ADLIB_OPERATOR_WAVE> choose waves, written to <ADLIB_WAVES>.
ADLIB_WAVES_ON = $20

;; The register of what timer 1 counts from, up to 256, a count each 80 microseconds.
ADLIB_TIMER_1 = $02

;; The register of what timer 2 counts from, up to 256, a count each 320 microseconds.
ADLIB_TIMER_2 = $03

;; The register that starts and stops the timers: <ADLIB_START_1>, <ADLIB_START_2>, <ADLIB_MASK_2>, <ADLIB_MASK_1> or
;; <ADLIB_CLEAR_STATUS>.
ADLIB_TIMER_CONTROL = $04

;; Runs timer 1, in <ADLIB_TIMER_CONTROL>.
ADLIB_START_1 = $01

;; Runs timer 2, in <ADLIB_TIMER_CONTROL>.
ADLIB_START_2 = $02

;; Keeps timer 2 out of the status, in <ADLIB_TIMER_CONTROL>.
ADLIB_MASK_2 = $20

;; Keeps timer 1 out of the status, in <ADLIB_TIMER_CONTROL>.
ADLIB_MASK_1 = $40

;; Clears the status, written alone to <ADLIB_TIMER_CONTROL>, which then ignores the other bits.
ADLIB_CLEAR_STATUS = $80

;; The register of two modes: $80 for speech, in which timer 1 keys the voices, and $40 to have bit 8 of the frequency
;; number, and not its bit 9, help choose how fast the operators' sound rises and falls.
ADLIB_MODE = $08

;; The register that keys the drums, a bit for each: $01 the hi-hat, $02 the cymbal, $04 the tom-tom, $08 the snare drum
;; and $10 the bass drum. <ADLIB_DRUMS_ON> gives them voices 6 to 8. $40 makes vibrato deep and $80 tremolo.
ADLIB_DRUMS = $BD

;; What takes voices 6 to 8 for the drums, in <ADLIB_DRUMS>.
ADLIB_DRUMS_ON = $20

; The registers of an operator.

;; The first of the registers of the operators' pitch, its multiple of the voice's in the low four bits (0 is a half,
;; and 11, 13 and 14 are 10, 12 and 15), with $10 for a sound that rises and falls much faster at higher pitches, $20 to
;; hold the note until its key is let go, $40 for vibrato and $80 for tremolo.
ADLIB_OPERATOR_PITCH = $20

;; The first of the registers of the operators' level: how much quieter than the loudest in the low six bits, in steps
;; of 0.75 dB, and in the top two how much quieter at higher pitches.
ADLIB_OPERATOR_LEVEL = $40

;; The first of the registers of how fast the operators' sound rises, in the high four bits, and falls at first, in the
;; low four. 15 is the fastest and 0 never.
ADLIB_OPERATOR_ATTACK = $60

;; The first of the registers of how far the operators' sound falls at first, in the high four bits, 3 dB a step but
;; 93 dB for 15, and how fast it dies away, in the low four.
ADLIB_OPERATOR_SUSTAIN = $80

;; The first of the registers of the operators' waves: 0 the sine, 1 its upper half, 2 both halves turned up, and 3
;; rising quarters.
ADLIB_OPERATOR_WAVE = $E0

; The registers of a voice.

;; The first of the registers of the low eight bits of the voices' frequency numbers. A pitch in hertz is its number
;; times 49716, divided by 2 to the power of 20 less the octave.
ADLIB_VOICE_FREQUENCY = $A0

;; The first of the registers of the high two bits of the voices' frequency numbers, with the octave, 0 to 7, above them
;; and <ADLIB_KEY_ON>.
ADLIB_VOICE_KEY = $B0

;; Starts a note, in <ADLIB_VOICE_KEY>. Without it the note dies away.
ADLIB_KEY_ON = $20

;; The first of the registers of how the voices' operators work together: <ADLIB_VOICE_MIX>, and above it in three
;; bits how much the first operator bends itself.
ADLIB_VOICE_CONNECTION = $C0

;; Has both of a voice's operators heard side by side, in <ADLIB_VOICE_CONNECTION>, where otherwise the first bends the
;; second.
ADLIB_VOICE_MIX = $01

.endif
