; retrocore: style=strict
;; OHIO SCIENTIFIC 68A2 SERIAL MONITOR ($FF00-$FFFF), AND THE 68A 8K ($FE00-$FEFF)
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
;; in RAM instead of reading the ACIA, such as OSI's paper tape reader routine. Power-on turns the hook off.
;;
;; G leaves the program's stack pointer at $1F2F, the top of the register image, so a program that runs an SWI with its
;; stack as G left it pushes its registers back into the image, and SWI's vector starts the monitor again: OSI calls it
;; a breakpoint. IRQ starts the monitor too, and NMI goes to <NmiHandler> in RAM. The jump at $FFF7 ($FEF7 in the
;; 68A 8K), which only power-on reaches, shares its address with the IRQ vector.
;;
;; The 68A2 is the 68A 8K monitor moved from $FE00 to $FF00. OSI's manual
;; ([OSI68A](https://osi.marks-lab.com/reference/files/OSI%2068A%208K%20PROM%20Monitor.pdf)) describes the 68A 8K and
;; lists it, and says only the addresses differ. On a Model 400 Superboard the one PROM socket answers at both $FE00
;; and $FF00, so either build works there. Its names for the routines, the ones MIKBUG's routines have, are each
;; definition's Also. Two of its statements don't match the PROM: it lists $1F30-$1F31 as the stack pointer G
;; loads, which no code reads, and gives IRQ's vector as $1FD0, where its own listing has $FEA8.
;;
;; MONITOR_PAGE selects the build: $FF, the default, for the 68A2, or $FE for the 68A 8K.
;;
;; Maintained by hand, with names for what the code does. OsiRomSourceTests check that it assembles byte-identically
;; to the PROM image 68A2.bin, and pin the 68A 8K build, which matches the listing in OSI's manual.

.ifndef MONITOR_PAGE
MONITOR_PAGE = $FF
.endif
.assert (MONITOR_PAGE = $FE) | (MONITOR_PAGE = $FF), "MONITOR_PAGE is $FE (68A 8K) or $FF (68A2)."

.cpu M6800
.include <ascii.inc>
.include "Hardware.asm"

; ---------------------------------------------------------------------------------------------------------------------
; Hardware

;; The PIA at $F700's port A (or its direction register), which power-on makes all inputs. The monitor does not
;; read it; OSI's paper tape reader routine for <InputHook> does, with bits 0-6 the character and bit 7 the sprocket
;; hole. On a Model 500 board the same PIA's other port drives address lines A16 and A17.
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

;; Where <InputCharacter> goes while <InputHookOn> is not zero, by a JMP, so the return address is
;; <InputCharacter>'s caller's. The routine gets a character into A, then jumps to <EchoKey::Mask> to have it checked
;; and echoed, or returns it itself. Either way it must keep B and X, as <ReadHexByte> and <Load> rely on
;; <InputCharacter> doing.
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

    .org MONITOR_PAGE * $100

;; Waits for a character from the terminal, or the input hook, and echoes it. B and X are kept as long as the input
;; hook keeps them too.
;; Out: A = the character, with bit 7 clear
;; Keeps: B, X
;; Also: INCH (OSI68A), INEEE (OSI68A)
.proc InputCharacter
    jmp ChooseInput

    ; Three bytes no code reaches: they read as asra and a bcc back to the PROM's first byte.
    .byte $47, $24, $FA
.endproc

;; Takes the character the ACIA has received and echoes it, or waits for another for a rubout.
;; Out: A = the character, with bit 7 clear
;; Keeps: B, X
.proc EchoKey
    ldaa AciaData

    ;; Where an input hook's routine sends the character it has in A, to have bit 7 cleared, rubout skipped and the
    ;; character echoed.
    Mask:
    anda #$7F
    cmpa #Ascii::DEL
    beq InputCharacter
    jmp WriteCharacter
.endproc

;; Reads keys until a hex digit comes, starting the monitor again for an R.
;; Out: A = the digit, its low four bits the value: '0' to '9', or 'A' to 'F' moved down to follow '9'
;; Keeps: B, X
;; Also: INHEX (OSI68A)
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
;; Also: BADDR (OSI68A)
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
;; Also: OUTHL (OSI68A)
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
;; Also: OUTHR (OSI68A)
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
;; Also: OUTCH (OSI68A), OUTEEE (OSI68A)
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
;; Also: OUTS (OSI68A)
.proc PrintSpace
    ldaa #Ascii::SP
    bra WriteCharacter
.endproc

    ; Three bytes no code reaches.
    .byte $00, $00, $00

;; Starts the monitor: sets up the terminal's ACIA and the stack, starts a line and takes a command.
;; Also: CONTROL (OSI68A)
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

    ; G: RTI pulls the registers from the image above the stack, which leaves the program's stack at its top.
    rti
.endproc

;; Sends input to the hook in RAM while it is on; otherwise waits for a key from the terminal. B and X are kept as
;; long as the input hook keeps them too.
;; Out: A = the character, with bit 7 clear
;; Keeps: B, X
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
.assert * = MONITOR_PAGE * $100 + $FA, "The jump's address, 8 bytes from the end, is the IRQ vector."

;; The SWI, NMI and RESET vectors, after the IRQ vector, high bytes first as the 6800 reads them. The 68A 8K's reach
;; the 6800 at $FFFA-$FFFF only where its PROM answers at $FF00 too, as on the Model 400.
Vectors:
    .dbyt Reset
    .dbyt NmiHandler
    .dbyt PowerOn
.assert Vectors = MONITOR_PAGE * $100 + $FA, "The vectors are the PROM's last six bytes."
