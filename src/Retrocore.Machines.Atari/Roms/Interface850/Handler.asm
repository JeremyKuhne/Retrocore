; retrocore: style=strict
;; THE 850 INTERFACE MODULE'S HANDLER FOR R1: TO R4:
;;
;; Our own program, written from the 850 Technical Manual, for no dump of the module's ROM is at hand. It is a CIO
;; handler (OS User's Manual, chapter 9) with the manual's commands, status bytes and errors:
;;
;; - Block output: characters collect in a port's block, which goes to the module when it is full, after a carriage
;;   return, on XIO 32 and on CLOSE.
;; - Concurrent I/O, from XIO 40 to CLOSE: the module joins the port to the serial bus, and this handler's interrupts
;;   take and send its characters through two buffers.
;;
;; CIO calls a routine with X = the IOCB's offset and Y = an error status, and the routine returns a status in Y. BASIC
;; calls <Put> itself, without CIO, so that takes nothing from the zero-page IOCB.
;;
;; <Table> is the first thing here, for the bootstrap finds two addresses by their places in it.

; The ports.

;; The module's serial ports.
PORTS = 4

;; The bytes in a port's block.
BLOCK_SIZE = 32

;; The bytes in the buffer for concurrent output, a power of 2.
OUTPUT_SIZE = 32

;; The bytes in the handler's own buffer for concurrent input.
INPUT_SIZE = 32

;; The bytes in the block the module takes, whatever AUX1 says are characters.
FRAME_SIZE = 64

;; The bytes of POKEY's settings that starting concurrent I/O returns: AUDF1 to AUDCTL.
SETTINGS_SIZE = 9

;; The seconds the module gets for a command, for a block at its slowest speed takes 8.
TIMEOUT = 15

; The IOCB's open mode, AUX1.

;; Set to use concurrent I/O.
MODE_CONCURRENT = %00000001

;; Set to read.
MODE_READ = %00000100

;; Set to write.
MODE_WRITE = %00001000

; The special commands.

;; XIO 32: sends the port's block now.
COMMAND_FORCE = 32

;; XIO 34: sets DTR, RTS and XMT.
COMMAND_CONTROL = 34

;; XIO 36: sets the baud rate, the word, the stop bits and the lines to check.
COMMAND_CONFIGURE = 36

;; XIO 38: sets the translation and the parity.
COMMAND_TRANSLATE = 38

;; XIO 40: starts concurrent I/O.
COMMAND_CONCURRENT = 40

; The translation and parity, XIO 38's AUX1.

;; The output parity's bits: 0 leaves bit 7 alone.
OUTPUT_PARITY = %00000011

;; Odd output parity.
OUTPUT_ODD = %00000001

;; Output with bit 7 set.
OUTPUT_SET = %00000011

;; The input parity's bits: 0 leaves bit 7 alone.
INPUT_PARITY = %00001100

;; Odd input parity.
INPUT_ODD = %00000100

;; Input with bit 7 cleared and not checked.
INPUT_CLEAR = %00001100

;; Set to translate only what means the same in ASCII and ATASCII.
TRANSLATE_HEAVY = %00010000

;; Set to translate nothing.
TRANSLATE_NONE = %00100000

;; Set to add a line feed after a carriage return.
APPEND_LINE_FEED = %01000000

; The error bits of a STATUS command that the handler keeps.

;; A received character had no stop bit.
ERROR_FRAMING = %10000000

;; A character came before the last had been taken from POKEY.
ERROR_OVERRUN = %01000000

;; A received character's parity was wrong.
ERROR_PARITY = %00100000

;; The input buffer was full, and lost its oldest character.
ERROR_OVERFLOW = %00010000

; The handler's own errors.

;; The port is open through another IOCB.
ERROR_PORT_OPEN = 150

;; The port isn't open for concurrent I/O.
ERROR_NOT_ENABLED = 151

;; The buffer given for concurrent input can't be one.
ERROR_BAD_BUFFER = 152

;; Concurrent I/O is active.
ERROR_ACTIVE = 153

;; Concurrent I/O isn't active.
ERROR_NOT_ACTIVE = 154

; Characters.

;; ASCII's carriage return.
CARRIAGE_RETURN = $0D

;; ASCII's line feed.
LINE_FEED = $0A

;; The first character heavy translation keeps.
FIRST_PRINTABLE = $20

;; The last character heavy translation keeps, the vertical bar.
LAST_PRINTABLE = $7C

; POKEY and the PIA.

;; SKCTL's serial bits for output by channel 2 and input by channel 4 that waits for its start bit.
SERIAL_FULL_DUPLEX = %01110000

;; The bits of SKCTL that read the keyboard and the paddles.
SERIAL_KEYBOARD = %00000111

;; The bit of SKSTAT that is clear after an overrun.
SERIAL_OVERRUN = %00100000

;; PBCTL with the serial bus's command line asserted.
COMMAND_LINE_ON = $34

;; PBCTL with the serial bus's command line released.
COMMAND_LINE_OFF = $3C

; HATABS.

;; The size of an entry of HATABS: the device's letter and its handler's address.
ENTRY_SIZE = 3

;; The offset of the last entry of HATABS.
LAST_ENTRY = 33

;; The handler's routines, in CIO's order, each less 1, then the jump to its initialization.
Table:
    .word Open - 1
    .word Close - 1
    .word Get - 1
    .word Put - 1
    .word Status - 1
    .word Special - 1
    jmp Initialize
.assert * - Table = INITIALIZE_OFFSET + 2, "The bootstrap finds the initialization."

;; Goes to the initialization that DOSINI had before this handler's, which the bootstrap puts here.
Previous:
    jmp NoPrevious
.assert * - Table = PREVIOUS_OFFSET + 2, "The bootstrap finds the previous initialization."

;; Does nothing: what <Previous> goes to when nothing was before the handler.
.proc NoPrevious
    rts
.endproc

;; Puts the handler in HATABS and above MEMLO, with every port closed. DOSINI calls it, so SYSTEM RESET does.
;;
;; The first call comes from the program that loaded the handler, which may be an AUTORUN.SYS that DOS's own
;; initialization is running: calling that again would load the handler again without end, so only later calls do.
;; Out: carry = clear
.proc Initialize
    lda Linked
    bne CallPrevious
    inc Linked
    bne CloseAll                ; always
    CallPrevious:
    jsr Previous
    CloseAll:

    ; Close the ports. Their translations stay, as the module's settings do.
    lda #0
    sta Active
    sta Errors
    ldx #PORTS - 1
    ClosePort:
    sta Owner,x
    sta Held,x
    dex
    bpl ClosePort

    ; SYSTEM RESET put the OS's vectors back, so while concurrent I/O was active <Vectors> had them too.
    ldx #4 - 1
    SetVector:
    lda Interrupts,x
    sta Vectors,x
    dex
    bpl SetVector

    ; After that the module still has the port on the bus.
    jsr LeaveBus

    ; Take the entry it had, or the first free one.
    ldx #0
    FindEntry:
    lda HATABS,x
    beq Found
    cmp #'R'
    beq Found
    .repeat ENTRY_SIZE
    inx
    .endrepeat
    cpx #LAST_ENTRY + 1
    bcc FindEntry
    bcs Done                    ; always: the table is full

    Found:
    lda #'R'
    sta HATABS,x
    lda TableAddress
    sta HATABS + 1,x
    lda TableAddress + 1
    sta HATABS + 2,x
    Done:
    lda EndAddress
    sta MEMLO
    lda EndAddress + 1
    sta MEMLO + 1
    clc
    rts
.endproc

;; Opens a port through an IOCB.
;; In: X = the IOCB
;; Out: Y = the status
.proc Open
    jsr FindPort
    bcs Return
    lda Active
    beq CheckOwner
    ldy #ERROR_ACTIVE
    rts

    CheckOwner:
    lda Owner,x
    beq Take
    ldy #ERROR_PORT_OPEN
    rts

    Take:
    jsr OwnerOfCall
    sta Owner,x
    lda ICAX1Z
    sta Mode,x
    lda #0
    sta Held,x
    ldy #SUCCES
    Return:
    rts
.endproc

;; Closes a port: sends what waits to go out, and ends concurrent I/O.
;; In: X = the IOCB
;; Out: Y = the status
.proc Close
    jsr FindPort
    bcs NotOwned

    ; CIO closes an IOCB whose OPEN failed too: there is no such port, or it isn't its.
    jsr IsOwner
    beq Owned
    NotOwned:
    ldy #SUCCES
    Return:
    rts

    Owned:
    lda #0
    sta Owner,x
    jsr CompareActive
    beq StopConcurrent          ; this port's concurrent I/O
    bcc SendHeld                ; none

    ; Another port's concurrent I/O has the bus, so characters that wait here are lost.
    ldy #SUCCES
    lda Held,x
    beq Return
    lda #0
    sta Held,x
    ldy #ERROR_ACTIVE
    rts

    SendHeld:
    jmp SendBlock

    StopConcurrent:
    lda Mode,x
    and #MODE_WRITE
    beq Restore

    ; Let the output go, and then POKEY's last character.
    WaitForBuffer:
    lda OutputCount
    ora Sending
    bne WaitForBuffer
    WaitForLast:
    lda IRQST
    and #IRQ_SERIAL_DONE
    bne WaitForLast

    Restore:
    php
    sei
    jsr SwapVectors
    lda POKMSK
    and #<(~(IRQ_SERIAL_INPUT | IRQ_SERIAL_OUTPUT))
    ora BreakEnable
    sta POKMSK
    sta IRQEN
    lda KeptControl
    sta SSKCTL
    sta SKCTL
    lda #0
    sta AUDCTL
    sta Active
    sta Errors
    jsr LeaveBus
    plp
    ldy #SUCCES
    rts
.endproc

;; Pulses the serial bus's command line, on which the module takes a port in concurrent I/O off the bus.
;; Uses: A, X, zero, negative
;; Keeps: Y, carry
.proc LeaveBus
    lda #COMMAND_LINE_ON
    sta PBCTL
    ldx #0
    Hold:
    dex
    bne Hold
    lda #COMMAND_LINE_OFF
    sta PBCTL
    rts
.endproc

;; Gets a character from the port's concurrent input, waiting for one.
;; In: X = the IOCB
;; Out: A = the character, Y = the status
.proc Get
    jsr FindPort
    bcs Return
    jsr IsOwner
    bne NotOpen
    jsr CompareActive
    beq Wait
    ldy #ERROR_NOT_ACTIVE
    bcc Return
    ldy #ERROR_ACTIVE
    rts
    NotOpen:
    ldy #NOTOPN
    Return:
    rts

    Wait:
    lda InputCount
    ora InputCount + 1
    beq Wait

    ; Take the oldest, before another interrupt.
    php
    sei
    jsr TakeInput
    plp
    sta Character

    ; The parity.
    lda Translation,x
    and #INPUT_PARITY
    beq Translate
    cmp #INPUT_CLEAR
    beq ClearParity
    pha
    lda Character
    jsr CountOnes
    pla
    and #INPUT_ODD
    beq WantEven
    bcc BadParity               ; an even number of ones
    bcs ClearParity             ; always
    WantEven:
    bcc ClearParity
    BadParity:
    php
    sei
    lda Errors
    ora #ERROR_PARITY
    sta Errors
    plp
    ClearParity:
    lda Character
    and #$7F
    sta Character

    ; Then the translation.
    Translate:
    lda Translation,x
    and #TRANSLATE_NONE
    bne Done
    lda Character
    and #$7F
    cmp #CARRIAGE_RETURN
    bne NotReturn
    lda #EOL
    NotReturn:
    sta Character
    cmp #EOL
    beq Done
    lda Translation,x
    and #TRANSLATE_HEAVY
    beq Done
    lda Character
    cmp #FIRST_PRINTABLE
    bcc Untranslatable
    cmp #LAST_PRINTABLE + 1
    bcc Done
    Untranslatable:
    lda Substitute,x
    sta Character

    Done:
    lda Character
    ldy #SUCCES
    rts
.endproc

;; Puts a character out: into the port's block, or its concurrent output.
;; In: A = the character, X = the IOCB
;; Out: Y = the status
.proc Put
    sta Character
    stx Iocb

    ; BASIC doesn't come through CIO, so the port is the IOCB's own.
    ldy ICDNO,x
    jsr CheckPort
    bcs Return
    jsr IsOwner
    beq CheckMode
    ldy #NOTOPN
    rts

    CheckMode:
    lda Mode,x
    and #MODE_WRITE
    bne CheckActive
    ldy #RDONLY
    rts

    CheckActive:
    jsr CompareActive
    beq Translate
    bcc Translate
    ldy #ERROR_ACTIVE
    Return:
    rts

    Translate:
    lda Translation,x
    and #TRANSLATE_NONE
    bne Plain
    lda Character
    cmp #EOL
    bne NotEnd
    lda #CARRIAGE_RETURN
    bne Translated              ; always
    NotEnd:
    lda Translation,x
    and #TRANSLATE_HEAVY
    beq Light
    lda Character
    cmp #FIRST_PRINTABLE
    bcc Dropped
    cmp #LAST_PRINTABLE + 1
    bcc Translated
    Dropped:
    ldy #SUCCES
    rts
    Light:
    lda Character
    and #$7F

    Translated:
    sta Character
    jsr Send
    bmi Return
    lda Character
    cmp #CARRIAGE_RETURN
    bne Return
    lda Translation,x
    and #APPEND_LINE_FEED
    beq Return
    lda #LINE_FEED
    bne Send                    ; always

    Plain:
    lda Character
    ; Falls into Send.
.endproc

;; Sends a translated character: gives it its parity and puts it in the block or the output buffer.
;; In: A = the character, X = the port, 0 to 3
;; Out: X = the port, Y = the status, negative = set on an error
.proc Send
    sta Outgoing
    lda Translation,x
    and #OUTPUT_PARITY
    beq HaveParity
    cmp #OUTPUT_SET
    beq SetParity
    pha
    lda Outgoing
    and #$7F
    sta Outgoing
    jsr CountOnes
    pla
    and #OUTPUT_ODD
    beq WantEven
    bcs HaveParity              ; an odd number of ones already
    bcc SetParity               ; always
    WantEven:
    bcc HaveParity
    SetParity:
    lda Outgoing
    ora #$80
    sta Outgoing

    HaveParity:
    lda Active
    bne Concurrent

    ; Into the port's block, which goes when it is full or the line ends, whatever the parity.
    txa
    .repeat 5
    asl a
    .endrepeat
    ora Held,x
    tay
    lda Outgoing
    sta Blocks,y
    inc Held,x
    and #$7F
    cmp #CARRIAGE_RETURN
    beq Full
    lda Held,x
    cmp #BLOCK_SIZE
    bcs Full
    ldy #SUCCES
    rts
    Full:
    jmp SendBlock

    ; Into the output buffer, once it has room, or straight to POKEY when that has nothing to send.
    Concurrent:
    lda OutputCount
    cmp #OUTPUT_SIZE
    bcs Concurrent
    php
    sei
    lda Sending
    bne Queue
    inc Sending
    lda Outgoing
    sta SEROUT
    jmp Sent
    Queue:
    ldy OutputIn
    lda Outgoing
    sta OutputBuffer,y
    iny
    tya
    and #OUTPUT_SIZE - 1
    sta OutputIn
    inc OutputCount
    Sent:
    plp
    ldy #SUCCES
    rts
.endproc
.assert BLOCK_SIZE = 1 << 5, "Send shifts the port to its block."

;; Returns the port's status in DVSTAT: its errors, and then its lines, or the characters in the buffers while
;; concurrent I/O is active.
;; In: X = the IOCB
;; Out: Y = the status
.proc Status
    jsr FindPort
    bcs Return
    jsr IsOwner
    beq Owned
    ldy #NOTOPN
    Return:
    rts

    Owned:
    jsr CompareActive
    beq Concurrent
    bcc AskModule
    ldy #ERROR_ACTIVE
    rts

    ; The module's two bytes. The handler's own errors ended with its concurrent I/O.
    AskModule:
    lda #<DVSTAT
    sta DBUFLO
    lda #>DVSTAT
    sta DBUFHI
    lda #2
    sta DBYTLO
    lda #0
    sta DAUX1
    sta DAUX2
    lda #ModuleCommand::STATUS
    ldx #DATA_IN
    jmp CallModule

    Concurrent:
    php
    sei
    lda Errors
    sta DVSTAT
    lda #0
    sta Errors
    lda InputCount
    sta DVSTAT + 1
    lda InputCount + 1
    sta DVSTAT + 2
    lda OutputCount
    sta DVSTAT + 3
    plp
    ldy #SUCCES
    rts
.endproc

;; Carries out XIO 32 to 40.
;;
;; BASIC's XIO puts its own AUX1 in the IOCB, so an open one gets its open mode back, which CIO checks the next command
;; against.
;; In: X = the IOCB
;; Out: Y = the status
.proc Special
    jsr FindPort
    bcs Return
    ldy #ERROR_ACTIVE
    lda Active
    bne RestoreMode
    jsr Dispatch

    RestoreMode:
    ldx Port
    jsr IsOwner
    bne Return
    lda Mode,x
    sta ICAX1Z
    Return:
    rts

    ; Goes to the command's routine.
    Dispatch:
    lda ICAX1Z
    sta DAUX1
    lda ICAX2Z
    sta DAUX2
    lda ICCOMZ
    cmp #COMMAND_TRANSLATE
    beq SetTranslation
    cmp #COMMAND_CONCURRENT
    beq GoConcurrent
    ldy #ModuleCommand::CONTROL
    cmp #COMMAND_CONTROL
    beq SetModule
    ldy #ModuleCommand::CONFIGURE
    cmp #COMMAND_CONFIGURE
    beq SetModule
    cmp #COMMAND_FORCE
    beq Force
    ldy #NVALID
    rts

    ; The module's own settings.
    SetModule:
    lda #0
    sta DBYTLO
    tya
    ldx #NO_DATA
    jmp CallModule

    ; The handler's.
    SetTranslation:
    lda ICAX1Z
    sta Translation,x
    lda ICAX2Z
    sta Substitute,x
    ldy #SUCCES
    rts

    Force:
    jsr IsOwner
    bne NotOpen
    jmp SendBlock
    NotOpen:
    ldy #NOTOPN
    rts

    GoConcurrent:
    jsr IsOwner
    bne NotOpen
    ; Falls into StartConcurrent.
.endproc

;; Starts concurrent I/O on an open port, XIO 40, with the handler's own input buffer when AUX1 is 0 and otherwise the
;; one at ICBALZ/ICBAHZ of ICBLLZ/ICBLHZ bytes.
;; In: X = the port, 0 to 3, which <Port> has too
;; Out: Y = the status
.proc StartConcurrent
    lda Mode,x
    and #MODE_CONCURRENT
    bne Enabled
    ldy #ERROR_NOT_ENABLED
    rts
    Enabled:

    ; What the block holds goes first.
    jsr SendBlock
    bmi Return

    ; The input buffer.
    lda ICAX1Z
    bne GivenBuffer
    lda InputBufferAddress
    ldy InputBufferAddress + 1
    sta InputStart
    sty InputStart + 1
    lda #INPUT_SIZE
    ldy #0
    beq HaveBuffer              ; always
    GivenBuffer:
    lda ICBALZ
    ldy ICBAHZ
    beq BadBuffer               ; page 0
    sta InputStart
    sty InputStart + 1
    lda ICBLLZ
    ldy ICBLHZ
    HaveBuffer:
    sta InputSize
    sty InputSize + 1
    ora InputSize + 1
    beq BadBuffer
    clc
    lda InputStart
    adc InputSize
    sta InputEnd
    lda InputStart + 1
    adc InputSize + 1
    sta InputEnd + 1
    bcc StartModule
    BadBuffer:
    ldy #ERROR_BAD_BUFFER
    Return:
    rts

    ; The module checks the lines and the settings, and answers with POKEY's.
    StartModule:
    lda Mode,x
    sta DAUX1
    lda #0
    sta DAUX2
    lda SettingsAddress
    sta DBUFLO
    lda SettingsAddress + 1
    sta DBUFHI
    lda #SETTINGS_SIZE
    sta DBYTLO
    lda #ModuleCommand::CONCURRENT
    ldx #DATA_IN
    jsr CallModule
    bpl Joined

    ; BREAK may have come after the module put the port on the bus.
    jmp LeaveBus
    Joined:

    ; Empty buffers.
    lda #0
    sta Errors
    sta InputCount
    sta InputCount + 1
    sta OutputCount
    sta OutputIn
    sta OutputOut
    sta Sending
    lda InputStart
    sta StoreInput + 1
    sta TakeInput + 1
    lda InputStart + 1
    sta StoreInput + 2
    sta TakeInput + 2

    ; POKEY's speed.
    php
    sei
    ldy #SETTINGS_SIZE - 1
    SetPokey:
    lda Settings,y
    sta AUDF1,y
    dey
    bpl SetPokey
    lda SSKCTL
    sta KeptControl
    and #SERIAL_KEYBOARD
    ora #SERIAL_FULL_DUPLEX
    sta SSKCTL
    sta SKCTL
    sta SKREST

    ; The interrupts of the directions it is open for, without BREAK's, which would leave the bus as it is.
    jsr SwapVectors
    lda POKMSK
    and #IRQ_BREAK
    sta BreakEnable
    ldy #0
    lda Mode,x
    and #MODE_READ
    beq CheckWrite
    ldy #IRQ_SERIAL_INPUT
    CheckWrite:
    sty Enables
    lda Mode,x
    and #MODE_WRITE
    beq Enable
    lda #IRQ_SERIAL_OUTPUT
    ora Enables
    sta Enables
    Enable:
    lda POKMSK
    and #<(~(IRQ_BREAK | IRQ_SERIAL_INPUT | IRQ_SERIAL_OUTPUT | IRQ_SERIAL_DONE))
    ora Enables
    sta POKMSK
    sta IRQEN
    inx
    stx Active
    plp
    ldy #SUCCES
    rts
.endproc

;; Sends the port's block to the module, if it holds anything, and empties it.
;; In: X = the port, 0 to 3, which <Port> has too
;; Out: X = the port, Y = the status, negative = set on an error
.proc SendBlock
    lda Held,x
    bne Holds
    ldy #SUCCES
    rts
    Holds:
    sta DAUX1
    lda #0
    sta DAUX2
    sta Held,x
    lda #FRAME_SIZE
    sta DBYTLO

    ; The port's block. The frame's bytes after the characters are whatever follows them.
    txa
    .repeat 5
    asl a
    .endrepeat
    clc
    adc BlocksAddress
    sta DBUFLO
    lda BlocksAddress + 1
    adc #0
    sta DBUFHI
    lda #ModuleCommand::WRITE
    ldx #DATA_OUT
    ; Falls into CallModule.
.endproc

;; Has SIO send the module a command for the port in <Port>.
;; In: A = the command, X = the direction for DSTATS, DBUFLO/DBUFHI = the data, DBYTLO = its bytes, DAUX1/DAUX2 = the
;;    command's own, Port = the port, 0 to 3
;; Out: X = the port, 0 to 3, Y = the status, negative = set on an error
.proc CallModule
    sta DCOMND
    stx DSTATS
    lda #PORTS_DEVICE
    sta DDEVIC
    ldx Port
    inx
    stx DUNIT
    lda #TIMEOUT
    sta DTIMLO
    lda #0
    sta DBYTHI
    jsr SIOV
    ldx Port
    cpy #0
    rts
.endproc

;; Finds the port that CIO's call is for, and keeps it in <Port> and the IOCB in <Iocb>.
;; In: X = the IOCB, ICDNOZ = the device number
;; Out: X = the port, 0 to 3, Y = NONDEV on an error, carry = set on an error
.proc FindPort
    stx Iocb
    ldy ICDNOZ
    ; Falls into CheckPort.
.endproc

;; Turns a device number into a port, and keeps it in <Port>.
;; In: Y = the device number
;; Out: X = the port, 0 to 3, Y = NONDEV on an error, carry = set on an error
.proc CheckPort
    dey
    cpy #PORTS
    bcs NoPort
    sty Port
    ldx Port
    rts
    NoPort:
    ldy #NONDEV
    rts
.endproc

;; Gets what <Owner> holds for a port opened by the IOCB of this call.
;; In: Iocb = the IOCB
;; Out: A = the IOCB's offset with bit 0 set
;; Keeps: X, Y
.proc OwnerOfCall
    lda Iocb
    ora #1
    rts
.endproc

;; Tells whether the IOCB of this call has the port open.
;; In: X = the port, 0 to 3, Iocb = the IOCB
;; Out: zero = set when it has
;; Keeps: X, Y
.proc IsOwner
    jsr OwnerOfCall
    cmp Owner,x
    rts
.endproc

;; Tells which port concurrent I/O is active on.
;; In: Port = the port, 0 to 3
;; Out: zero = set when it is this port, carry = clear when it is none, and set for this or another port
;; Keeps: X, Y
.proc CompareActive
    lda Active
    beq None
    clc
    sbc Port
    sec
    rts
    None:
    lda #1
    clc
    rts
.endproc

;; Counts the ones in a byte.
;; In: A = the byte
;; Out: carry = set when their number is odd
;; Keeps: X
.proc CountOnes
    sta Bits
    lda #0
    Next:
    lsr Bits
    adc #0
    ldy Bits
    bne Next
    lsr a
    rts
.endproc

;; Exchanges the serial input and output vectors with <Vectors>: the handler's for the OS's, or back.
;; Keeps: X
.proc SwapVectors
    txa
    pha
    ldx #4 - 1
    Next:
    ldy VSERIN,x
    lda Vectors,x
    sta VSERIN,x
    tya
    sta Vectors,x
    dex
    bpl Next
    pla
    tax
    rts
.endproc
.assert VSEROR = VSERIN + 2, "SwapVectors exchanges both at once."

;; The serial input ready interrupt: puts the character in the input buffer, over the oldest when it is full.
;;
;; The OS has pushed A.
.proc InputReady
    lda SKSTAT
    bmi Framed
    lda Errors
    ora #ERROR_FRAMING
    sta Errors
    Framed:
    lda SKSTAT
    and #SERIAL_OVERRUN
    bne InTime
    lda Errors
    ora #ERROR_OVERRUN
    sta Errors
    InTime:
    sta SKREST

    lda InputCount
    cmp InputSize
    bne HasRoom
    lda InputCount + 1
    cmp InputSize + 1
    bne HasRoom
    lda Errors
    ora #ERROR_OVERFLOW
    sta Errors
    jsr TakeInput
    HasRoom:
    lda SERIN
    jsr StoreInput
    pla
    rti
.endproc

;; Puts a character in the input buffer. The address is the buffer's next free place, and moves on.
;; In: A = the character
;; Keeps: X, Y
.proc StoreInput
    sta $FFFF
    inc InputCount
    bne Counted
    inc InputCount + 1
    Counted:
    inc StoreInput + 1
    bne SamePage
    inc StoreInput + 2
    SamePage:
    lda StoreInput + 1
    cmp InputEnd
    bne Return
    lda StoreInput + 2
    cmp InputEnd + 1
    bne Return
    lda InputStart
    sta StoreInput + 1
    lda InputStart + 1
    sta StoreInput + 2
    Return:
    rts
.endproc

;; Takes the oldest character from the input buffer, which holds one. The address is that character's, and moves on.
;; Out: A = the character
;; Keeps: X, Y
.proc TakeInput
    lda $FFFF
    pha
    lda InputCount
    bne SameHigh
    dec InputCount + 1
    SameHigh:
    dec InputCount
    inc TakeInput + 1
    bne SamePage
    inc TakeInput + 2
    SamePage:
    lda TakeInput + 1
    cmp InputEnd
    bne Return
    lda TakeInput + 2
    cmp InputEnd + 1
    bne Return
    lda InputStart
    sta TakeInput + 1
    lda InputStart + 1
    sta TakeInput + 2
    Return:
    pla
    rts
.endproc

;; The serial output needed interrupt: gives POKEY the next character of the output buffer.
;;
;; The OS has pushed A.
.proc OutputNeeded
    lda OutputCount
    bne Next
    sta Sending
    pla
    rti
    Next:
    tya
    pha
    ldy OutputOut
    lda OutputBuffer,y
    sta SEROUT
    iny
    tya
    and #OUTPUT_SIZE - 1
    sta OutputOut
    dec OutputCount
    pla
    tay
    pla
    rti
.endproc

; Addresses, which code can't hold as constants: the bootstrap moves whole words.

;; The address of <Table>.
TableAddress:
    .word Table

;; The address of <Blocks>.
BlocksAddress:
    .word Blocks

;; The address of <InputBuffer>.
InputBufferAddress:
    .word InputBuffer

;; The address of <Settings>.
SettingsAddress:
    .word Settings

;; The first address after the handler's memory, for MEMLO.
EndAddress:
    .word HandlerEnd

;; The handler's interrupts, for VSERIN and VSEROR.
Interrupts:
    .word InputReady
    .word OutputNeeded

; Variables.

;; The handler's interrupts, or the vectors they replaced while concurrent I/O is active.
Vectors:
    .res 4, 0

;; Whether <Initialize> has run.
Linked:
    .byte 0

;; The IOCB of the call, as an offset.
Iocb:
    .byte 0

;; The port of the call, 0 to 3.
Port:
    .byte 0

;; The character being got or put.
Character:
    .byte 0

;; The character being sent, translated.
Outgoing:
    .byte 0

;; The byte <CountOnes> counts in.
Bits:
    .byte 0

;; The interrupts being enabled.
Enables:
    .byte 0

;; The port concurrent I/O is active on, 1 to 4, or 0.
Active:
    .byte 0

;; The concurrent I/O's errors since the last STATUS, in its first byte's bits.
Errors:
    .byte 0

;; The IOCB each port is open through, with bit 0 set, or 0.
Owner:
    .res PORTS, 0

;; The mode each port is open in.
Mode:
    .res PORTS, 0

;; Each port's translation and parity.
Translation:
    .res PORTS, 0

;; What heavy translation makes of a character it can't translate, for each port.
Substitute:
    .res PORTS, 0

;; The characters in each port's block.
Held:
    .res PORTS, 0

;; Whether POKMSK had BREAK's interrupt before concurrent I/O.
BreakEnable:
    .byte 0

;; SSKCTL before concurrent I/O.
KeptControl:
    .byte 0

;; Whether POKEY has a character of ours that it hasn't asked for another after.
Sending:
    .byte 0

;; The characters in the output buffer.
OutputCount:
    .byte 0

;; Where the next character goes in the output buffer.
OutputIn:
    .byte 0

;; Where the next character to send is in the output buffer.
OutputOut:
    .byte 0

;; The input buffer's address.
InputStart:
    .word 0

;; The address after the input buffer.
InputEnd:
    .word 0

;; The input buffer's size.
InputSize:
    .word 0

;; The characters in the input buffer.
InputCount:
    .word 0

;; POKEY's settings from the module.
Settings:
    .res SETTINGS_SIZE, 0

; The buffers, which aren't sent: they are the memory after the handler, where the bootstrap has its table first.

;; The ports' blocks.
Blocks = *

;; The buffer for concurrent output.
OutputBuffer = Blocks + PORTS * BLOCK_SIZE

;; The handler's own buffer for concurrent input.
InputBuffer = OutputBuffer + OUTPUT_SIZE

;; The end of the handler's memory.
HandlerEnd = InputBuffer + INPUT_SIZE
.assert HandlerEnd - Blocks >= (PORTS - 1) * BLOCK_SIZE + FRAME_SIZE, "The last port's frame is the handler's memory."
