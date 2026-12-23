; retrocore: style=strict
;; APPLE DESKTOP BUS TRANSCEIVER ROM (342S0440-B)
;;
;; The firmware of the Macintosh SE's PIC1654, which is between the VIA and the Apple Desktop Bus with the keyboard and
;; the mouse on it: 512 words of 12 bits, each two bytes here, low byte first. Pic1654.asm defines the instructions.
;;
;; The VIA says what it wants with two lines, the state (<BusState>), and a byte goes between the VIA's shift register
;; and the transceiver at each change of it. The first byte is a command, and the low 4 bits of one, with a device's
;; address above them, say what it does: 0 resets all devices, 1 empties a device's buffer, 8 to 11 send a device up to
;; 8 bytes (Listen) and 12 to 15 ask it for them (Talk). While the VIA leaves the state at <BusState::IDLE>, the
;; transceiver repeats the last Talk by itself every 10 ms or so, and interrupts when a device answers or asks for
;; service.
;;
;; On the bus, a bit is low for a part of its 100 microseconds and then high: for 65 of them low it is a 0, and for 35 a
;; 1. A command starts with a long low part, the attention, and a stop bit ends it. A device that wants to be asked
;; keeps the line low longer in a command's stop bit: a request for service.
;;
;; The times here count machine cycles, eight periods of 3.672 MHz: 2.18 microseconds. Every instruction takes one, and
;; two if it jumps or skips.
;;
;; The *Guide to the Macintosh Family Hardware* (GMFH) describes the bus and the state lines. No listing of the firmware
;; is at hand, so its names are this source's own.
;;
;; Maintained by hand. MacSeRomSourceTests check that it assembles byte-identically to the ROM.

.include "Pic1654.asm"

;; The state lines of the VIA, bits 0 and 1 of <PicFile::PORT_A>.
.enum BusState
    ;; A new command.
    COMMAND = 0
    ;; The first byte of the command's data, the third, and so on.
    EVEN = 1
    ;; The second byte of the command's data, the fourth, and so on.
    ODD = 2
    ;; Nothing more to do for the VIA.
    IDLE = 3
.endenum

;; The two bits of the state lines.
BUS_STATE_BITS = 3

;; What <PicFile::PORT_A> is set to for a low bus. Bit 2 drives the bus by way of a transistor, which inverts it.
BUS_LOW = $F7

;; What <PicFile::PORT_A> is set to for a bus that is left to its devices, and high without one.
BUS_HIGH = $FB

;; The bit of <PicFile::PORT_A> that reads the bus.
BUS_LINE_BIT = 3

;; The bit of <PicFile::PORT_B> that clocks the VIA's shift register, high between bytes.
VIA_CLOCK = $04

;; The bit of <PicFile::PORT_B> with the data to or from the VIA, high between bytes.
VIA_DATA = $08

;; The number of <VIA_DATA>'s bit.
VIA_DATA_BIT = 3

;; The bit of <PicFile::PORT_B> that interrupts the 68000, when it is low.
VIA_INTERRUPT = $10

;; The number of <VIA_INTERRUPT>'s bit.
VIA_INTERRUPT_BIT = 4

;; The transceiver's memory.
.enum BusFile
    ;; The state lines, as the main loop last found them changed: <BusState>.
    STATE = 8
    ;; The state that has been dealt with.
    DONE_STATE = 9
    ;; The command to send.
    COMMAND = 10
    ;; How many bytes there are to send.
    TO_SEND = 11
    ;; For a Listen how many bytes the VIA has given, and for a Talk how many are left to give the VIA.
    BYTES = 12
    ;; The byte that goes to the VIA or comes from it.
    BYTE = 13
    ;; The <BusFlag> bits, <BusFile::STATE> in bits 0 and 1 and the command's bits 2 and 3 above it.
    FLAGS = 15
    ;; Counts a delay.
    DELAY = 16
    ;; Counts bits, or how long a line takes.
    COUNT = 17
    ;; What <PicFile::PORT_B> is between bytes.
    PORT_B = 19
    ;; The last Talk, to repeat.
    TALK = 20
    ;; Counts the rounds of <BusFile::ROUNDS>.
    LONG_ROUNDS = 21
    ;; Counts the main loop's rounds.
    ROUNDS = 22
    ;; The <TalkFlag> bits.
    TALK_FLAGS = 23
    ;; A command's data, up to 8 bytes, to the end of the registers.
    BUFFER = 24
