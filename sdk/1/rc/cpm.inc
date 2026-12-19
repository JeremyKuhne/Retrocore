; retrocore: style=strict
;; The portable macros' routines under CP/M: the BDOS's console, on every Z80 machine that runs CP/M
;;
;; `rc/z80.inc` includes it inside <Rc> on a `cpm` target. CP/M owns the console, so the routines are the
;; environment's, not a machine's: they write and read through the BDOS, which ends a line with a Return and a line
;; feed. A line is edited as the CCP edits a command: Backspace or Delete rubs out, Control-X starts the line again.
;; Keys past the line's room are dropped, unseen, until Return or a line feed, which also ends a line.
;; CP/M has no call that clears the screen, so <Clear> writes the terminal's own control where it is known, the
;; Kaypro II's, and elsewhere a screen of new lines, which moves the old text off and leaves the cursor at the bottom
;; left.

;; The rows a screen of new lines moves the old text up by.
SCREEN_LINES = 24

.if .defined(RC_MACHINE_KAYPRO)
;; The Kaypro II's control that clears its screen and homes the cursor, the ADM-3A's.
CLEAR_SCREEN = Ascii::SUB
.endif

;; What <DIRECT_CONSOLE_IO> takes in E to read a key, if one is waiting, rather than write a character.
READ_IF_READY = $FF

.section BSS

;; <READ_CONSOLE_BUFFER>'s buffer: the most characters it takes, the count it read, then the characters.
.struct ConsoleBuffer
    ;; The most characters the line takes, which <GetLine> sets.
    MAXIMUM_LENGTH .byte
    ;; The characters the BDOS read.
    LENGTH .byte
    ;; The characters, without the Return.
    CHARACTERS .res 255
.endstruct

;; The line the BDOS reads, before <GetLine> copies it to the program's buffer.
LineBlock:
    .res .sizeof(ConsoleBuffer)

.section CODE

;; Writes a character through the BDOS's console output; <RC_NEWLINE> writes a Return and a line feed.
;; In: A = the character, in ASCII
;; Keeps: A, BC, DE, HL, IX, IY
.proc PutChar
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    PUSH IY
    CP RC_NEWLINE
    JR NZ,Write
    CALL WriteCharacter
    LD A,LINE_FEED

    Write:
    CALL WriteCharacter
    POP IY
    POP IX
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Writes a character through the BDOS's console output, which keeps no register.
;; In: A = the character
.proc WriteCharacter
    LD E,A
    LD C,CONSOLE_OUTPUT
    JP BdosEntry
.endproc

;; Waits for a key, without showing it, through the BDOS's direct console input.
;; Out: A = its character, in ASCII; <RC_NEWLINE> for Return
;; Keeps: BC, DE, HL, IX, IY
.proc GetKey
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    PUSH IY

    NotYet:
    LD E,READ_IF_READY
    LD C,DIRECT_CONSOLE_IO
    CALL BdosEntry
    OR A
    JR Z,NotYet
    POP IY
    POP IX
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Reads a line through the BDOS's line editor, copies it to the program's buffer and ends it with its 0, then starts
;; a new line, as the BDOS leaves the cursor on the line read.
;; Out: A = the line's characters, without the 0
;; Keeps: BC, DE, HL, IX, IY
.proc GetLine
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    PUSH IY
    LD A,[LineRoom]
    LD [LineBlock + ConsoleBuffer::MAXIMUM_LENGTH],A
    LD DE,LineBlock
    LD C,READ_CONSOLE_BUFFER
    CALL BdosEntry

    ; The BDOS ends the read as soon as the line fills, before its Return: the keys up to the Return are dropped,
    ; unseen. A line it ended at the Return is shorter than its room, or empty.
    LD A,[LineBlock + ConsoleBuffer::LENGTH]
    OR A
    JR Z,Read
    LD HL,LineRoom
    CP [HL]
    JR C,Read

    NextDropped:
    LD E,READ_IF_READY
    LD C,DIRECT_CONSOLE_IO
    CALL BdosEntry
    CP RETURN
    JR Z,Read
    CP LINE_FEED
    JR NZ,NextDropped

    Read:
    LD A,RETURN
    CALL WriteCharacter
    LD A,LINE_FEED
    CALL WriteCharacter

    ; The characters go to the program's buffer, as many as it has room for: with a maximum of 0, the BDOS still
    ; takes a character.
    LD A,[LineRoom]
    LD C,A
    LD A,[LineBlock + ConsoleBuffer::LENGTH]
    CP C
    JR C,Fits
    LD A,C

    Fits:
    LD C,A
    LD B,0
    PUSH AF
    OR A
    JR Z,Copied
    LD HL,LineBlock + ConsoleBuffer::CHARACTERS
    LD DE,[LineBuffer]
    LDIR

    Copied:
    POP AF
    CALL EndLine
    POP IY
    POP IX
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Clears the screen: the terminal's control where it is known, else a screen of new lines.
;; Keeps: BC, DE, HL, IX, IY
.proc Clear
    .if .defined(CLEAR_SCREEN)
    LD A,CLEAR_SCREEN
    JP PutChar
    .else
    PUSH BC
    LD B,SCREEN_LINES

    NextLine:
    LD A,RC_NEWLINE
    CALL PutChar
    DJNZ NextLine
    POP BC
    RET
    .endif
.endproc

;; Goes back to the CCP's prompt through a warm boot. It never returns.
.proc Exit
    JP WarmBoot
.endproc
