; retrocore: style=strict
;; The VIOROM's system monitor: its start and the reading of a command, for Viorom.asm.

;; The monitor. A command is a letter, then hexadecimal numbers with a comma or a space between them, and Return. A key
;; pressed while memory is shown, tested or compared, or the cassette is used, stops the command.
.scope Monitor

;; Starts the monitor, for <Vectors::RunMonitor>.
;; Also: MONT (VIOFM77)
.proc Start
    lxi sp,MONITOR_STACK

    ; Sets the SIO 2's 8251 up, whatever it waited for: the second byte resets it if the first was taken as a command
    ; or as the mode, and the third is then the mode, 16 clocks a bit, 7 data bits and 1.5 stop bits.
    mvi a,USART_MODE
    out STATUS_PORT
    cma
    out STATUS_PORT
    cma
    out STATUS_PORT
    mvi a,USART_COMMAND
    out STATUS_PORT
    call Terminal::Initialize
    lxi h,SignOn
    call Console::WriteText
    ; Falls into Prompt.
.endproc

;; What the 8251 is given for its mode. Its complement, $55, is a command that resets it.
USART_MODE = $AA

;; What the 8251 is given for its command: receive, send, and tell the device to.
USART_COMMAND = $27

;; Asks for a command and runs it. Also where a command ends that an error or a key stops.
;; Also: PRMPT (VIOFM77)
.proc Prompt
    lxi sp,MONITOR_STACK
    call Console::NewLine
    mvi a,'?'
    call Terminal::Write
    call Console::Read
    mov b,a
    lxi d,Prompt
    push d
    lhld UserCommands
    mov a,h
    ora a
    mov a,b
    jz OwnTable
    call Tables::Find
    jnz Run

    ;; Looks in the firmware's table.
    ;; Also: NUCMD (VIOFM77)
    OwnTable:
    mov a,b
    lxi h,Tables::MonitorCommands
    call Tables::Find
    rz
    mvi b,1

    ;; Runs the command's routine, which returns to the prompt. B = 1 for the firmware's own, and those that share code
    ;; count it up or down to tell themselves apart.
    ;; Also: FNDCMD (VIOFM77)
    Run:
    pchl
.endproc

;; What the monitor says first.
;; Also: SIGNON (VIOFM77)
SignOn:
    .byte "IMSAI SMP/80.0", 0

;; IMSAI's copyright, which is not shown.
CopyrightNotice:
    .byte "COPYRIGHT 6/77"

.endscope