.endenum

;; The bits of <BusFile::FLAGS> over the state.
.enum BusFlag
    ;; The command is a Listen or a Talk.
    HAS_DATA = 3
    ;; A device asked for service.
    SERVICE = 4
    ;; No device answered, or the command has no answer.
    NO_ANSWER = 5
.endenum

;; The number of <BusFile::FLAGS>' bit that is set in the states <BusState::ODD> and <BusState::IDLE>.
STATE_HIGH_BIT = 1

;; The bits of <BusFile::TALK_FLAGS>.
.enum TalkFlag
    ;; <BusFile::TALK> has a command.
    KNOWN = 0
    ;; A Talk that the transceiver repeated by itself has something for the VIA: an answer or a request for service.
    ANSWERED = 1
    ;; The VIA has the command byte of that Talk, or was told of it by an interrupt when it sent a command.
    TOLD = 2
    ;; The command of the VIA's hasn't been sent yet.
    WAITING = 3
.endenum

;; How many rounds of the main loop <BusFile::ROUNDS> counts: about 4 ms.
ROUNDS = 115

;; How often <BusFile::ROUNDS> is counted before <BusFile::BYTE> goes to the VIA again: about 0.4 s, with the
;; Talks that are repeated meanwhile.
LONG_ROUNDS = 84

;; How often the end of a request for service, and the start of an answer, are looked for, 6 and 5
;; cycles apart.
LONGEST_WAIT = 26

;; What <Transceiver::Wait> gets for the attention, which with the instructions around it is 0.8 ms long.
ATTENTION_WAIT = 104

;; How many tests <Transceiver::ReadBit> has for the end of a bit's low part, 2 cycles apart.
HIGH_TESTS = 20

;; How many of <Transceiver::ReadBit>'s tests for the next low part return with a 0.
ZERO_TESTS = 22

;; How many of <Transceiver::ReadBit>'s tests for the next low part, after those, return with a 1.
ONE_TESTS = 14

;; Starts, at the reset, which ends up here from the ROM's last word.
;;
;; The main loop, from <Transceiver::NextRound> on, waits for a change of the state lines. While there is none it
;; repeats the last Talk.
.scope Transceiver
Start:
    movlw BUS_HIGH
    movwf PicFile::PORT_A
    movlw $FF
    movwf PicFile::PORT_B
    clrf PicFile::STATUS

    ; Clears the memory. The upper bits of <PicFile::SELECT> read as ones, so it counts up to 0 after the last register.
    movlw 7
    movwf PicFile::SELECT
ClearNext:
    clrf PicFile::INDIRECT
    incfsz PicFile::SELECT
    goto ClearNext
    movlw BusState::IDLE
    movwf BusFile::DONE_STATE
    movlw $FF
    movwf BusFile::PORT_B

