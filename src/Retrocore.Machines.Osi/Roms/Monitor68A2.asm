; retrocore: style=strict
;; OHIO SCIENTIFIC 68A2 SERIAL MONITOR ($FF00-$FFFF)
;;
;; The PROM monitor of Ohio Scientific's serial systems with a Motorola 6800 CPU, the 6800's counterpart of the 65A
;; (Monitor65A.asm), with the same terminal ACIA at $FC00 and the same commands. Reset sets up the ACIA, sends a
;; carriage return and line feed, and takes one command key, which it echoes with a space:
;;
;;   L hhhh hh hh ...   loads hex bytes from address hhhh on, for as long as they come
;;   P hhhh             prints the bytes from hhhh on in hex, eight to a line, until a key is pressed
;;   G                  runs a program with the registers in page $1F, from <ProgramStatus> to <ProgramCounter>
;;
;; Any other key takes another command. Digits are read until a hex digit comes, so spaces and other keys between them
;; are skipped, and R anywhere a digit is expected starts the monitor again: it is how a load ends. A key that ends a
;; dump is taken as the next command. Rubout ($7F), which paper tape uses as padding, is ignored.
;;
;; A program can take over the monitor's input: with <InputHookOn> not zero, <InputCharacter> jumps to <InputHook>
;; in RAM instead of reading the ACIA. Power-on turns the hook off.
;;
;; IRQ and SWI start the monitor again, and NMI goes to <NmiHandler> in RAM. The jump at $FFF7, which only power-on
;; reaches, shares its address with the IRQ vector.
;;
;; Maintained by hand, with names for what the code does. OsiRomSourceTests check that it assembles byte-identically
;; to the PROM image 68A2.bin.

.cpu M6800
.include <ascii.inc>
.include "Hardware.asm"

; ---------------------------------------------------------------------------------------------------------------------
; Hardware

;; The PIA at $F700's port A (or its direction register), which power-on makes all inputs. The monitor does not
;; read it.
;; See: <PiaControlA>
PiaPortA = $F700

;; The PIA at $F700's port A control register. Bit 2 chooses whether <PiaPortA> is the port (set) or its direction
;; register (clear).
PiaControlA = $F701

; ---------------------------------------------------------------------------------------------------------------------
; RAM in page $1F

;; The monitor's stack, below the register image.
MonitorStack = $1F28

;; The condition codes a program run by G starts with; RTI pulls the image from here up.
ProgramStatus = $1F29

;; The B a program run by G starts with.
ProgramB = $1F2A

;; The A a program run by G starts with.
ProgramA = $1F2B

;; The X a program run by G starts with, high byte first.
ProgramX = $1F2C

;; The address G runs, high byte first.
ProgramCounter = $1F2E

;; The address a load or dump starts at, high byte first.
Address = $1F34

;; Where <InputCharacter> goes while <InputHookOn> is not zero. It must return the character in A and keep B and X,
;; as <ReadHexByte> and <Load> rely on <InputCharacter> doing.
InputHook = $1FB0

;; Not zero to send <InputCharacter> to <InputHook>.
InputHookOn = $1FDF

;; Where NMI goes: RAM, for a program to fill.
NmiHandler = $1FE0

; ---------------------------------------------------------------------------------------------------------------------
; Commands and characters

;; The key that loads bytes.
COMMAND_LOAD = 'L'

;; The key that prints bytes.
COMMAND_PRINT = 'P'

;; The key that runs a program.
COMMAND_GO = 'G'

;; The key that starts the monitor again where a hex digit is expected.
COMMAND_RESTART = 'R'

;; The characters between '9' and 'A', which a hex letter is moved across: down when read, up when printed.
LETTER_GAP = 'A' - '9' - 1

    .org $FF00

;; Waits for a character from the terminal, or the input hook, and echoes it.
;; Out: A = the character, with bit 7 clear
.proc InputCharacter
    jmp ChooseInput

    ; Three bytes no code reaches: they read as asra and a bcc back to $FF00.
    .byte $47, $24, $FA
.endproc

;; Takes the character the ACIA has received and echoes it, or waits for another for a rubout.
;; Out: A = the character, with bit 7 clear
;; Keeps: B, X
.proc EchoKey
    ldaa AciaData
    anda #$7F
    cmpa #Ascii::DEL
    beq InputCharacter
    jmp WriteCharacter
.endproc

;; Reads keys until a hex digit comes, starting the monitor again for an R.
;; Out: A = the digit, its low four bits the value: '0' to '9', or 'A' to 'F' moved down to follow '9'
;; Keeps: B, X
.proc ReadHexDigit
    bsr InputCharacter
    cmpa #COMMAND_RESTART
    beq Restart
    cmpa #'0'
    bmi ReadHexDigit
    cmpa #'9'
    ble Done

    ; A letter from A to F.
    cmpa #'A'
    bmi ReadHexDigit
    cmpa #'F'
    bgt ReadHexDigit
    suba #LETTER_GAP
    Done:
    rts

    Restart:
    jmp Reset
.endproc

;; The L command: reads an address, then stores each hex byte that follows, until an R.
.proc Load
    bsr ReadAddress
    Loop:
    bsr ReadHexByte
    staa 0,x
    inx
    bra Loop
.endproc

