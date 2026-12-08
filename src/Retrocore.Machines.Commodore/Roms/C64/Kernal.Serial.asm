; retrocore: style=strict
; COMMODORE 64 KERNAL: THE SERIAL BUS ($ED09-$EEBA)

; The serial bus: the commands, sending and receiving a byte, and the line routines. Commodore's listings call this
; part SERIAL4.0; it is the same in 901227-01, -02 and -03. Unlike the VIC-20's, the 64's kernal keeps all of its line
; routines here, none in the patch area.
;
; The bus is Commodore's serial version of the PET's IEEE-488, for the disk drives and printers (devices 4 to 30: device
; 31 can't be addressed, since LISTEN and TALK with 31 are the UNLISTEN and UNTALK commands). It has three shared lines,
; ATN, CLK and DATA, each pulled up: any device may pull a line low, and it is high only while every device has released
; it. The 64 drives them from CIA 2's port A, bit 3 for ATN (<CIA2_SERIAL_ATN>), bit 4 for CLK (<CIA2_SERIAL_CLOCK_OUT>)
; and bit 5 for DATA (<CIA2_SERIAL_DATA_OUT>), each through an inverter, so a set bit pulls its line low; it reads CLK
; and DATA back, not inverted, on bits 6 and 7 (<CIA2_SERIAL_CLOCK_IN>, <CIA2_SERIAL_DATA_IN>), set while the line is
; high. The port's other bits pick the VIC-II's memory bank (bits 0 and 1) and send RS-232 (bit 2), so each line routine
; changes its one bit by reading the port and writing it back; RS-232's NMI writes bit 2 the same way, which is why
; <Listen> first stops RS-232 (<Rs232::Pause>). The timeouts are counted by CIA 1's timer B.
;
; A byte goes from the talker, which holds CLK, to the listeners, which hold DATA. The talker releases CLK when it
; is ready to send, and the listeners release DATA when they are ready to take it. Then, for each of the eight bits,
; low bit first, the talker puts the bit on DATA (released for a 1) and releases CLK while it is valid; at the end
; each listener pulls DATA within a millisecond to accept the byte. A talker that waits longer than about 200
; microseconds before the first bit marks the byte as the last (EOI, End Or Identify), and the listener answers by
; pulsing DATA. While ATN is pulled, every device listens, and the bytes are commands: LISTEN or TALK with a device
; number, a secondary address, or UNLISTEN or UNTALK.

.scope Serial continued

; The commands, sent under ATN.

;; The LISTEN command, ORed with the device number: the device is to take the bytes that follow.
COMMAND_LISTEN = $20

;; The TALK command, ORed with the device number: the device is to send.
COMMAND_TALK = $40

;; The UNLISTEN command: every listener stops listening.
COMMAND_UNLISTEN = $3F

;; The UNTALK command: the talker stops talking.
COMMAND_UNTALK = $5F

; The lines' inputs in CIA 2's port A: <ReadLines> shifts the port left, which puts DATA's bit in carry and CLK's in the
; negative flag.
.assert CIA2_SERIAL_DATA_IN = $80 && CIA2_SERIAL_CLOCK_IN = $40, "The shift must put DATA in carry and CLK in negative."

; The timing.

;; Timer B's high byte for a wait of about a millisecond: at least $0400 counts, 1024 cycles, the low byte being
;; whatever was last latched (the tape's routines set it).
MILLISECOND_TIMER_HIGH = $04

;; Timer B's high byte for the EOI wait: at least $0100 counts, 256 cycles, about a quarter of a millisecond. A
;; talker that waits longer than that before it sends marks the byte as the last.
EOI_TIMER_HIGH = $01

;; The bits in a byte, each clocked on its own.
BITS_PER_BYTE = 8

;; The passes of <ReleaseLines>' delay loop, 5 cycles each: with the code around it, about 55 cycles.
RELEASE_DELAY = 10

;; The passes of <WaitOneMillisecond>'s loop, 5 cycles each: 184, about 920 cycles, which with the call comes to a
;; little under a millisecond. Commodore's listing writes it as 200 passes, a millisecond at 1 MHz, less 16.
MILLISECOND_LOOPS = 200 - 16

;; Sends the TALK command for the device in A, under ATN, so that it sends to the 64; ATN stays pulled.
;;
;; It skips <Listen>'s first instruction to share its code: the byte waiting in <BufferedCharacter> goes first, with
;; EOI, then the command. Follow it with <SendTalkSecondary>, or with <TurnAround> when there is no secondary address.
;; Commodore's listings and *Mapping the Commodore 64* name it TALK (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalTalk>.
;; In: A = the device, 4 to 30
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when a device does not answer
;; Keeps: X, Y
.proc Talk
    ora #COMMAND_TALK
    .byte OPCODE_BIT                ; skips Listen's ORA, so the command stays TALK
    .assert * = Listen, "Talk's BIT must take Listen's first instruction as its operand."
.endproc

;; Sends the LISTEN command for the device in A, under ATN, so that it takes the bytes that follow; ATN stays
;; pulled.
;;
;; It first stops RS-232 (<Rs232::Pause>: it waits until RS-232 has nothing left to send and no byte half received, and
;; turns off its start-bit interrupt), whose NMIs would upset the bus's timing and write the port the bus is on. Then it
;; sends any byte still waiting in <BufferedCharacter>, with EOI, since it was the last of what went before. Follow it
;; with <SendSecondary>, or release ATN with <ReleaseAtn>.
;; *Mapping the Commodore 64* names it LISTEN (M64, M64C), the name of <KernalListen>.
;; In: A = the device, 4 to 30
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when a device does not answer
;; Keeps: X, Y
;; Entry:
;;   SendCommand = sends the command in A as it is (<Unlisten> and <Untalk> come here)
;; Also: LISTN (K64R1, K64R2, K64R3)
.proc Listen
    ora #COMMAND_LISTEN
    jsr Rs232::Pause

    ;; Sends the command in A, first sending a byte still waiting, with EOI.
    ;; Also: LIST1 (K64R1, K64R2, K64R3)
    SendCommand:
    pha
    bit CharacterWaiting
    bpl NoneWaiting

    ; The byte waiting goes with EOI, and then nothing waits.
    sec
    ror EndOfFile
    jsr SendBufferedByte
    lsr CharacterWaiting
    lsr EndOfFile

    ;; Puts the command in <BufferedCharacter>, turns interrupts off and releases DATA.
    ;;
    ;; The compare that follows was meant to release CLK too before UNLISTEN, but <ReleaseData> has just loaded A with
    ;; CIA 2's port A, less <CIA2_SERIAL_DATA_OUT>, so A is never <COMMAND_UNLISTEN>, which has that bit set, and CLK
    ;; stays pulled. Nothing is lost: CLK would be pulled again at once, and <Unlisten> releases every line when the
    ;; command is sent.
    ;; Also: LIST2 (K64R1, K64R2, K64R3)
    NoneWaiting:
    pla
    sta BufferedCharacter
    sei
    jsr ReleaseData
    cmp #COMMAND_UNLISTEN           ; A is CIA 2's port A here, not the command
    bne PullAtn
    jsr ReleaseClock

    ;; Pulls ATN, so that every device listens for the command.
    ;; Also: LIST5 (K64R1, K64R2, K64R3)
    PullAtn:
    lda Cia2PortA
    ora #CIA2_SERIAL_ATN
    sta Cia2PortA
    ; Falls into SendCommandByte.
.endproc

;; Sends <BufferedCharacter> as the first byte under ATN: turns interrupts off, pulls CLK, releases DATA and gives the
;; devices a millisecond to answer ATN by pulling DATA.
;; In: BufferedCharacter = the byte, EndOfFile = bit 7 set to send it with EOI
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when a device does not answer
;; Keeps: X, Y
;; Also: ISOURA (K64R1, K64R2, K64R3)
.proc SendCommandByte
    sei
    jsr PullClock
    jsr ReleaseData
    jsr WaitOneMillisecond
    ; Falls into SendBufferedByte.
.endproc

;; Sends <BufferedCharacter> to the listeners, with EOI if <EndOfFile>'s bit 7 is set, with interrupts off meanwhile.
;;
;; It finds no device when DATA is high (no listener holds it), waits for the listeners to be ready, clocks the eight
;; bits out, low bit first, and waits up to a millisecond on CIA 1's timer B for a listener to accept the byte. It
;; ends with interrupts on, on every path, and <BufferedCharacter> shifted out (a byte of 1s).
;;
;; Reading <Cia1InterruptControl> for timer B clears all of CIA 1's interrupt flags, not only timer B's: a jiffy-clock
;; interrupt (timer A's) that comes due while interrupts are off, before the last read, is lost.
;; In: BufferedCharacter = the byte, EndOfFile = bit 7 set to send it with EOI
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> ORed in with no device, both timeout bits when a listener pulls DATA
;;   during the byte or does not accept it; the lines are then released
;; Keeps: X, Y
;; Also: ISOUR (K64R1, K64R2, K64R3)
.proc SendBufferedByte
    sei

    ; DATA still high with it released: no device is listening.
    jsr ReleaseData
    jsr ReadLines
    bcs BusError

    ; Ready to send: CLK released. With EOI, the listeners must see the wait first.
    jsr ReleaseClock
    bit EndOfFile
    bpl WaitReady

    ;; EOI: waits for the listeners to release DATA, ready for the byte, and then hold back, so they see the wait...
    ;; Also: ISR02 (K64R1, K64R2, K64R3)
    EoiReleased:
    jsr ReadLines
    bcc EoiReleased

    ;; ...and for a listener to pull DATA again, which acknowledges the EOI.
    ;; Also: ISR03 (K64R1, K64R2, K64R3)
    EoiAcknowledged:
    jsr ReadLines
    bcs EoiAcknowledged

    ;; Waits for the listeners to release DATA, ready for the byte, then pulls CLK to start it.
    ;; Also: NOEOI (K64R1, K64R2, K64R3)
    WaitReady:
    jsr ReadLines
    bcc WaitReady
    jsr PullClock
    lda #BITS_PER_BYTE
    sta BitCount

    ;; Each bit, low bit first. DATA must be released when a bit starts: a listener pulling it is a timeout.
    ;; Also: ISR01 (K64R1, K64R2, K64R3)
    NextBit:
    lda Cia2PortA
    cmp Cia2PortA
    bne NextBit                     ; until two reads agree
    asl a                           ; carry = DATA
    bcc BusError::Timeout
    ror BufferedCharacter
    bcs BitOne
    jsr PullData
    bne ClockBit                    ; always: PullData leaves A nonzero

    ;; A 1: DATA released.
    ;; Also: ISRHI (K64R1, K64R2, K64R3)
    BitOne:
    jsr ReleaseData

    ;; Releases CLK while the bit is valid, then in one write releases DATA and pulls CLK for the next.
    ;; Also: ISRCLK (K64R1, K64R2, K64R3)
    ClockBit:
    jsr ReleaseClock
    nop
    nop
    nop
    nop
    lda Cia2PortA
    and #<~CIA2_SERIAL_DATA_OUT
    ora #CIA2_SERIAL_CLOCK_OUT
    sta Cia2PortA
    dec BitCount
    bne NextBit

    ; Timer B, one-shot from its latch, and its flags cleared.
    lda #MILLISECOND_TIMER_HIGH
    sta Cia1TimerBHigh
    lda #CIA_TIMER_ONE_SHOT_START
    sta Cia1ControlB
    lda Cia1InterruptControl

    ;; Waits up to a millisecond for a listener to pull DATA, which accepts the byte.
    ;; Also: ISR04 (K64R1, K64R2, K64R3)
    WaitAccepted:
    lda Cia1InterruptControl
    and #CIA_INTERRUPT_TIMER_B
    bne BusError::Timeout
    jsr ReadLines
    bcs WaitAccepted
    cli
    rts
.endproc

;; The serial routines' error exit for a device that is not there: ORs <STATUS_DEVICE_NOT_PRESENT> into <IoStatus>,
;; turns interrupts on and releases every line, with carry clear.
;;
;; The routines report a failed transfer in <IoStatus> alone, never in carry, so that the channel routines can go on
;; and test the status when the commands are done.
;; In: A = the status bits, at <BusError::SetStatus>
;; Out: carry = clear
;; Keeps: X, Y
;; Entry:
;;   Timeout = ORs in both timeout bits, <STATUS_WRITE_TIMEOUT> and <STATUS_READ_TIMEOUT>: a listener did not answer
;;   SetStatus = ORs in the bits in A (<ReceiveByte> comes here with <STATUS_READ_TIMEOUT>)
;; Also: NODEV (K64R1, K64R2, K64R3)
.proc BusError
    lda #STATUS_DEVICE_NOT_PRESENT
    .byte OPCODE_BIT                ; skips Timeout's LDA

    ;; ORs in both timeout bits: a listener did not answer. Commodore's listings call it a framing error.
    ;; Also: FRMERR (K64R1, K64R2, K64R3)
    Timeout:
    lda #STATUS_WRITE_TIMEOUT | STATUS_READ_TIMEOUT

    ;; ORs the bits in A into <IoStatus> (through <Channels::ReadStatus::SetStatus>) and releases the lines.
    ;; Also: CSBERR (K64R1, K64R2, K64R3)
    SetStatus:
    jsr Channels::ReadStatus::SetStatus
    cli
    clc
    bcc ReleaseLines
.endproc

;; Sends a secondary address after <Listen>, still under ATN, and then releases ATN.
;;
;; The secondary address picks the device's channel: $60 ORed with it for data, $E0 to close the channel and $F0 to
;; open it; the caller makes the byte.
;; *Mapping the Commodore 64* names it SECOND (M64, M64C), the name of <KernalSendSecondary>.
;; In: A = the secondary address byte
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when the device does not answer
;; Keeps: X, Y
;; Also: SECND (K64R1, K64R2, K64R3)
.proc SendSecondary
    sta BufferedCharacter
    jsr SendCommandByte
    ; Falls into ReleaseAtn.
.endproc

;; Releases ATN, ending the commands.
;; Out: A = CIA 2's port A without <CIA2_SERIAL_ATN>; the channel routines branch on it as nonzero, which it is while
;;   CLK is still pulled after a byte sent (<CIA2_SERIAL_CLOCK_OUT>)
;; Keeps: X, Y, carry
;; Also: SCATN (K64R1, K64R2, K64R3)
.proc ReleaseAtn
    lda Cia2PortA
    and #<~CIA2_SERIAL_ATN
    sta Cia2PortA
    rts
.endproc

;; Sends a secondary address after <Talk>, still under ATN, and then makes the device the talker with
;; <TurnAround>.
;;
;; <TurnAround> follows even when the address was not taken, and then waits for a talker for ever if no device
;; answers.
;; Commodore's listings and *Mapping the Commodore 64* name it TKSA (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalSendTalkSecondary>.
;; In: A = the secondary address byte, $60 ORed with the channel
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when the device does not answer; the
;;   lines are released before <TurnAround>
;; Keeps: X, Y
.proc SendTalkSecondary
    sta BufferedCharacter
    jsr SendCommandByte
    ; Falls into TurnAround.
.endproc

;; Makes the device that was told to talk the talker: the 64 pulls DATA as a listener, releases ATN and CLK, and
;; waits for the device to pull CLK, which it holds as the talker.
;;
;; It has no timeout: it waits for as long as CLK stays high, for ever if no device is talking.
;; Out: carry = clear (DATA, which it holds low)
;; Keeps: X, Y
;; Also: TKATN (K64R1, K64R2, K64R3)
.proc TurnAround
    sei
    jsr PullData
    jsr ReleaseAtn
    jsr ReleaseClock

    ;; Waits for the talker to pull CLK low.
    ;; Also: TKATN1 (K64R1, K64R2, K64R3)
    WaitForTalker:
    jsr ReadLines
    bmi WaitForTalker
    cli
    rts
.endproc

;; Sends a byte to the listeners, one byte late: it keeps A in <BufferedCharacter> and sends the byte kept before, so
;; that the last byte, still kept at <Unlisten>, can go with EOI.
;; Commodore's listings and *Mapping the Commodore 64* name it CIOUT (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalSendByte>.
;; In: A = the byte
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when the earlier byte is not taken
;; Keeps: A, X, Y
.proc SendByte
    bit CharacterWaiting
    bmi SendPrevious

    ; The first byte only waits.
    sec
    ror CharacterWaiting
    bne Buffer                      ; always: CharacterWaiting is $80 or more

    ;; Sends the byte already waiting.
    ;; Also: CI2 (K64R1, K64R2, K64R3)
    SendPrevious:
    pha
    jsr SendBufferedByte
    pla

    ;; Keeps A in <BufferedCharacter>, until the next byte or <Unlisten>.
    ;; Also: CI4 (K64R1, K64R2, K64R3)
    Buffer:
    sta BufferedCharacter
    clc
    rts
.endproc

;; Sends the UNTALK command, under ATN, and releases every line: the talker stops.
;;
;; It turns interrupts off and pulls CLK and ATN itself, then skips <Unlisten>'s first instruction to send its own
;; command through <Listen::SendCommand>.
;; Commodore's listings and *Mapping the Commodore 64* name it UNTLK (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalUntalk>.
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when no device answers
;; Keeps: X, Y
.proc Untalk
    sei
    jsr PullClock
    lda Cia2PortA
    ora #CIA2_SERIAL_ATN
    sta Cia2PortA
    lda #COMMAND_UNTALK
    .byte OPCODE_BIT                ; skips Unlisten's LDA, so the command stays UNTALK
    .assert * = Unlisten, "Untalk's BIT must take Unlisten's first instruction as its operand."
.endproc

;; Sends the UNLISTEN command, under ATN, after the byte still waiting, with EOI, and releases every line: the
;; listeners stop.
;; Commodore's listings and *Mapping the Commodore 64* name it UNLSN (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalUnlisten>.
;; Out: carry = clear
;; Errors: IoStatus = <STATUS_DEVICE_NOT_PRESENT> or both timeout bits ORed in when no device answers
;; Keeps: X, Y
.proc Unlisten
    lda #COMMAND_UNLISTEN
    jsr Listen::SendCommand
    ; Falls into ReleaseLines.
.endproc

;; Releases ATN, waits about 55 microseconds, and releases CLK and DATA, leaving the bus idle.
;; Keeps: X, Y, carry
;; Entry:
;;   ClockAndData = leaves ATN as it is: the wait, then CLK and DATA (<ReceiveByte> comes here)
;; Also: DLABYE (K64R1, K64R2, K64R3)
.proc ReleaseLines
    jsr ReleaseAtn

    ;; The wait, then CLK and DATA released.
    ;; Also: DLADLH (K64R1, K64R2, K64R3)
    ClockAndData:
    txa
    ldx #RELEASE_DELAY

    ;; The wait.
    ;; Also: DLAD00 (K64R1, K64R2, K64R3)
    Delay:
    dex
    bne Delay
    tax
    jsr ReleaseClock
    jmp ReleaseData
.endproc

;; Receives a byte from the talker, with interrupts off meanwhile.
;;
;; It releases CLK and waits for the talker to release CLK (ready to send), then starts CIA 1's timer B and releases
;; DATA (ready to take the byte). If the talker then waits more than 256 counts of the timer before pulling CLK, the
;; byte is the last: it acknowledges by pulling DATA for about 85 cycles, until the timer is started again and DATA
;; released, ORs <STATUS_END_OF_FILE> into <IoStatus> meanwhile, and waits again. Each bit is read when the talker
;; releases CLK, low bit first, and at the end it pulls DATA to accept the byte; if <IoStatus>'s end-of-file bit is set
;; by then, as after EOI (or left set from before), it releases CLK and DATA again.
;;
;; Reading <Cia1InterruptControl> for timer B clears all of CIA 1's interrupt flags, not only timer B's: a jiffy-clock
;; interrupt (timer A's) that comes due while interrupts are off, before the last read, is lost.
;; Commodore's listings and *Mapping the Commodore 64* name it ACPTR (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalReceiveByte>.
;; Out: A = the byte, carry = clear
;; Errors: IoStatus = <STATUS_READ_TIMEOUT> ORed in when the talker does not send after the EOI wait; the lines are
;;   then released and A is not a byte
;; Keeps: X, Y
.proc ReceiveByte
    sei
    lda #0
    sta BitCount                    ; 0 until the EOI wait has been seen
    jsr ReleaseClock

    ;; Waits for the talker to release CLK: ready to send.
    ;; Also: ACP00A (K64R1, K64R2, K64R3)
    WaitForTalker:
    jsr ReadLines
    bpl WaitForTalker

    ;; Times the talker's wait, 256 counts at least, releases DATA (ready for the byte) and clears the timer's flags.
    ;; Also: EOIACP (K64R1, K64R2, K64R3)
    StartTimer:
    lda #EOI_TIMER_HIGH
    sta Cia1TimerBHigh
    lda #CIA_TIMER_ONE_SHOT_START
    sta Cia1ControlB
    jsr ReleaseData
    lda Cia1InterruptControl

    ;; Until the talker pulls CLK or the time is up.
    ;; Also: ACP00 (K64R1, K64R2, K64R3)
    WaitForClock:
    lda Cia1InterruptControl
    and #CIA_INTERRUPT_TIMER_B
    bne TimedOut
    jsr ReadLines
    bmi WaitForClock
    bpl ReadBits

    ;; Out of time a second time: a read timeout.
    ;; Also: ACP00B (K64R1, K64R2, K64R3)
    TimedOut:
    lda BitCount
    beq Eoi
    lda #STATUS_READ_TIMEOUT
    jmp BusError::SetStatus

    ;; Out of time the first time: EOI. Acknowledges it by pulling DATA, which <ReceiveByte::StartTimer> releases again,
    ;; and waits for the byte again. Releasing CLK, which is already released, only lengthens the pulse.
    ;; Also: ACP00C (K64R1, K64R2, K64R3)
    Eoi:
    jsr PullData
    jsr ReleaseClock
    lda #STATUS_END_OF_FILE
    jsr Channels::ReadStatus::SetStatus
    inc BitCount
    bne StartTimer                  ; always: BitCount is now 1

    ;; The talker has pulled CLK: eight bits follow.
    ;; Also: ACP01 (K64R1, K64R2, K64R3)
    ReadBits:
    lda #BITS_PER_BYTE
    sta BitCount

    ;; Each bit, as the talker releases CLK: DATA, into <ReceivedByte>'s top.
    ;; Also: ACP03 (K64R1, K64R2, K64R3)
    WaitClockHigh:
    lda Cia2PortA
    cmp Cia2PortA
    bne WaitClockHigh               ; until two reads agree
    asl a                           ; carry = DATA, negative = CLK
    bpl WaitClockHigh
    ror ReceivedByte

    ;; And CLK pulled again, before the next bit.
    ;; Also: ACP03A (K64R1, K64R2, K64R3)
    WaitClockLow:
    lda Cia2PortA
    cmp Cia2PortA
    bne WaitClockLow
    asl a
    bmi WaitClockLow
    dec BitCount
    bne WaitClockHigh

    ; Accepts the byte; after EOI, releases the lines again.
    jsr PullData
    bit IoStatus                    ; overflow = the end-of-file bit
    bvc Done
    jsr ReleaseLines::ClockAndData

    ;; Returns the byte, with interrupts on.
    ;; Also: ACP04 (K64R1, K64R2, K64R3)
    Done:
    lda ReceivedByte
    cli
    clc
    rts
.endproc

;; Releases CLK, letting it go high unless a device holds it: clears <CIA2_SERIAL_CLOCK_OUT>, so the inverter stops
;; pulling.
;; Out: A = CIA 2's port A as written
;; Keeps: X, Y, carry
;; Also: CLKHI (K64R1, K64R2, K64R3)
.proc ReleaseClock
    lda Cia2PortA
    and #<~CIA2_SERIAL_CLOCK_OUT
    sta Cia2PortA
    rts
.endproc

;; Pulls CLK low: sets <CIA2_SERIAL_CLOCK_OUT>, so the inverter pulls the line.
;; Out: A = CIA 2's port A as written
;; Keeps: X, Y, carry
;; Also: CLKLO (K64R1, K64R2, K64R3)
.proc PullClock
    lda Cia2PortA
    ora #CIA2_SERIAL_CLOCK_OUT
    sta Cia2PortA
    rts
.endproc

;; Releases DATA, letting it go high unless a device holds it: clears <CIA2_SERIAL_DATA_OUT>, so the inverter stops
;; pulling.
;; Out: A = CIA 2's port A as written, never <COMMAND_UNLISTEN>
;; Keeps: X, Y, carry
;; Also: DATAHI (K64R1, K64R2, K64R3)
.proc ReleaseData
    lda Cia2PortA
    and #<~CIA2_SERIAL_DATA_OUT
    sta Cia2PortA
    rts
.endproc

;; Pulls DATA low: sets <CIA2_SERIAL_DATA_OUT>, so the inverter pulls the line.
;; Out: A = CIA 2's port A as written, zero = clear, always (the byte has <CIA2_SERIAL_DATA_OUT> set), so a caller can
;;   follow it with BNE
;; Keeps: X, Y, carry
;; Also: DATALO (K64R1, K64R2, K64R3)
.proc PullData
    lda Cia2PortA
    ora #CIA2_SERIAL_DATA_OUT
    sta Cia2PortA
    rts
.endproc

;; Reads the serial bus's lines on CIA 2's port A, again until two reads agree so a line changing mid-read is not
;; taken, and shifts them left once, so DATA lands in carry and CLK in the negative flag.
;; Out: carry = set while DATA is released (high), negative = set while CLK is released (high), A = port A shifted
;;   left once
;; Keeps: X, Y
;; Also: DEBPIA (K64R1, K64R2, K64R3)
.proc ReadLines
    lda Cia2PortA
    cmp Cia2PortA
    bne ReadLines
    asl a
    rts
.endproc

;; Waits a little under a millisecond in a loop of <MILLISECOND_LOOPS> passes; the VIC-20's waits on a timer.
;; Out: A = X
;; Keeps: X, Y, carry
;; Also: W1MS (K64R1, K64R2, K64R3)
.proc WaitOneMillisecond
    txa
    ldx #MILLISECOND_LOOPS

    ;; The loop, 5 cycles a pass.
    ;; Also: W1MS1 (K64R1, K64R2, K64R3)
    Wait:
    dex
    bne Wait
    tax
    rts
.endproc

.endscope