;; Waits for the state lines to change.
NextRound:
    movf PicFile::PORT_A, TO_W
    xorwf BusFile::DONE_STATE, TO_W
    andlw BUS_STATE_BITS
    btfsc PicFile::STATUS, PicStatus::ZERO
    goto SameState
    movf PicFile::PORT_A, TO_W
    andlw BUS_STATE_BITS
    movwf BusFile::STATE
    movlw ROUNDS
    movwf BusFile::ROUNDS
    movlw LONG_ROUNDS
    movwf BusFile::LONG_ROUNDS
    movf BusFile::PORT_B, TO_W
    iorlw VIA_INTERRUPT | VIA_DATA | VIA_CLOCK
    movwf BusFile::PORT_B

    ; Goes by the command's bits 2 and 3 and the state.
    movf BusFile::FLAGS, TO_W
    andlw ~BUS_STATE_BITS & $FF
    iorwf BusFile::STATE, TO_W
    movwf BusFile::FLAGS
    andlw $0F
    addwf PicFile::PROGRAM_COUNTER

    ; The commands 0 to 3: the reset, and what empties a device's buffer.
    goto TakeCommand
    goto GiveFirstByte
    goto GiveByte
    goto EndState

    ; The commands 4 to 7, which don't exist.
    goto TakeCommand
    goto GiveFirstByte
    goto GiveByte
    goto EndState

    ; Listen.
    goto SendListen
    goto TakeByte
    goto TakeByte
    goto SendListen

    ; Talk.
    goto TakeCommand
    goto SendTalk
    goto GiveByte

    ; A Talk that the VIA didn't wait for is the one to repeat from now on.
    btfss BusFile::TALK_FLAGS, TalkFlag::WAITING
    goto EndState
    movf BusFile::COMMAND, TO_W
    movwf BusFile::TALK
    bsf BusFile::TALK_FLAGS, TalkFlag::KNOWN

;; Sets the interrupt line and leaves the bus high, now that a state has been dealt with.
EndState:
    movf BusFile::PORT_B, TO_W
    movwf PicFile::PORT_B

;; Leaves the bus high, now that a state has been dealt with.
KeepInterrupt:
    movlw BUS_HIGH
    movwf PicFile::PORT_A
    movf BusFile::STATE, TO_W
    movwf BusFile::DONE_STATE
    goto NextRound

SameState:
    decfsz BusFile::ROUNDS
    goto TellAnswer
    movlw ROUNDS
    movwf BusFile::ROUNDS
    decfsz BusFile::LONG_ROUNDS
    goto RepeatTalk

    ; The VIA gets the last byte again now and then.
    movlw LONG_ROUNDS
    movwf BusFile::LONG_ROUNDS
    call GiveToVia
    goto NextRound

; Every second time, repeats the last Talk, if the VIA leaves the bus alone and has had the last answer.
RepeatTalk:
    btfsc BusFile::LONG_ROUNDS, 0
    goto TellAnswer
    movf BusFile::STATE, TO_W
    xorlw BusState::IDLE
    btfss PicFile::STATUS, PicStatus::ZERO
    goto NextRound
    btfsc BusFile::TALK_FLAGS, TalkFlag::ANSWERED
    goto TellCommand
    btfss BusFile::TALK_FLAGS, TalkFlag::KNOWN
    goto NextRound
    movf BusFile::FLAGS, TO_W
    andlw $0F
    movwf BusFile::FLAGS
    movf BusFile::TALK, TO_W
    movwf BusFile::COMMAND
    goto SendCommand

; Once a device has answered, gives the VIA the command it answered to.
TellAnswer:
    movf BusFile::STATE, TO_W
    xorlw BusState::IDLE
    btfss PicFile::STATUS, PicStatus::ZERO
    goto NextRound
    btfss BusFile::TALK_FLAGS, TalkFlag::ANSWERED
    goto NextRound
TellCommand:
    btfsc BusFile::TALK_FLAGS, TalkFlag::TOLD
    goto NextRound
    movf BusFile::TALK, TO_W
    movwf BusFile::BYTE
    call GiveToVia
    bsf BusFile::TALK_FLAGS, TalkFlag::TOLD
    goto NextRound

;; Shifts a byte to the VIA, high bit first. The clock's rises have the VIA take the bits.
;; In: BusFile::BYTE = the byte, which stays
;; Out: BusFile::COUNT = 0
GiveToVia:
    movlw 8
    movwf BusFile::COUNT
    movf BusFile::PORT_B, TO_W