;; Reads four hex digits into <Address> and X.
;; Out: X = the address, A = its low byte
.proc ReadAddress
    bsr ReadHexByte
    staa Address
    bsr ReadHexByte
    staa Address + 1
    ldx Address
    rts
.endproc

;; Reads two hex digits into a byte.
;; Out: A = the byte, B = its high digit times 16
;; Keeps: X
.proc ReadHexByte
    bsr ReadHexDigit
    asla
    asla
    asla
    asla
    tab
    bsr ReadHexDigit
    anda #$0F
    aba
    rts
.endproc

    ; Two bytes no code reaches.
    .byte $00, $00

;; The P command: reads an address, then prints the bytes from there on, a line at a time, until a key is pressed.
.proc Print
    bsr ReadAddress
    Line:
    ldaa #Ascii::CR
    bsr WriteCharacter
    ldaa #Ascii::LF
    bsr WriteCharacter
    bsr PrintNextByte
    bsr PrintNextByte
    bsr PrintNextByte
    bsr PrintNextByte
    bsr PrintNextByte
    bsr PrintNextByte
    bsr PrintNextByte
    bsr PrintNextByte

    ; Another line unless a key has come, which is the next command.
    ldaa AciaControl
    asra
    bcc Line
    jmp Reset::NextCommand
.endproc

;; Prints the byte at X as two hex digits and a space, and moves X on.
;; In: X = the byte's address
;; Out: X = the next byte's
;; Keeps: B
.proc PrintNextByte
    bsr PrintByteAndSpace
    rts
.endproc

;; Sends the high digit of a byte to the terminal in hex.
;; In: A = the byte
;; Keeps: B, X
.proc PrintHighDigit
    lsra
    lsra
    lsra
    lsra
    ; Falls into PrintDigit.
.endproc

;; Sends the low digit of a byte to the terminal in hex.
;; In: A = the byte
;; Keeps: B, X
.proc PrintDigit
    anda #$0F
    adda #'0'
    cmpa #'9'
    bls WriteCharacter

    ; 10 to 15 are A to F.
    adda #LETTER_GAP
    ; Falls into WriteCharacter.
.endproc

;; Waits for the terminal's ACIA to be ready, then sends a character.
;; In: A = the character
;; Keeps: A, B, X
.proc WriteCharacter
    pshb
    Wait:
    ldab AciaControl
    asrb
    asrb
    bcc Wait
    staa AciaData
    pulb
    rts
.endproc

;; Prints the byte at X as two hex digits, and moves X on.
;; In: X = the byte's address
;; Out: X = the next byte's
;; Keeps: B
.proc PrintByte
    ldaa 0,x
    bsr PrintHighDigit
    ldaa 0,x
    bsr PrintDigit
    inx
    rts
.endproc

;; Prints the byte at X as two hex digits and a space, and moves X on.
;; In: X = the byte's address
;; Out: X = the next byte's
;; Keeps: B
.proc PrintByteAndSpace
    bsr PrintByte
    ; Falls into PrintSpace.
.endproc

;; Sends a space to the terminal.
;; Keeps: B, X
.proc PrintSpace
    ldaa #Ascii::SP
    bra WriteCharacter
.endproc

    ; Three bytes no code reaches.
    .byte $00, $00, $00

;; Starts the monitor: sets up the terminal's ACIA and the stack, starts a line and takes a command.
.proc Reset
    ldaa #ACIA_MASTER_RESET
    staa AciaControl
    ldaa #ACIA_TERMINAL_FORMAT
    staa AciaControl

    ;; Takes the next command, after a dump or an unknown key.
    NextCommand:
    lds #MonitorStack
    ldaa #Ascii::CR
    bsr WriteCharacter
    ldaa #Ascii::LF
    bsr WriteCharacter
    jsr InputCharacter
    tab
    bsr PrintSpace
    cmpb #COMMAND_LOAD
    bne NotLoad
    jmp Load
    NotLoad:
    cmpb #COMMAND_PRINT
    beq Print
    cmpb #COMMAND_GO
    bne NextCommand

    ; G: RTI pulls the registers from the image above the stack.
    rti
.endproc

;; Sends input to the hook in RAM while it is on; otherwise waits for a key from the terminal.
;; Out: A = the character, with bit 7 clear
.proc ChooseInput
    ldaa InputHookOn
    beq Wait
    jmp InputHook
    Wait:
    ldaa AciaControl
    asra
    bcc Wait
    jmp EchoKey
.endproc

    ; Three bytes no code reaches.
    .byte $00, $00, $00

;; Starts the system: turns the input hook off, makes the PIA's port A inputs, and starts the monitor.
.proc PowerOn
    clr InputHookOn
    ldab #0
    stab PiaControlA
    stab PiaPortA
    ldab #PIA_PORT_SELECTED
    stab PiaControlA

    ; The jump's address is also the IRQ vector.
    jmp Reset
.endproc
.assert * = $FFFA, "The jump's address, at $FFF8, is the IRQ vector."

;; The SWI, NMI and RESET vectors, after the IRQ vector at $FFF8, high bytes first as the 6800 reads them.
Vectors:
    .dbyt Reset
    .dbyt NmiHandler
    .dbyt PowerOn
.assert Vectors = $FFFA, "The vectors are the PROM's last six bytes."
