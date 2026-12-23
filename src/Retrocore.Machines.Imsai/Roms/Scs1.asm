; retrocore: style=strict
;; IMSAI's Self-Contained System, SCS-1, for the IMSAI 8080: a monitor, a line editor and an assembler that keep their
;; files in memory, in the 4 KB at $0000. It assembles byte-identically to Rev. 2, of October 6, 1976, as z80pack's
;; scs1.hex has it (ImsaiProgramSourceTests).
;;
;; The user types commands of four letters on the terminal, which <Commands::Table> lists, and lines that start with a
;; line number, which go into the current file. The files are lists of such lines, and <Assembler::Assemble> assembles
;; the current one into memory.
;;
;; The names IMSAI's listing uses are kept as historical names.

.cpu I8080

.include "Scs1Equates.asm"

.org $0000

;; What is at the bottom of memory.
.scope Vectors

;; Starts the system, with no files and no break points.
.proc Start
    jmp SetUp
.endproc

;; Goes back to the system, which keeps its files.
.proc Restart
    jmp Monitor
.endproc

.org $0008

;; Where <RESTART_1> goes, which a break point puts in a program.
.proc Break
    jmp BreakPointCommands::Reached
.endproc

.endscope

.org $0040

;; Sets the terminal and the memory up.
;; Also: INITA (SCS76)
.proc SetUp
    ; The 8251 takes the first byte as its mode or, if it has had one, as a command. Either way the next is a command,
    ; to reset it.
    mvi a,ANY_MODE
    out TERMINAL_STATUS
    mvi a,USART_RESET
    out TERMINAL_STATUS
    mvi a,USART_MODE
    out TERMINAL_STATUS
    mvi a,USART_COMMAND
    out TERMINAL_STATUS

    ; No files.
    lxi h,CurrentFile
    mvi c,FILE_COUNT * FILE_SIZE
    xra a

    ;; Clears a byte.
    ;; Also: INIT2 (SCS76)
    NextFileByte:
    mov m,a
    inx h
    dcr c
    jnz NextFileByte

    ; No break points.
    mvi b,BREAK_POINT_COUNT * .sizeof(BreakPoint)
    lxi h,BreakPoints

    ;; Clears a byte.
    ;; Also: INIT3 (SCS76)
    NextBreakPointByte:
    mov m,a
    inx h
    dcr b
    jnz NextBreakPointByte
    ; Falls into Monitor.
.endproc

;; What the 8251 is given for a mode or a command, before it is reset.
ANY_MODE = $AA

;; The 8251's command that resets it.
USART_RESET = $40

;; The 8251's mode: 16 clocks a bit, 8 data bits, no parity and 2 stop bits.
USART_MODE = $CE

;; The 8251's command: receive, send, tell the terminal to, and forget errors.
USART_COMMAND = $37

;; Reads a line, and runs its command or puts it in the file. Every command comes back here, and every error.
;; Also: EOR (SCS76)
.proc Monitor
    lxi sp,STACK_TOP
    call Console::NewLine
    call Console::ReadLine
    inx h
    mov a,m

    ; A digit, or a character before the digits.
    cpi '9' + 1
    jc Editor::PutLine

    call Commands::ReadParameters
    call Commands::Run
    jmp Monitor
.endproc

.include "Scs1Console.asm"
.include "Scs1Commands.asm"
.include "Scs1Numbers.asm"
.include "Scs1Memory.asm"
.include "Scs1Files.asm"
.include "Scs1Editor.asm"
.include "Scs1Assembler.asm"
.include "Scs1Instructions.asm"
.include "Scs1Opcodes.asm"
.include "Scs1Operands.asm"
.include "Scs1Errors.asm"
.include "Scs1BreakPoints.asm"