NextBitOut:
    andlw ~VIA_CLOCK & $FF
    movwf PicFile::PORT_B
    iorlw VIA_DATA
    btfss BusFile::BYTE, 7
    andlw ~VIA_DATA & $FF
    movwf PicFile::PORT_B
    rlf BusFile::BYTE
    iorlw VIA_CLOCK
    movwf PicFile::PORT_B
    decfsz BusFile::COUNT
    goto NextBitOut
    rlf BusFile::BYTE ; the ninth rotation, as the carry is a part of it
    iorlw VIA_DATA | VIA_CLOCK
    movwf PicFile::PORT_B
    retlw 0

;; Shifts a byte in from the VIA, high bit first.
;; Out: BusFile::BYTE = the byte, BusFile::COUNT = 0
TakeFromVia:
    movlw 8
    movwf BusFile::COUNT
    movf BusFile::PORT_B, TO_W
NextBitIn:
    andlw ~VIA_CLOCK & $FF
    movwf PicFile::PORT_B
    bcf PicFile::STATUS, PicStatus::CARRY
    nop
    iorlw VIA_DATA | VIA_CLOCK
    movwf PicFile::PORT_B
    btfsc PicFile::PORT_B, VIA_DATA_BIT
    bsf PicFile::STATUS, PicStatus::CARRY
    rlf BusFile::BYTE
    decfsz BusFile::COUNT
    goto NextBitIn
    retlw 0

;; Fills <BusFile::BUFFER> with ones.
;; Out: PicFile::SELECT = 0
ClearBuffer:
    movlw BusFile::BUFFER
    movwf PicFile::SELECT
    movlw $FF
NextOnes:
    movwf PicFile::INDIRECT
    incfsz PicFile::SELECT
    goto NextOnes
    goto Cleared
Cleared:
    retlw 0

;; Waits for 3 cycles for each that W has and 6 more, the call's among them. <WaitOneLonger> and <Wait> are 1 and 2
;; cycles shorter.
;; Out: BusFile::DELAY = 0
WaitTwoLonger:
    nop

;; Waits for 3 cycles for each that W has and 5 more, as <WaitTwoLonger> does.
;; Out: BusFile::DELAY = 0
WaitOneLonger:
    nop

;; Waits for 3 cycles for each that W has and 4 more, as <WaitTwoLonger> does.
;; Out: BusFile::DELAY = 0
Wait:
    movwf BusFile::DELAY
NextWait:
    decfsz BusFile::DELAY
    goto NextWait
Waited:
    retlw 0

;; Sends a start bit, a 1, and then bytes as <SendBytes> does.
;; In: PicFile::SELECT = the register with the first byte, BusFile::TO_SEND = how many
SendData:
    movlw BUS_LOW
    movwf PicFile::PORT_A
    movlw 3
    call WaitOneLonger
    movlw BUS_HIGH
    movwf PicFile::PORT_A
    movlw 7
    call Wait

;; Sends bytes on the bus, high bit first, and a stop bit. Leaves the bus high at the end of the stop bit's low part,
;; where a device that wants service goes on keeping it low.
;; In: PicFile::SELECT = the register with the first byte, BusFile::TO_SEND = how many
;; Out: PicFile::SELECT = the last register, whose byte is as it was
SendBytes:
    movlw 8
    movwf BusFile::COUNT

; A bit is low for 35 microseconds, and for a 0 goes on for 30 more.
NextBusBit:
    movlw BUS_LOW
    movwf PicFile::PORT_A
    movlw 2
    call Wait
    rlf PicFile::INDIRECT
    btfss PicFile::STATUS, PicStatus::CARRY
    goto SendZero
    movlw BUS_HIGH
    movwf PicFile::PORT_A
    movlw 2
    call WaitTwoLonger
EndBit:
    movlw BUS_HIGH
    movwf PicFile::PORT_A
    decfsz BusFile::COUNT
    goto EndHighPart

    ; The next byte. The ninth rotation puts the last one back, as the carry is a part of it. Setting bit 3 of the
    ; counter, which is 0, makes it 8.
    decfsz BusFile::TO_SEND
    goto NextByte
    goto SendStop
NextByte:
    rlf PicFile::INDIRECT
    bsf BusFile::COUNT, 3
    incf PicFile::SELECT
    call Waited
    goto NextBusBit
SendStop:
    movlw 1
    call Wait
    movlw BUS_LOW
    movwf PicFile::PORT_A
    movlw 8
    call Wait
    movlw BUS_HIGH
    movwf PicFile::PORT_A
    rlf PicFile::INDIRECT
    retlw 0
SendZero:
    movlw 2
    call Wait
    goto EndBit
EndHighPart:
    movlw 1
    call WaitOneLonger
    goto NextBusBit

;; Reads a bit from the bus, whose low part has just started, and waits for the next bit's low part. The longer the
;; low part takes, the nearer to the start of the second list of tests the high part begins, and the longer the line has
;; to stay high to get to the returns with a 1. So the bit is a 1 when the line is high for longer than it was low, by a
;; few tests.
;;
;; When the bus stays high, the answer is over, and the firmware runs on at <EndAnswer> without returning. A bus that
;; stays low is no answer. The bit comes back in W.
ReadBit:
    .repeat HIGH_TESTS, TEST
    btfsc PicFile::PORT_A, BUS_LINE_BIT
    goto WaitForLow + (HIGH_TESTS - 1 - TEST) * 4
    .endrepeat
    bsf BusFile::FLAGS, BusFlag::NO_ANSWER
    retlw 0
WaitForLow:
    .repeat ZERO_TESTS
    btfss PicFile::PORT_A, BUS_LINE_BIT
    retlw 0
    .endrepeat
    .repeat ONE_TESTS
    btfss PicFile::PORT_A, BUS_LINE_BIT
    retlw 1
    .endrepeat

;; Ends an answer. An answer of one byte counts as none, as the bus's devices send at least two.
;; In: PicFile::SELECT = after the last byte
EndAnswer:
    movf PicFile::SELECT, TO_W
    andlw $0F
    xorlw 8

;; Ends a Talk, and gives the VIA the first byte, or, when the transceiver repeated the Talk by itself, goes on to
;; <EndRepeat>. W has how many bytes the answer has.
GiveAnswer:
    movwf BusFile::BYTES
    xorlw 1
    btfsc PicFile::STATUS, PicStatus::ZERO
    bsf BusFile::FLAGS, BusFlag::NO_ANSWER
    movlw BusFile::BUFFER
    movwf PicFile::SELECT
    btfsc BusFile::FLAGS, STATE_HIGH_BIT
    goto EndRepeat
    goto GiveFirstByte

;; Takes a byte of a Listen's data from the VIA.
TakeByte:
    call TakeFromVia
    movf BusFile::BYTE, TO_W
    movwf PicFile::INDIRECT
    incf PicFile::SELECT
    incf BusFile::BYTES
    movlw $FF
    movwf BusFile::BYTE
    goto KeepInterrupt

;; Sends a Talk when the VIA wants its first byte, unless it has been sent, as one is that the transceiver repeated.
SendTalk:
    btfss BusFile::TALK_FLAGS, TalkFlag::WAITING
    goto GiveFirstByte
    movf BusFile::COMMAND, TO_W
    movwf BusFile::TALK
    bsf BusFile::TALK_FLAGS, TalkFlag::KNOWN
    goto SendCommand

;; Gives the VIA an answer's first byte, with an interrupt when there is no answer.
GiveFirstByte:
    btfsc BusFile::FLAGS, BusFlag::NO_ANSWER
    bcf BusFile::PORT_B, VIA_INTERRUPT_BIT
    bcf BusFile::FLAGS, BusFlag::NO_ANSWER
    movlw 1 << TalkFlag::KNOWN
    movwf BusFile::TALK_FLAGS
    goto GiveNextByte

;; Gives the VIA another byte, with an interrupt when a device asked for service, once, or when the byte is after the
;; answer's end.
GiveByte:
    btfsc BusFile::FLAGS, BusFlag::SERVICE
    bcf BusFile::PORT_B, VIA_INTERRUPT_BIT
    bcf BusFile::FLAGS, BusFlag::SERVICE
GiveNextByte:
    movf BusFile::BYTES
    btfsc PicFile::STATUS, PicStatus::ZERO
    bcf BusFile::PORT_B, VIA_INTERRUPT_BIT
    btfss PicFile::STATUS, PicStatus::ZERO
    decf BusFile::BYTES
    movf PicFile::INDIRECT, TO_W
    movwf BusFile::BYTE
    call GiveToVia
    incf PicFile::SELECT
    goto KeepInterrupt

;; Sends a Listen and its data, when the VIA has given all of it: at a new command or when it is done.
SendListen:
    bcf BusFile::TALK_FLAGS, TalkFlag::WAITING
    movlw BUS_LOW
    movwf PicFile::PORT_A
    nop
    movlw ATTENTION_WAIT + 14
    call Wait
    movlw BusFile::COMMAND
    movwf PicFile::SELECT
    movlw 1
    movwf BusFile::TO_SEND
    movlw BUS_HIGH
    movwf PicFile::PORT_A
    movlw 6
    call Wait
    nop
    call SendBytes

    ; A device that asks for service keeps the line low. Then comes the pause before the data.
    movlw LONGEST_WAIT
    movwf BusFile::DELAY
NextListenTest:
    btfsc PicFile::PORT_A, BUS_LINE_BIT
    goto ListenPause
    bsf BusFile::FLAGS, BusFlag::SERVICE
    decfsz BusFile::DELAY
    goto NextListenTest
ListenPause:
    movlw 17
    btfsc BusFile::FLAGS, BusFlag::SERVICE
    movlw 26
    call Wait
    movlw BusFile::BUFFER
    movwf PicFile::SELECT
    movf BusFile::BYTES, TO_W
    movwf BusFile::TO_SEND
    call SendData
    call ClearBuffer
    btfss BusFile::FLAGS, 0
    goto TakeCommand
    clrf BusFile::FLAGS
    movlw BusFile::BUFFER
    movwf PicFile::SELECT
    goto EndState

;; Takes a new command from the VIA. When a repeated Talk has something for the VIA, that goes first: the command is
;; taken in and dropped, and an interrupt tells the 68000, which has to send it again.
TakeCommand:
    btfss BusFile::TALK_FLAGS, TalkFlag::ANSWERED
    goto NewCommand
    bcf BusFile::PORT_B, VIA_INTERRUPT_BIT
    call TakeFromVia
    bsf BusFile::TALK_FLAGS, TalkFlag::TOLD
    goto KeepInterrupt
NewCommand:
    call TakeFromVia
    clrf BusFile::BYTES
    movf BusFile::BYTE, TO_W
    movwf BusFile::COMMAND
    andlw $0C
    movwf BusFile::FLAGS
    movlw $FF
    movwf BusFile::BYTE
    bsf BusFile::TALK_FLAGS, TalkFlag::WAITING

    ; A Listen's data comes first, and a Talk waits until the VIA wants its first byte.
    btfss BusFile::FLAGS, BusFlag::HAS_DATA
    goto SendAtOnce
    movlw BusFile::BUFFER
    movwf PicFile::SELECT
    goto KeepInterrupt
SendAtOnce:
    bsf BusFile::FLAGS, BusFlag::NO_ANSWER

;; Sends <BusFile::COMMAND>, and for a Talk reads the answer.
SendCommand:
    bcf BusFile::TALK_FLAGS, TalkFlag::WAITING
    movlw BUS_LOW
    movwf PicFile::PORT_A
    call ClearBuffer
    movlw ATTENTION_WAIT
    call Wait
    movf BusFile::COMMAND, TO_W
    andlw $0F
    xorlw 0
    btfss PicFile::STATUS, PicStatus::ZERO
    goto SendCommandByte

    ; The reset, for which the bus is low for more than 3 ms. The transceiver starts anew too.
    movlw BUS_LOW
    movwf PicFile::PORT_A
    movlw 255
    call Wait
    movlw 228
    call WaitOneLonger
    movlw BUS_HIGH
    movwf PicFile::PORT_A
    goto ResetVector

SendCommandByte:
    movlw BUS_HIGH
    movwf PicFile::PORT_A
    movlw 5
    call Wait
    movlw BusFile::COMMAND
    movwf PicFile::SELECT
    movlw 1
    movwf BusFile::TO_SEND
    call SendBytes

    ; A device that asks for service keeps the line low.
    movlw LONGEST_WAIT
    movwf BusFile::DELAY
NextTalkTest:
    btfsc PicFile::PORT_A, BUS_LINE_BIT
    goto CommandSent
    bsf BusFile::FLAGS, BusFlag::SERVICE
    decfsz BusFile::DELAY
    goto NextTalkTest
CommandSent:
    btfss BusFile::FLAGS, BusFlag::HAS_DATA
    goto NothingToRead
    bcf PicFile::STATUS, PicStatus::CARRY
    movlw BusFile::BUFFER
    movwf PicFile::SELECT

    ; Waits for the answer's start bit.
    movlw LONGEST_WAIT
    movwf BusFile::COUNT
NextStartTest:
    btfss PicFile::PORT_A, BUS_LINE_BIT
    goto ReadAnswer
    decfsz BusFile::COUNT
    goto NextStartTest
    bsf BusFile::FLAGS, BusFlag::NO_ANSWER
    movlw 2
    goto GiveAnswer

; Reads the start bit, and then up to 8 bytes. There is no time for a loop between two bits.
ReadAnswer:
    call ReadBit
    goto NextAnswerByte
NextAnswerByte:
    clrf PicFile::INDIRECT
    .repeat 7
    call ReadBit
    iorwf PicFile::INDIRECT
    rlf PicFile::INDIRECT
    .endrepeat
    call ReadBit
    iorwf PicFile::INDIRECT
    incfsz PicFile::SELECT
    goto NextAnswerByte
    goto EndAnswer

; A command without an answer gives the VIA two bytes of ones. A repeated Talk gets here too if the VIA's last command
; was neither a Listen nor a Talk, as <RepeatTalk> leaves <BusFlag::HAS_DATA> as that had it: a mistake, as its answer
; isn't read, and it counts as answered. The Macintosh SE's ROM always sends a Talk last.
NothingToRead:
    movlw 2
    movwf BusFile::BYTES
    movlw BusFile::BUFFER
    movwf PicFile::SELECT

;; Ends a Talk that the transceiver repeated by itself, or a command that has no answer. When there is an answer or a
;; request for service, interrupts the 68000 while the VIA leaves the bus alone.
EndRepeat:
    btfsc BusFile::FLAGS, BusFlag::SERVICE
    bsf BusFile::TALK_FLAGS, TalkFlag::ANSWERED
    btfss BusFile::FLAGS, BusFlag::NO_ANSWER
    bsf BusFile::TALK_FLAGS, TalkFlag::ANSWERED
    btfss BusFile::TALK_FLAGS, TalkFlag::ANSWERED
    goto KeepInterrupt
    btfss PicFile::PORT_B, 0
    goto KeepInterrupt
    btfss PicFile::PORT_B, 1
    goto KeepInterrupt
    bcf BusFile::PORT_B, VIA_INTERRUPT_BIT
    goto EndState

;; The ROM's last word, where the PIC1654 starts.
ResetVector:
    goto Start
.endscope
