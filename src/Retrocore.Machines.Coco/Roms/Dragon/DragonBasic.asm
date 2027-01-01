;; DRAGON BASIC ($8000-$BFFF): THE ROMS OF THE DRAGON 32, 64, 200 AND 200-E
;;
;; The Dragon's 16K ROM is Microsoft BASIC for the 6809 as Dragon Data's computers have it: the code of the Color
;; Computer's Color BASIC and Extended Color BASIC, in one ROM and another order, with its own tokens and its own
;; routines for the hardware.
;;
;; The ROM starts with a table of JMPs to the routines that need the hardware (<HWINIT_ENTRY> on), which BASIC
;; calls through too, and the Color Computer's table of ROM calls is at $A000 (<POLCAT>). The interrupt vectors at
;; the top (<VECTRS>) point into page 1 of RAM, where each is a JMP a program can change. The same way, BASIC calls
;; most of its device handling through the RAM hooks <RVEC0> to <RVEC24>, which DragonDOS replaces with JMPs.
;;
;; A program line is stored crunched (<CRUNCH>), with each reserved word a one-byte token: commands from $80, and
;; functions as $FF and a second byte. The interpreter (<NEWSTT>) finds a token's routine through the tables in
;; <COMVEC>, one for BASIC and one for a cartridge. Errors load their code into B and jump to <ERROR>. Numbers are
;; five-byte floating point, an exponent and four bytes of mantissa, in <FPA0> and <FPA1> while they are worked on.
;;
;; Three symbols choose the ROM, and each assembles byte-identically:
;;
;; - DRAGON = 32, the default, builds the Dragon 32's.
;; - DRAGON = 64 builds the Dragon 64's, with its serial port (<SERIN>, <SEROUT>), a choice of printer port
;;   (<LPTSND>), MEM and VARPTR above 32767 (`MEM64`), and EXEC 48000 (`EXEC64K`), which moves BASIC to the top of
;;   RAM. DRAGON = 200 builds the Dragon 200's and the Tano Dragon's, the same but for its mark (<ROMMARK>).
;; - RAM64K = 1 with either builds the second ROM, which the 64K mode copies to $C000 and runs there. It has no
;;   hardware start-up, and a key held down repeats (`KEYRPT`).
;; - SPANISH = 1 with DRAGON = 200 builds the Dragon 200-E's version 1.4 of both, with a second character set
;;   (`SWAPSET`), accents (`ACCENTED`) and a letter with a tilde on the keyboard.
;;
;; Labels follow the names Microsoft's BASIC and Spectral Associates' Color BASIC and Extended BASIC Unravelled use
;; where they have them, as ColorBasic.asm and ExtendedBasic.asm do. The hardware's routines are explained in Smeed
;; and Sommerville's Inside the Dragon (1983) and the Dragon 64's supplement. The comments are our own.
;;
;; Maintained by hand. DragonRomSourceTests check that each ROM assembles byte-identically.

.ifndef DRAGON
DRAGON = 32
.endif
.ifndef RAM64K
RAM64K = 0
.endif
.ifndef SPANISH
SPANISH = 0
.endif
.assert (DRAGON = 32) | (DRAGON = 64) | (DRAGON = 200), "DRAGON is 32, 64 or 200."
.assert (RAM64K = 0) | (RAM64K = 1) & (DRAGON != 32), "RAM64K is 0 or 1, and the Dragon 32 has no 64K mode."
.assert (SPANISH = 0) | (SPANISH = 1) & (DRAGON = 200), "SPANISH is 0 or 1, and the Spanish Dragon is a 200."

;; The DAC's middle level as sound sends it: a Dragon 64 leaves bit 1, the printer's strobe, low,
;; but for the high level that PLAY's V command sets.
.if DRAGON = 32
DACMID = $7E
.else
DACMID = $7C
.endif

.cpu M6809
.include <ascii.inc>
.include "../ColorBasicEquates.asm"
.include "../ExtendedBasicEquates.asm"
.include "DragonBasicEquates.asm"

.if RAM64K
ROMBASE = $C000
.else
ROMBASE = $8000
.endif
.org ROMBASE

;; The routines that need the Dragon's hardware, each a JMP: a program calls one here, and the ROM itself does too,
;; so a machine with other hardware needs only other routines behind the same table. DragonDOS and Dragon 64
;; BASIC's 64K mode keep it.
;;
;; <HWINIT_ENTRY> sets up the PIAs and the SAM, then returns through Y. In the 64K mode's ROM it is the cold start
;; instead, and <SWINIT_ENTRY> the warm start.
;; See: <HWINIT>
HWINIT_ENTRY:
.if RAM64K
.if SPANISH
    JMP COLDSTE                     ; this ROM's start, once it has been copied to RAM
.else
    JMP COLDST64                    ; this ROM's start, once it has been copied to RAM
.endif
.else
    JMP HWINIT
.endif
;; Sets up the RAM the hardware's routines use.
;;
;; See: <SWINIT>
SWINIT_ENTRY:
.if RAM64K
    JMP BAWMST                      ; the 64K mode's warm start
.else
    JMP SWINIT
.endif
;; Reads the keyboard. See: <KEYIN>
KEYIN_ENTRY:
    JMP KEYIN

;; Blinks the cursor. See: <BLINK>
BLINK_ENTRY:
    JMP BLINK

;; Writes a character to the screen. See: <SCRCHR>
SCRCHR_ENTRY:
    JMP SCRCHR

;; Writes a character to the printer. See: <PRINTR>
PRINTR_ENTRY:
    JMP PRINTR

;; Reads the joysticks. See: <GETJOY>
GETJOY_ENTRY:
    JMP GETJOY

;; Starts the cassette motor. See: <MOTORGO>
MOTORON_ENTRY:
    JMP MOTORGO

;; Stops the cassette motor. See: <MOTORSTOP>
MOTOROFF_ENTRY:
    JMP MOTORSTOP

;; Writes a cassette leader. See: <WRLDR>
WRLDR_ENTRY:
    JMP WRLDR

;; Writes a byte to the cassette. See: <SNDBYTE>
SNDBYTE_ENTRY:
    JMP SNDBYTE

;; Starts the cassette and finds a leader. See: <CASON>
CASON_ENTRY:
    JMP CASON

;; Reads a byte from the cassette. See: <RDBYTE>
RDBYTE_ENTRY:
    JMP RDBYTE

;; Reads a bit from the cassette. See: <RDBIT>
RDBIT_ENTRY:
    JMP RDBIT

;; Reads a byte from the serial port. See: <SERIN>
SERIN_ENTRY:
    JMP SERIN

;; Writes a byte to the serial port. See: <SEROUT>
SEROUT_ENTRY:
    JMP SEROUT

;; Sets the serial port's speed. See: <SERSET>
SERSET_ENTRY:
    JMP SERSET

;; The commands' and operators' reserved words, in token order from $80.
COMWRD:
    KEYWORD "FOR"
    KEYWORD "GO"
    KEYWORD "REM"
    KEYWORD "'"
    KEYWORD "ELSE"
    KEYWORD "IF"
    KEYWORD "DATA"
    KEYWORD "PRINT"
    KEYWORD "ON"
    KEYWORD "INPUT"
    KEYWORD "END"
    KEYWORD "NEXT"
    KEYWORD "DIM"
    KEYWORD "READ"
    KEYWORD "LET"
    KEYWORD "RUN"
    KEYWORD "RESTORE"
    KEYWORD "RETURN"
    KEYWORD "STOP"
    KEYWORD "POKE"
    KEYWORD "CONT"
    KEYWORD "LIST"
    KEYWORD "CLEAR"
    KEYWORD "NEW"
    KEYWORD "DEF"
    KEYWORD "CLOAD"
    KEYWORD "CSAVE"
    KEYWORD "OPEN"
    KEYWORD "CLOSE"
    KEYWORD "LLIST"
    KEYWORD "SET"
    KEYWORD "RESET"
    KEYWORD "CLS"
    KEYWORD "MOTOR"
    KEYWORD "SOUND"
    KEYWORD "AUDIO"
    KEYWORD "EXEC"
    KEYWORD "SKIPF"

;; The rest of the commands' and operators' reserved words, in token order from <TK_DEL>.
XCOMWRD:
    KEYWORD "DEL"
    KEYWORD "EDIT"
    KEYWORD "TRON"
    KEYWORD "TROFF"
    KEYWORD "LINE"
    KEYWORD "PCLS"
    KEYWORD "PSET"
    KEYWORD "PRESET"
    KEYWORD "SCREEN"
    KEYWORD "PCLEAR"
    KEYWORD "COLOR"
    KEYWORD "CIRCLE"
    KEYWORD "PAINT"
    KEYWORD "GET"
    KEYWORD "PUT"
    KEYWORD "DRAW"
    KEYWORD "PCOPY"
    KEYWORD "PMODE"
    KEYWORD "PLAY"
    KEYWORD "DLOAD"
    KEYWORD "RENUM"
    KEYWORD "TAB("
    KEYWORD "TO"
    KEYWORD "SUB"
    KEYWORD "FN"
    KEYWORD "THEN"
    KEYWORD "NOT"
    KEYWORD "STEP"
    KEYWORD "OFF"
    KEYWORD "+"
    KEYWORD "-"
    KEYWORD "*"
    KEYWORD "/"
    KEYWORD "^"
    KEYWORD "AND"
    KEYWORD "OR"
    KEYWORD ">"
    KEYWORD "="
    KEYWORD "<"
    KEYWORD "USING"

;; The commands' routines, in token order from $80.
COMDSP:
    .dbyt FOR
    .dbyt GO
    .dbyt REM
    .dbyt REM                       ; '
    .dbyt REM                       ; ELSE
    .dbyt IF
    .dbyt DATA
    .dbyt PRINT
    .dbyt ON
    .dbyt INPUT
    .dbyt END
    .dbyt NEXT
    .dbyt DIM
    .dbyt READ
    .dbyt LET
    .dbyt RUN
    .dbyt RESTORE
    .dbyt RETURN
    .dbyt STOP
    .dbyt POKE
    .dbyt CONT
    .dbyt LIST
    .dbyt CLEAR
    .dbyt NEW
    .dbyt DEF
    .dbyt CLOAD
    .dbyt CSAVE
    .dbyt OPEN
    .dbyt CLOSE
    .dbyt LLIST
    .dbyt SET
    .dbyt RESET
    .dbyt CLS
    .dbyt MOTOR
    .dbyt SOUND
    .dbyt AUDIO
    .dbyt EXEC
    .dbyt SKIPF
    .dbyt DEL
    .dbyt EDIT
    .dbyt TRON
    .dbyt TROFF
    .dbyt LINE
    .dbyt PCLS
    .dbyt PSET
    .dbyt PRESET
    .dbyt SCREEN
    .dbyt PCLEAR
    .dbyt COLOR
    .dbyt CIRCLE
    .dbyt PAINT
    .dbyt GET
    .dbyt PUT
    .dbyt DRAW
    .dbyt PCOPY
    .dbyt PMOD
    .dbyt PLAY
    .dbyt DLOAD
    .dbyt RENUM

;; The functions' reserved words, in token order from $FF $80.
FUNWRD:
    KEYWORD "SGN"
    KEYWORD "INT"
    KEYWORD "ABS"
    KEYWORD "POS"
    KEYWORD "RND"
    KEYWORD "SQR"
    KEYWORD "LOG"
    KEYWORD "EXP"
    KEYWORD "SIN"
    KEYWORD "COS"
    KEYWORD "TAN"
    KEYWORD "ATN"
    KEYWORD "PEEK"
    KEYWORD "LEN"
    KEYWORD "STR$"
    KEYWORD "VAL"
    KEYWORD "ASC"
    KEYWORD "CHR$"
    KEYWORD "EOF"
    KEYWORD "JOYSTK"
    KEYWORD "FIX"
    KEYWORD "HEX$"
    KEYWORD "LEFT$"
    KEYWORD "RIGHT$"
    KEYWORD "MID$"
    KEYWORD "POINT"
    KEYWORD "INKEY$"
    KEYWORD "MEM"
    KEYWORD "VARPTR"
    KEYWORD "INSTR"
    KEYWORD "TIMER"
    KEYWORD "PPOINT"
    KEYWORD "STRING$"
    KEYWORD "USR"

;; The functions' routines, in token order from $FF $80.
FUNDSP:
    .dbyt SGN
    .dbyt INT
    .dbyt ABS
    .dbyt POS
    .dbyt RND
    .dbyt SQR
    .dbyt LOG
    .dbyt EXP
    .dbyt SIN
    .dbyt COS
    .dbyt TAN
    .dbyt ATN
    .dbyt PEEK
    .dbyt LEN
    .dbyt STR
    .dbyt VAL
    .dbyt ASC
    .dbyt CHR
    .dbyt EOF
    .dbyt JOYSTK
    .dbyt FIX
    .dbyt HEXDOL
    .dbyt LEFT
    .dbyt RIGHT
    .dbyt MID
    .dbyt POINT
    .dbyt INKEY
    .dbyt MEM
    .dbyt VARPT
    .dbyt INSTR
    .dbyt TIMER
    .dbyt PPOINT
    .dbyt STRING
    .dbyt USRCALL

;; The operators: each one's precedence, then its routine, in token order from <TK_PLUS>.
OPTAB:
    .byte $79
    .dbyt FPADD                     ; +
    .byte $79
    .dbyt FPSUB                     ; -
    .byte $7B
    .dbyt FPMUL                     ; *
    .byte $7B
    .dbyt FPDIV                     ; /
    .byte $7F
    .dbyt XPOWER                    ; ^
    .byte $50
    .dbyt ANDOP                     ; AND
    .byte $46
    .dbyt OROP                      ; OR

;; The errors' two-letter names, in code order.
ERRTAB:
    .byte "NF", "SN", "RG", "OD", "FC", "OV", "OM", "UL", "BS", "DD", "/0", "ID", "TM", "OS", "LS", "ST"
    .byte "CN", "UF", "FD", "AO", "DN", "IO", "FM", "NO", "IE", "DS", "NE"

;; " ERROR", after an error's name.
MSGERR:
    .byte " ERROR", 0

;; " IN ", before the line an error happened in.
MSGIN:
    .byte " IN ", 0

;; The prompt on a line of its own: OK. The 200-E's 64K mode prompts with `OKEY`.
MSGOK:
.if SPANISH & RAM64K
    .byte Ascii::CR, "oK", Ascii::CR, 0
.else
    .byte Ascii::CR, "OK", Ascii::CR, 0
.endif
;; BREAK, on a line of its own.
MSGBRK:
    .byte Ascii::CR, "BREAK", 0

;; Searches the stack for the FOR of a loop: the one whose variable is in <VARDES>, or with <VARDES> zero the
;; innermost, whose variable it then sets.
;;
;; Out:  X = the FOR's entry, zero = set when found
FNDFOR:
    LEAX 4,S                        ; past this routine's and its caller's returns
FNDFOR_NEXT:
    LDB #18                         ; a FOR entry's size
    STX TEMPTR
    LDA ,X
    SUBA #TK_FOR
    BNE FNDFOR_DONE                 ; not a FOR entry: the end of the loops
    LDX 1,X                         ; its variable
    STX TMPTR1
    LDX VARDES
    BEQ FNDFOR_FIRST
    CMPX TMPTR1
    BEQ FNDFOR_DONE
    LDX TEMPTR
    ABX
    BRA FNDFOR_NEXT
FNDFOR_FIRST:
    LDX TMPTR1
    STX VARDES
FNDFOR_DONE:
    LDX TEMPTR
    TSTA
    RTS

;; Checks for room, then moves a block of memory up, as <MOVEUP_UNCHECKED> does.
;;
;; In:   D = the block's new end
MOVEUP:
    BSR CHKMEM
;; Moves the bytes from <V47> up to <V43> so that they end at <V41>, starting from the top.
;;
;; Out:  V45 = the block's new start
MOVEUP_UNCHECKED:
    LDU V41
    LEAU 1,U
    LDX V43
    LEAX 1,X
MOVEUP_LOOP:
    LDA ,-X
    PSHU A
    CMPX V47
    BNE MOVEUP_LOOP
    STU V45
CHKMEM_DONE:
    RTS

;; Checks that B more words fit on the stack.
;;
;; In:   B = the words
;; Errors: ?OM ERROR when they don't
GETSTK:
    CLRA
    ASLB
    ADDD ARYEND
;; Checks that memory up to D, and 58 bytes more, stays below the stack.
;;
;; In:   D = the address
;; Errors: ?OM ERROR when it doesn't
CHKMEM:
    ADDD #58
    BLO OMERR
    STS BOTSTK
    CMPD BOTSTK
    BLO CHKMEM_DONE
;; Raises ?OM ERROR: out of memory.
OMERR:
    LDB #ERR_OM
;; The error handler: stops the cassette and the sound, resets the stack, shows ?, the error's name and ERROR,
;; and the line when a program was running, then prompts.
;;
;; In:   B = the error's code
;; Calls: RVEC16, RVEC17
ERROR:
    JSR RVEC16
    JSR RVEC17
    JSR MOTOROFF_ENTRY
    JSR SNDOFF
    JSR RSTSTK
    CLR DEVNUM
    JSR NEWLIN                       ; at the start of a line
    JSR OUTQST                       ; ?
    LDX #ERRTAB
ERROR_SHOW:
    ABX
    BSR ERRCHR
    BSR ERRCHR
    LDX #MSGERR-1
;; Shows a message, then the line number when a program was running, then prompts.
;;
;; In:   X = the message, less one
REPORT:
    JSR STROUT1
    LDA CURLIN
    INCA
    BEQ OKPRMT                      ; direct mode
    JSR INPRT                      ; IN and the line
;; Prompts with <MSGOK>, then runs the direct-mode loop, <MAINLP>.
OKPRMT:
    JSR NEWLIN
.if SPANISH & RAM64K
    LDX #OKEY
.else
    LDX #MSGOK
.endif
    JSR STROUT1
;; The direct-mode loop: reads a line, then adds it to the program when it starts with a line number, and runs it
;; otherwise. A line read from a cassette file must be numbered.
;;
;; Errors: ?DS ERROR for an unnumbered line in a file
MAINLP:
    JSR LINEIN
    LDU #$FFFF
    STU CURLIN                      ; direct mode
    BCS MAINLP                      ; BREAK
    TST CINBFL
    LBNE LDEND                      ; the file's end
    STX CHARAD
    JSR GETNCH
    BEQ MAINLP                      ; an empty line
    BCS EDITLN                      ; a line number
    LDB #ERR_DS
    TST DEVNUM
    BNE ERROR
    JSR CRUNCH                       ; crunch it
MAINLP_RUN:
    JMP GONE                       ;   and run it

;; Shows one character of an error's name.
;;
;; In:   X = the character
ERRCHR:
    LDA ,X+
    JMP OUTCH

;; Adds a numbered line to the program, replacing the line with its number, or deletes that line when nothing
;; follows the number. Variables are cleared and the lines relinked.
EDITLN:
    JSR LINGET                       ; BINVAL = the line number
EDITLN_NUMBER:
    LDX BINVAL
    STX LINHDR                      ; the number goes before the text, ready to copy
    JSR CRUNCH                       ; crunch the rest: B = its length
    STB TMPLOC
    BSR FINDLN
    BLO EDITLN_INSERT               ; no line with that number
    LDD V47
    SUBD ,X                         ; minus the old line's length
    ADDD VARTAB
    STD VARTAB
    LDU ,X                          ; close up the gap
EDITLN_CLOSE:
    PULU A
    STA ,X+
    CMPX VARTAB
    BNE EDITLN_CLOSE
EDITLN_INSERT:
    LDA LINBUF
    BEQ EDITLN_DONE                 ; only a number: the line is deleted
    LDD VARTAB
    STD V43
    ADDB TMPLOC
    ADCA #0
    STD V41
    JSR MOVEUP                      ; make room where the line goes
    LDU #LINHDR-2                   ; the link, the number and the text
EDITLN_COPY:
    PULU A
    STA ,X+
    CMPX V45
    BNE EDITLN_COPY
    LDX V41
    STX VARTAB
EDITLN_DONE:
    BSR CLRVAR
    BSR LINKLN
    BRA MAINLP

;; Relinks the program: sets each line's link to the line after it.
LINKLN:
    LDX TXTTAB
LINKLN_LINE:
    LDD ,X
    BEQ LINKLN_DONE                 ; the zero link after the last line
    LEAU 4,X                        ; the text
LINKLN_END:
    LDA ,U+
    BNE LINKLN_END
    STU ,X
    LDX ,X
    BRA LINKLN_LINE

;; Finds the program line numbered <BINVAL>, or the first line after it.
;;
;; Out:  X, V47 = the line, or the one after it, carry = set when no line has the number
FINDLN:
    LDD BINVAL
    LDX TXTTAB
FINDLN_NEXT:
    LDU ,X
    BEQ FINDLN_PAST                 ; the end of the program
    CMPD 2,X
    BLS FINDLN_DONE                 ; this line's number or past it
    LDX ,X
    BRA FINDLN_NEXT
FINDLN_PAST:
    ORCC #$01
FINDLN_DONE:
    STX V47
LINKLN_DONE:
    RTS

;; Runs NEW: erases the program and the variables.
NEW:
    BNE FINDLN_DONE                 ; something follows: an error later
;; Erases the program, then clears the variables as <CLRVAR> does.
ERASEP:
    LDX TXTTAB
    CLR ,X+
    CLR ,X+                         ; a zero link: no lines
    STX VARTAB
;; Clears the variables, strings and arrays, restores DATA, points the program at its start and resets the
;; stack, as RUN does.
CLRVAR:
    LDX TXTTAB
    JSR SETPTR
CLRHOOK:
    JSR RVEC19
;; Clears the strings, variables and arrays, restores DATA and resets the stack.
CLRSTR:
    LDX MEMSIZ
    STX STRTAB
    JSR RESTORE
    LDX VARTAB
    STX ARYTAB
    STX ARYEND
;; Resets the stack below the strings, empties the string descriptor stack, and forgets where a program stopped,
;; so CONT cannot continue it.
RSTSTK:
    LDX #STRSTK
    STX TEMPPT
    LDX ,S                          ; the return address
    LDS FRETOP
    CLR ,-S                         ; a zero ends the FOR search
    CLR OLDPTR
    CLR OLDPTR+1
    CLR ARYDIS
    JMP ,X

;; Runs FOR v=start TO end STEP s: sets the variable, then puts on the stack an 18-byte entry: the FOR token, the
;; variable's address, the step and its sign, the end, the line number and where the loop's body starts. An
;; entry already there for the variable is replaced.
FOR:
    LDA #$80
    STA ARYDIS                      ; the variable must not be an array
    JSR LET                      ; the assignment: v=start
    JSR FNDFOR
    LEAS 2,S
    BNE FOR_NEW
    LDX TEMPTR                      ; drop the variable's old loop and those inside it
    LEAS B,X
FOR_NEW:
    LDB #9
    JSR GETSTK
    JSR SKPSTM                       ; X = the end of the statement
    LDD CURLIN
    PSHS A,B,X
    LDB #TK_TO
    JSR SYNCHR
    JSR CKNUM
    JSR FRMNUM                       ; the end value
    LDB FP0SGN
    ORB #$7F
    ANDB FPA0
    STB FPA0                        ; packed form: the sign in the mantissa's top bit
    LDY #FORSTP
    JMP PUSHF0                      ; push it, then come back to FORSTP

;; Finishes FOR: pushes the step, 1 unless STEP gives one, its sign, the variable's address and the FOR token.
FORSTP:
    LDX #FPONE
    JSR MOVFM
    JSR GETCCH
    CMPA #TK_STEP
    BNE FORSTP_PUSH
    JSR GETNCH
    JSR FRMNUM
FORSTP_PUSH:
    JSR SIGN
    JSR PUSHFP
    LDD VARDES
    PSHS A,B
    LDA #TK_FOR
    PSHS A
;; The interpreter's loop: checks for BREAK, then runs the next statement, moving to the next line at a line's
;; end, and ends the program after its last line.
;;
;; Errors: ?SN ERROR when a statement is followed by anything but a colon or the line's end
;; Calls: RVEC20
NEWSTT:
    JSR RVEC20
    ANDCC #$AF                      ; let interrupts in
    BSR ISCNTC
    LDX CHARAD
    STX TINPTR                      ; where this statement starts, for STOP and CONT
    LDA ,X+
    BEQ NEWSTT_LINE
    CMPA #':'
    BEQ GONE
SNERR1:
    JMP SNERR
NEWSTT_LINE:
    LDA ,X++                        ; the next line's link: zero after the last line
    STA ENDFLG
    LBEQ ENDPRG                     ; it ends the program
XVEC20_NUMBER:
    LDD ,X+
    STD CURLIN
    STX CHARAD                      ; GETNCH starts after the number
    LDA TRCFLG
    BEQ GONE
.if SPANISH
    LDA #'('
.else
    LDA #'['
.endif
    JSR PUTCHR
    LDA CURLIN                      ; B still has its low byte
    JSR LINPRT
.if SPANISH
    LDA #')'
.else
    LDA #']'
.endif
    JSR PUTCHR
GONE:
    JSR GETNCH
    BSR GONE2
GONE_NEWSTT:
    BRA NEWSTT

;; Runs the statement at the character in A.
;;
;; Calls: RVEC9
GONE2:
    BEQ RESTORE_DONE                ; an empty statement
    JSR RVEC9
    TSTA
    LBPL LET                     ; not a token: an assignment
    CMPA #TK_RENUM
    BHI GONE_OTHER
    LDX COMVEC+3                    ; the command table
GONE_DISPATCH:
    ASLA                            ; two bytes a command, from $80
    TFR A,B
    ABX
    JSR GETNCH
    JMP [,X]
GONE_OTHER:
    CMPA #$FF                       ; a function token's first byte
    BEQ GONE_FUNCTION
    CMPA #TK_USING
    BLS SNERR1                 ; TAB( to USING, which start no statement
    JMP [COMVEC+13]                 ; a cartridge's commands
GONE_FUNCTION:
    JSR GETNCH
    CMPA #TK_MID
    LBEQ MIDSTR                     ; MID$(...)=
    CMPA #TK_TIMER
    LBEQ TIMEQ                      ; TIMER=
    JSR RVEC22
    BRA SNERR1

;; Runs RESTORE: READ starts again at the program's first DATA.
RESTORE:
    LDX TXTTAB
    LEAX -1,X
RESTORE_SET:
    STX DATPTR
RESTORE_DONE:
    RTS

;; Checks the keyboard while a program runs: BREAK stops it, SHIFT-@ (SHIFT-space on the 200-E) pauses it until
;; another key is pressed, and any other key is kept for INKEY$.
ISCNTC:
    JSR KEYIN_ENTRY
    BEQ ISCNTC_DONE
ISCNTC_KEY:
    CMPA #$03                       ; BREAK
    BEQ STOP
    CMPA #$13                       ; SHIFT-@, or SHIFT-space on the 200-E
    BEQ ISCNTC_PAUSE
    STA IKEYIM
ISCNTC_DONE:
    RTS
ISCNTC_PAUSE:
    JSR KEYIN_ENTRY
    BEQ ISCNTC_PAUSE
    BRA ISCNTC_KEY

;; Runs END: closes the files and ends the program with <MSGOK>.
END:
    JSR CLSALL
    JSR GETCCH
    BRA STOP_CHECK                  ; the carry clear: END

;; Runs STOP, as BREAK does: stops the program with <MSGBRK> and the line, where CONT can continue it.
STOP:
    ORCC #$01                       ; the carry set: STOP
STOP_CHECK:
    BNE CONT_DONE                   ; something follows: an error later
    LDX CHARAD
    STX TINPTR
;; Stops the program, as END when the carry is clear and as STOP when it is set.
;;
;; In:   carry = set for STOP
STOPIT:
    ROR ENDFLG
    LEAS 2,S                        ; not back to the interpreter
;; Ends the program: keeps where it stopped, for CONT, then prompts with <MSGOK> after END or shows <MSGBRK> after
;; STOP.
ENDPRG:
    LDX CURLIN
    CMPX #$FFFF
    BEQ ENDPRG_MSG                  ; direct mode: nothing to continue
    STX OLDTXT
    LDX TINPTR
    STX OLDPTR
ENDPRG_MSG:
    CLR DEVNUM
    LDX #MSGBRK-1
    TST ENDFLG
    LBPL OKPRMT
    JMP REPORT

;; Runs CONT: continues the program where STOP or BREAK stopped it.
;;
;; Errors: ?CN ERROR when it cannot be continued
CONT:
    BNE CONT_DONE
    LDB #ERR_CN
    LDX OLDPTR
    LBEQ ERROR
    STX CHARAD
    LDX OLDTXT
    STX CURLIN
CONT_DONE:
    RTS

;; Runs CLEAR size,top: sets aside size bytes of string space just below top, the first address BASIC then leaves
;; alone, and clears the variables.
;;
;; Errors: ?OM ERROR when there is not room
CLEAR:
    BEQ CLEAR_DONE
    JSR POSINT                      ; D = the string space
    PSHS A,B
    LDX MEMSIZ
    JSR GETCCH
    BEQ CLEAR_SIZE
    JSR SYNCOM
    JSR GETADR                       ; X = the top
    LEAX -1,X
    CMPX TOPRAM
    BHI CLEAR_OM
CLEAR_SIZE:
    TFR X,D
    SUBD ,S++
    BLO CLEAR_OM
    TFR D,U                         ; the start of string space
    SUBD #58
    BLO CLEAR_OM
    SUBD VARTAB
    BLO CLEAR_OM
    STU FRETOP
    STX MEMSIZ
CLEAR_DONE:
    JMP CLRHOOK
CLEAR_OM:
    JMP OMERR

;; Runs RUN: closes the files, clears the variables and runs the program from its start, or from the line given.
;;
;; Calls: RVEC18
RUN:
    JSR RVEC18
    JSR XVEC18                      ; PLAY's and DRAW's defaults
    JSR CLSALL
    JSR GETCCH
    LBEQ CLRVAR
    JSR CLRHOOK
    BRA RUN_LINE

;; Runs GOTO and GOSUB, which start with the token GO: GOSUB pushes the line and the place after it, then both go
;; to the line.
;;
;; Errors: ?SN ERROR when TO or SUB does not follow
GO:
    TFR A,B
GO_NEXT:
    JSR GETNCH
    CMPB #TK_TO
    BEQ GOTO
    CMPB #TK_SUB
    BNE SNERR2
    LDB #3
    JSR GETSTK
    LDU CHARAD
    LDX CURLIN
    LDA #TK_SUB
    PSHS A,X,U                      ; the GOSUB's entry: its token, line and place
RUN_LINE:
    BSR GOTO
    JMP NEWSTT

;; Goes to the line whose number follows, searching from the next line when the number is higher.
;;
;; Errors: ?UL ERROR when there is no such line
GOTO:
    JSR GETCCH
    JSR LINGET                       ; BINVAL = the line number
    BSR SKPLIN
    LEAX 1,X                        ; the next line
    LDD BINVAL
    CMPD CURLIN
    BHI GOTO_FIND
GOTO_START:
    LDX TXTTAB
GOTO_FIND:
    JSR FINDLN_NEXT
    BLO ULERR
;; Points <CHARAD> just before X, where <GETNCH> reads next.
;;
;; In:   X = the next character
SETPTR:
    LEAX -1,X
    STX CHARAD
SETPTR_DONE:
    RTS

;; Runs RETURN: drops the loops inside the subroutine, then continues after its GOSUB.
;;
;; Errors: ?RG ERROR without a GOSUB
RETURN:
    BNE SETPTR_DONE
    LDA #$FF
    STA VARDES                      ; matches no FOR, so the search passes them all
    JSR FNDFOR
    TFR X,S
    CMPA #TK_SUB-TK_FOR
    BEQ RETURN_POP
    LDB #ERR_RG
    .byte $8C                       ; CMPX #: skips the LDB below

;; Raises ?UL ERROR: an undefined line.
ULERR:
    LDB #ERR_UL
    JMP ERROR
SNERR2:
    JMP SNERR
RETURN_POP:
    PULS A,X,U
    STX CURLIN
    STU CHARAD
;; Runs DATA, which READ reads and running skips: goes to the statement's end.
DATA:
    BSR SKPSTM
    .byte $8C                       ; CMPX #: skips the BSR below

;; Runs REM and ': goes to the line's end.
REM:
    BSR SKPLIN
    STX CHARAD
SKIP_DONE:
    RTS

;; Finds the end of the statement: a colon or the line's end, outside quotes.
;;
;; Out:  X = the end
SKPSTM:
    LDB #':'
    .byte $86                       ; LDA #: skips the CLRB below

;; Finds the end of the line, counting the IFs on the way in <IFCTR>.
;;
;; Out:  X = the end
SKPLIN:
    CLRB
    STB CHARAC
    CLRB
    LDX CHARAD
SKIP_QUOTE:
    TFR B,A                         ; swap the terminators: inside quotes only the line's end ends it
    LDB CHARAC
    STA CHARAC
SKIP_CHAR:
    LDA ,X
    BEQ SKIP_DONE
    PSHS B
    CMPA ,S+
    BEQ SKIP_DONE
    LEAX 1,X
    CMPA #'"'
    BEQ SKIP_QUOTE
    INCA
    BNE SKIP_IF
    LEAX 1,X                        ; $FF: a function token's second byte
SKIP_IF:
    CMPA #TK_IF+1
    BNE SKIP_CHAR
    INC IFCTR
    BRA SKIP_CHAR

;; Runs IF condition THEN statements ELSE statements: a false condition skips to the ELSE that matches this IF,
;; or to the line's end. THEN or ELSE followed by a line number goes to that line; GOTO may take THEN's place.
;;
;; Errors: ?SN ERROR when THEN or GOTO does not follow the condition
IF:
    JSR FRMNUM
    JSR GETCCH
    CMPA #TK_GO
    BEQ IF_TEST
    LDB #TK_THEN
    JSR SYNCHR
IF_TEST:
    LDA FP0EXP
    BNE IF_THEN                     ; true
    CLR IFCTR
IF_SKIP:
    BSR DATA                        ; to the next statement
    TSTA
    BEQ SKIP_DONE                   ; the line's end
    JSR GETNCH
    CMPA #TK_ELSE
    BNE IF_SKIP
    DEC IFCTR                       ; an ELSE: this IF's, unless an inner IF claims it
    BPL IF_SKIP
    JSR GETNCH
IF_THEN:
    JSR GETCCH
    LBCS GOTO                       ; a line number
    JMP GONE2

;; Runs ON n GOTO and ON n GOSUB: goes to the nth line number in the list, or on to the next statement when n is
;; 0 or past the list's end.
;;
;; Errors: ?SN ERROR when GOTO or GOSUB does not follow
ON:
    JSR GETBYT                       ; FPA0+3 = n
    LDB #TK_GO
    JSR SYNCHR
    PSHS A                          ; TO or SUB
    CMPA #TK_SUB
    BEQ ON_COUNT
    CMPA #TK_TO
ON_CHECK:
    BNE SNERR2
ON_COUNT:
    DEC FPA0+3
    BNE ON_SKIP
    PULS B
    JMP GO_NEXT
ON_SKIP:
    JSR GETNCH
    BSR LINGET
    CMPA #','
    BEQ ON_COUNT
    PULS B,PC

;; Reads a line number, 0-63999.
;;
;; In:   A = the first character, carry = set when it is a digit
;; Out:  BINVAL = the number, A = the character after it
;; Errors: ?SN ERROR past 63999
LINGET:
    LDX ZERO
    STX BINVAL
LINGET_DIGIT:
    BCC LINGET_DONE                 ; not a digit
    SUBA #'0'
    STA CHARAC
    LDD BINVAL
    CMPA #$18                       ; 6400 or more: times 10 is too big
    BHI ON_CHECK
    ASLB                            ; times 10: times 4, plus itself, times 2
    ROLA
    ASLB
    ROLA
    ADDD BINVAL
    ASLB
    ROLA
    ADDB CHARAC
    ADCA #0
    STD BINVAL
    JSR GETNCH
    BRA LINGET_DIGIT

;; Runs LET, the assignment v=expression, which needs no LET.
;;
;; Errors: ?SN ERROR without =, ?TM ERROR when the types differ
LET:
    JSR PTRGET
    STX VARDES
    LDB #TK_EQUAL
    JSR SYNCHR
    LDA VALTYP
    PSHS A
    JSR FRMEVL
LET_VALUE:
    PULS A
    RORA                            ; the variable's type, in the carry
    JSR CKTYPE
    LBEQ MOVVAR                      ; numeric: store FPA0

;; Assigns the string in FPA0 to the string variable at <VARDES>, first copying it into string space unless it
;; is a literal in the program or a string just made there.
LETSTR:
    JSR RVEC21
    LDX FPA0+2                      ; the string's descriptor
    LDD FRETOP
    CMPD 2,X
    BHS LETSTR_STORE                ; its text is in the program
    CMPX VARTAB
    BLO LETSTR_STORE                ; a temporary descriptor: the string is new
LETSTR_COPY:
    LDB ,X
    JSR STRINI                       ; room for a copy
    LDX V4D
    JSR MOVSTR
    LDX #STRDES
LETSTR_STORE:
    STX V4D
    JSR FRETMS                       ; free the temporary descriptor
    LDU V4D
    LDX VARDES
    PULU A,B,Y                      ; the length and the text's address
    STA ,X
    STY 2,X
LINGET_DONE:
    RTS

;; ?REDO, asking for INPUT's line again.
MSGRDO:
    .byte "?REDO", Ascii::CR, 0

;; Handles an item INPUT or READ could not use: ?FD ERROR from a file, ?SN ERROR in the DATA's line for READ,
;; and for INPUT <MSGRDO> and the INPUT statement again.
BADINP:
    LDB #ERR_FD
    TST DEVNUM
    BEQ BADINP_READ
BADINP_ERROR:
    JMP ERROR
BADINP_READ:
    LDA INPFLG
    BEQ BADINP_REDO
    LDX DATTXT
    STX CURLIN
    JMP SNERR
BADINP_REDO:
    LDX #MSGRDO-1
    JSR STROUT1
    LDX TINPTR
    STX CHARAD
    RTS

;; Runs INPUT: reads values for the variables listed from the keyboard, after an optional prompt in quotes, or
;; with # from a file.
;;
;; Errors: ?ID ERROR in direct mode
INPUT:
    JSR NODIRECT
    BSR INPDEV
    CLR DEVNUM
    RTS
INPDEV:
    CMPA #'#'
    BNE INPDEV_PROMPT
    JSR GETDEV
    JSR CHKIN
INPDEV_FILE:
    JSR SYNCOM
INPDEV_PROMPT:
    CMPA #'"'
    BNE INPDEV_LINE
    JSR STRLIT                      ; the prompt
    LDB #';'
    JSR SYNCHR
    JSR STRPRT
INPDEV_LINE:
    LDX #LINBUF
    CLR ,X
    TST DEVNUM
    BNE INPRD                       ; a file: its first line is read for the first variable
    BSR INPLIN
    LDB #','
    STB ,X
    BRA INPRD

;; Shows ? and a space, then reads a line of input. BREAK stops the program.
;;
;; Errors: ?IE ERROR at a file's end
INPLIN:
    JSR OUTQST
    JSR OUTSPC
INPLIN_READ:
    JSR LINEIN
    BCC INPLIN_END
    LEAS 4,S
    JMP STOPIT
INPLIN_END:
    LDB #ERR_IE
    TST CINBFL
    BNE BADINP_ERROR
    RTS

;; Runs READ: takes values for the variables listed from the DATA statements, in order.
;;
;; Errors: ?OD ERROR past the last DATA
READ:
    LDX DATPTR
    .byte $86                       ; LDA #: skips the CLRA below, so A is not zero

;; Reads values for INPUT, from X, or for READ, into each variable listed. INPUT comes here, and READ past the CLRA,
;; with A not zero.
;;
;; In:   X = where the values start
INPRD:
    CLRA
    STA INPFLG
    STX DATTMP
INPRD_VAR:
    JSR PTRGET
    STX VARDES
    LDX CHARAD
    STX BINVAL                      ; the statement's place
    LDX DATTMP
    LDA ,X
    BNE INPRD_ITEM
    LDA INPFLG
    BNE READ_DATA                   ; READ: find the next DATA
    JSR RVEC10
    JSR OUTQST                       ; INPUT: ?? and another line
    BSR INPLIN
INPRD_ITEM:
    STX CHARAD
    JSR GETNCH
    LDB VALTYP
    BEQ INPRD_NUMBER
    LDX CHARAD
    STA CHARAC
    CMPA #'"'
    BEQ INPRD_STRING                ; a quoted string ends at the quote
    LEAX -1,X
    CLRA
    STA CHARAC
    JSR SETPRM
    TST PRTDEV
    BNE INPRD_STRING                ; from the cassette: the whole line
    LDA #':'
    STA CHARAC
    LDA #','
INPRD_STRING:
    STA ENDCHR
    JSR STRLT3
    JSR STRLIT_END
    JSR LETSTR
    BRA INPRD_NEXT
INPRD_NUMBER:
    JSR FIN
    JSR MOVVAR
INPRD_NEXT:
    JSR GETCCH
    BEQ INPRD_STEP
    CMPA #','
    LBNE BADINP
INPRD_STEP:
    LDX CHARAD
    STX DATTMP
    LDX BINVAL
    STX CHARAD
    JSR GETCCH
    BEQ INPRD_END
    JSR SYNCOM
    BRA INPRD_VAR
READ_DATA:
    STX CHARAD
    JSR SKPSTM
    LEAX 1,X
    TSTA
    BNE READ_FIND
    LDB #ERR_OD                     ; the line's end: on to the next line
    LDU ,X++
    BEQ NEXT_ERROR                       ; no more lines
    LDD ,X++
    STD DATTXT
READ_FIND:
    LDA ,X
    CMPA #TK_DATA
    BNE READ_DATA
    BRA INPRD_ITEM
INPRD_END:
    LDX DATTMP
    LDB INPFLG
    LBNE RESTORE_SET                ; READ: the next item comes from here
    LDA ,X
    BEQ INPRD_EXIT
    LDX #MSGXTR-1                   ; INPUT had more than it needed
    JMP STROUT1
INPRD_EXIT:
    RTS

;; ?EXTRA IGNORED, after an INPUT line with values left over.
MSGXTR:
    .byte "?EXTRA IGNORED", Ascii::CR, 0

;; Runs NEXT, or NEXT v1,v2: steps the loop's variable and goes back to the loop's body, or ends the loop when the
;; variable has passed the end.
;;
;; Errors: ?NF ERROR without a matching FOR
NEXT:
    BNE NEXT_VAR
    LDX ZERO                        ; no variable: the innermost loop
    BRA NEXT_FIND
NEXT_VAR:
    JSR PTRGET
NEXT_FIND:
    STX VARDES
    JSR FNDFOR
    BEQ NEXT_STEP
    LDB #ERR_NF
NEXT_ERROR:
    BRA ERRJMP
NEXT_STEP:
    TFR X,S                         ; drop the loops inside this one
    LEAX 3,X
    JSR MOVFM                       ; FPA0 = the step
    LDA 8,S
    STA FP0SGN
    LDX VARDES
    JSR FADDX                       ; add the variable
    JSR MOVVAR                       ;   and store it back
    LEAX 9,S
    JSR FCOMP                       ; compare with the end
    SUBB 8,S                        ;   in the step's direction
    BEQ NEXT_DONE
    LDX 14,S                        ; not past it: back to the loop's body
    STX CURLIN
    LDX 16,S
    STX CHARAD
NEXT_LOOP:
    JMP NEWSTT
NEXT_DONE:
    LEAS 18,S                       ; the loop is over: drop its entry
    JSR GETCCH
    CMPA #','
    BNE NEXT_LOOP
    JSR GETNCH
    BSR NEXT_VAR                    ; NEXT the next variable listed

;; Evaluates an expression, which must be numeric.
;;
;; Out:  FPA0 = its value
;; Errors: ?TM ERROR for a string
FRMNUM:
    BSR FRMEVL
;; Checks that the value just evaluated is numeric.
;;
;; Errors: ?TM ERROR for a string
CKNUM:
    ANDCC #$FE
    .byte $7D                       ; TST >: skips the ORCC below

;; Checks that the value just evaluated is a string.
;;
;; Errors: ?TM ERROR for a number
CKSTR:
    ORCC #$01
;; Checks the value's type: a string when the carry is set, a number when it is clear.
;;
;; In:   carry = set for a string
;; Errors: ?TM ERROR when the type differs
CKTYPE:
    TST VALTYP
    BCS CKTYPE_STRING
    BPL INPRD_EXIT
    .byte $8C                       ; CMPX #: skips the BMI below
CKTYPE_STRING:
    BMI INPRD_EXIT
;; Raises ?TM ERROR: a number where a string should be, or a string where a number should.
TMERR:
    LDB #ERR_TM
;; Jumps to the error handler.
;;
;; In:   B = the error's code
ERRJMP:
    JMP ERROR

;; Evaluates an expression, numeric or string.
;;
;; Out:  FPA0 = a number's value, or its +2,+3 a string's descriptor; VALTYP = its type
FRMEVL:
    BSR BACKUP
FRMEVL_START:
    CLRA                            ; the lowest precedence: the whole expression
    .byte $8C                       ; CMPX #: skips the PSHS below

;; Evaluates an expression as far as operators of higher precedence than A go, comparing first when B holds the
;; relational operators seen.
;;
;; Operators wait on the stack with their precedence, their routine and the value on their left, and are applied
;; when an operator of no higher precedence follows: $46 OR, $50 AND, $5A NOT, $64 the comparisons, $79 + and -,
;; $7B * and /, $7D unary minus and $7F ^.
;;
;; In:   A = the precedence, B = the relational operators
EVLPRC:
    PSHS B
    PSHS A
    LDB #1
    JSR GETSTK
    JSR EVAL                        ; the first term
FRMEVL_TERM:
    CLR TRELFL
EVLPRC_OPERATOR:
    JSR GETCCH
EVLPRC_RELATION:
    SUBA #TK_GREATER
    BLO EVLPRC_ARITH
    CMPA #3
    BHS EVLPRC_ARITH                ; not >, = or <
    CMPA #1                         ; bit 0 >, bit 1 =, bit 2 <
    ROLA
    EORA TRELFL
    CMPA TRELFL
    BLO SNERR3                      ; the same operator twice
    STA TRELFL
    JSR GETNCH
    BRA EVLPRC_RELATION
EVLPRC_ARITH:
    LDB TRELFL
    BNE EVLPRC_COMPARE
    LBHS EVLPRC_END                 ; past the operators
    ADDA #7                         ; + to OR: 0-6
    BHS EVLPRC_END                  ; before them
    ADCA VALTYP
    LBEQ CAT                      ; + after a string: join them
    ADCA #$FF
    PSHS A
    ASLA                            ; three bytes an operator in OPTAB
    ADDA ,S+
    LDX #OPTAB
    LEAX A,X
EVLPRC_TABLE:
    PULS A                          ; the precedence waiting
    CMPA ,X
    BHS EVLPRC_CHECK                ; no lower than this operator's: apply it first
    BSR CKNUM
EVLPRC_PUSH:
    PSHS A
    BSR PUSHOP                      ; this operator waits; evaluate its right side
    LDX RELPTR
    PULS A
    BNE EVLPRC_PREVIOUS
    TSTA
    LBEQ EVLPRC_EXP
    BRA EVLPRC_APPLY
EVLPRC_COMPARE:
    ASL VALTYP
    ROLB                            ; bit 0: the operands are strings
    BSR BACKUP
    LDX #RELENT
    STB TRELFL
    CLR VALTYP
    BRA EVLPRC_TABLE

;; Moves <CHARAD> back one character.
BACKUP:
    LDX CHARAD
    JMP SETPTR

;; The comparisons' entry, as in <OPTAB>: their precedence and their routine.
RELENT:
    .byte $64
    .dbyt RELOP
EVLPRC_PREVIOUS:
    CMPA ,X
    BHS EVLPRC_APPLY
    BRA EVLPRC_PUSH

;; Pushes an operator's routine and the value on its left, then evaluates its right side as far as its
;; precedence goes.
;;
;; In:   X = the operator's entry
PUSHOP:
    LDD 1,X
    PSHS A,B
    BSR PUSHPR
    LDB TRELFL
    LBRA EVLPRC
SNERR3:
    JMP SNERR

;; Pushes FPA0 with its sign under the return address, and loads the operator's precedence.
;;
;; In:   X = the operator's entry
;; Out:  A = its precedence
PUSHPR:
    LDB FP0SGN
    LDA ,X
;; Pushes FPA0, with the sign in B, under the return address.
;;
;; In:   B = the sign
PUSHFP:
    PULS Y
    PSHS B
;; Pushes FPA0, unpacked: its exponent, then its mantissa; the return address comes from Y.
;;
;; In:   Y = where to return
PUSHF0:
    LDB FP0EXP
    LDX FPA0
    LDU FPA0+2
    PSHS B,X,U
    JMP ,Y
EVLPRC_END:
    LDX ZERO
    LDA ,S+
    BEQ EVLPRC_EXP                  ; nothing waiting
EVLPRC_CHECK:
    CMPA #$64
    BEQ EVLPRC_SAVE                 ; a comparison works on strings too
    JSR CKNUM
EVLPRC_SAVE:
    STX RELPTR
EVLPRC_APPLY:
    PULS B                          ; the relational operators and the type
    CMPA #$5A
    BEQ EVLPRC_DONE                 ; NOT: done by EVAL_NOT
    CMPA #$7D
    BEQ EVLPRC_DONE                 ; unary minus: done by EVAL_MINUS
    LSRB
    STB RELFLG
    PULS A,X,U                      ; FPA1 = the value on the left
    STA FP1EXP
    STX FPA1
    STU FPA1+2
    PULS B
    STB FP1SGN
    EORB FP0SGN
    STB RESSGN                      ; then the operator's routine returns through the stack
EVLPRC_EXP:
    LDB FP0EXP
EVLPRC_DONE:
    RTS

;; Evaluates a term: a number, a string in quotes, a variable, a function, an expression in parentheses, or one
;; after NOT, + or -.
;;
;; Out:  FPA0 = its value, VALTYP = its type
;; Calls: RVEC15
EVAL:
    JSR RVEC15
    CLR VALTYP
    JSR GETNCH
    BHS EVAL_OTHER
EVAL_NUMBER:
    JMP FIN                      ; a number
EVAL_OTHER:
    JSR ISLETC
    BHS EVAL_VAR                       ; a letter: a variable
    CMPA #'.'
    BEQ EVAL_NUMBER
    CMPA #TK_MINUS
    BEQ EVAL_MINUS
    CMPA #TK_PLUS
    BEQ EVAL                        ; unary plus does nothing
    CMPA #'"'
    BNE EVAL_NOT
;; Evaluates the string in quotes at <CHARAD>, making a temporary descriptor for it.
STRLIT:
    LDX CHARAD
    JSR STRLT2
;; Moves <CHARAD> to the end of the string just scanned, kept in <COEFPT>.
STRLIT_END:
    LDX COEFPT
    STX CHARAD
    RTS
EVAL_NOT:
    CMPA #TK_NOT
    BNE EVAL_FN_USER
    LDA #$5A                        ; NOT's precedence
    JSR EVLPRC
    JSR INTCNV
    COMA
    COMB
    JMP GIVABF
EVAL_FN_USER:
    CMPA #TK_FN
    LBEQ FNCALL
    CMPA #'&'
    LBEQ HEXOCT
EVAL_FUNCTION:
    INCA
    BEQ EVAL_FN                      ; $FF: a function
;; Evaluates an expression in parentheses.
;;
;; Errors: ?SN ERROR without the parentheses
PARENS:
    BSR SYNLPR
    JSR FRMEVL
;; Checks that ) comes next and moves past it.
SYNRPR:
    LDB #')'
    .byte $8C                       ; CMPX #: skips the LDB below

;; Checks that ( comes next and moves past it.
SYNLPR:
    LDB #'('
    .byte $8C                       ; CMPX #: skips the LDB below

;; Checks that a comma comes next and moves past it.
SYNCOM:
    LDB #','
;; Checks that the character in B comes next and moves past it.
;;
;; In:   B = the character
;; Out:  A = the character after it, as <GETNCH> leaves it
;; Errors: ?SN ERROR when another character comes
SYNCHR:
    CMPB [CHARAD]
    BNE SNERR
    JMP GETNCH

;; Raises ?SN ERROR: a syntax error.
SNERR:
    LDB #ERR_SN
    JMP ERROR
EVAL_MINUS:
    LDA #$7D                        ; unary minus's precedence
    JSR EVLPRC
    JMP NEGATE
EVAL_VAR:
    JSR PTRGET                       ; X = the variable
    STX FPA0+2
    LDA VALTYP
    BNE EVLPRC_DONE                 ; a string: its descriptor is enough
    JMP MOVFM
EVAL_FN:
    JSR GETNCH                      ; the function's token
    TFR A,B
    ASLB                            ; its place, times two
    JSR GETNCH
    CMPB #(TK_USR-$80)*2
    BLS EVAL_FN_COLOR
    JMP [COMVEC+18]                 ; a cartridge's functions
EVAL_FN_COLOR:
    PSHS B
    CMPB #(TK_LEFT-$80)*2
    BLO EVAL_FN_PARENS              ; one argument in parentheses
    CMPB #(TK_INKEY-$80)*2
    BHS EVAL_FN_CALL                ; from INKEY$ on: no argument, or the function reads its own
    BSR SYNLPR
    LDA ,S
    CMPA #(TK_POINT-$80)*2
    BHS EVAL_FN_CALL                ; POINT reads its own arguments
    JSR FRMEVL                      ; LEFT$, RIGHT$ and MID$: a string
    BSR SYNCOM
    JSR CKSTR
    PULS A
    LDU FPA0+2
    PSHS A,U
    JSR GETBYT                       ;   and a number
    PULS A
    PSHS A,B
    .byte $8E                       ; LDX #: skips the BSR below
EVAL_FN_PARENS:
    BSR PARENS
EVAL_FN_CALL:
    PULS B
    LDX COMVEC+8                    ; the function table
EVAL_FN_DISPATCH:
    ABX
    JSR [,X]
    JMP CKNUM

;; The OR operator: the bitwise OR of two integers, -32768 to 32767.
OROP:
    .byte $86                       ; LDA #: skips the CLRA below, so A is not zero

;; The AND operator: the bitwise AND of two integers, -32768 to 32767.
ANDOP:
    CLRA
    STA TMPLOC                      ; zero for AND
    JSR INTCNV
    STD CHARAC                      ; the right side
    JSR MOVFA                       ; FPA0 = the left side
    JSR INTCNV
    TST TMPLOC
    BNE ANDOP_OR
    ANDA CHARAC
    ANDB ENDCHR
    BRA ANDOP_GIVE
ANDOP_OR:
    ORA CHARAC
    ORB ENDCHR
ANDOP_GIVE:
    JMP GIVABF

;; The comparisons: compares the two numbers or strings, then gives -1 when the relation <RELFLG> asks for holds
;; and 0 when it doesn't. Strings compare by their characters, then their lengths.
RELOP:
    JSR CKTYPE
    BNE RELOP_STRING
    LDA FP1SGN                      ; pack FPA1, the left side
    ORA #$7F
    ANDA FPA1
    STA FPA1
    LDX #FP1EXP
    JSR FCOMP                       ; B = the comparison: -1, 0 or 1
    BRA RELOP_RESULT
RELOP_STRING:
    CLR VALTYP
    DEC TRELFL
    JSR FREFAC                       ; the right string
    STB STRDES
    STX STRDES+2
    LDX FPA1+2
    JSR FRETMP                       ; the left string
    LDA STRDES
    PSHS B
    SUBA ,S+                        ; compare the lengths
    BEQ RELOP_LENGTH
    LDA #1
    BHS RELOP_LENGTH
    LDB STRDES                      ; the right is shorter: compare as far as it goes
    NEGA
RELOP_LENGTH:
    STA FP0SGN                      ; the result if the shorter matches
    LDU STRDES+2
    INCB
RELOP_NEXT:
    DECB
    BNE RELOP_COMPARE
    LDB FP0SGN
    BRA RELOP_RESULT
RELOP_COMPARE:
    LDA ,X+
    CMPA ,U+
    BEQ RELOP_NEXT
    LDB #$FF
    BHS RELOP_RESULT
    NEGB
RELOP_RESULT:
    ADDB #1                         ; 0 the left greater, 1 equal, 2 the left less
    ROLB                            ; the matching relational bit: >, = or <
    ANDB RELFLG
    BEQ RELOP_GIVE
    LDB #$FF
RELOP_GIVE:
    JMP BTOFP
DIM_NEXT:
    JSR SYNCOM
;; Runs DIM: makes each array listed, with the sizes given.
;;
;; Errors: ?DD ERROR for an array that already exists
DIM:
    LDB #1                          ; DIMFLG: making arrays
    BSR PTRGT2
    JSR GETCCH
    BNE DIM_NEXT
    RTS

;; Finds the variable whose name is next, making it when it does not exist: a simple variable, or with ( an array
;; element. A variable read before it is set is not made: its value is <ZERO>.
;;
;; Only the first two characters of a name count; $ makes it a string, and its second character then has bit 7
;; set. A simple variable takes seven bytes after the program: its name, then a number or a string's descriptor.
;;
;; Out:  X, VARPTR = the variable's value, VALTYP = its type; for one read before it is set, X = <ZERO> and VARPTR stays
;; Errors: ?SN ERROR when no letter starts the name
PTRGET:
    CLRB
    JSR GETCCH
;; Finds or makes a variable, as <PTRGET> does, or with B nonzero makes an array, as DIM does.
;;
;; In:   A = the name's first character, B = <DIMFLG>
PTRGT2:
    STB DIMFLG
PTRGT2_NAME:
    STA VARNAM
    JSR GETCCH
    BSR ISLETC
    LBLO SNERR
    CLRB
    STB VALTYP
    JSR GETNCH
    BLO PTRGET_SECOND               ; a digit
    BSR ISLETC
    BLO PTRGET_TYPE                 ; neither: a one-character name
PTRGET_SECOND:
    TFR A,B
PTRGET_SKIP:
    JSR GETNCH                      ; the rest of the name does not count
    BLO PTRGET_SKIP
    BSR ISLETC
    BHS PTRGET_SKIP
PTRGET_TYPE:
    CMPA #'$'
    BNE PTRGET_NAME
    COM VALTYP                      ; a string
    ADDB #$80
    JSR GETNCH
PTRGET_NAME:
    STB VARNAM+1
    ORA ARYDIS                      ; an array cannot be found where ARYDIS forbids one
    SUBA #'('
    LBEQ ARRAY
    CLR ARYDIS
    LDX VARTAB
    LDD VARNAM
PTRGET_SEARCH:
    CMPX ARYTAB
    BEQ PTRGET_NEW
    CMPD ,X++
    BEQ PTRGET_FOUND
    LEAX 5,X
    BRA PTRGET_SEARCH

;; Tests for a letter.
;;
;; In:   A = the character
;; Out:  carry = clear for 'A'-'Z', or on the 200-E 'A'-$7E
ISLETC:
    CMPA #'A'
    BLO ISLETC_DONE
.if SPANISH
    SUBA #$7E+1                     ; to $7E: lower case, and the Spanish letters among the codes from $5B
    SUBA #$81
.else
    SUBA #'Z'+1
    SUBA #$A5                       ; A as it was, the carry set past 'Z'
.endif
ISLETC_DONE:
    RTS

PTRGET_NEW:
    LDX #ZERO
    LDU ,S
    CMPU #EVAL_VAR+3
    BEQ PTRGET_DONE                 ; read in an expression: zero, without making it
    LDD ARYEND
    STD V43
    ADDD #7
    STD V41
    LDX ARYTAB
    STX V47
    JSR MOVEUP                      ; move the arrays up seven bytes
    LDX V41
    STX ARYEND
    LDX V45
    STX ARYTAB
    LDX V47
    LDD VARNAM
    STD ,X++
    CLRA
    CLRB
    STD ,X                          ; a zero value
    STD 2,X
    STA 4,X
PTRGET_FOUND:
    STX VARPTR
PTRGET_DONE:
    RTS

;; -32768 in packed floating point.
M32768:
    .byte $90, $80, $00, $00, $00

;; Moves past the current character, then evaluates an integer from 0 to 32767, as <POSINT> does.
NXTINT:
    JSR GETNCH
;; Evaluates an integer from 0 to 32767.
;;
;; Out:  D = the integer
;; Errors: ?FC ERROR when negative or too big
POSINT:
    JSR FRMNUM
;; Converts FPA0, which must not be negative, to an integer, as <INTCNV> does.
POSCHK:
    JSR CKNUM
    LDA FP0SGN
    BMI FCERR

;; Converts FPA0 to an integer from -32768 to 32767.
;;
;; Out:  D = the integer
;; Errors: ?TM ERROR for a string, ?FC ERROR out of range
INTCNV:
    JSR CKNUM
    LDA FP0EXP
    CMPA #$90
    BLO INTCNV_OK                   ; below 32768
    LDX #M32768
    JSR FCOMP
    BNE FCERR                       ; only -32768 is allowed so far out
INTCNV_OK:
    JSR QINT
    LDD FPA0+2
    RTS

;; Finds an array element, or with <DIMFLG> set makes the array: each subscript is evaluated and pushed, then
;; the arrays after the variables are searched. An array used before DIM is made with 11 elements to a
;; dimension.
;;
;; An array is its name, its size, the number of dimensions, each dimension's size, then five bytes an element.
;;
;; Out:  X, VARPTR = the element
;; Errors: ?BS ERROR for a subscript out of range or a different number of them, ?DD ERROR when DIM finds the
;;         array made
ARRAY:
    LDB DIMFLG
    LDA VALTYP
    PSHS A,B
    CLRB                            ; the number of subscripts
ARRAY_SUBSCRIPT:
    LDX VARNAM
    PSHS B,X
    BSR NXTINT
    PULS B,X,Y
    STX VARNAM
    LDU FPA0+2
    PSHS Y,U                        ; the subscript, under VALTYP and DIMFLG
    INCB
    JSR GETCCH
    CMPA #','
    BEQ ARRAY_SUBSCRIPT
    STB TMPLOC
    JSR SYNRPR
    PULS A,B
    STA VALTYP
    STB DIMFLG
    LDX ARYTAB
ARRAY_SEARCH:
    CMPX ARYEND
    BEQ ARRAY_NEW
    LDD VARNAM
    CMPD ,X
    BEQ ARRAY_FOUND
    LDD 2,X                         ; its size
    LEAX D,X
    BRA ARRAY_SEARCH
ARRAY_FOUND:
    LDB #ERR_DD
    LDA DIMFLG
    BNE ARRAY_ERROR
    LDB TMPLOC
    CMPB 4,X
    BEQ ARRAY_ELEMENT
;; Raises ?BS ERROR: a subscript out of range.
BSERR:
    LDB #ERR_BS
    .byte $8C                       ; CMPX #: skips the LDB below

;; Raises ?FC ERROR: an illegal function call, such as an argument out of range.
FCERR:
    LDB #ERR_FC
ARRAY_ERROR:
    JMP ERROR
ARRAY_NEW:
    LDD #5                          ; bytes an element
    STD COEFPT
    LDD VARNAM
    STD ,X
    LDB TMPLOC
    STB 4,X
    JSR GETSTK
    STX V41
ARRAY_DIM:
    LDB #11                         ; without DIM: 0 to 10
    CLRA
    TST DIMFLG
    BEQ ARRAY_SIZE
    PULS A,B
    ADDD #1                         ; DIM's subscript plus one
ARRAY_SIZE:
    STD 5,X
    BSR ARYMUL                      ; the size so far, times this dimension
    STD COEFPT
    LEAX 2,X
    DEC TMPLOC
    BNE ARRAY_DIM
    STX TEMPTR                      ; the first element, less 5
    ADDD TEMPTR
    LBLO OMERR
    TFR D,X
    JSR CHKMEM
    SUBD #53
    STD ARYEND
    CLRA
ARRAY_CLEAR:
    LEAX -1,X
    STA 5,X
    CMPX TEMPTR
    BNE ARRAY_CLEAR
    LDX V41
    LDA ARYEND
    SUBD V41
    STD 2,X                         ; the array's size
    LDA DIMFLG
    BNE ARRAY_DONE
ARRAY_ELEMENT:
    LDB 4,X
    STB TMPLOC
    CLRA
    CLRB
ARRAY_INDEX:
    STD COEFPT
    PULS A,B
    STD FPA0+2
    CMPD 5,X
    BHS ARYMUL_BS                   ; past the dimension
    LDU COEFPT
    BEQ ARRAY_STEP
    BSR ARYMUL
    ADDD FPA0+2
ARRAY_STEP:
    LEAX 2,X
    DEC TMPLOC
    BNE ARRAY_INDEX
    STD ,--S                        ; times five bytes an element
    ASLB
    ROLA
    ASLB
    ROLA
    ADDD ,S++
    LEAX D,X
    LEAX 5,X
    STX VARPTR
ARRAY_DONE:
    RTS

;; Multiplies <COEFPT> by a dimension's size, for an array's size or an element's place.
;;
;; In:   X = the array's dimension, less 5
;; Out:  D = the product
;; Errors: ?BS ERROR past 65535
ARYMUL:
    LDA #16
    STA V45
    LDD 5,X
    STD BOTSTK
    CLRA
    CLRB
ARYMUL_BIT:
    ASLB
    ROLA
    BLO ARYMUL_BS
    ASL COEFPT+1
    ROL COEFPT
    BHS ARYMUL_NEXT
    ADDD BOTSTK
    BLO ARYMUL_BS
ARYMUL_NEXT:
    DEC V45
    BNE ARYMUL_BIT
    RTS
ARYMUL_BS:
    JMP BSERR

;; Runs the MEM function: the free memory between the arrays and the stack.
MEM:
    TFR S,D
.if DRAGON = 32
    SUBD ARYEND
    .byte $21                       ; BRN: skips the CLRA below
.else
    JMP MEM64
.endif
;; Returns B, 0-255, as a function's result.
;;
;; In:   B = the result
GIVB:
    CLRA
;; Returns D, -32768 to 32767, as a function's result.
;;
;; In:   D = the result
GIVABF:
    CLR VALTYP
    STD FPA0
    LDB #$90                        ; the binary point after 16 bits
    JMP FLTD

;; Runs the STR$ function: a number as the text PRINT shows.
STR:
    JSR CKNUM
    LDU #STRBUF+2
    JSR FOUTU
    LEAS 2,S
    LDX #STRBUF+1
    BRA STRLT2

;; Reserves room in string space for a string, keeping X in <V4D>, as <STRSPA> does.
;;
;; In:   B = the length, X = kept
STRINI:
    STX V4D
;; Reserves room in string space for a string and puts it in the temporary descriptor <STRDES>.
;;
;; In:   B = the length
;; Out:  X = the room
STRSPA:
    BSR GETSPA
;; Sets the temporary descriptor <STRDES>.
;;
;; In:   B = the length, X = the text
STRSET:
    STX STRDES+2
    STB STRDES
    RTS

;; Scans the string that starts at X, as <STRLT2> does.
STRLX:
    LEAX -1,X
;; Scans a string in quotes, its quote at X, and pushes its descriptor.
;;
;; In:   X = the opening quote
STRLT2:
    LDA #'"'
STRLT2_ENDS:
    STA CHARAC
    STA ENDCHR
;; Scans a string from X+1 to a zero or either terminator, then pushes its descriptor, copying it into string space
;; first when it is in a buffer. A closing quote is skipped.
;;
;; In:   X = the character before it, CHARAC and ENDCHR = the terminators
;; Out:  COEFPT = where the scan stopped
STRLT3:
    LEAX 1,X
    STX RESSGN                      ; its start
    STX STRDES+2
    LDB #$FF
STRLT3_CHAR:
    INCB
    LDA ,X+
    BEQ STRLT3_BACK
    CMPA CHARAC
    BEQ STRLT3_END
    CMPA ENDCHR
    BNE STRLT3_CHAR
STRLT3_END:
    CMPA #'"'
    BEQ STRLT3_DONE                 ; past the quote
STRLT3_BACK:
    LEAX -1,X
STRLT3_DONE:
    STX COEFPT
    STB STRDES
    JSR RVEC19
    LDU RESSGN
    CMPU #STRBUF+2
    BHI PUTNEW                      ; in the program: used where it is
    BSR STRINI
    LDX RESSGN
    JSR MOVINS
;; Pushes the temporary descriptor <STRDES> onto the string descriptor stack, making it the value in FPA0.
;;
;; Errors: ?ST ERROR when the stack is full
PUTNEW:
    LDX TEMPPT
    CMPX #STRSTK+40
    BNE PUTNEW_STORE
    LDB #ERR_ST
PUTNEW_ERROR:
    JMP ERROR
PUTNEW_STORE:
    LDA STRDES
.if DRAGON = 32
    STA <<0,X
.else
    STA ,X
.endif
    LDD STRDES+2
    STD 2,X
    LDA #$FF
    STA VALTYP
    STX LASTPT
    STX FPA0+2
    LEAX 5,X
    STX TEMPPT
    RTS

;; Reserves room for a string at the bottom of the strings in use, collecting garbage once when there is not
;; enough.
;;
;; In:   B = the length
;; Out:  X, FRESPC = the room
;; Errors: ?OS ERROR when there is not enough even then
GETSPA:
    CLR GARBFL
GETSPA_TRY:
    CLRA
    PSHS A,B
    LDD STRTAB
    SUBD ,S+
    CMPD FRETOP
    BLO GETSPA_FULL
    STD STRTAB
    LDX STRTAB
    LEAX 1,X
    STX FRESPC
    PULS B,PC
GETSPA_FULL:
    LDB #ERR_OS
    COM GARBFL
    BEQ PUTNEW_ERROR                ; collected already
    BSR GARBAG
    PULS B
    BRA GETSPA_TRY

;; Collects garbage: moves the strings still in use to the top of string space, leaving the room the others took
;; free. Each pass finds the highest string not yet moved, among the temporary descriptors, the variables and the
;; arrays, and moves it up.
GARBAG:
    LDX MEMSIZ
GARBAG_PASS:
    STX STRTAB
    CLRA
    CLRB
    STD V4B                         ; the descriptor of the string to move
    LDX FRETOP
    STX V47                         ; its address
    LDX #STRSTK
GARBAG_TEMPS:
    CMPX TEMPPT
    BEQ GARBAG_VARS
    BSR GARBAG_CHECK
    BRA GARBAG_TEMPS
GARBAG_VARS:
    LDX VARTAB
GARBAG_VAR:
    CMPX ARYTAB
    BEQ GARBAG_ARRAYS
    BSR GARBAG_SIMPLE
    BRA GARBAG_VAR
GARBAG_ARRAYS:
    STX V41
GARBAG_ARRAY:
    LDX V41
GARBAG_NEXT:
    CMPX ARYEND
    BEQ GARBAG_MOVE
    LDD 2,X
    ADDD V41
    STD V41                         ; the next array
    LDA 1,X
    BPL GARBAG_ARRAY                ; not a string array
    LDB 4,X
    ASLB
    ADDB #5
    ABX                             ; its first element
GARBAG_ELEMENT:
    CMPX V41
    BEQ GARBAG_NEXT
    BSR GARBAG_CHECK
    BRA GARBAG_ELEMENT
GARBAG_SIMPLE:
    LDA 1,X
    LEAX 2,X
    BPL GARBAG_SKIP                 ; not a string
GARBAG_CHECK:
    LDB ,X
    BEQ GARBAG_SKIP                 ; empty
    LDD 2,X
    CMPD STRTAB
    BHI GARBAG_SKIP                 ; moved already
    CMPD V47
    BLS GARBAG_SKIP                 ; lower than the highest found
    STX V4B
    STD V47
GARBAG_SKIP:
    LEAX 5,X
GARBAG_DONE:
    RTS
GARBAG_MOVE:
    LDX V4B
    BEQ GARBAG_DONE                 ; nothing left to move
    CLRA
    LDB ,X
    DECB
    ADDD V47
    STD V43
    LDX STRTAB
    STX V41
    JSR MOVEUP_UNCHECKED
    LDX V4B
    LDD V45
    STD 2,X
    LDX V45
    LEAX -1,X
    JMP GARBAG_PASS

;; Joins two strings for +.
;;
;; Errors: ?LS ERROR when the result is longer than 255
CAT:
    LDD FPA0+2
    PSHS A,B                        ; the left string
    JSR EVAL
    JSR CKSTR
    PULS X
    STX RESSGN
    LDB ,X
    LDX FPA0+2
    ADDB ,X
    BHS CAT_ROOM
    LDB #ERR_LS
    JMP ERROR
CAT_ROOM:
    JSR STRINI
    LDX RESSGN
    LDB ,X
    BSR MOVSTR                      ; the left string
    LDX V4D
    BSR FRETMP
    BSR MOVINS                      ; then the right
    LDX RESSGN
    BSR FRETMP
    JSR PUTNEW
    JMP EVLPRC_OPERATOR

;; Copies a string into the room at <FRESPC>.
;;
;; In:   B = its length, X = its descriptor
MOVSTR:
    LDX 2,X
;; Copies B bytes from X into the room at <FRESPC>, and moves <FRESPC> past them.
;;
;; In:   B = the count, X = the bytes
MOVINS:
    LDU FRESPC
    INCB
    BRA MOVINS_COUNT
MOVINS_LOOP:
    LDA ,X+
    STA ,U+
MOVINS_COUNT:
    DECB
    BNE MOVINS_LOOP
    STU FRESPC
    RTS

;; Checks that the value is a string, then frees it, as <FREFAC> does.
FRESTR:
    JSR CKSTR
;; Frees the string in FPA0, as <FRETMP> does.
FREFAC:
    LDX FPA0+2
;; Frees a string: drops its descriptor from the stack when it was the last pushed, and gives back its room when
;; it was the last made.
;;
;; In:   X = its descriptor
;; Out:  B = its length, X = its text
FRETMP:
    LDB ,X
    BSR FRETMS
    BNE FRETMP_KEEP
    LDX 2+5,X                       ; the descriptor just dropped
    LEAX -1,X
    CMPX STRTAB
    BNE FRETMP_DONE
    PSHS B
    ADDD STRTAB
    STD STRTAB
    PULS B
FRETMP_DONE:
    LEAX 1,X
    RTS
FRETMP_KEEP:
    LDX 2,X
    RTS

;; Drops a descriptor from the string descriptor stack when it is the last pushed.
;;
;; In:   X = the descriptor
;; Out:  zero = set when dropped
FRETMS:
    CMPX LASTPT
    BNE FRETMS_DONE
    STX TEMPPT
    LEAX -5,X
    STX LASTPT
    CLRA
FRETMS_DONE:
    RTS

;; Runs the LEN function: a string's length.
LEN:
    BSR LENSTR
LEN_GIVE:
    JMP GIVB

;; Frees the string in FPA0 and gives its length.
;;
;; Out:  B = the length, X = the text, zero = set when empty
LENSTR:
    BSR FRESTR
    CLR VALTYP
    TSTB
    RTS

;; Runs the CHR$ function: a one-character string.
CHR:
    JSR BYTCHK
;; Makes a one-character string of the character in <FPA0>+3, as the function's result.
CHRSTR:
    LDB #1
    JSR GETSPA
    LDA FPA0+3
    JSR STRSET
    STA ,X
CHRSTR_DONE:
    LEAS 2,S                        ; past the function call's numeric check
;; Pushes the temporary descriptor, as a function's string result.
STRDONE:
    JMP PUTNEW

;; Runs the ASC function: a string's first character code.
ASC:
    BSR FIRSTC
    BRA LEN_GIVE

;; Gives the first character of the string in FPA0.
;;
;; Out:  B = the character
;; Errors: ?FC ERROR for an empty string
FIRSTC:
    BSR LENSTR
    BEQ FCERR2
    LDB ,X
    RTS

;; Runs the LEFT$(s,n) function: the string's first n characters.
LEFT:
    BSR STRARG
LEFT_START:
    CLRA                            ; from the first character
LEFT_LIMIT:
    CMPB ,X
    BLS SUBSTR
    LDB ,X                          ; no more than the string has
    CLRA
;; Makes a string of part of another as a function's result.
;;
;; In:   A = where the part starts, B = its length, V4D = the string's descriptor
SUBSTR:
    PSHS A,B
    JSR STRSPA
    LDX V4D
    BSR FRETMP
    PULS B
    ABX
    PULS B
    JSR MOVINS
    BRA STRDONE

;; Runs the RIGHT$(s,n) function: the string's last n characters.
RIGHT:
    BSR STRARG
    SUBA ,X
    NEGA                            ; start at the length less n
    BRA LEFT_LIMIT

;; Runs the MID$(s,start,n) function: n characters from the start'th, or to the end without n.
;;
;; Errors: ?FC ERROR for a start of 0
MID:
    LDB #$FF                        ; no n: as many as there are
    STB FPA0+3
    JSR GETCCH
    CMPA #')'
    BEQ MID_START
    JSR SYNCOM
    BSR GETBYT
MID_START:
    BSR STRARG
    BEQ FCERR2
    CLRB
    DECA                            ; from 0
    CMPA ,X
    BHS SUBSTR                      ; past the end: an empty string
    TFR A,B
    SUBB ,X
    NEGB                            ; what is left
    CMPB FPA0+3
    BLS SUBSTR
    LDB FPA0+3
    BRA SUBSTR

;; Takes the arguments the function call left on the stack for LEFT$, RIGHT$ and MID$, after checking for ).
;;
;; Out:  A, B = the number, V4D, X = the string's descriptor, zero = set when the number is 0
STRARG:
    JSR SYNRPR
    LDU ,S
    LDX 5,S
    STX V4D
    LDA 4,S
    LDB 4,S
    LEAS 7,S
    TFR U,PC
FCERR2:
    JMP FCERR

;; Moves past the current character, then evaluates a number from 0 to 255, as <GETBYT> does.
NXTBYT:
    JSR GETNCH
;; Evaluates a number from 0 to 255.
;;
;; Out:  B, FPA0+3 = the number, A = the current character, as <GETCCH> leaves it
;; Errors: ?FC ERROR out of range
GETBYT:
    JSR FRMNUM
;; Converts FPA0 to a number from 0 to 255, as <GETBYT> does.
BYTCHK:
    JSR POSCHK
    TSTA
    BNE FCERR2
    JMP GETCCH

;; Runs the VAL function: the number a string starts with, or 0.
VAL:
    JSR LENSTR
    LBEQ ZEROF0                     ; empty: 0
    LDU CHARAD
    STX CHARAD                      ; read the string as if it were the program
    ABX
    LDA ,X
    PSHS A,X,U
    CLR ,X                          ; end it with a zero for now
    JSR GETCCH
    JSR FIN
    PULS A,X,U
    STA ,X
    STU CHARAD
    RTS

;; Evaluates an address, then a comma and a number from 0 to 255, as POKE takes.
;;
;; Out:  BINVAL = the address, B = the number
ADRBYT:
    BSR GETADR
    STX BINVAL
;; Checks for a comma, then evaluates a number from 0 to 255.
;;
;; Out:  B = the number
COMBYT:
    JSR SYNCOM
    BRA GETBYT

;; Evaluates an address, 0-65535.
;;
;; Out:  X = the address
;; Errors: ?FC ERROR out of range
GETADR:
    JSR FRMNUM
;; Converts FPA0 to an address, as <GETADR> does.
ADRCHK:
    LDA FP0SGN
    BMI FCERR2
    LDA FP0EXP
    CMPA #$90
    BHI FCERR2
    JSR QINT
    LDX FPA0+2
    RTS

;; Runs the PEEK function: the byte at an address.
PEEK:
    BSR ADRCHK
    LDB ,X
    JMP GIVB

;; Runs POKE address,value: stores a byte.
POKE:
    BSR ADRBYT
    LDX BINVAL
    STB ,X
    RTS

;; Runs LLIST: lists the program on the printer, as LIST does.
LLIST:
    LDB #$FE                        ; the printer
    STB DEVNUM
    JSR GETCCH
;; Runs LIST, LIST n, LIST n-, LIST -m or LIST n-m: shows the program's lines in that range, then prompts.
LIST:
    PSHS CC                         ; zero set: no range
    JSR LINGET
    JSR FINDLN
    STX LSTTXT
    PULS CC
    BEQ LIST_ALL
    JSR GETCCH
    BEQ LIST_RANGE                  ; one line
    CMPA #TK_MINUS
    BNE LIST_DONE
    JSR GETNCH
    BEQ LIST_ALL                    ; to the end
    JSR LINGET
    BEQ LIST_RANGE
LIST_DONE:
    RTS
LIST_ALL:
    LDU #$FFFF
    STU BINVAL
LIST_RANGE:
    LEAS 2,S                        ; not back to the interpreter
    LDX LSTTXT
LIST_LINE:
    JSR NEWLIN
    JSR CHKBRK
    LDD ,X
    BNE LIST_SHOW
LIST_END:
    JSR CLSONE
    CLR DEVNUM
    JMP OKPRMT
LIST_SHOW:
    STX LSTTXT
    LDD 2,X
    CMPD BINVAL
    BHI LIST_END                    ; past the range
    JSR LINPRT                       ; the line number
    JSR OUTSPC
    LDX LSTTXT
    BSR DETOK
    LDX [LSTTXT]
    LDU #LINBUF+1
LIST_TEXT:
    LDA ,U+
    BEQ LIST_LINE
    JSR OUTCH
    BRA LIST_TEXT

;; Expands a program line's tokens back into their words in the line input buffer, from <LINBUF>+1. A colon
;; before ELSE or ', which CRUNCH put there, is left out, and a token no table knows shows as !.
;;
;; In:   X = the line
;; Calls: RVEC24
DETOK:
    JSR RVEC24
    LEAX 4,X                        ; past the link and the line number
    LDY #LINBUF+1
DETOK_CHAR:
    LDA ,X+
    BEQ DETOK_DONE
    BMI DETOK_TOKEN
    CMPA #':'
    BNE DETOK_PUT
    LDB ,X
    CMPB #TK_ELSE
    BEQ DETOK_CHAR
    CMPB #TK_APOS
    BEQ DETOK_CHAR
    .byte $8C                       ; CMPX #: skips the LDA below
DETOK_BANG:
    LDA #'!'
DETOK_PUT:
    BSR DETOK_STORE
    BRA DETOK_CHAR
DETOK_TOKEN:
    LDU #COMVEC-10
    CMPA #$FF
    BNE DETOK_FIND
    LDA ,X+                         ; a function: its second byte
    LEAU 5,U                        ; and the functions' half of each table
DETOK_FIND:
    ANDA #$7F
DETOK_TABLE:
    LEAU 10,U                       ; the next ROM's table
    TST ,U
    BEQ DETOK_BANG                  ; no ROM has it
    SUBA ,U
    BPL DETOK_TABLE
    ADDA ,U                         ; its place in this table
    LDU 1,U
DETOK_SKIP:
    DECA
    BMI DETOK_COPY
DETOK_WORD:
    TST ,U+                         ; skip a word: to its last letter, with bit 7 set
    BPL DETOK_WORD
    BRA DETOK_SKIP
DETOK_COPY:
    LDA ,U
    BSR DETOK_STORE
    TST ,U+
    BPL DETOK_COPY
    BRA DETOK_CHAR
DETOK_STORE:
    CMPY #LINBUF+LBUFMX
    BHS DETOK_DONE                  ; the buffer is full
    ANDA #$7F
    STA ,Y+
    CLR ,Y
DETOK_DONE:
    RTS

;; Crunches the line at <CHARAD> into <LINBUF>: each reserved word, in BASIC's table or a cartridge's,
;; becomes its token, or $FF and a token for a function. ? becomes PRINT, and ' and ELSE get a colon before
;; them. A quoted string, a variable's name and what follows REM, ' or DATA stay as they are.
;;
;; Out:  D = the crunched line's length, with the two zeros after it and its line number,
;;       CHARAD = the line, less one
;; Calls: RVEC23
CRUNCH:
    JSR RVEC23
    LDX CHARAD
    LDU #LINBUF
CRUNCH_STATEMENT:
    CLR V43                         ; not in a name
    CLR V44                         ; not in DATA
CRUNCH_CHAR:
    LDA ,X+
    BEQ CRUNCH_STORE
    TST V43
    BEQ CRUNCH_TEXT
    JSR ISLETC                      ; letters and digits continue a name
    BHS CRUNCH_STORE
    CMPA #'0'
    BLO CRUNCH_NAME_END
    CMPA #'9'
    BLS CRUNCH_STORE
CRUNCH_NAME_END:
    CLR V43
CRUNCH_TEXT:
    CMPA #' '
    BEQ CRUNCH_STORE
    STA V42
    CMPA #'"'
    BEQ CRUNCH_QUOTE
    TST V44
    BEQ CRUNCH_QUESTION
CRUNCH_STORE:
    STA ,U+
    BEQ CRUNCH_END
    CMPA #':'
    BEQ CRUNCH_STATEMENT
CRUNCH_NEXT:
    BRA CRUNCH_CHAR
CRUNCH_END:
    CLR ,U+                         ; two zeros: no next line yet
    CLR ,U+
    TFR U,D
    SUBD #LINHDR
    LDX #LINBUF-1
    STX CHARAD
    RTS
CRUNCH_QUESTION:
    CMPA #'?'
    BNE CRUNCH_APOSTROPHE
    LDA #TK_PRINT
    BRA CRUNCH_STORE
CRUNCH_APOSTROPHE:
    CMPA #$27                       ; '
    BNE CRUNCH_DIGIT
    LDD #(':'*256)+TK_APOS
    STD ,U++
CRUNCH_REST:
    CLR V42                         ; to the line's end
CRUNCH_RAW:
    LDA ,X+
    BEQ CRUNCH_STORE
    CMPA V42
    BEQ CRUNCH_STORE
CRUNCH_QUOTE:
    STA ,U+
    BRA CRUNCH_RAW
CRUNCH_DIGIT:
    CMPA #'0'
    BLO CRUNCH_WORD
    CMPA #';'+1
    BLO CRUNCH_STORE                ; digits, colon and semicolon
CRUNCH_WORD:
    LEAX -1,X
    PSHS X,U
    CLR V41                         ; commands first, then $FF: functions
    LDU #COMVEC-10
CRUNCH_PASS:
    CLR V42                         ; the token, less $80
CRUNCH_TABLE:
    LEAU 10,U                       ; the next ROM's table
    LDA ,U
    BEQ CRUNCH_FUNCTIONS
    LDY 1,U
CRUNCH_TRY:
    LDX ,S
CRUNCH_MATCH:
    LDB ,Y+
    SUBB ,X+
    BEQ CRUNCH_MATCH
    CMPB #$80
    BNE CRUNCH_MISS                 ; not unless only the last letter's bit 7 differs
    LEAS 2,S                        ; a reserved word: drop the text's start
    PULS U
    ORB V42                         ; the token
    LDA V41
    BNE CRUNCH_TWO                  ; a function: $FF, then the token
    CMPB #TK_ELSE
    BNE CRUNCH_TOKEN
    LDA #':'
CRUNCH_TWO:
    STD ,U++
    BRA CRUNCH_NEXT
CRUNCH_TOKEN:
    STB ,U+
    CMPB #TK_DATA
    BNE CRUNCH_REM
    INC V44
CRUNCH_REM:
    CMPB #TK_REM
    BEQ CRUNCH_REST
CRUNCH_LOOP:
    BRA CRUNCH_NEXT
CRUNCH_FUNCTIONS:
    LDU #COMVEC+5-10
    COM V41
    BNE CRUNCH_PASS
    PULS X,U                        ; no reserved word: the character as it is
    LDA ,X+
    STA ,U+
    JSR ISLETC
    BLO CRUNCH_LOOP
    COM V43                         ; a letter starts a name
    BRA CRUNCH_LOOP
CRUNCH_MISS:
    INC V42
    DECA
    BEQ CRUNCH_TABLE                ; this ROM's words are done
    LEAY -1,Y
CRUNCH_SKIP:
    LDB ,Y+                         ; to the next word
    BPL CRUNCH_SKIP
    BRA CRUNCH_TRY

;; Runs PRINT: shows each item listed, numbers and strings; a comma moves to the next print zone, a semicolon
;; joins items, and TAB( moves to a column. A list that does not end with a comma, a semicolon or TAB( ends
;; the line.
;; PRINT @ starts at a screen position, and PRINT # writes to a device.
PRINT:
    BEQ PRNTCR
    BSR PRINT_AT
    CLR DEVNUM
    RTS
PRINT_AT:
    CMPA #'@'
    BNE PRINT_DEV
    JSR SETCUR
    BRA PRINT_COMMA
PRINT_DEV:
    CMPA #'#'
    BNE PRINTL
    JSR GETDEV
    JSR CHKOUT
PRINT_COMMA:
    JSR GETCCH
    BEQ PRNTCR
    JSR SYNCOM
;; Prints the list of items that follows.
PRINTL:
    CMPA #TK_USING
    LBEQ USING
PRINTL_END:
    BEQ NEWLIN_DONE
PRINTL_ITEM:
    CMPA #TK_TAB
    BEQ PRINTL_TAB
    CMPA #','
    BEQ PRINTL_FIELD
    CMPA #';'
    BEQ PRINTL_SKIP
    JSR FRMEVL
    LDA VALTYP
    PSHS A
    BNE PRINTL_STRING
    JSR FOUT                      ; a number: its text, with a space or - before it
    JSR STRLX
PRINTL_STRING:
    BSR STRPRT
    PULS B
    JSR SETPRM
    TST PRTDEV
    BEQ PRINTL_SPACE
    BSR PRNTCR                      ; to the cassette: each item on its own line
    JSR GETCCH
    BRA PRINTL_END
PRINTL_SPACE:
    TSTB
    BNE PRINTL_NEXT                 ; a string
    JSR GETCCH
    CMPA #','
    BEQ PRINTL_FIELD
    BSR OUTSPC                      ; a space after a number
PRINTL_NEXT:
    JSR GETCCH
    BNE PRINTL_ITEM
;; Ends the line: prints a carriage return.
PRNTCR:
    LDA #Ascii::CR
    BRA OUTCH

;; Starts a new line unless the device is at the start of one.
NEWLIN:
    JSR SETPRM
    BEQ PRNTCR                      ; the cassette: always
    LDA DEVPOS
    BNE PRNTCR
NEWLIN_DONE:
    RTS
PRINTL_FIELD:
    JSR SETPRM
    BEQ PRINTL_ANY
    LDB DEVPOS
    CMPB DEVLCF
    BLO PRINTL_ZONE
    BSR PRNTCR                      ; past the last zone: a new line
    BRA PRINTL_SKIP
PRINTL_ANY:
    LDB DEVPOS
PRINTL_ZONE:
    SUBB DEVCFW                     ; the spaces to the next zone
    BHS PRINTL_ZONE
    NEGB
    BRA PRINTL_PAD
PRINTL_TAB:
    JSR NXTBYT
    CMPA #')'
    LBNE SNERR
    JSR SETPRM
    SUBB DEVPOS
    BLS PRINTL_SKIP                 ; at or past the column
PRINTL_PAD:
    TST PRTDEV
    BNE PRINTL_SKIP
PRINTL_SPACES:
    BSR OUTSPC
    DECB
    BNE PRINTL_SPACES
PRINTL_SKIP:
    JSR GETNCH
    JMP PRINTL_END

;; Prints a message: the text from X+1 to a zero or a quote.
;;
;; In:   X = the text, less one
STROUT1:
    JSR STRLT2
;; Prints the string in FPA0, freeing it.
STRPRT:
    JSR FREFAC
STRPRT_COUNT:
    INCB
STRPRT_CHAR:
    DECB
    BEQ NEWLIN_DONE
    LDA ,X+
    BSR OUTCH
    BRA STRPRT_CHAR

;; Prints a space.
OUTSPC:
    LDA #' '
    .byte $8C                       ; CMPX #: skips the LDA below

;; Prints a question mark.
OUTQST:
    LDA #'?'
;; Prints a character, as <PUTCHR> does.
;;
;; In:   A = the character
OUTCH:
    JMP PUTCHR

;; Adds 0.5 to FPA0, as <FADDX> does.
ADDHLF:
    LDX #FHALF
    BRA FADDX

;; Subtracts FPA0 from the packed number at X.
;;
;; In:   X = the number
;; Out:  FPA0 = the difference
FSUBX:
    JSR CONUPK
;; The - operator: subtracts FPA0 from FPA1.
;;
;; Out:  FPA0 = the difference
FPSUB:
    COM FP0SGN
    COM RESSGN
    BRA FPADD

;; Adds the packed number at X to FPA0.
;;
;; In:   X = the number
;; Out:  FPA0 = the sum
FADDX:
    JSR CONUPK
;; The + operator: adds FPA1 to FPA0. The smaller is shifted right to line up with the larger, and added in
;; two's complement when their signs differ, and the sum is normalized and rounded.
;;
;; In:   B = FPA0's exponent
;; Out:  FPA0 = the sum
;; Errors: ?OV ERROR when it is too big
FPADD:
    TSTB
    LBEQ MOVFA                      ; FPA0 is zero: the sum is FPA1
    LDX #FP1EXP                     ; shift FPA1
FPADD_ALIGN:
    TFR A,B
    TSTB
    BEQ FPADD_DONE                  ; FPA1 is zero
    SUBB FP0EXP
    BEQ FPADD_BYTES
    BLO FPADD_SHIFT
    STA FP0EXP                      ; FPA1 is larger: the sum has its exponent and sign
    LDA FP1SGN
    STA FP0SGN
    LDX #FP0EXP                     ; shift FPA0
    NEGB
FPADD_SHIFT:
    CMPB #$F8
    BLE FPADD_BYTES                 ; a byte or more
    CLRA
    LSR 1,X
    JSR SHIFTR_LOW
FPADD_SUM:
    LDB RESSGN
    BPL FPADD_ADD
    COM 1,X                         ; the signs differ: add its complement
    COM 2,X
    COM 3,X
    COM 4,X
    COMA
    ADCA #0
FPADD_ADD:
    STA FPSBYT
    LDA FPA0+3
    ADCA FPA1+3
    STA FPA0+3
    LDA FPA0+2
    ADCA FPA1+2
    STA FPA0+2
    LDA FPA0+1
    ADCA FPA1+1
    STA FPA0+1
    LDA FPA0
    ADCA FPA1
    STA FPA0
    TSTB
    BPL FPADD_CARRY
FPADD_SIGN:
    BLO NORMAL                      ; no borrow: positive
    BSR NEGFAC
;; Normalizes FPA0: shifts its mantissa left until bit 7 is set, taking the shifts from its exponent, then rounds
;; on the fifth byte.
NORMAL:
    CLRB
NORMAL_BYTE:
    LDA FPA0
    BNE NORMAL_TEST
    LDA FPA0+1                      ; a whole byte at a time while the top is zero
    STA FPA0
    LDA FPA0+2
    STA FPA0+1
    LDA FPA0+3
    STA FPA0+2
    LDA FPSBYT
    STA FPA0+3
    CLR FPSBYT
    ADDB #8
    CMPB #40
    BLT NORMAL_BYTE
;; Sets FPA0 to zero.
ZEROF0:
    CLRA
ZEROF0_EXP:
    STA FP0EXP
    STA FP0SGN
FPADD_DONE:
    RTS
FPADD_BYTES:
    BSR SHIFTR
    CLRB
    BRA FPADD_SUM
NORMAL_BIT:
    INCB
    ASL FPSBYT
    ROL FPA0+3
    ROL FPA0+2
    ROL FPA0+1
    ROL FPA0
NORMAL_TEST:
    BPL NORMAL_BIT
    LDA FP0EXP
    PSHS B
    SUBA ,S+
    STA FP0EXP
    BLS ZEROF0                      ; too small: zero
    .byte $8C                       ; CMPX #: skips the BCS below
FPADD_CARRY:
    BCS ROUND_UP                    ; the sum carried: shift it right
    ASL FPSBYT
    LDA #0
    STA FPSBYT
    BRA ROUND
ROUND_UP:
    INC FP0EXP
    BEQ OVERR
    ROR FPA0
    ROR FPA0+1
    ROR FPA0+2
    ROR FPA0+3
;; Rounds FPA0 up when the carry is set.
ROUND:
    BCC ROUND_DONE
    BSR INCMAN
    BEQ ROUND_UP                    ; the mantissa overflowed
ROUND_DONE:
    RTS

;; Negates FPA0: its sign, and its mantissa in two's complement.
NEGFAC:
    COM FP0SGN
;; Complements FPA0's mantissa, then adds one.
COMMAN:
    COM FPA0
    COM FPA0+1
    COM FPA0+2
    COM FPA0+3
;; Adds one to FPA0's mantissa.
;;
;; Out:  zero = set when it overflowed to zero
INCMAN:
    LDX FPA0+2
    LEAX 1,X
    STX FPA0+2
    BNE INCMAN_DONE
    LDX FPA0
    LEAX 1,X
    STX FPA0
INCMAN_DONE:
    RTS

;; Raises ?OV ERROR: a number too big.
OVERR:
    LDB #ERR_OV
    JMP ERROR

;; Shifts the multiply's product, FPA2, right a whole byte, as <SHIFTR> does.
SHFTF2:
    LDX #FPA2-1
SHIFTR_BYTE:
    LDA 4,X                         ; a whole byte: the low byte to the fifth
    STA FPSBYT
    LDA 3,X
    STA 4,X
    LDA 2,X
    STA 3,X
    LDA 1,X
    STA 2,X
    LDA FPCARY
    STA 1,X
;; Shifts the mantissa after X right by -B bits: whole bytes, then bits.
;;
;; In:   B = minus the bits, X = the number's exponent, FPCARY = what fills from the left
;; Out:  A = the bits shifted out
SHIFTR:
    ADDB #8
    BLE SHIFTR_BYTE
    LDA FPSBYT
    SUBB #8
    BEQ SHIFTR_DONE
SHIFTR_BIT:
    ASR 1,X
SHIFTR_LOW:
    ROR 2,X
    ROR 3,X
    ROR 4,X
    RORA
    INCB
    BNE SHIFTR_BIT
SHIFTR_DONE:
    RTS

;; 1 in packed floating point.
FPONE:
    .byte $81, $00, $00, $00, $00

;; The logarithm's series, for <ODDPOL>: its degree, then four coefficients, highest first.
LOGCOF:
    .byte 3
    .byte $7F, $5E, $56, $CB, $79
    .byte $80, $13, $9B, $0B, $64
    .byte $80, $76, $38, $93, $16
    .byte $82, $38, $AA, $3B, $20

;; The square root of 1/2, sqrt(2) and -1/2 in packed floating point.
FSQHLF:
    .byte $80, $35, $04, $F3, $34
FSQTWO:
    .byte $81, $35, $04, $F3, $34
FMHALF:
    .byte $80, $80, $00, $00, $00

;; The natural logarithm of 2 in packed floating point.
FLN2:
    .byte $80, $31, $72, $17, $F8

;; Runs the LOG function: the natural logarithm. With the number as m times 2^e, m between 1/2 and 1, the logarithm
;; is (e - 1/2 + log2(m * sqrt(2))) * ln 2, and log2 of m * sqrt(2) comes from a series in
;; (m * sqrt(2) - 1) / (m * sqrt(2) + 1).
;;
;; Errors: ?FC ERROR for zero or a negative number
LOG:
    JSR SIGN
    LBLE FCERR
    LDX #FSQHLF
    LDA FP0EXP
    SUBA #$80
    PSHS A                          ; e
    LDA #$80
    STA FP0EXP                      ; m
    JSR FADDX
    LDX #FSQTWO
    JSR FDIVX                       ; sqrt(2) / (m + 1/sqrt(2))
    LDX #FPONE
    JSR FSUBX                       ; 1 less it
    LDX #LOGCOF
    JSR ODDPOL
    LDX #FMHALF
    JSR FADDX
    PULS B
    JSR FADDB                       ; plus e
    LDX #FLN2

;; Multiplies FPA0 by the packed number at X.
;;
;; In:   X = the number
;; Out:  FPA0 = the product
FMULX:
    BSR CONUPK
;; The * operator: multiplies FPA0 by FPA1, a byte of FPA0 at a time, low byte first, into FPA2. The low bytes of
;; the product are kept in <VAB>-<VAE>, which RND uses.
;;
;; In:   B = FPA0's exponent
;; Out:  FPA0 = the product
;; Errors: ?OV ERROR when it is too big
FPMUL:
    BEQ MULBYT_DONE                 ; FPA0 is zero
    BSR MULDIV
;; Multiplies FPA0's mantissa by FPA1's, then normalizes.
FMULT:
    LDA #0
    STA FPA2
    STA FPA2+1
    STA FPA2+2
    STA FPA2+3
    LDB FPA0+3
    BSR MULBYT
    LDB FPSBYT
    STB VAE
    LDB FPA0+2
    BSR MULBYT
    LDB FPSBYT
    STB VAD
    LDB FPA0+1
    BSR MULBYT
    LDB FPSBYT
    STB VAC
    LDB FPA0
    BSR MULBYT_NONZERO
    LDB FPSBYT
    STB VAB
    JSR MOVF2
    JMP NORMAL

;; Adds FPA1 times one byte of FPA0 to FPA2, shifting FPA2 right a bit for each of the byte's bits.
;;
;; In:   B = the byte
MULBYT:
    LBEQ SHFTF2
MULBYT_NONZERO:
    COMA                            ; the carry set: a bit that ends the loop
MULBYT_BIT:
    LDA FPA2
    RORB
    BEQ MULBYT_DONE
    BCC MULBYT_SHIFT
    LDA FPA2+3
    ADDA FPA1+3
    STA FPA2+3
    LDA FPA2+2
    ADCA FPA1+2
    STA FPA2+2
    LDA FPA2+1
    ADCA FPA1+1
    STA FPA2+1
    LDA FPA2
    ADCA FPA1
MULBYT_SHIFT:
    RORA
    STA FPA2
    ROR FPA2+1
    ROR FPA2+2
    ROR FPA2+3
    ROR FPSBYT
    CLRA
    BRA MULBYT_BIT
MULBYT_DONE:
    RTS

;; Unpacks the number at X into FPA1, and sets the result's sign.
;;
;; In:   X = the packed number
;; Out:  FPA1 = it, RESSGN = the product of the signs, B = FPA0's exponent
CONUPK:
    LDD 1,X
    STA FP1SGN
    ORA #$80                        ; the mantissa's top bit, which packing drops
    STD FPA1
    LDB FP1SGN
    EORB FP0SGN
    STB RESSGN
    LDD 3,X
    STD FPA1+2
    LDA ,X
    STA FP1EXP
    LDB FP0EXP
    RTS

;; Works out the exponent of a product or quotient: adds FPA1's exponent to FPA0's and sets the result's sign.
;; A result too small is zero, and the caller's work is skipped.
;;
;; In:   A = FPA1's exponent
;; Errors: ?OV ERROR when too big
MULDIV:
    TSTA
    BEQ MULDIV_ZERO
    ADDA FP0EXP
    RORA                            ; the carry and bit 7: out of range when they are the same
    ROLA
    BVC MULDIV_ZERO
    ADDA #$80
    STA FP0EXP
    BEQ MULDIV_RANGE
    LDA RESSGN
    STA FP0SGN
    RTS

;; Handles a result out of range: zero when FPA0 is negative, ?OV ERROR when it is positive.
MULDIV_SIGN:
    LDA FP0SGN
    COMA
    BRA MULDIV_RANGE
MULDIV_ZERO:
    LEAS 2,S                        ; not back to the caller
MULDIV_RANGE:
    LBPL ZEROF0
OVERR2:
    JMP OVERR

;; Multiplies FPA0 by 10: times 4, plus itself, times 2.
;;
;; Errors: ?OV ERROR when too big
MUL10:
    JSR MOVAF
    BEQ MUL10_DONE
    ADDA #2
    BLO OVERR2
    CLR RESSGN
    JSR FPADD_ALIGN
    INC FP0EXP
    BEQ OVERR2
MUL10_DONE:
    RTS

;; 10 in packed floating point.
FTEN:
    .byte $84, $20, $00, $00, $00

;; Divides FPA0 by 10.
DIV10:
    JSR MOVAF
    LDX #FTEN
    CLRB
;; Divides FPA1 by the packed number at X, which it unpacks into FPA0, as <FPDIV> does.
;;
;; In:   B = the result's sign, X = the divisor
DIVIDE:
    STB RESSGN
    JSR MOVFM
    .byte $8C                       ; CMPX #: skips the BSR below

;; Divides the packed number at X by FPA0.
;;
;; In:   X = the dividend
FDIVX:
    BSR CONUPK
;; The / operator: divides FPA1 by FPA0, comparing and subtracting a bit at a time into FPA2.
;;
;; In:   B = FPA0's exponent
;; Out:  FPA0 = the quotient
;; Errors: ?/0 ERROR when FPA0 is zero, ?OV ERROR when the quotient is too big
FPDIV:
    BEQ DV0ERR
    NEG FP0EXP
    BSR MULDIV
    INC FP0EXP
    BEQ OVERR2
    LDX #FPA2
    LDB #4                          ; four bytes of quotient
    STB TMPLOC
    LDB #1                          ; a bit that marks a full byte when it shifts out
FPDIV_COMPARE:
    LDA FPA0
    CMPA FPA1
    BNE FPDIV_BIT
    LDA FPA0+1
    CMPA FPA1+1
    BNE FPDIV_BIT
    LDA FPA0+2
    CMPA FPA1+2
    BNE FPDIV_BIT
    LDA FPA0+3
    CMPA FPA1+3
    BNE FPDIV_BIT
    COMA                            ; equal: the carry set, as for less
FPDIV_BIT:
    TFR CC,A                        ; the carry: FPA0 fits into FPA1
    ROLB
    BHS FPDIV_TEST
    STB ,X+                         ; a byte of quotient
    DEC TMPLOC
    BMI FPDIV_DONE
    BEQ FPDIV_ROUND
    LDB #1
FPDIV_TEST:
    TFR A,CC
    BLO FPDIV_SUBTRACT
FPDIV_SHIFT:
    ASL FPA1+3
    ROL FPA1+2
    ROL FPA1+1
    ROL FPA1
    BLO FPDIV_BIT                   ; a bit out of the top: it fits
    BMI FPDIV_COMPARE
    BRA FPDIV_BIT
FPDIV_SUBTRACT:
    LDA FPA1+3
    SUBA FPA0+3
    STA FPA1+3
    LDA FPA1+2
    SBCA FPA0+2
    STA FPA1+2
    LDA FPA1+1
    SBCA FPA0+1
    STA FPA1+1
    LDA FPA1
    SBCA FPA0
    STA FPA1
    BRA FPDIV_SHIFT
FPDIV_ROUND:
    LDB #$40                        ; two more bits, for rounding
    BRA FPDIV_TEST
FPDIV_DONE:
    RORB
    RORB
    RORB
    STB FPSBYT
    BSR MOVF2
    JMP NORMAL

;; Raises ?/0 ERROR: division by zero.
DV0ERR:
    LDB #ERR_DV0
    JMP ERROR

;; Moves FPA2's mantissa into FPA0's.
MOVF2:
    LDX FPA2
    STX FPA0
    LDX FPA2+2
    STX FPA0+2
    RTS

;; Unpacks the number at X into FPA0.
;;
;; In:   X = the packed number
;; Keeps: A
MOVFM:
    PSHS A
    LDD 1,X
    STA FP0SGN
    ORA #$80                        ; the mantissa's top bit
    STD FPA0
    CLR FPSBYT
    LDB ,X
    LDX 3,X
    STX FPA0+2
    STB FP0EXP
    PULS A,PC

;; Packs FPA0 into <V45>.
MOVV45:
    LDX #V45
    BRA MOVMF

;; Packs FPA0 into <V40>.
MOVV40:
    LDX #V40
    .byte $8C                       ; CMPX #: skips the LDX below

;; Packs FPA0 into the variable at <VARDES>.
MOVVAR:
    LDX VARDES
;; Packs FPA0 into five bytes at X: the exponent, then the mantissa with the sign in its top bit.
;;
;; In:   X = where
MOVMF:
    LDA FP0EXP
    STA ,X
    LDA FP0SGN
    ORA #$7F
    ANDA FPA0
    STA 1,X
    LDA FPA0+1
    STA 2,X
    LDU FPA0+2
    STU 3,X
    RTS

;; Copies FPA1 into FPA0.
;;
;; Out:  A = the sign
MOVFA:
    LDA FP1SGN
MOVFA_SIGN:
    STA FP0SGN
    LDX FP1EXP                      ; the exponent and the mantissa's top byte
    STX FP0EXP
    CLR FPSBYT
    LDA FPA1+1
    STA FPA0+1
    LDA FP0SGN
    LDX FPA1+2
    STX FPA0+2
    RTS

;; Copies FPA0 into FPA1.
;;
;; Out:  A = the exponent, zero = set when FPA0 is zero
MOVAF:
    LDD FP0EXP
    STD FP1EXP
    LDX FPA0+1
    STX FPA1+1
    LDX FPA0+3
    STX FPA1+3
    TSTA
    RTS

;; Gives FPA0's sign.
;;
;; Out:  B = 0 when zero, 1 when positive, -1 when negative
SIGN:
    LDB FP0EXP
    BEQ SIGN_DONE
SIGN_FPA0:
    LDB FP0SGN
SIGN_B:
    ROLB
    LDB #$FF
    BLO SIGN_DONE
    NEGB
SIGN_DONE:
    RTS

;; Runs the SGN function: -1, 0 or 1 as the number is negative, zero or positive.
SGN:
    BSR SIGN
;; Makes B, a signed number, the value in FPA0.
;;
;; In:   B = the number
BTOFP:
    STB FPA0
    CLR FPA0+1
    LDB #$88                        ; the binary point after 8 bits
;; Makes the signed number in <FPA0>, its binary point after B less $80 bits, the value in FPA0.
;;
;; In:   B = the exponent
FLTD:
    LDA FPA0
    SUBA #$80                       ; the carry clear when negative
FLTD_EXP:
    STB FP0EXP
    LDD ZERO
    STD FPA0+2
    STA FPSBYT
    STA FP0SGN
    JMP FPADD_SIGN

;; Runs the ABS function: the number without its sign.
ABS:
    CLR FP0SGN
    RTS

;; Compares FPA0 with the packed number at X.
;;
;; In:   X = the number
;; Out:  B = 0 when equal, 1 when FPA0 is larger, -1 when smaller, zero = set when equal
FCOMP:
    LDB ,X
    BEQ SIGN                        ; X is zero: FPA0's sign decides
    LDB 1,X
    EORB FP0SGN
    BMI SIGN_FPA0                   ; the signs differ
FCOMP_SAME:
    LDB FP0EXP
    CMPB ,X
    BNE FCOMP_DIFFER
    LDB 1,X
    ORB #$7F
    ANDB FPA0
    CMPB 1,X
    BNE FCOMP_DIFFER
    LDB FPA0+1
    CMPB 2,X
    BNE FCOMP_DIFFER
    LDB FPA0+2
    CMPB 3,X
    BNE FCOMP_DIFFER
    LDB FPA0+3
    SUBB 4,X
    BNE FCOMP_DIFFER
    RTS
FCOMP_DIFFER:
    RORB                            ; the borrow: FPA0 the smaller in size
    EORB FP0SGN                     ;   and the larger when negative
    BRA SIGN_B

;; Rounds FPA0 down to a 32-bit integer in its mantissa, two's complement when negative.
;;
;; Out:  FPA0..FPA0+3 = the integer
QINT:
    LDB FP0EXP
    BEQ QINT_ZERO
    SUBB #$A0                       ; minus the bits to shift
    LDA FP0SGN
    BPL QINT_SHIFT
    COM FPCARY                      ; negative: fill with ones
    JSR COMMAN
QINT_SHIFT:
    LDX #FP0EXP
    CMPB #$F8
    BGT QINT_BITS
    JSR SHIFTR
    CLR FPCARY
    RTS
QINT_BITS:
    CLR FPCARY
    LDA FP0SGN
    ROLA
    ROR FPA0
    JMP SHIFTR_LOW

;; Runs the INT function: the largest whole number not greater than the number.
INT:
    LDB FP0EXP
    CMPB #$A0
    BHS INT_DONE                    ; too big to have a fraction
    BSR QINT
    STB FPSBYT
    LDA FP0SGN
    STB FP0SGN
    SUBA #$80                       ; the carry clear when negative
    LDA #$A0
    STA FP0EXP
    LDA FPA0+3
    STA CHARAC
    JMP FPADD_SIGN
QINT_ZERO:
    STB FPA0
    STB FPA0+1
    STB FPA0+2
    STB FPA0+3
INT_DONE:
    RTS

;; Reads a number from the program's text at <CHARAD>: digits with a point and an exponent, E then a sign and
;; digits, signed or not.
;;
;; In:   A = the first character, carry = set when it is a digit
;; Out:  FPA0 = the number
FIN:
    LDX ZERO
    STX FP0SGN                      ; and COEFCT: the number's sign
    STX FP0EXP
    STX FPA0+1
    STX FPA0+2
    STX V47                         ; the exponent and its sign
    STX V45                         ; the digits after the point, and the point seen
    BLO FIN_DIGIT
    CMPA #'&'
    LBEQ HEXOCT
    CMPA #'-'
    BNE FIN_PLUS
    COM COEFCT
    BRA FIN_NEXT
FIN_PLUS:
    CMPA #'+'
    BNE FIN_CHAR
FIN_NEXT:
    JSR GETNCH
    BLO FIN_DIGIT
FIN_CHAR:
    CMPA #'.'
    BEQ FIN_POINT
    CMPA #'E'
    BNE FIN_SCALE
    JSR GETNCH
    BLO FIN_EXP_DIGIT
    CMPA #TK_MINUS
    BEQ FIN_EXP_MINUS
    CMPA #'-'
    BEQ FIN_EXP_MINUS
    CMPA #TK_PLUS
    BEQ FIN_EXP_NEXT
    CMPA #'+'
    BEQ FIN_EXP_NEXT
    BRA FIN_EXP_END
FIN_EXP_MINUS:
    COM V48
FIN_EXP_NEXT:
    JSR GETNCH
    BLO FIN_EXP_DIGIT
FIN_EXP_END:
    TST V48
    BEQ FIN_SCALE
    NEG V47
    BRA FIN_SCALE
FIN_POINT:
    COM V46
    BNE FIN_NEXT                    ; the first point; a second ends the number
FIN_SCALE:
    LDA V47
    SUBA V45                        ; the exponent less the digits after the point
    STA V47
    BEQ FIN_SIGN
    BPL FIN_MULTIPLY
FIN_DIVIDE:
    JSR DIV10
    INC V47
    BNE FIN_DIVIDE
    BRA FIN_SIGN
FIN_MULTIPLY:
    JSR MUL10
    DEC V47
    BNE FIN_MULTIPLY
FIN_SIGN:
    LDA COEFCT
    BPL INT_DONE
    JMP NEGATE
FIN_DIGIT:
    LDB V45
    SUBB V46                        ; one more after the point, once it is seen
    STB V45
    PSHS A
    JSR MUL10
    PULS B
    SUBB #'0'
    BSR FADDB
    BRA FIN_NEXT

;; Adds B, a signed number, to FPA0.
;;
;; In:   B = the number
FADDB:
    JSR MOVV40
    JSR BTOFP
    LDX #V40
    JMP FADDX
FIN_EXP_DIGIT:
    LDB V47                         ; the exponent times 10
    ASLB
    ASLB
    ADDB V47
    ASLB
    SUBA #'0'
    PSHS B
    ADDA ,S+
    STA V47
    BRA FIN_EXP_NEXT

;; 99999999.9 in packed floating point.
FMAX9:
    .byte $9B, $3E, $BC, $1F, $FD

;; 999999999 in packed floating point.
FMAX10:
    .byte $9E, $6E, $6B, $27, $FD

;; 1E9 in packed floating point.
FBILN:
    .byte $9E, $6E, $6B, $28, $00

;; Prints <MSGIN> and the line being run, after an error's or BREAK's message.
INPRT:
    LDX #MSGIN-1
    BSR LINPRT_OUT
    LDD CURLIN
;; Prints a number from 0 to 65535, such as a line number.
;;
;; In:   D = the number
LINPRT:
    STD FPA0
    LDB #$90                        ; the binary point after 16 bits
    COMA                            ; the carry set: positive
    JSR FLTD_EXP
    BSR FOUT
LINPRT_OUT:
    JMP STROUT1

;; Turns FPA0 into the text PRINT shows, at <STRBUF>+3, as <FOUTU> does.
FOUT:
    LDU #STRBUF+3
;; Turns FPA0 into text: a space or a minus sign, then up to nine digits with a point where it falls, or a digit,
;; the point, the rest and an exponent E+nn or E-nn when the number is very large or small. Trailing zeros after
;; the point are left off.
;;
;; In:   U = where the text goes
;; Out:  X = <STRBUF>+3, the text, ended by a zero
FOUTU:
    LDA #' '
    LDB FP0SGN
    BPL FOUT_SIGN
    LDA #'-'
FOUT_SIGN:
    STA ,U+
    STU COEFPT
    STA FP0SGN                      ; positive from here on
    LDA #'0'
    LDB FP0EXP
    LBEQ FOUT_ZERO
    CLRA                            ; the power of ten, so far
    CMPB #$80
    BHI FOUT_SCALE
    LDX #FBILN                      ; below 1: times a billion first
    JSR FMULX
    LDA #-9 & $FF
FOUT_SCALE:
    STA V45
FOUT_LARGE:
    LDX #FMAX10
    JSR FCOMP_SAME
    BGT FOUT_DIVIDE                 ; above 999999999: divide by 10
FOUT_SMALL:
    LDX #FMAX9
    JSR FCOMP_SAME
    BGT FOUT_DIGITS                 ; nine digits before the point
    JSR MUL10
    DEC V45
    BRA FOUT_SMALL
FOUT_DIVIDE:
    JSR DIV10
    INC V45
    BRA FOUT_LARGE
FOUT_DIGITS:
    JSR ADDHLF
    JSR QINT                        ; nine digits, rounded, as an integer
    LDB #1                          ; digits before the point
    LDA V45
    ADDA #10
    BMI FOUT_FORMAT                 ; too small: an exponent
    CMPA #11
    BHS FOUT_FORMAT                 ; too large: an exponent
    DECA                            ; the point's place: no exponent
    TFR A,B
    LDA #2
FOUT_FORMAT:
    DECA
    DECA
    STA V47                         ; the exponent, or zero
    STB V45
    BGT FOUT_TABLE
    LDU COEFPT                      ; the point comes first
    LDA #'.'
    STA ,U+
    TSTB
    BEQ FOUT_TABLE
    LDA #'0'
    STA ,U+
FOUT_TABLE:
    LDX #FPWRTB
    LDB #$80                        ; bit 7: subtracting
FOUT_DIGIT:
    LDA FPA0+3                      ; add or subtract the power until the sign changes
    ADDA 3,X
    STA FPA0+3
    LDA FPA0+2
    ADCA 2,X
    STA FPA0+2
    LDA FPA0+1
    ADCA 1,X
    STA FPA0+1
    LDA FPA0
    ADCA ,X
    STA FPA0
    INCB
    RORB
    ROLB
    BVC FOUT_DIGIT
    BHS FOUT_STORE
    SUBB #11                        ; counting down: the digit is 10 less the count
    NEGB
FOUT_STORE:
    ADDB #'0'-1
    LEAX 4,X
    TFR B,A
    ANDA #$7F
    STA ,U+
    DEC V45
    BNE FOUT_NEXT
    LDA #'.'
    STA ,U+
FOUT_NEXT:
    COMB                            ; the other direction for the next power
    ANDB #$80
    CMPX #FPWRTB+36
    BNE FOUT_DIGIT
FOUT_TRIM:
    LDA ,-U                         ; drop trailing zeros
    CMPA #'0'
    BEQ FOUT_TRIM
    CMPA #'.'
    BNE FOUT_EXPONENT
    LEAU -1,U                       ; and a trailing point
FOUT_EXPONENT:
    LDA #'+'
    LDB V47
    BEQ FOUT_END
    BPL FOUT_E
    LDA #'-'
    NEGB
FOUT_E:
    STA 2,U
    LDA #'E'
    STA 1,U
    LDA #'0'-1
FOUT_TENS:
    INCA
    SUBB #10
    BHS FOUT_TENS
    ADDB #'9'+1
    STD 3,U                         ; its two digits
    CLR 5,U
    BRA FOUT_DONE
FOUT_ZERO:
    STA ,U
FOUT_END:
    CLR 1,U
FOUT_DONE:
    LDX #STRBUF+3
FOUT_EXIT:
    RTS

;; 0.5 in packed floating point.
FHALF:
    .byte $80, $00, $00, $00, $00

;; The powers of ten FOUT takes the digits out with, as 32-bit integers, their signs alternating: -10^8, 10^7,
;; -10^6, 10^5, -10^4, 10^3, -10^2, 10 and -1.
FPWRTB:
    .byte $FA, $0A, $1F, $00
    .byte $00, $98, $96, $80
    .byte $FF, $F0, $BD, $C0
    .byte $00, $01, $86, $A0
    .byte $FF, $FF, $D8, $F0
    .byte $00, $00, $03, $E8
    .byte $FF, $FF, $FF, $9C
    .byte $00, $00, $00, $0A
    .byte $FF, $FF, $FF, $FF

;; Runs the SQR function: the square root, as the number raised to the power 1/2.
;;
;; Errors: ?FC ERROR for a negative number
SQR:
    JSR MOVAF
    LDX #FHALF
    JSR MOVFM
;; Raises FPA1 to the power FPA0: the ^ operator.
XPOWER:
    BEQ EXP
    TSTA
    BNE XPOWER_BASE
    LDA FP0SGN
    LBMI DV0ERR
    JMP ZEROF0_EXP                  ; 0^x: 0
XPOWER_BASE:
    LDX #V4A
    JSR MOVMF                       ; keep the power
    CLRB                            ; a positive result
    LDA FP1SGN
    BPL XPOWER_LOG
    JSR INT
    LDX #V4A
    LDA FP1SGN
    JSR FCOMP_SAME
    BNE XPOWER_LOG                  ; not whole: LOG raises ?FC ERROR
    COMA                            ; the base positive
    LDB CHARAC                      ; the power's low byte: bit 0 odd
XPOWER_LOG:
    JSR MOVFA_SIGN
    PSHS B
    JSR LOG
    LDX #V4A
    JSR FMULX
    BSR EXP
    PULS A
    RORA
    BCC FOUT_EXIT                   ; not an odd whole number: the result is positive
;; Negates FPA0, unless it is zero.
NEGATE:
    LDA FP0EXP
    BEQ @done
    COM FP0SGN
@done:
    RTS

;; 1/ln 2, which turns a power of e into a power of 2, in packed floating point.
FLOG2E:
    .byte $81, $38, $AA, $3B, $29

;; The series for 2^x between 0 and 1, for <POLY>: its degree, then eight coefficients, highest first.
EXPCOF:
    .byte 7
    .byte $71, $34, $58, $3E, $56
    .byte $74, $16, $7E, $B3, $1B
    .byte $77, $2F, $EE, $E3, $85
    .byte $7A, $1D, $84, $1C, $2A
    .byte $7C, $63, $59, $58, $0A
    .byte $7E, $75, $FD, $E7, $C6
    .byte $80, $31, $72, $18, $10
    .byte $81, $00, $00, $00, $00

;; Runs the EXP function: e raised to a power, as 2 raised to the power over ln 2. The whole part of that becomes
;; the exponent, and a series gives 2 raised to the fraction.
;;
;; Errors: ?OV ERROR when the result is too big; too small is zero
EXP:
    LDX #FLOG2E
    BSR MULX
    JSR MOVV40
    LDA FP0EXP
    CMPA #$88
    BLO EXP_INT                     ; below 128
EXP_RANGE:
    JMP MULDIV_SIGN
EXP_INT:
    JSR INT
    LDA CHARAC                      ; the whole part
    ADDA #$81                       ; as an exponent, plus one
    BEQ EXP_RANGE                   ; 127: too big
    DECA
    PSHS A
    LDX #V40
    JSR FSUBX                       ; the fraction
    LDX #EXPCOF
    BSR POLYX
    CLR RESSGN
    PULS A
    JSR MULDIV
NEGATE_DONE:
    RTS

;; Evaluates an odd polynomial at FPA0: x times a polynomial in x squared, with the coefficients at X.
;;
;; In:   X = the coefficients, as <POLY> takes them
ODDPOL:
    STX COEFPT
    JSR MOVV40                      ; keep x
    BSR MULX                        ; x squared
    BSR POLY
    LDX #V40                        ; times x
;; Multiplies FPA0 by the packed number at X, as <FMULX> does.
MULX:
    JMP FMULX

;; Evaluates a polynomial at FPA0, with the coefficients at X, as <POLY> does.
POLYX:
    STX COEFPT
;; Evaluates a polynomial at FPA0 by Horner's rule: the coefficients at <COEFPT> are its degree, then the
;; coefficients from the highest power down, packed.
;;
;; Out:  FPA0 = the value
POLY:
    JSR MOVV45                      ; keep x
    LDX COEFPT
    LDB ,X+
    STB COEFCT
    STX COEFPT
POLY_TERM:
    BSR MULX                        ; times x, or the first coefficient
    LDX COEFPT
    LEAX 5,X
    STX COEFPT
    JSR FADDX                       ; plus the next coefficient
    LDX #V45
    DEC COEFCT
    BNE POLY_TERM
    RTS

;; Runs the RND function: RND(n) a whole number from 1 to n; RND(0) a fraction from 0 to 1; and RND(-n) a
;; fraction that starts the sequence again from -n.
;;
;; Each number comes from the last: the seed times a constant, plus a constant, its low 32 bits kept.
RND:
    JSR SIGN
    BMI RNDNEW                      ; the number itself as the seed
    BEQ RND01
    BSR RND_INT
    JSR MOVV40                      ; n
    BSR RND01
    LDX #V40
    BSR MULX
    LDX #FPONE
    JSR FADDX                       ; times n, plus 1
RND_INT:
    JMP INT

;; Makes the next random fraction, from 0 to 1, from the seed in <RVSEED>.
RND01:
    LDX RVSEED+1
    STX FPA0
    LDX RVSEED+3
    STX FPA0+2
;; Makes a random fraction from the mantissa in FPA0, and keeps it as the seed.
RNDNEW:
    LDX RNDMUL
    STX FPA1
    LDX RNDMUL+2
    STX FPA1+2
    JSR FMULT                       ; the product's low bytes are in VAB-VAE
    LDD VAD
    ADDD #$658B
    STD RVSEED+3
    STD FPA0+2
    LDD VAB
    ADCB #$B0
    ADCA #$05                       ; plus $05B0658B
    STD RVSEED+1
    STD FPA0
    CLR FP0SGN
    LDA #$80                        ; a fraction
    STA FP0EXP
    LDA FPA2+2
    STA FPSBYT
    JMP NORMAL

;; The random numbers' multiplier.
RNDMUL:
    .dbyt $40E6, $4DAB
    ;; Runs the COS function: the cosine of an angle in radians, as the sine of the angle plus pi/2.
COS:
    LDX #FPIHLF
    JSR FADDX

;; Runs the SIN function: the sine of an angle in radians. The angle is reduced to a fraction of a turn, folded
;; into a quarter turn, then a series of odd powers gives the sine.
SIN:
    JSR MOVAF
    LDX #FTWOPI
    LDB FP1SGN
    JSR DIVIDE                      ; turns
    JSR MOVAF
    BSR RND_INT
    CLR RESSGN
    LDA FP1EXP
    LDB FP0EXP
    JSR FPSUB                       ; the fraction of a turn
    LDX #FQTR
    JSR FSUBX                       ; a quarter less it
    LDA FP0SGN
    PSHS A
    BPL SIN_NEGATE
    JSR ADDHLF
    LDA FP0SGN
    BMI SIN_QUARTER
    COM RELFLG
SIN_NEGATE:
    JSR NEGATE
SIN_QUARTER:
    LDX #FQTR
    JSR FADDX
    PULS A
    TSTA
    BPL SIN_SERIES
    JSR NEGATE
SIN_SERIES:
    LDX #SINCOF
SIN_POLY:
    JMP ODDPOL

;; Runs the TAN function: the tangent of an angle in radians, its sine over its cosine. The cosine reuses the end of
;; <SIN>, with the quadrant the sine found.
;;
;; Errors: ?OV ERROR when the cosine is zero
TAN:
    JSR MOVV40                      ; keep the angle
    CLR RELFLG
    BSR SIN
    LDX #V4A
    JSR MOVMF                       ; keep the sine
    LDX #V40
    JSR MOVFM
    CLR FP0SGN
    LDA RELFLG
    BSR TAN_COS
    TST FP0EXP
    LBEQ OVERR
    LDX #V4A
TAN_DIVIDE:
    JMP FDIVX
TAN_COS:
    PSHS A
    BRA SIN_NEGATE

;; Half of pi in packed floating point.
FPIHLF:
    .byte $81, $49, $0F, $DA, $A2

;; 2 times pi in packed floating point.
FTWOPI:
    .byte $83, $49, $0F, $DA, $A2

;; 0.25 in packed floating point.
FQTR:
    .byte $7F, $00, $00, $00, $00

;; The sine's series in turns, for <ODDPOL>: its degree, then six coefficients, highest first.
SINCOF:
    .byte 5
    .byte $84, $E6, $1A, $2D, $1B
    .byte $86, $28, $07, $FB, $F8
    .byte $87, $99, $68, $89, $01
    .byte $87, $23, $35, $DF, $E1
    .byte $86, $A5, $5D, $E7, $28
    .byte $83, $49, $0F, $DA, $A2

;; Two numbers nothing uses.
UNUSED:
    .byte $A1, $54, $46, $8F, $13
    .byte $8F, $52, $43, $89, $CD

;; Runs the ATN function: the arctangent, in radians. Beyond 1 it is pi/2 less the arctangent of the reciprocal, so
;; the series always works below 1.
ATN:
    LDA FP0SGN
    PSHS A
    BPL ATN_RANGE
    BSR ATN_NEGATE                  ; work on the magnitude
ATN_RANGE:
    LDA FP0EXP
    PSHS A
    CMPA #$81
    BLO ATN_SERIES                  ; below 1
    LDX #FPONE
    BSR TAN_DIVIDE
ATN_SERIES:
    LDX #ATNCOF
    BSR SIN_POLY
    PULS A
    CMPA #$81
    BLO ATN_SIGN
    LDX #FPIHLF
    JSR FSUBX                       ; pi/2 less it
ATN_SIGN:
    PULS A
    TSTA
    BPL ATN_DONE
ATN_NEGATE:
    JMP NEGATE
ATN_DONE:
    RTS

;; The arctangent's series, for <ODDPOL>: its degree, then twelve coefficients, highest first.
ATNCOF:
    .byte 11
    .byte $76, $B3, $83, $BD, $D3
    .byte $79, $1E, $F4, $A6, $F5
    .byte $7B, $83, $FC, $B0, $10
    .byte $7C, $0C, $1F, $67, $CA
    .byte $7C, $DE, $53, $CB, $C1
    .byte $7D, $14, $64, $70, $4C
    .byte $7D, $B7, $EA, $51, $7A
    .byte $7D, $63, $30, $88, $7E
    .byte $7E, $92, $44, $99, $3A
    .byte $7E, $4C, $CC, $91, $C7
    .byte $7F, $AA, $AA, $AA, $13
    .byte $81, $00, $00, $00, $00

;; Sets PLAY's volume, tempo, octave and note length, and DRAW's angle, scale and starting point in the middle of the
;; screen, to their defaults, for RUN and the cold start.
XVEC18:
.if DRAGON = 32
    LDD #$BA42
.else
    LDD #$B844                      ; bit 1, the printer's strobe, stays low
.endif
    STD VOLHI                       ; the default volume's high and low DAC levels
    LDA #2
    STA TEMPO
    STA OCTAVE
    ASLA
    STA NOTELN                      ; quarter notes
    CLR DOTVAL
    LDD ZERO
    STD ANGLE                       ; and SCALE
    LDB #128
    STD HORDEF
    LDB #96
    STD VERDEF
XVEC18_DONE:
    RTS

;; Runs CSAVEM, from <CSAVE>: CSAVEM "name",start,end,exec saves memory from start to end as a machine language file
;; that runs from exec.
;;
;; Errors: ?FC ERROR when end is below start
CSAVEM:
    JSR GETNCH
    JSR GETNAM
    BSR COMADR
    STX CASBUF+13                   ; the header's load address
    BSR COMADR
    CMPX 2,S
    LBLO FCERR                      ; the end before the start
    BSR COMADR
    STX CASBUF+11                   ; the header's start address
    JSR GETCCH
    BNE XVEC18_DONE                 ; more on the line: a mistake, as the RTS there goes to the start address
    LDA #2                          ; machine language
    LDX ZERO                        ; binary, without gaps
    JSR WRHDR
    CLR FILSTA
    INC BLKTYP                      ; data blocks
    JSR WRLDR_ENTRY
    LDX 4,S                         ; the start
XCSAVE_BLOCK:
    STX CBUFAD
    LDA #255
    STA BLKLEN
    LDD 2,S
    SUBD CBUFAD                     ; the bytes left, less one
    BHS XCSAVE_SIZE
    LEAS 6,S                        ; all written: drop the addresses
    JMP CSAVE_END
XCSAVE_SIZE:
    CMPD #255
    BHS XCSAVE_WRITE                ; a full block
    INCB
    STB BLKLEN                      ; the last block, shorter
XCSAVE_WRITE:
    JSR SNDBLK
    BRA XCSAVE_BLOCK

;; Reads a comma and an address, and leaves the address on the stack, under the return address.
COMADR:
    JSR SYNCOM
    JSR GETADR
    LDU ,S
    STX ,S
    TFR U,PC

;; Runs the FIX function: the number without its fraction, toward zero, where INT goes down.
FIX:
    JSR SIGN
    BMI FIX_NEGATIVE
FIX_INT:
    JMP INT
FIX_NEGATIVE:
    COM FP0SGN
    BSR FIX_INT
    JMP NEGATE

;; Runs EDIT: edits a program line one subcommand at a time, as Microsoft's BASICs do. A count may come before a
;; subcommand: n space moves right n characters, and n backspace left; nD deletes; nC changes; I inserts, X
;; inserts at the end, and H deletes the rest and inserts, until ENTER or ESC (or SHIFT-up arrow); nSc moves to the
;; nth c, and nKc deletes up to it; L shows the line and starts again at its start; A starts again from the line in
;; the program; ENTER and E keep the edited line, and Q leaves it as it was.
;;
;; Errors: ?UL ERROR when the line does not exist
EDIT:
    JSR LINNUM
    LEAS 2,S                        ; never return to the statement loop
EDIT_LINE:
    LDA #1
    STA VD8                         ; show the line first
    JSR FINDLN
    LBLO ULERR
    JSR DETOK                       ; the line's text, from LINBUF+1
    TFR Y,D
    SUBD #LINBUF+2
    STB VD7                         ; its length
EDIT_START:
    LDD BINVAL
    JSR LINPRT
    JSR OUTSPC
    LDX #LINBUF+1                   ; the cursor at the line's start
    LDB VD8
    BNE EDIT_LIST
EDIT_COMMAND:
    CLRB                            ; no count yet
EDIT_COUNT:
    JSR EDTKEY
    JSR DIGCHK
    BLO EDIT_KEY                    ; not a digit
    SUBA #'0'
    PSHS A
    LDA #10
    MUL
    ADDB ,S+                        ; the count times 10, plus the digit
    BRA EDIT_COUNT
EDIT_KEY:
    SUBB #1
    ADCB #1                         ; a count of 0 is 1
    CMPA #'A'
    BNE EDIT_L
    JSR PRNTCR
    BRA EDIT_LINE
EDIT_L:
    CMPA #'L'
    BNE EDIT_ENTER
EDIT_LIST:
    BSR EDIT_REST
    CLR VD8
    JSR PRNTCR
    BRA EDIT_START
EDIT_ENTER_INSERT:
    LEAS 2,S                        ; ENTER while inserting: leave the insert
EDIT_ENTER:
    CMPA #Ascii::CR
    BNE EDIT_E
    BSR EDIT_REST
EDIT_SAVE:
    JSR PRNTCR
    LDX #LINBUF+1
    STX CHARAD
    JMP EDITLN_NUMBER               ; crunch it and put it in the program
EDIT_E:
    CMPA #'E'
    BEQ EDIT_SAVE
    CMPA #'Q'
    BNE EDIT_OTHER
    JSR PRNTCR
    JMP OKPRMT
EDIT_OTHER:
    BSR EDIT_SPACE
    BRA EDIT_COMMAND

;; Runs EDIT's space, D, I, X, H, C, backspace, K and S subcommands; any other key does nothing.
;;
;; In:   A = the subcommand, B = its count, X = the cursor
EDIT_SPACE:
    CMPA #' '
    BNE EDIT_D
    .byte $8C                       ; CMPX #: skips the LDB below, to move the count

;; Shows the rest of the line from the cursor, moving the cursor to its end.
EDIT_REST:
    LDB #249                        ; as many as a line has
EDIT_SHOW:
    LDA ,X
    BEQ EDIT_SHOW_DONE
    JSR PUTCHR
    LEAX 1,X
    DECB
    BNE EDIT_SHOW
EDIT_SHOW_DONE:
    RTS
EDIT_D:
    CMPA #'D'
    BNE EDIT_C
EDIT_DELETE:
    TST ,X
    BEQ EDIT_SHOW_DONE              ; nothing left to delete
    BSR EDIT_REMOVE
    DECB
    BNE EDIT_DELETE
    RTS

;; Removes the character at the cursor, moving the rest of the line left.
;;
;; In:   X = the cursor
EDIT_REMOVE:
    DEC VD7
    LEAY -1,X
EDIT_REMOVE_NEXT:
    LEAY 1,Y
    LDA 1,Y
    STA ,Y
    BNE EDIT_REMOVE_NEXT
    RTS

EDIT_I:
    CMPA #'I'
    BEQ EDIT_INSERT
    CMPA #'X'
    BEQ EDIT_EXTEND
    CMPA #'H'
    BNE EDIT_BS
    CLR ,X                          ; delete the rest
    TFR X,D
    SUBD #LINBUF+2
    STB VD7
EDIT_EXTEND:
    BSR EDIT_REST
EDIT_INSERT:
    JSR EDTKEY
    CMPA #Ascii::CR
    BEQ EDIT_ENTER_INSERT
    CMPA #$1B
    BEQ EDIT_DONE                   ; ESC: back to subcommands
    CMPA #$08
    BNE EDIT_INSERT_CHAR
    CMPX #LINBUF+1
    BEQ EDIT_INSERT                 ; at the start: nothing to rub out
    BSR EDIT_LEFT
    BSR EDIT_REMOVE
    BRA EDIT_INSERT
EDIT_C:
    CMPA #'C'
    BNE EDIT_I
EDIT_CHANGE:
    TST ,X
    BEQ EDIT_DONE                   ; at the line's end
    JSR EDTKEY
    BLO EDIT_CHANGE_STORE           ; a character
    BRA EDIT_CHANGE
EDIT_CHANGE_STORE:
    STA ,X+
    BSR EDIT_OUT
    DECB
    BNE EDIT_CHANGE
EDIT_DONE:
    RTS
EDIT_INSERT_CHAR:
    LDB VD7
    CMPB #249
    BNE EDIT_INSERT_ROOM
    BRA EDIT_INSERT                 ; the line is full
EDIT_INSERT_ROOM:
    PSHS X
EDIT_INSERT_END:
    TST ,X+
    BNE EDIT_INSERT_END
EDIT_INSERT_MOVE:
    LDB ,-X                         ; move the rest of the line right one
    STB 1,X
    CMPX ,S
    BNE EDIT_INSERT_MOVE
    LEAS 2,S
    STA ,X+
    BSR EDIT_OUT
    INC VD7
    BRA EDIT_INSERT
EDIT_BS:
    CMPA #$08
    BNE EDIT_K
EDIT_BACK:
    BSR EDIT_LEFT
    DECB
    BNE EDIT_BACK
    RTS

;; Moves the cursor left one character, unless it is at the line's start.
EDIT_LEFT:
    CMPX #LINBUF+1
    BEQ EDIT_DONE
    LEAX -1,X
    LDA #$08
EDIT_OUT:
    JMP PUTCHR
EDIT_K:
    CMPA #'K'
    BEQ EDIT_FIND                   ; A nonzero: kill
    SUBA #'S'
    BEQ EDIT_FIND                   ; A zero: search
    RTS
EDIT_FIND:
    PSHS A
    BSR EDTKEY                      ; the character to find
    PSHS A
EDIT_FIND_NEXT:
    LDA ,X
    BEQ EDIT_FIND_DONE              ; not found
    TST 1,S
    BNE EDIT_FIND_KILL
    BSR EDIT_OUT                    ; search: move past it
    LEAX 1,X
    BRA EDIT_FIND_CHECK
EDIT_FIND_KILL:
    JSR EDIT_REMOVE
EDIT_FIND_CHECK:
    LDA ,X
    CMPA ,S
    BNE EDIT_FIND_NEXT
    DECB                            ; one more found
    BNE EDIT_FIND_NEXT
EDIT_FIND_DONE:
    PULS Y,PC                       ; drop the two bytes and return

;; Waits for a key for EDIT, ignoring keys above $7E and, but on the 200-E with its accented vowels, control keys other
;; than ENTER, ESC and backspace. SHIFT-up arrow is ESC.
;;
;; Out:  A = the key, carry = set for a character to store
EDTKEY:
    JSR INCHR
    CMPA #$7F
    BHS EDTKEY
    CMPA #$5F                       ; SHIFT-up arrow
    BNE EDTKEY_CHECK
    LDA #$1B
EDTKEY_CHECK:
    CMPA #Ascii::CR
    BEQ EDTKEY_DONE
    CMPA #$1B
    BEQ EDTKEY_DONE
    CMPA #$08
    BEQ EDTKEY_DONE
.if SPANISH = 0
    CMPA #' '
    BLO EDTKEY
.endif
    ORCC #$01                       ; carry: a character
EDTKEY_DONE:
    RTS
.if SPANISH
.if RAM64K
    .byte $E3, $1A, $01, $39        ; unused: the end of the code this replaced
.else
    STA CURCHR                      ; unused
    PULS X,PC
.endif
.endif

;; Runs TRON: shows each line's number in brackets, or parentheses on the 200-E, as it runs.
TRON:
    .byte $86                       ; LDA #: skips the CLRA below, so A is not zero

;; Runs TROFF: stops TRON.
TROFF:
    CLRA
    STA TRCFLG
    RTS

;; Runs the POS function: the column a device's output is at, 0 for the screen's left edge.
;;
;; In:   FPA0 = the device number
POS:
    LDA DEVNUM
    PSHS A
    JSR SETDEV
    JSR CHKOUT
    JSR SETPRM
    LDB DEVPOS
    PULS A
    STA DEVNUM
    JMP GIVB

;; Runs the VARPTR function: the address of a variable's value, or of an array's start. The variable must already
;; exist, since making it would move the arrays.
;;
;; Errors: ?FC ERROR when the variable does not exist yet
VARPT:
    JSR SYNLPR
    LDD ARYEND
    PSHS A,B
    JSR PTRGET
    JSR SYNRPR
    PULS A,B
    EXG X,D
    CMPX ARYEND
    BNE MIDSTR_FC                   ; it was just made
.if DRAGON = 32
    JMP GIVABF
.else
    JMP GIVADR
.endif

;; Runs MID$(s$,start,length)=t$: replaces part of a string variable with another string's characters, in place.
;; The variable keeps its length: no more of t$ goes in than length, or than the variable has from start.
;;
;; A string whose text is still in the program, as a literal assigned to it, is copied into string space first,
;; so the program is not changed.
;;
;; Errors: ?FC ERROR when start is 0 or past the string's end
MIDSTR:
    JSR GETNCH                      ; past MID$
    JSR SYNLPR
    JSR PTRGET
    PSHS X                          ; the variable's descriptor
    LDD 2,X
    CMPD FRETOP
    BLS MIDSTR_COPY                 ; below string space: in the program
    SUBD MEMSIZ
    BLS MIDSTR_START                ; in string space
MIDSTR_COPY:
    LDB ,X
    JSR GETSPA
    PSHS X
    LDX 2,S
    JSR MOVSTR
    PULS X,U
    STX 2,U                         ; the copy's address
    PSHS U
MIDSTR_START:
    JSR COMBYT
    PSHS B                          ; start
    TSTB
    BEQ MIDSTR_FC
    LDB #255                        ; no length: all of t$ that fits
    CMPA #')'
    BEQ MIDSTR_LENGTH
    JSR COMBYT
MIDSTR_LENGTH:
    PSHS B                          ; length
    JSR SYNRPR
    LDB #TK_EQUAL
    JSR SYNCHR
    BSR FRMSTR                      ; t$
    TFR X,U
    LDX 2,S
    LDA ,X
    SUBA 1,S
    BHS MIDSTR_ROOM
MIDSTR_FC:
    JMP FCERR                       ; start past the end
MIDSTR_ROOM:
    INCA                            ; the characters from start to the end
    CMPA ,S
    BHS MIDSTR_PLACE
    STA ,S                          ; fewer than length
MIDSTR_PLACE:
    LDA 1,S
    EXG A,B                         ; A = t$'s length, B = start
    LDX 2,X
    DECB
    ABX                             ; where t$ goes
    TSTA
    BEQ MIDSTR_DONE                 ; t$ is empty
    CMPA ,S
    BLS MIDSTR_MOVE
    LDA ,S
MIDSTR_MOVE:
    TFR A,B
    EXG U,X
    JSR MOVEXU
MIDSTR_DONE:
    PULS A,B,X,PC

;; Evaluates a string expression and frees its temporary string, ready to use.
;;
;; Out:  B = its length, X = its text
FRMSTR:
    JSR FRMEVL
    JMP FRESTR

;; Runs the STRING$(n,c) function: n copies of a character, given as its code or as a string's first character.
STRING:
    JSR SYNLPR
    JSR GETBYT
    PSHS B                          ; n
    JSR SYNCOM
    JSR FRMEVL
    JSR SYNRPR
    LDA VALTYP
    BNE STRING_FIRST
    JSR BYTCHK                      ; a character code
    BRA STRING_MAKE
STRING_FIRST:
    JSR FIRSTC                      ; a string's first character
STRING_MAKE:
    PSHS B
    LDB 1,S
    JSR STRSPA
    PULS A,B
    BEQ STRING_DONE                 ; n is 0
STRING_FILL:
    STA ,X+
    DECB
    BNE STRING_FILL
STRING_DONE:
    JMP CHRSTR_DONE

;; Runs the INSTR([start,]s$,t$) function: where t$ first appears in s$ at or after start (1 by default), or 0
;; when it does not. An empty t$ is found at start, unless start is past s$'s end.
;;
;; Errors: ?FC ERROR when start is 0
INSTR:
    JSR SYNLPR
    JSR FRMEVL
    LDB #1
    PSHS B                          ; start
    LDA VALTYP
    BNE INSTR_SEARCH                ; no start given
    JSR BYTCHK
    STB ,S
    BEQ MIDSTR_FC
    JSR SYNCOM
    JSR FRMEVL
    JSR CKSTR
INSTR_SEARCH:
    LDX FPA0+2
    PSHS X                          ; s$'s descriptor
    JSR SYNCOM
    JSR FRMSTR
    PSHS B,X                        ; t$'s length and text
    JSR SYNRPR
    LDX 3,S
    JSR FRETMP                      ; s$'s length and text
    PSHS B
    CMPB 6,S
    BLO INSTR_NONE                  ; start is past its end
    LDA 1,S
    BEQ INSTR_FOUND                 ; t$ is empty
    LDB 6,S
    DECB
    ABX
INSTR_TRY:
    LEAY ,X
    LDU 2,S
    LDB 1,S
    LDA ,S
    SUBA 6,S
    INCA                            ; the characters left
    CMPA 1,S
    BLO INSTR_NONE                  ; fewer than t$ has
INSTR_COMPARE:
    LDA ,X+
    CMPA ,U+
    BNE INSTR_NEXT
    DECB
    BNE INSTR_COMPARE
INSTR_FOUND:
    LDB 6,S
    .byte $21                       ; BRN: skips the CLRB below
INSTR_NONE:
    CLRB
    LEAS 7,S
    JMP GIVB
INSTR_NEXT:
    INC 6,S
    LEAX 1,Y
    BRA INSTR_TRY
HEXOCT:
    CLR FPA0+2
    CLR FPA0+3
    LDX #FPA0+2                     ; the value
    JSR GETNCH
    CMPA #'O'
    BEQ HEXOCT_OCTAL
    CMPA #'H'
    BEQ HEXOCT_HEX
    JSR GETCCH                      ; octal, with its first digit read
    BRA HEXOCT_OCTAL_CHECK
HEXOCT_OCTAL_DIGIT:
    CMPA #'8'                       ; 8 slips through: only 9 is refused
    LBHI SNERR
    LDB #3
    BSR HEXOCT_SHIFT
HEXOCT_OCTAL:
    JSR GETNCH
HEXOCT_OCTAL_CHECK:
    BLO HEXOCT_OCTAL_DIGIT          ; a digit
;; Returns the 16-bit number at <FPA0>+2 as the result, from 0 to 65535.
GIVINT:
    CLR FPA0
    CLR FPA0+1
    CLR VALTYP
    CLR FPSBYT
    CLR FP0SGN
    LDB #$A0                        ; the binary point after 32 bits
    STB FP0EXP
    JMP NORMAL
HEXOCT_HEX:
    JSR GETNCH
    BLO HEXOCT_HEX_DIGIT            ; 0-9
    JSR ISLETC
    BLO GIVINT                      ; not a letter: the end
    CMPA #'G'
    BHS GIVINT                      ; past F
    SUBA #'A' - '0' - 10            ; A-F after 9
HEXOCT_HEX_DIGIT:
    LDB #4
    BSR HEXOCT_SHIFT
    BRA HEXOCT_HEX

;; Shifts the value left a digit's bits and adds the digit.
;;
;; In:   A = the digit's character, B = its bits, X = the value
;; Errors: ?OV ERROR past 16 bits
HEXOCT_SHIFT:
    ASL 1,X
    ROL ,X
    LBCS OVERR
    DECB
    BNE HEXOCT_SHIFT
    SUBA #'0'
    ADDA 1,X
    STA 1,X
XVEC19_DONE:
    RTS

;; Raises ?ID ERROR in direct mode.
NODIRECT:
    LDX CURLIN
    LEAX 1,X
    BNE XVEC19_DONE                 ; a program is running
    LDB #ERR_ID
NODIRECT_ERROR:
    JMP ERROR

;; Runs DEF FN: DEF FNname(variable)=expression keeps where the expression is, and the variable, in the function's
;; variable, then skips the rest of the statement. DEF USR goes to <DEFUSR>.
;;
;; Errors: ?ID ERROR in direct mode
DEF:
    LDX [CHARAD]
    CMPX #$FF00 | TK_USR
    LBEQ DEFUSR
    BSR FNNAME
    BSR NODIRECT
    JSR SYNLPR
    LDB #$80
    STB ARYDIS                      ; a simple variable
    JSR PTRGET
    BSR FNNAME_NUMBER
    JSR SYNRPR
    LDB #TK_EQUAL
    JSR SYNCHR
    LDX V4B
    LDD CHARAD
    STD ,X                          ; the expression
    LDD VARPTR
    STD 2,X                         ; the variable
    JMP DATA

;; Reads FN and a function's name, and finds or makes its variable: the name with bit 7 set in its first character,
;; so it is apart from the variables.
;;
;; Out:  X, V4B = the function's variable
FNNAME:
    LDB #TK_FN
    JSR SYNCHR
    LDB #$80
    STB ARYDIS
    ORA #$80
    JSR PTRGT2_NAME
    STX V4B
FNNAME_NUMBER:
    JMP CKNUM

;; Calls a function DEF FN made: evaluates its argument, gives the value to the function's variable, evaluates its
;; expression, then gives the variable back the value it had.
;;
;; Errors: ?UF ERROR when the function is not defined
FNCALL:
    BSR FNNAME
    PSHS X
    JSR PARENS
    BSR FNNAME_NUMBER
    PULS U
    LDB #ERR_UF
    LDX 2,U                         ; the variable
    BEQ NODIRECT_ERROR              ; never defined
    LDY CHARAD
    LDU ,U
    STU CHARAD                      ; read the expression
    LDA 4,X
    PSHS A
    LDD ,X
    LDU 2,X
    PSHS A,B,X,Y,U                  ; the variable's value, and the program's place
    JSR MOVMF
    JSR FRMNUM
    PULS A,B,X,Y,U
    STD ,X
    STU 2,X
    PULS A
    STA 4,X
    JSR GETCCH
    LBNE SNERR                      ; the expression must be all of its statement
    STY CHARAD
FNCALL_DONE:
    RTS

;; Runs DEF USRn=address: sets where USRn calls, for n from 0 to 9.
DEFUSR:
    JSR GETNCH
.if DRAGON != 32
    JSR GETNCH                      ; past USR
.endif
    BSR USRSLOT
    PSHS X
    BSR EQADR
.if DRAGON = 32
    PULS U
    STX ,U
.else
    STX [,S++]
.endif
    RTS

;; Reads the digit after USR, 0 if there is none, and finds its address in the USR table at <USRADR>.
;;
;; The Dragon 32 reads the next character first, which is right for DEF USR, but a call is already at its digit and
;; loses it, a mistake: USR1(x) calls USR0, and a program has to write USR01(x).
;;
;; Out:  X = the address's place
USRSLOT:
    CLRB
.if DRAGON = 32
    JSR GETNCH
.else
    JSR GETCCH
.endif
    BHS USRSLOT_NUMBER              ; no digit
    SUBA #'0'
    TFR A,B
    JSR GETNCH
USRSLOT_NUMBER:
    LDX USRADR
    ASLB
    ABX
    RTS

;; Calls USRn(argument): evaluates the argument and calls the machine language routine DEF USRn set, by returning
;; into it.
;;
;; Out:  A = the argument's type, as <VALTYP>; X = FPA0's exponent for a number, or a string's descriptor
USRCALL:
    BSR USRSLOT
    LDX ,X
    PSHS X                          ; the routine, as the return address
    JSR PARENS
    LDX #FP0EXP
    LDA VALTYP
    BEQ USRCALL_DONE
    JSR FREFAC
    LDX FPA0+2
    LDA VALTYP
USRCALL_DONE:
    RTS

;; Reads = and a 16-bit address.
;;
;; Out:  X = the address
EQADR:
    LDB #TK_EQUAL
    JSR SYNCHR
    JMP GETADR

;; The IRQ handler: on the field sync interrupt, 50 times a second or 60 on the Tano, counts TIMER
;; up, and PLAY's and SOUND's timers down.
XIRQSV:
.if SPANISH & (RAM64K = 0)
    JMP IRQ64                       ; make the key held down repeat first
.else
    LDA PIA0+3
.endif
XIRQSV_TEST:
    BMI XIRQSV_FIELD
    RTI
XIRQSV_FIELD:
    LDA PIA0+2                      ; acknowledge it
XIRQSV_TIMER:
    LDX TIMVAL
    LEAX 1,X
    STX TIMVAL
    JMP PLAYIRQ

;; Runs TIMER=n: sets the timer, which counts the video's fields, fiftieths of a second or sixtieths on the Tano.
TIMEQ:
    JSR GETNCH
    BSR EQADR
    STX TIMVAL
    RTS

;; Runs the TIMER function: the video's fields counted since it was set, from 0 to 65535.
TIMER:
    LDX TIMVAL
    STX FPA0+2
    JMP GIVINT

;; Runs DEL n, DEL n-m and DEL n-: deletes a line, or the lines from n to m, or from n to the end. With no line n,
;; the deleting starts at the next line after it.
;;
;; Errors: ?FC ERROR with no line number
DEL:
    LBEQ FCERR
    JSR LINGET
    JSR FINDLN
    STX VD3                         ; the first line to delete
    JSR GETCCH
    BEQ DEL_FIRST                   ; just n
    CMPA #TK_MINUS
    BNE MOVPRG_DONE
    JSR GETNCH
    BEQ DEL_END
    BSR LINNUM
    BRA DEL_FIRST
DEL_END:
    LDA #$FF
    STA BINVAL                      ; past the last line
DEL_FIRST:
    LDU VD3
    .byte $8C                       ; CMPX #: skips the LDU below
DEL_NEXT:
    LDU ,U
    LDD ,U
    BEQ DEL_MOVE                    ; the end of the program
    LDD 2,U
    SUBD BINVAL
    BLS DEL_NEXT                    ; not past the last line to delete
DEL_MOVE:
    LDX VD3
    BSR MOVPRG
    JSR CLRVAR
    LDX VD3
    JSR LINKLN_LINE
    JMP OKPRMT

;; Reads a line number, which must end the statement.
;;
;; Out:  BINVAL = the number
LINNUM:
    JSR LINGET
    JMP NAMEND_CHECK

MOVPRG_BYTE:
    LDA ,U+
    STA ,X+
;; Moves the program down: the bytes from U up to the variables' start go to X, and the variables start after them.
;;
;; In:   U = the first byte to keep, X = where it goes
MOVPRG:
    CMPU VARTAB
    BNE MOVPRG_BYTE
    STX VARTAB
MOVPRG_DONE:
    RTS

;; Runs LINE INPUT [#device,]["prompt";]v$: reads a whole line, commas and quotes and all, into a string variable.
;;
;; Errors: ?ID ERROR in direct mode
LINEINPUT:
    JSR NODIRECT
    JSR GETNCH                      ; past INPUT
    CMPA #'#'
    BNE LINEINPUT_PROMPT
    JSR GETDEV
    JSR CHKIN
    JSR SYNCOM
LINEINPUT_PROMPT:
    CMPA #'"'
    BNE LINEINPUT_READ
    JSR STRLIT
    LDB #';'
    JSR SYNCHR
    JSR STRPRT
LINEINPUT_READ:
    LEAS -2,S                       ; room for what INPLIN drops on BREAK
    JSR INPLIN_READ
    LEAS 2,S
LINEINPUT_VARIABLE:
    CLR DEVNUM
    JSR PTRGET
    STX VARDES
    JSR CKSTR
    LDX #LINBUF
    CLRA                            ; only the line's end ends it
    JSR STRLT2_ENDS
    JMP LETSTR

;; Reads a line number for RENUM.
;;
;; Out:  X, BINVAL = the number
RENUM_NUMBER:
    JSR LINGET
    LDX BINVAL
    RTS

;; Finds the first line to renumber, or the line with the number in X.
;;
;; Out:  X = the line, or the next line after the number
RENUM_OLD:
    LDX VD1
RENUM_FIND:
    STX BINVAL
    JMP FINDLN

;; Runs RENUM [new][,[old][,step]]: renumbers the lines from old (the first line, by default) to the end, as new
;; (10), new + step (10), and so on, and every GOTO, GOSUB, THEN and ELSE that names them. A line a reference names
;; that does not exist is reported as UL, and the reference keeps its number.
;;
;; The references are first packed in place as five bytes, 1 and then the number with its zero bytes flagged, so
;; they can be found and changed whatever their length; at the end they are turned back into text.
;;
;; Errors: ?FC ERROR when step is 0, when new is not past every line that is not renumbered, or when a number
;; would pass 63999
RENUM:
    JSR CLRHOOK
    LDD #10
    STD VD5                         ; new
    STD VCF                         ; step
    CLRB
    STD VD1                         ; old
    JSR GETCCH
    BHS RENUM_OLDARG                ; no new
    BSR RENUM_NUMBER
    STX VD5
    JSR GETCCH
RENUM_OLDARG:
    BEQ RENUM_START
    JSR SYNCOM
    BHS RENUM_STEPARG               ; no old
    BSR RENUM_NUMBER
    STX VD1
    JSR GETCCH
RENUM_STEPARG:
    BEQ RENUM_START
    JSR SYNCOM
    BHS RENUM_END                   ; no step
    BSR RENUM_NUMBER
    STX VCF
    BEQ RENUM_FC
RENUM_END:
    JSR NAMEND_CHECK
RENUM_START:
    BSR RENUM_OLD
    STX VD3                         ; the first line to renumber
    LDX VD5
    BSR RENUM_FIND
    CMPX VD3
    BLO RENUM_FC                    ; new is below a line before old
    BSR RENUM_CHECK                 ; every new number in range?
    JSR RENUM_PACK
    JSR LINKLN
    BSR RENUM_OLD
    STX VD3
    BSR RENUM_REFS                  ; each reference to the line it names
    BSR RENUM_LINES                 ; the lines' new numbers
    BSR RENUM_REFS                  ; each reference to its line's new number
    JSR RENUM_TEXT
    JSR CLRHOOK
    JSR LINKLN
    JMP OKPRMT

;; Gives the lines from the first to renumber their new numbers, or with RENUM_CHECK only checks that every new
;; number is below 64000.
;;
;; Errors: ?FC ERROR past 63999
RENUM_CHECK:
    .byte $86                       ; LDA #: skips the CLRA below, so A is not zero
RENUM_LINES:
    CLRA
    STA VD8                         ; zero: store the numbers
    LDX VD3
    LDD VD5
    BSR PRGEND
RENUM_LINES_NEXT:
    TST VD8
    BNE RENUM_LINES_LINK
    STD 2,X
RENUM_LINES_LINK:
    LDX ,X
    BSR PRGEND
    ADDD VCF
    BLO RENUM_FC
    CMPA #$FA                       ; 64000
    BLO RENUM_LINES_NEXT
RENUM_FC:
    JMP FCERR

;; Returns from the caller when X is at the program's end, the zero link after its last line.
;;
;; In:   X = a line
PRGEND:
    PSHS A,B
    LDD ,X
    PULS A,B
    BNE PRGEND_DONE
    LEAS 2,S
PRGEND_DONE:
    RTS

;; Goes through every packed reference once: 1, a line number not looked up yet, becomes 2 and the address of the
;; line it names, or 3 when there is no such line; 2 becomes 1 and the named line's number, which is its new number
;; by now.
RENUM_REFS:
    LDX TXTTAB
    LEAX -1,X
RENUM_REFS_LINE:
    LEAX 1,X
    BSR PRGEND
RENUM_REFS_SKIP:
    LEAX 3,X                        ; past the link and number, or a reference's bytes
RENUM_REFS_NEXT:
    LEAX 1,X
    LDA ,X
    BEQ RENUM_REFS_LINE
    STX TEMPTR
    DECA
    BEQ RENUM_REFS_FIND             ; 1
    DECA
    BEQ RENUM_REFS_NEW              ; 2
    DECA
    BNE RENUM_REFS_NEXT
RENUM_REFS_MISSING:
    LDA #3
    STA ,X+
    BRA RENUM_REFS_SKIP
RENUM_REFS_FIND:
    LDD 1,X
    DEC 2,X
    BEQ RENUM_REFS_LOW
    CLRA                            ; the high byte is zero
RENUM_REFS_LOW:
    LDB 3,X
    DEC 4,X
    BEQ RENUM_REFS_SEARCH
    CLRB                            ; the low byte is zero
RENUM_REFS_SEARCH:
    STD 1,X
    STD BINVAL
    JSR FINDLN
RENUM_REFS_STORE:
    LDX TEMPTR
    BLO RENUM_REFS_MISSING
    LDD V47
    INC ,X+                         ; 1 becomes 2, or 0 becomes 1
    STD ,X
    BRA RENUM_REFS_SKIP
RENUM_REFS_NEW:
    CLR ,X                          ; and the carry
    LDX 1,X
    LDX 2,X                         ; the line's number
    STX V47
    BRA RENUM_REFS_STORE

;; Packs each line number after GOTO, GOSUB, THEN and ELSE, and those in ON ... GOTO and GOSUB lists, as 1, the
;; number's high byte, 1 or 2 when it is zero, the low byte, and 1 or 2, moving the program to fit.
RENUM_PACK:
    LDX TXTTAB
    BRA RENUM_PACK_START
RENUM_PACK_LINE:
    LDX CHARAD
    LEAX 1,X
RENUM_PACK_START:
    BSR PRGEND
    LEAX 2,X
RENUM_PACK_SKIP:
    LEAX 1,X
RENUM_PACK_AT:
    STX CHARAD
RENUM_PACK_NEXT:
    JSR GETNCH
RENUM_PACK_CHECK:
    TSTA
    BEQ RENUM_PACK_LINE
    BPL RENUM_PACK_NEXT             ; not a token
    LDX CHARAD
    CMPA #$FF
    BEQ RENUM_PACK_SKIP             ; a function: skip its second byte
    JSR RVEC22
    CMPA #TK_THEN
    BEQ RENUM_PACK_NUMBER
    CMPA #TK_ELSE
    BEQ RENUM_PACK_NUMBER
    CMPA #TK_GO
    BNE RENUM_PACK_NEXT
    JSR GETNCH
    CMPA #TK_TO
    BEQ RENUM_PACK_NUMBER
    CMPA #TK_SUB
    BNE RENUM_PACK_AT
RENUM_PACK_NUMBER:
    JSR GETNCH
    BLO RENUM_PACK_DIGITS
RENUM_PACK_ON:
    JSR GETCCH
    BRA RENUM_PACK_CHECK
RENUM_PACK_DIGITS:
    LDX CHARAD
    PSHS X
    JSR LINGET
    LDX CHARAD
RENUM_PACK_BACK:
    LDA ,-X
    JSR DIGCHK
    BLO RENUM_PACK_BACK             ; back to the last digit
    LEAX 1,X
    TFR X,D
    SUBB 1,S                        ; the digits' length
    SUBB #5
    BEQ RENUM_PACK_STORE
    BLO RENUM_PACK_ROOM             ; fewer than five
    LEAU ,X
    NEGB
    LEAX B,X
    JSR MOVPRG                      ; close up the extra digits
    BRA RENUM_PACK_STORE
RENUM_PACK_ROOM:
    STX V47
    LDX VARTAB
    STX V43
    NEGB
    LEAX B,X
    STX V41
    STX VARTAB
    JSR MOVEUP                      ; open up room for five
    LDX V45
    STX CHARAD
RENUM_PACK_STORE:
    PULS X
    LDA #1
    STA ,X
    STA 2,X
    STA 4,X
    LDB BINVAL
    BNE RENUM_PACK_LOW
    LDB #1
    INC 2,X
RENUM_PACK_LOW:
    STB 1,X
    LDB BINVAL+1
    BNE RENUM_PACK_DONE
    LDB #1
    INC 4,X
RENUM_PACK_DONE:
    STB 3,X
    JSR GETCCH
    CMPA #','
    BEQ RENUM_PACK_NUMBER           ; the next number in an ON list
    BRA RENUM_PACK_ON

;; Turns each packed reference back into its number's digits, moving the program to fit, and reports each
;; reference to a line that does not exist as UL number IN line.
RENUM_TEXT:
    LDX TXTTAB
    LEAX -1,X
RENUM_TEXT_LINE:
    LEAX 1,X
    LDD 2,X
    STD CURLIN                      ; for IN line
    JSR PRGEND
    LEAX 3,X
RENUM_TEXT_NEXT:
    LEAX 1,X
RENUM_TEXT_CHECK:
    LDA ,X
    BEQ RENUM_TEXT_LINE
    DECA
    BEQ RENUM_TEXT_NUMBER           ; 1
    SUBA #2
    BNE RENUM_TEXT_NEXT             ; not 3
    PSHS X
    LDX #RENUM_UL-1
    JSR STROUT1
    LDX ,S
    LDD 1,X
    JSR LINPRT
    JSR INPRT
    JSR PRNTCR
    PULS X
RENUM_TEXT_NUMBER:
    PSHS X
    LDD 1,X
    STD FPA0+2
    JSR GIVINT
    JSR FOUT
    PULS U
    LDB #5
RENUM_TEXT_COPY:
    LEAX 1,X                        ; past FOUT's sign
    LDA ,X
    BEQ RENUM_TEXT_CLOSE
    DECB
    STA ,U+
    BRA RENUM_TEXT_COPY
RENUM_TEXT_CLOSE:
    LEAX ,U
    TSTB
    BEQ RENUM_TEXT_CHECK
    LEAY ,U
    LEAU B,U
    JSR MOVPRG                      ; close up what the digits did not fill
    LEAX ,Y
    BRA RENUM_TEXT_CHECK

;; RENUM's message for a line that does not exist, ended by a zero.
RENUM_UL:
    .byte "UL ", 0
.if DRAGON != 32
;; The Dragon 64's MEM: the free memory as a number from 0 to 65535, where the Dragon 32's shows more than 32767 as
;; negative.
MEM64:
    SUBD ARYEND
;; The Dragon 64's VARPTR, whose result comes here as D: a number from 0 to 65535.
GIVADR:
    CLR VALTYP
    STD FPA0+2
    LDB #$90                        ; no effect: GIVINT sets its own exponent
    JMP GIVINT
.endif
.if SPANISH
;; The codes of the keys whose shifted codes follow no pattern, unshifted and then shifted.
CONTAB:
    .byte "0", $7D                  ; 0
    .byte ",<"
    .byte "-="
    .byte ".>"
    .byte "/?"
    .byte ";+"
    .byte $5E, $5F                  ; up arrow, shifted _
    .byte $0A, $5B                  ; down arrow, shifted [
    .byte $08, $15                  ; left arrow (backspace), shifted Control-U
    .byte $09, $5D                  ; right arrow, shifted ]
    .byte $20, $13                  ; space bar, shifted Control-S
    .byte Ascii::CR, $12            ; ENTER, shifted for the case toggle
    .byte $0C, $40                  ; CLEAR, shifted @
    .byte $03, $7B                  ; BREAK, shifted {

;; The sign-on message, ended by a zero.
SIGNON:
    .byte "BASIC V1.4"
.endif
    .res ROMBASE+$2000-*, 0         ; unused

;; The ROM calls, at the Color Computer's addresses: each holds the address of a routine, so a program calls one
;; with `JSR [POLCAT]`, and its machine code can run on both computers. The 64K mode has them at $E000 instead.
;;
;; See: <KEYIN_ENTRY>, <PUTCHR>, <CASON_ENTRY>, <GETBLK>, <SNDBLK>, <GETJOY_ENTRY>, <WRLDR_ENTRY>
POLCAT:
    .dbyt KEYIN_ENTRY               ; POLCAT: reads the keyboard, returning a key in A or zero

;; Inherit: <POLCAT>
CHROUT:
    .dbyt PUTCHR                    ; CHROUT: prints the character in A on the device in DEVNUM

;; Inherit: <POLCAT>
CSRDON:
    .dbyt CASON_ENTRY               ; CSRDON: starts the cassette motor and finds a leader

;; Inherit: <POLCAT>
BLKIN:
    .dbyt GETBLK                    ; BLKIN: reads a cassette block into the buffer at CBUFAD

;; Inherit: <POLCAT>
BLKOUT:
    .dbyt SNDBLK                    ; BLKOUT: writes a cassette block from the buffer at CBUFAD

;; Inherit: <POLCAT>
JOYIN:
    .dbyt GETJOY_ENTRY              ; JOYIN: reads the joysticks into POTVAL

;; Inherit: <POLCAT>
WRTLDR:
    .dbyt WRLDR_ENTRY               ; WRTLDR: starts the cassette motor and writes a leader

;; Runs the HEX$ function: a number from 0 to 65535 as hex digits, without leading zeros.
HEXDOL:
    JSR ADRCHK
    LDX #STRBUF+2
    LDB #4                          ; four digits
HEXDOL_DIGIT:
    PSHS B
    CLRB
    LDA #4
HEXDOL_SHIFT:
    ASL FPA0+3
    ROL FPA0+2
    ROLB                            ; the next four bits into B
    DECA
    BNE HEXDOL_SHIFT
    TSTB
    BNE HEXDOL_SHOW
    LDA ,S
    DECA
    BEQ HEXDOL_SHOW                 ; the last digit, even 0
    CMPX #STRBUF+2
    BEQ HEXDOL_NEXT                 ; a leading zero
HEXDOL_SHOW:
    ADDB #'0'
    CMPB #'9'
    BLS HEXDOL_STORE
    ADDB #'A' - '9' - 1
HEXDOL_STORE:
    STB ,X+
    CLR ,X
HEXDOL_NEXT:
    PULS B
    DECB
    BNE HEXDOL_DIGIT
    LEAS 2,S                        ; a string: return past the function call's number check
    LDX #STRBUF+1
    JMP STRLT2

;; Runs DLOAD and DLOADM: DLOAD["name"][,baud] loads a BASIC program in text from a host computer through the
;; serial port, as if its lines were typed; DLOADM["name"][,baud][,offset] loads a machine language file, as
;; CLOADM does. The baud is <SERSET>'s number for it, 0 to 6, and stays set. The Dragon 32 has no serial port, and
;; refuses any. On the others it always ends in ?IO ERROR: see <DLRECV>.
;;
;; The program arrives through console in, as device -3, a block at a time from <DLOPEN>.
;;
;; Errors: ?FC ERROR for a baud there is not, ?FM ERROR when the file is not of the kind asked for, ?NE ERROR when
;;         the host has no such file
DLOAD:
    JSR CLSALL_CASSETTE
DLOAD_KIND:
    CLR ,-S                         ; not DLOADM
    JSR GETCCH
    CMPA #'M'
    BNE DLOAD_NAME
    STA ,S
    JSR GETNCH
DLOAD_NAME:
    JSR GETNAM
    JSR GETCCH
    BEQ DLOAD_OPEN
    JSR SYNCOM
    CMPA #','
    BEQ DLOAD_OPEN                  ; no baud
    JSR GETBYT
    JSR SERSET_ENTRY
    LBCS FCERR
DLOAD_OPEN:
    JSR DLOPEN
    PSHS A
    LDA #$FD
    STA DEVNUM                      ; DLOAD's device, -3
    PULS A
    TST ,S+
    BNE XCLOAD_TYPE                 ; DLOADM
    JSR NAMEND_CHECK
    TSTB
    BEQ DLOAD_FM                    ; not text
    JSR ERASEP
    JMP MAINLP                      ; the lines come in as typed lines
DLOAD_FM:
    JMP FMERR

;; Runs CLOADM, from <CLOAD>: a machine language file saved without gaps is read by <CLOADM_OFFSET>, and one saved
;; in blocks with gaps is read here, as <XCLOAD_TYPE> reads DLOADM's.
CLOADM:
    CLR FILSTA
    JSR GETNCH
    JSR GETNAM
    JSR FINDFL
    TST CASBUF+10                   ; the gap flag
    LBEQ CLOADM_OFFSET
    LDU CASBUF+8                    ; the type and text flag
    DEC DEVNUM                      ; the cassette, -1
    JSR RDDATA
    TFR U,D
;; Loads a machine language file through console in: records of a zero, a length and an address, then the bytes,
;; until one of $FF, an unused length and the address to run, which goes in <EXECJP>. Each address is offset by
;; the number after a comma, if there is one.
;;
;; In:   A = the file's type, B = its text flag
;; Errors: ?FM ERROR unless it is binary machine language; ?IO ERROR when a byte does not stay in RAM
XCLOAD_TYPE:
    SUBD #$0200                     ; machine language, binary
    BNE DLOAD_FM
    LDX ZERO
    JSR GETCCH
    BEQ XCLOAD_OFFSET
    JSR SYNCOM
    JSR GETADR
XCLOAD_OFFSET:
    STX VD3
    JSR NAMEND_CHECK
XCLOAD_RECORD:
    BSR BINBYTE
    PSHS A                          ; 0 data, $FF the end
    BSR BINWORD
    TFR D,Y                         ; the length
    BSR BINWORD
    ADDD VD3
    STD EXECJP
    TFR D,X
    LDA ,S+
    LBNE CLSONE                     ; the end: the address is where to run
XCLOAD_BYTE:
    BSR BINBYTE
    STA ,X
    CMPA ,X+
    BNE BINBYTE_IO
    LEAY -1,Y
    BNE XCLOAD_BYTE
    BRA XCLOAD_RECORD

;; Reads a 16-bit word through console in, high byte first.
;;
;; Out:  D = the word
BINWORD:
    BSR BINBYTE_SWAP
BINBYTE_SWAP:
    BSR BINBYTE
    EXG A,B
BINBYTE_DONE:
    RTS

;; Reads a byte through console in.
;;
;; Out:  A = the byte
;; Errors: ?IO ERROR at the file's end
BINBYTE:
    JSR CONIN
    TST CINBFL
    BEQ BINBYTE_DONE
BINBYTE_IO:
    JMP IOERR

;; Asks the host for the file named in <CFNBUF> and reads its first block.
;;
;; Out:  A = the file's type, B = its text flag
;; Errors: ?NE ERROR when the host has no such file, but <DLFILE> ends in ?IO ERROR first
DLOPEN:
    BSR DLFILE
    PSHS A,B
    INCA
    BEQ DLOPEN_NE                   ; type $FF: not found
    LDU ZERO                        ; block 0
    BSR DLBLOCK
    PULS A,B,PC
DLOPEN_NE:
    LDB #ERR_NE
    JMP ERROR

;; Reads the next block of the file into the cassette buffer, for console in.
DLNEXT:
    LDU CBUFAD                      ; its number
;; Reads a block of the file into the cassette buffer, and sets the buffer's count and pointer for console in.
;;
;; In:   U = the block's number
DLBLOCK:
    LEAX 1,U
    STX CBUFAD                      ; the next one's number
    LDX #CASBUF
    JSR DLREAD
    JMP RDDATA_COUNT

;; Asks the host for a file: sends $8A, which the host echoes, then the name and a checksum, which the host
;; acknowledges with $C8, then reads the file's type and text flag and their checksum. Each step is tried again
;; when it fails, up to five times.
;;
;; Out:  A = the file's type, $FF when there is no such file; B = its text flag
;; Errors: ?IO ERROR after five failures
DLFILE:
    CLRA
    PSHS A,B,X                      ; the tries, the checksum, then the type and text flag
    LEAY ,S
    BRA DLFILE_ASK
DLFILE_RETRY:
    BSR DLRETRY
DLFILE_ASK:
    LDA #$8A
    BSR DLSEND
    BNE DLFILE_RETRY
    LDX #CFNBUF+1
DLFILE_NAME:
    LDA ,X+
    JSR RSOUTSUM
    CMPX #CFNBUF+9
    BNE DLFILE_NAME
    BSR DLSUM
    BNE DLFILE_RETRY
    BSR DLRECV
    BNE DLFILE_RETRY
    STA 2,Y                         ; the type
    BSR DLRECV
    BNE DLFILE_RETRY
    STA 3,Y                         ; the text flag
    BSR DLCHECK
    BNE DLFILE_RETRY
    LEAS 2,S
    PULS A,B,PC

;; Counts a failed try; after five, tells the host to stop with $BC.
;;
;; In:   Y = the transfer's frame
;; Errors: ?IO ERROR after five failures
DLRETRY:
    INC ,Y
    LDA ,Y
    CMPA #5
    BLO DLSUM_DONE
    LDA #$BC
    JSR SEROUT_ENTRY
    JMP IOERR

;; Sends a byte and waits for the host to echo it.
;;
;; In:   A = the byte
;; Out:  zero = set when the echo matches
DLSEND:
    PSHS A
    BSR DLXFER
    BNE DLSEND_DONE                 ; no answer
    CMPA ,S
DLSEND_DONE:
    PULS A,PC

;; Sends the checksum and waits for the host's $C8.
;;
;; Out:  zero = set when it came
DLSUM:
    LDA 1,Y
    BSR DLXFER
    BNE DLSUM_DONE
    CMPA #$C8
DLSUM_DONE:
    RTS

;; Reads the host's checksum and checks it against the bytes read.
;;
;; Out:  A = zero, and zero = set, when they agree
DLCHECK:
    BSR DLRECV
    BNE DLSUM_DONE
    LDA 1,Y
    RTS

;; Reads a byte, adding it to the checksum.
;;
;; The code takes a clear zero flag as a timeout, but <SERIN> has none, and leaves the flags as they were on entry. So
;; <DLREAD>, which reads a block's bytes with the flag clear, always finds one.
;;
;; Out:  A = the byte, zero = as it was on entry
DLRECV:
    JSR SERIN_ENTRY
    PSHS CC,A
    EORA 1,Y
    STA 1,Y
    PULS CC,A,PC

;; Reads a 128-byte block of the file: sends $97, which the host echoes, then the block's number as two 7-bit bytes
;; and a checksum, then reads the count of the block's bytes the file uses, the 128 bytes and their checksum. Each
;; step is tried again when it fails, up to five times.
;;
;; In:   U = the block's number, X = where it goes
;; Out:  A = the bytes of it the file uses
;; Errors: ?IO ERROR after five failures
DLREAD:
    CLRA
    PSHS A,B,X,Y,U
    ASL 7,S
    ROL 6,S
    LSR 7,S                         ; seven bits in each byte
    LEAY ,S
    BRA DLREAD_ASK
DLREAD_RETRY:
    BSR DLRETRY
DLREAD_ASK:
    LDA #$97
    BSR DLSEND
    BNE DLREAD_RETRY
    LDA 6,Y
    BSR RSOUTSUM
    LDA 7,Y
    BSR RSOUTSUM
    BSR DLSUM
    BNE DLREAD_RETRY
    BSR DLRECV
    BNE DLREAD_RETRY
    STA 4,Y                         ; the count
    LDX 2,Y
    LDB #128
DLREAD_BYTE:
    BSR DLRECV
    BNE DLREAD_RETRY
    STA ,X+
    DECB
    BNE DLREAD_BYTE
    BSR DLCHECK
    BNE DLREAD_RETRY
    LEAS 4,S
    PULS A,B,X,PC                   ; A = the count

;; Sends a byte, starting a new checksum, then reads the answer.
;;
;; In:   A = the byte
DLXFER:
    CLR 1,Y
    BSR RSOUT
    JMP SERIN_ENTRY

;; Sends a byte to the serial port, and works it into the checksum at 1,Y.
RSOUTSUM:
    PSHS A
    EORA 1,Y
    STA 1,Y
    PULS A
;; Sends a byte to the serial port.
;;
;; In:   A = the byte
RSOUT:
    JMP SEROUT_ENTRY

;; PRINT USING's ! field: the string's first character.
USING_ONE:
    LDA #1
    STA VD9                         ; the field's width
;; Prints a string item in a field of VD9 characters: its first characters, padded with spaces.
;;
;; In:   B = the format's characters left, before this field's last
USING_STRING:
    DECB
    JSR USING_PLUS
    JSR GETCCH
    LBEQ USING_LINE                 ; no more items
    STB VD3
    JSR FRMEVL
    JSR CKSTR
    LDX FPA0+2
    STX V4D
    LDB VD9
    JSR LEFT_START                  ; no more than the field holds
    JSR STRPRT
    LDX FPA0+2
    LDB VD9
    SUBB ,X                         ; the spaces to pad with
USING_PAD:
    DECB
    LBMI USING_NEXT
    JSR OUTSPC
    BRA USING_PAD

;; PRINT USING's %spaces% field: as many characters as the field is wide, the two % signs included. A % without
;; its closing % is printed as itself.
USING_SPACES:
    STB VD3
    STX TEMPTR
    LDA #2
    STA VD9
USING_SPACES_NEXT:
    LDA ,X
    CMPA #'%'
    BEQ USING_STRING
    CMPA #' '
    BNE USING_SPACES_NONE
    INC VD9
    LEAX 1,X
    DECB
    BNE USING_SPACES_NEXT
USING_SPACES_NONE:
    LDX TEMPTR
    LDB VD3
    LDA #'%'
;; Prints a format character that is not part of a field.
USING_LITERAL:
    JSR USING_PLUS
    JSR PUTCHR
    BRA USING_FIELD

;; Runs PRINT USING format$;items: prints each item in the next field of the format, and the format's other
;; characters as they are, starting the format again when it runs out and items are left. The fields are:
;;
;; - ! the first character of a string, and %spaces% as many characters as it is wide;
;; - # for each digit, with . for the point and , anywhere left of it for commas every three digits;
;; - ** before the digits to fill with asterisks, $$ for a dollar sign just left of the digits, and **$ for both;
;; - + before or after the digits for the number's sign, - after them for a sign only when negative;
;; - ^^^^ after the digits for an exponent.
;;
;; A number too wide for its field is printed with % before it. <VDA> holds the field's flags: bit 6 commas, bit 5
;; asterisks, bit 4 a dollar sign, bit 3 a + for a positive number, bit 2 the sign after the digits, bit 0 an
;; exponent. <VD9> counts the places before the point, and <VD8> the point and those after it.
;;
;; Errors: ?FC ERROR for an empty format, one with no field and items left, or a field of more than 16 places, the
;; point included
USING:
    JSR FRMEVL_START
    JSR CKSTR
    LDB #';'
    JSR SYNCHR
    LDX FPA0+2
    STX VD5                         ; the format
    BRA USING_FORMAT
USING_AGAIN:
    LDA VD7
    BEQ USING_FC                    ; the format has no field to print the items in
    LDX VD5
USING_FORMAT:
    CLR VD7
    LDB ,X
    BNE USING_TEXT
USING_FC:
    JMP FCERR
USING_TEXT:
    LDX 2,X
USING_FIELD:
    CLR VDA
USING_CHAR:
    CLR VD9
    LDA ,X+
    CMPA #'!'
    LBEQ USING_ONE
    CMPA #'#'
    BEQ USING_NUMBER
    DECB
    BNE USING_PLUSSIGN
    JSR USING_PLUS                  ; the format's last character
    JSR PUTCHR
USING_END:
    JSR GETCCH
    BNE USING_AGAIN                 ; items left: the format again
    LDA VD7
USING_LINE:
    BNE USING_FREE                  ; it ended with a comma or semicolon
    JSR PRNTCR
USING_FREE:
    LDX VD5
    JMP FRETMP
USING_PLUSSIGN:
    CMPA #'+'
    BNE USING_OTHER
    JSR USING_PLUS                  ; an earlier + was not a sign
    LDA #$08
    STA VDA                         ; a sign before the number
    BRA USING_CHAR
USING_OTHER:
    CMPA #'.'
    BEQ USING_POINT
    CMPA #'%'
    LBEQ USING_SPACES
    CMPA ,X                         ; two the same?
USING_PAIR:
    BNE USING_LITERAL
    CMPA #'$'
    BEQ USING_DOLLAR
    CMPA #'*'
    BNE USING_PAIR                  ; not **: a character
    LDA VDA
    ORA #$20                        ; asterisks
    STA VDA
    CMPB #2
    BLO USING_SECOND
    LDA 1,X
    CMPA #'$'
    BNE USING_SECOND
    DECB                            ; **$
    LEAX 1,X
    INC VD9
USING_DOLLAR:
    LDA VDA
    ORA #$10                        ; a dollar sign
    STA VDA
USING_SECOND:
    LEAX 1,X
    INC VD9
USING_NUMBER:
    CLR VD8
USING_LEFT:
    INC VD9
    DECB
    BEQ USING_SIGN
    LDA ,X+
    CMPA #'.'
    BEQ USING_RIGHT
    CMPA #'#'
    BEQ USING_LEFT
    CMPA #','
    BNE USING_EXP
    LDA VDA
    ORA #$40                        ; commas
    STA VDA
    BRA USING_LEFT
USING_POINT:
    LDA ,X
    CMPA #'#'
    LBNE USING_LITERAL              ; a point without a digit after it
    LDA #1
    STA VD8
    LEAX 1,X
USING_RIGHT:
    INC VD8
    DECB
    BEQ USING_SIGN
    LDA ,X+
    CMPA #'#'
    BEQ USING_RIGHT
USING_EXP:
    CMPA #'^'
    BNE USING_SIGN
    CMPA ,X
    BNE USING_SIGN
    CMPA 1,X
    BNE USING_SIGN
    CMPA 2,X
    BNE USING_SIGN
    CMPB #4
    BLO USING_SIGN
    SUBB #4
    LEAX 4,X
    INC VDA                         ; an exponent
USING_SIGN:
    LEAX -1,X
    INC VD9
    LDA VDA
    BITA #$08
    BNE USING_ITEM                  ; the sign goes before
    DEC VD9
    TSTB
    BEQ USING_ITEM
    LDA ,X
    SUBA #'-'
    BEQ USING_TRAIL                 ; - after: a sign after when negative
    CMPA #$FE                       ; '+', less '-'
    BNE USING_ITEM
    LDA #$08                        ; + after: a sign after, always
USING_TRAIL:
    ORA #$04
    ORA VDA
    STA VDA
    DECB
USING_ITEM:
    JSR GETCCH
    LBEQ USING_LINE                 ; no more items
    STB VD3
    JSR FRMNUM
    LDA VD9
    ADDA VD8
    CMPA #17
    LBHI FCERR                      ; more than 16 places
    JSR PUFOUT
    LEAX -1,X
    JSR STROUT1
USING_NEXT:
    CLR VD7
    JSR GETCCH
    BEQ USING_RESUME
    STA VD7
    CMPA #';'
    BEQ USING_SEMI
    JSR SYNCOM
    BRA USING_RESUME
USING_SEMI:
    JSR GETNCH
USING_RESUME:
    LDX VD5
    LDB ,X
    SUBB VD3
    LDX 2,X
    ABX                             ; the format where this field ended
    LDB VD3
    LBNE USING_FIELD
    JMP USING_END

;; Prints a + that turned out not to start a number's field.
USING_PLUS:
    PSHS A
    LDA #'+'
    TST VDA
    BEQ USING_PLUS_DONE
    JSR PUTCHR
USING_PLUS_DONE:
    PULS A,PC

;; Formats FPA0 for a PRINT USING number field, as <VDA>, <VD9> and <VD8> describe it, in the string buffer from
;; <STRBUF>+4: the sign or a space, then the digits with the point, commas, dollar sign, fill and exponent the
;; field asks for. A number too wide for the field, or of a billion or more without an exponent, gets % before it.
;;
;; Out:  X = the text, from <STRBUF>+3 or after
PUFOUT:
    LDU #STRBUF+4
    LDB #' '
    LDA VDA
    BITA #$08
    BEQ PUFOUT_SIGN
    LDB #'+'                        ; a + for a positive number
PUFOUT_SIGN:
    TST FP0SGN
    BPL PUFOUT_STORE
    CLR FP0SGN
    LDB #'-'
PUFOUT_STORE:
    STB ,U+
    LDB #'0'                        ; room for a leading digit
    STB ,U+
    ANDA #$01
    LBNE PUFOUT_EXP
    LDX #FBILN
    JSR FCOMP_SAME
    BMI PUFOUT_FIXED                ; below a billion
    JSR FOUT                        ; too big: as PRINT shows it
PUFOUT_END:
    LDA ,X+
    BNE PUFOUT_END
PUFOUT_OVER:
    LDA ,-X                         ; move it right one
    STA 1,X
    CMPX #STRBUF+3
    BNE PUFOUT_OVER
    LDA #'%'
    STA ,X
    RTS
PUFOUT_FIXED:
    LDA FP0EXP
    STA V47
    BEQ PUFOUT_SCALED               ; zero
    JSR PUSCALE
PUFOUT_SCALED:
    LDA V47
    LBMI PUFOUT_SMALL               ; fewer than nine digits before the point
    NEGA
    ADDA VD9
    SUBA #9
    JSR ZEROS                       ; leading zeros, for a field wider than the digits
    JSR PUCOUNT
    JSR PUDIGS
    LDA V47
    JSR PUZEROS                     ; zeros before the point
    LDA V47
    JSR PUPOINT
    LDA VD8
    BNE PUFOUT_RIGHT
    LEAU -1,U                       ; no digits after the point: no point
PUFOUT_RIGHT:
    DECA
    JSR ZEROS                       ; zeros after the point
PUFOUT_FINISH:
    JSR PUFILL
    TSTA
    BEQ PUFOUT_TRIM
    CMPB #'*'
    BEQ PUFOUT_TRIM
    STB ,U+                         ; the sign after
PUFOUT_TRIM:
    CLR ,U
    LDX #STRBUF+3
PUFOUT_LEAD:
    LEAX 1,X
    STX TEMPTR
    LDA VARPTR+1                    ; where the point is,
    SUBA TEMPTR+1
    SUBA VD9                        ;   less the places before it: zero at the field's start
    BEQ PUFOUT_DONE
    LDA ,X
    CMPA #' '
    BEQ PUFOUT_LEAD
    CMPA #'*'
    BEQ PUFOUT_LEAD
    CLRA                            ; the end of what is kept
PUFOUT_SIGNS:
    PSHS A
    LDA ,X+
    CMPA #'-'
    BEQ PUFOUT_SIGNS
    CMPA #'+'
    BEQ PUFOUT_SIGNS
    CMPA #'$'
    BEQ PUFOUT_SIGNS
    CMPA #'0'
    BNE PUFOUT_TOOWIDE
    LDA 1,X
    BSR DIGCHK
    BLO PUFOUT_TOOWIDE
PUFOUT_PUTBACK:
    PULS A                          ; drop a leading zero: the signs move over it
    STA ,-X
    BNE PUFOUT_PUTBACK
    BRA PUFOUT_LEAD
PUFOUT_TOOWIDE:
    PULS A
    TSTA
    BNE PUFOUT_TOOWIDE
    LDX TEMPTR
    LDA #'%'
    STA ,-X
PUFOUT_DONE:
    RTS

;; Checks for a decimal digit.
;;
;; In:   A = the character
;; Out:  carry = clear for a digit
DIGCHK:
    CMPA #'0'
    BLO DIGCHK_DONE
    SUBA #'9' + 1
    SUBA #-('9' + 1) & $FF          ; back to the character, the carry set above '9'
DIGCHK_DONE:
    RTS

PUFOUT_SMALL:
    LDA VD8
    BEQ PUFOUT_SMALL_ADD
    DECA
PUFOUT_SMALL_ADD:
    ADDA V47
    BMI PUFOUT_SMALL_SHIFT
    CLRA
PUFOUT_SMALL_SHIFT:
    PSHS A
PUFOUT_SMALL_DIV:
    BPL PUFOUT_SMALL_DIGITS
    PSHS A
    JSR DIV10                       ; drop the digits the field has no room for
    PULS A
    INCA
    BRA PUFOUT_SMALL_DIV
PUFOUT_SMALL_DIGITS:
    LDA V47
    SUBA ,S+
    STA V47
    ADDA #9
    BMI PUFOUT_TINY
    LDA VD9
    SUBA #9
    SUBA V47
    BSR ZEROS
    JSR PUCOUNT
    BRA PUFOUT_DIGITS

ZEROS_ONE:
    PSHS A
    LDA #'0'
    STA ,U+
    PULS A
;; Puts zeros in the buffer.
;;
;; In:   A = how many, U = where
ZEROS:
    DECA
    BPL ZEROS_ONE
    RTS

PUFOUT_TINY:
    LDA VD9
    BSR ZEROS
    JSR PUPOINT_HERE
    LDA #$F7
    SUBA V47
    BSR ZEROS                       ; the zeros after the point
    CLR V45
    CLR VD7
PUFOUT_DIGITS:
    JSR PUDIGS
    LDA VD8
    BNE PUFOUT_DIGITS_RIGHT
    LDU VARPTR                      ; no digits after the point: drop it
PUFOUT_DIGITS_RIGHT:
    ADDA V47
    LBRA PUFOUT_RIGHT

;; Formats an exponent field: the digits scaled to fill the places, then E, the exponent's sign and two digits.
PUFOUT_EXP:
    LDA FP0EXP
    PSHS A
    BEQ PUFOUT_EXP_PLACES           ; zero
    JSR PUSCALE
PUFOUT_EXP_PLACES:
    LDA VD8
    BEQ PUFOUT_EXP_ADD
    DECA
PUFOUT_EXP_ADD:
    ADDA VD9
    CLR STRBUF+3
    LDB VDA
    ANDB #$04
    BNE PUFOUT_EXP_SIGN
    COM STRBUF+3                    ; no sign after: one place less
PUFOUT_EXP_SIGN:
    ADDA STRBUF+3
    SUBA #9
    PSHS A
PUFOUT_EXP_DIV:
    BPL PUFOUT_EXP_POINT
    PSHS A
    JSR DIV10
    PULS A
    INCA
    BRA PUFOUT_EXP_DIV
PUFOUT_EXP_POINT:
    LDA ,S
    BMI PUFOUT_EXP_LEFT
    CLRA
PUFOUT_EXP_LEFT:
    NEGA
    ADDA VD9
    INCA
    ADDA STRBUF+3
    STA V45                         ; one more than the digits before the point
    CLR VD7                         ; no commas
    JSR PUDIGS
    PULS A
    JSR PUZEROS
    LDA VD8
    BNE PUFOUT_EXP_VALUE
    LEAU -1,U
PUFOUT_EXP_VALUE:
    LDB ,S+
    BEQ PUFOUT_EXP_SHOW             ; zero: E+00
    LDB V47
    ADDB #9
    SUBB VD9
    SUBB STRBUF+3
PUFOUT_EXP_SHOW:
    LDA #'+'
    TSTB
    BPL PUFOUT_EXP_DIGITS
    LDA #'-'
    NEGB
PUFOUT_EXP_DIGITS:
    STA 1,U
    LDA #'E'
    STA ,U++
    LDA #'0' - 1
PUFOUT_EXP_TENS:
    INCA
    SUBB #10
    BCC PUFOUT_EXP_TENS
    ADDB #'0'+10
    STD ,U++
    CLR ,U
    JMP PUFOUT_FINISH

;; Fills the field's leading zeros with spaces, or with asterisks for **, and puts the dollar sign and a sign before
;; the digits.
;;
;; Out:  A = nonzero when the sign goes after the digits, B = the sign or the fill
PUFILL:
    LDX #STRBUF+4
    LDB ,X                          ; the sign
    PSHS B
    LDA #' '
    LDB VDA
    BITB #$20
    PULS B
    BEQ PUFILL_START
    LDA #'*'
    CMPB #' '
    BNE PUFILL_START
    TFR A,B                         ; a positive number's space is filled too
PUFILL_START:
    PSHS B
PUFILL_NEXT:
    STA ,X+
    LDB ,X
    BEQ PUFILL_ZERO
    CMPB #'E'
    BEQ PUFILL_ZERO
    CMPB #'0'
    BEQ PUFILL_NEXT
    CMPB #','
    BEQ PUFILL_NEXT
    CMPB #'.'
    BNE PUFILL_DOLLAR
PUFILL_ZERO:
    LDA #'0'                        ; all zeros: keep one
    STA ,-X
PUFILL_DOLLAR:
    LDA VDA
    BITA #$10
    BEQ PUFILL_SIGN
    LDB #'$'
    STB ,-X
PUFILL_SIGN:
    ANDA #$04
    PULS B
    BNE PUFILL_DONE
    STB ,-X
PUFILL_DONE:
    RTS

;; Scales FPA0 to nine digits before its point, between 99999999.9 and 999999999, counting the powers of ten in
;; <V47>.
PUSCALE:
    PSHS U
    CLRA
PUSCALE_BIG:
    STA V47
    LDB FP0EXP
    CMPB #$80
    BHI PUSCALE_HIGH                ; 1 or more
    LDX #FBILN
    JSR FMULX                       ; times a billion
    LDA V47
    SUBA #9
    BRA PUSCALE_BIG
PUSCALE_DIV:
    JSR DIV10
    INC V47
PUSCALE_HIGH:
    LDX #FMAX10
    JSR FCOMP_SAME
    BGT PUSCALE_DIV
PUSCALE_LOW:
    LDX #FMAX9
    JSR FCOMP_SAME
    BGT PUSCALE_DONE
    JSR MUL10
    DEC V47
    BRA PUSCALE_LOW
PUSCALE_DONE:
    PULS U,PC

;; Rounds FPA0 to a whole number and puts its nine digits in the buffer, with the point and commas as <PUPOINT>
;; counts them, as <FOUT> does.
;;
;; In:   U = where
PUDIGS:
    PSHS U
    JSR ADDHLF
    JSR QINT
    PULS U
    LDX #FPWRTB
    LDB #$80                        ; subtracting
PUDIGS_NEXT:
    BSR PUPOINT
PUDIGS_ADD:
    LDA FPA0+3
    ADDA 3,X
    STA FPA0+3
    LDA FPA0+2
    ADCA 2,X
    STA FPA0+2
    LDA FPA0+1
    ADCA 1,X
    STA FPA0+1
    LDA FPA0
    ADCA ,X
    STA FPA0
    INCB
    RORB
    ROLB                            ; overflow: the sign changed
    BVC PUDIGS_ADD
    BHS PUDIGS_DIGIT
    SUBB #11
    NEGB
PUDIGS_DIGIT:
    ADDB #'0' - 1
    LEAX 4,X
    TFR B,A
    ANDA #$7F
    STA ,U+
    COMB
    ANDB #$80
    CMPX #FPWRTB + 9 * 4
    BNE PUDIGS_NEXT
    CLR ,U
;; Counts a digit toward the point, putting the point there, and a comma every three digits when there are commas.
PUPOINT:
    DEC V45
    BNE PUPOINT_COMMA
;; Puts the point in the buffer, keeping where it is in <VARPTR>.
PUPOINT_HERE:
    STU VARPTR
    LDA #'.'
    STA ,U+
    CLR VD7                         ; no commas after the point
    RTS
PUPOINT_COMMA:
    DEC VD7
    BNE PUPOINT_DONE
    LDA #3
    STA VD7
    LDA #','
    STA ,U+
PUPOINT_DONE:
    RTS

;; Starts the counts for <PUPOINT>: the digits before the point, and when there are commas, where the first comma
;; goes.
PUCOUNT:
    LDA V47
    ADDA #10
    STA V45
    INCA
PUCOUNT_MOD:
    SUBA #3
    BHS PUCOUNT_MOD
    ADDA #5
    STA VD7
    LDA VDA
    ANDA #$40
    BNE PUCOUNT_DONE
    STA VD7                         ; no commas
PUCOUNT_DONE:
    RTS

PUZEROS_ONE:
    PSHS A
    BSR PUPOINT
    PULS A
;; Puts zeros in the buffer, counting them toward the point as <PUPOINT> does.
;;
;; In:   A = how many
PUZEROS:
    DECA
    BMI PUZEROS_DONE
    PSHS A
    LDA #'0'
    STA ,U+
    LDA ,S+
    BNE PUZEROS_ONE
PUZEROS_DONE:
    RTS

;; Finds the routine that turns a point into its byte and pixel mask for the current PMODE.
;;
;; Out:  U = the routine
PIXRTN:
    LDU #PIXTAB
    LDA PMODE
    ASLA
    LDU A,U
    RTS

;; Finds the byte and pixel mask of the point <HORBEG>, <VERBEG> on the graphics page.
;;
;; Out:  X = the byte, A = the pixel's bits
PIXADR:
    BSR PIXRTN
    JMP ,U

;; The routines <PIXADR> uses, for each PMODE: the two-color modes 0, 2 and 4 have eight pixels a byte, the
;; four-color modes 1 and 3 four.
PIXTAB:
    .dbyt PIXADR2
    .dbyt PIXADR4
    .dbyt PIXADR2
    .dbyt PIXADR4
    .dbyt PIXADR2

;; Finds a point's byte and mask in a two-color mode.
;;
;; Out:  X = the byte, A = the pixel's bit
PIXADR2:
    PSHS B,U
    LDB HORBYT
    LDA VERBEG+1
    MUL
    ADDD BEGGRP
    TFR D,X                         ; the row
    LDB HORBEG+1
    LSRB
    LSRB
    LSRB
    ABX                             ; eight pixels a byte
    LDA HORBEG+1
    ANDA #$07
    LDU #PIXMASK2
    LDA A,U
    PULS B,U,PC

;; Finds a point's byte and mask in a four-color mode.
;;
;; Out:  X = the byte, A = the pixel's two bits
PIXADR4:
    PSHS B,U
    LDB HORBYT
    LDA VERBEG+1
    MUL
    ADDD BEGGRP
    TFR D,X
    LDB HORBEG+1
    LSRB
    LSRB
    ABX                             ; four pixels a byte
    LDA HORBEG+1
    ANDA #$03
    LDU #PIXMASK4
    LDA A,U
    PULS B,U,PC

;; The pixels' bits in a byte, left to right, in the two-color modes and in the four-color modes.
PIXMASK2:
    .byte $80, $40, $20, $10, $08, $04, $02, $01
PIXMASK4:
    .byte $C0, $30, $0C, $03

;; Moves a pixel's byte down a row.
;;
;; In:   X = the byte
PIXDOWN:
    LDB HORBYT
    ABX
    RTS

;; Moves a pixel right one, in a two-color mode.
;;
;; In:   X = the byte, A = the pixel's bit
PIXRIGHT2:
    LSRA
    BHS PIXRIGHT2_DONE
    RORA                            ; $80, in the next byte
PIXRIGHT2_BYTE:
    LEAX 1,X
PIXRIGHT2_DONE:
    RTS

;; Moves a pixel right one, in a four-color mode.
;;
;; In:   X = the byte, A = the pixel's bits
PIXRIGHT4:
    LSRA
    BHS PIXRIGHT2                   ; the second shift
    LDA #$C0
    LEAX 1,X
    RTS

;; Reads a point, x and then a comma and y, as screen coordinates, limited to 255 and 191.
;;
;; In:   Y = where it goes: <HORBEG>, or <HOREND> through <GETXY_LIMIT>
GETXY:
    JSR ADRBYT
    LDY #HORBEG
GETXY_LIMIT:
    CMPB #192
    BLO GETXY_HORIZONTAL
    LDB #191
GETXY_HORIZONTAL:
    CLRA
    STD 2,Y
    LDD BINVAL
    CMPD #256
    BLO GETXY_STORE
    LDD #255
GETXY_STORE:
    STD ,Y
    RTS

;; Reads a point, as <GETXY> does, then scales it for the PMODE.
GETXYS:
    JSR GETXY
;; Scales the point <HORBEG>, <VERBEG> from screen coordinates, 256 by 192, to the PMODE's pixels: half as many
;; rows in PMODEs 0 and 1, half as many columns in PMODEs 0 to 3.
GRSCALE:
    LDU #HORBEG
;; Scales the point at U, as <GRSCALE> does.
GRSCALE_AT:
    LDA PMODE
    CMPA #2
    BHS GRSCALE_HORIZONTAL
    LDD 2,U
    LSRA
    RORB
    STD 2,U
GRSCALE_HORIZONTAL:
    LDA PMODE
    CMPA #4
    BHS GRSCALE_DONE
    LDD ,U
    LSRA
    RORB
    STD ,U
GRSCALE_DONE:
    RTS

;; Runs the PPOINT(x,y) function: the color of a point on the graphics page, 0 to 8.
PPOINT:
    JSR PARXY
    JSR GRSCALE
    JSR PIXADR
    ANDA ,X
    LDB PMODE
    RORB
    BHS PPOINT_TWO                  ; a two-color mode
PPOINT_FOUR:
    CMPA #4
    BLO PPOINT_COLOR
    RORA                            ; the pixel's two bits down to bits 0 and 1
    RORA
    BRA PPOINT_FOUR
PPOINT_COLOR:
    INCA
    ASLA
    ADDA CSSVAL
    LSRA                            ; plus 4 in the second color set
PPOINT_DONE:
    TFR A,B
    JMP GIVB
PPOINT_TWO:
    TSTA
    BEQ PPOINT_DONE                 ; off: 0
    CLRA
    BRA PPOINT_COLOR

;; Runs PSET(x,y[,c]): sets a point to the foreground color, or to c.
PSET:
    LDA #1
    BRA PSET_FLAG

;; Runs PRESET(x,y): sets a point to the background color.
PRESET:
    CLRA
PSET_FLAG:
    STA SETFLG
    JSR SYNLPR
    JSR GETXYS
    JSR PSETCOLOR
    JSR SYNRPR
    JSR PIXADR
;; Sets a pixel to the working color <ALLCOL>, noting in <CHGFLG> when that changed it.
;;
;; In:   X = the byte, A = the pixel's bits
PIXSET:
    LDB ,X
    PSHS B
    TFR A,B
    COMA
    ANDA ,X                         ; the other pixels
    ANDB ALLCOL                     ; this one in the color
    PSHS B
    ORA ,S+
    STA ,X
    SUBA ,S+
    ORA CHGFLG
    STA CHGFLG
    RTS

;; Reads LINE's points, (x1,y1)-(x2,y2), into <HORBEG> and <HOREND>; with -(x2,y2) the line starts at the last
;; one's end, <HORDEF>.
;;
;; In:   A = the character after LINE
LINEXY:
    LDX HORDEF
    STX HORBEG
    LDX VERDEF
    STX VERBEG
    CMPA #TK_MINUS
    BEQ LINEXY_END
    JSR PARXY
LINEXY_END:
    LDB #TK_MINUS
    JSR SYNCHR
    JSR SYNLPR
    JSR ADRBYT
    LDY #HOREND
    JSR GETXY_LIMIT
    BRA PARXY_DONE

;; Reads a point in parentheses into <HORBEG>.
PARXY:
    JSR SYNLPR
    JSR GETXY
PARXY_DONE:
    JMP SYNRPR

;; Runs LINE (x1,y1)-(x2,y2),PSET|PRESET[,B|,BF]: draws a line, or with B a box, or with BF a filled box, in the
;; foreground color for PSET or the background for PRESET. LINE INPUT goes to <LINEINPUT>.
LINE:
    CMPA #TK_INPUT
    LBEQ LINEINPUT
    CMPA #'('
    BEQ LINE_POINTS
    CMPA #TK_MINUS
    BEQ LINE_POINTS
    LDB #'@'                        ; LINE@ is LINE too
    JSR SYNCHR
LINE_POINTS:
    JSR LINEXY
    LDX HOREND
    STX HORDEF                      ; the next line starts at this one's end
    LDX VEREND
    STX VERDEF
    JSR SYNCOM
    CMPA #TK_PRESET
    BEQ LINE_PRESET
    CMPA #TK_PSET
    LBNE SNERR
    LDB #1
    .byte $86                       ; LDA #: skips the CLRB below
LINE_PRESET:
    CLRB
    PSHS B
    JSR GETNCH
    JSR LINESCALE
    PULS B
    STB SETFLG
    JSR SETWORK
    JSR GETCCH
    LBEQ DLINE                      ; a line
    JSR SYNCOM
    LDB #'B'
    JSR SYNCHR
    BNE LINE_FILL
    BSR HLINE                       ; a box: the top,
    BSR VLINE                       ;   the left side,
    LDX HORBEG
    PSHS X
    LDX HOREND
    STX HORBEG
    BSR VLINE                       ;   the right side
    PULS X
    STX HORBEG
    LDX VEREND
    STX VERBEG
    BRA HLINE                       ;   and the bottom

;; Scales LINE's two points for the PMODE.
LINESCALE:
    JSR GRSCALE
    LDU #HOREND
    JMP GRSCALE_AT

LINE_FILL:
    LDB #'F'
    JSR SYNCHR
    BRA LINE_FILL_NEXT              ; a row at a time from the top's y to the bottom's
LINE_FILL_UP:
    LEAX -1,X
LINE_FILL_ROW:
    STX VERBEG
LINE_FILL_NEXT:
    JSR HLINE
    LDX VERBEG
    CMPX VEREND
    BEQ LINE_FILL_DONE
    BHS LINE_FILL_UP
    LEAX 1,X
    BRA LINE_FILL_ROW
LINE_FILL_DONE:
    RTS

;; Draws a horizontal line from <HORBEG> to <HOREND> at <VERBEG>.
HLINE:
    LDX HORBEG
    PSHS X
    JSR DIFFX
    BHS HLINE_START
    LDX HOREND
    STX HORBEG                      ; from the left end
HLINE_START:
    TFR D,Y
    LEAY 1,Y
    JSR PIXADR
    PULS U
    STU HORBEG
    BSR RIGHTRTN
;; Sets pixels in a line, moving with the routine in U after each.
;;
;; In:   X, A = the first pixel, Y = how many, U = the routine that moves along
PLOTLINE:
    STA VD7
    JSR PIXSET
    LDA VD7
    JSR ,U
    LEAY -1,Y
    BNE PLOTLINE
    RTS

VLINE_DROP:
    PULS A,B
;; Draws a vertical line from <VERBEG> to <VEREND> at <HORBEG>.
VLINE:
    LDD VERBEG
    PSHS A,B
    JSR DIFFY
    BHS VLINE_START
    LDX VEREND
    STX VERBEG                      ; from the top
VLINE_START:
    TFR D,Y
    LEAY 1,Y
    JSR PIXADR
    PULS U
    STU VERBEG
    BSR DOWNRTN
    BRA PLOTLINE

;; The routines that move a pixel right one, for each PMODE.
RIGHTTAB:
    .dbyt PIXRIGHT2
    .dbyt PIXRIGHT4
    .dbyt PIXRIGHT2
    .dbyt PIXRIGHT4
    .dbyt PIXRIGHT2

;; Finds the routine that moves a pixel right one in the current PMODE.
;;
;; Out:  U = the routine
RIGHTRTN:
    LDU #RIGHTTAB
    LDB PMODE
    ASLB
    LDU B,U
    RTS

;; Finds the routine that moves a pixel down a row.
;;
;; Out:  U = the routine
DOWNRTN:
    LDU #PIXDOWN
    RTS

;; Draws a line from <HORBEG>, <VERBEG> to <HOREND>, <VEREND> by stepping along the longer axis, and along the
;; shorter one whenever the error built up passes the longer one's length.
DLINE:
    LDY #INCY
    JSR DIFFY
    LBEQ HLINE                      ; flat
    BHS DLINE_X
    LDY #DECY                       ; going up
DLINE_X:
    PSHS A,B
    LDU #INCX
    JSR DIFFX
    BEQ VLINE_DROP                  ; upright
    BHS DLINE_MAJOR
    LDU #DECX                       ; going left
DLINE_MAJOR:
    CMPD ,S
    PULS X
    BHS DLINE_START                 ; wider than it is tall
    EXG U,Y
    EXG D,X
DLINE_START:
    PSHS A,B,U                      ; the steps left, and the longer axis's step
    PSHS A,B                        ; the longer axis's length
    LSRA
    RORB                            ; the error starts at half of it
    BLO DLINE_ERROR
    CMPU #INCY + 1
    BLO DLINE_ERROR                 ; stepping right or down
    SUBD #1
DLINE_ERROR:
    PSHS A,B,X                      ; the error, and the shorter axis's length
    JSR PIXRTN
DLINE_POINT:
    JSR ,U
    JSR PIXSET
    LDX 6,S
    BEQ DLINE_DONE
    LEAX -1,X
    STX 6,S
    JSR [8,S]                       ; a step along the longer axis
    LDD ,S
    ADDD 2,S
    STD ,S
    SUBD 4,S
    BLO DLINE_POINT
    STD ,S
    JSR ,Y                          ; and one along the shorter
    BRA DLINE_POINT
DLINE_DONE:
    PULS X
    PULS A,B,X,Y,U,PC

;; Steps <HORBEG> right one.
INCX:
    LDX HORBEG
    LEAX 1,X
    STX HORBEG
    RTS

;; Steps <VERBEG> down one.
INCY:
    LDX VERBEG
    LEAX 1,X
    STX VERBEG
    RTS

;; Steps <HORBEG> left one.
DECX:
    LDX HORBEG
    LEAX -1,X
    STX HORBEG
    RTS

;; Steps <VERBEG> up one.
DECY:
    LDX VERBEG
    LEAX -1,X
    STX VERBEG
    RTS

;; Sets <VD3>, <VD5> to the graphics page's last point, 255,191, scaled for the PMODE.
GRLIMIT:
    LDU #VD3
    LDX #255
    STX ,U
    LDX #191
    STX 2,U
    JMP GRSCALE_AT

;; Runs PCLS[c]: clears the graphics page to a color, or to the background color.
PCLS:
    BEQ PCLS_BACK
    BSR GETCOLOR
PCLS_FILL:
    LDA #$55
    MUL                             ; the color in every pixel of a byte
    LDX BEGGRP
PCLS_BYTE:
    STB ,X+
    CMPX ENDGRP
    BNE PCLS_BYTE
    RTS
PCLS_BACK:
    LDB BAKCOL
    BRA PCLS_FILL

;; Runs COLOR [foreground][,background]: sets the colors graphics draw in.
COLOR:
    CMPA #','
    BEQ COLOR_BACK
    BSR GETCOLOR
    STB FORCOL
    JSR GETCCH
    BEQ COLOR_DONE
COLOR_BACK:
    JSR SYNCOM
    BSR GETCOLOR
    STB BAKCOL
COLOR_DONE:
    RTS

;; Reads a color, 0 to 8, as the bits a pixel holds for it in the current PMODE.
;;
;; Out:  B = the pixel's bits in its lowest two, A = 8 for colors 5 to 8, the second color set
;; Errors: ?FC ERROR above 8
GETCOLOR:
    JSR GETBYT
;; Turns a color, 0 to 8, into the bits a pixel holds for it, as <GETCOLOR> does.
CHKCOLOR:
    CMPB #9
    LBHS FCERR
    CLRA
    CMPB #5
    BLO CHKCOLOR_MODE
    LDA #8
    SUBB #4                         ; 5-8 are 1-4 in the second set
CHKCOLOR_MODE:
    PSHS A
    LDA PMODE
    RORA
    BHS CHKCOLOR_TWO
    TSTB                            ; four colors: 1-4 are 0-3, and 0 is 3
    BNE CHKCOLOR_FOUR
CHKCOLOR_ALL:
    LDB #4
CHKCOLOR_FOUR:
    DECB
CHKCOLOR_DONE:
    PULS A,PC
CHKCOLOR_TWO:
    RORB                            ; two colors: odd is on, even off
    BLO CHKCOLOR_ALL
    CLRB
    BRA CHKCOLOR_DONE

;; Sets the working color for PSET and PRESET, and reads a color after the point when there is one.
PSETCOLOR:
    JSR SETWORK
    JSR GETCCH
    BEQ PSETCOLOR_DONE
    CMPA #')'
    BEQ PSETCOLOR_DONE
    JSR SYNCOM
    CMPA #','
    BEQ PSETCOLOR_DONE
    JSR GETCOLOR
    BSR SETWORK_COLOR
PSETCOLOR_DONE:
    JMP GETCCH

;; Sets the working color: the foreground for PSET, the background for PRESET, as <SETFLG> says.
SETWORK:
    LDB FORCOL
    TST SETFLG
    BNE SETWORK_COLOR
    LDB BAKCOL
;; Sets the working color.
;;
;; In:   B = the pixel's bits
SETWORK_COLOR:
    STB WCOLOR
    LDA #$55
    MUL
    STB ALLCOL                      ; in every pixel of a byte
    RTS

;; Shows the graphics page, or with zero set the text screen.
SETSCREEN:
    BNE GRAPHSCREEN
;; Shows the text screen: the SAM's text mode and the page at <VIDRAM>, and the VDG's text mode.
TEXTSCREEN:
    PSHS A,B,X
    LDX #SAMREG+8
    STA 10,X                        ; F6 clear
    STA 8,X                         ; F5 clear
    STA 6,X                         ; F4 clear
    STA 4,X                         ; F3 clear
    STA 2,X                         ; F2 clear
    STA 1,X                         ; F1 set: $0400
    STA -2,X                        ; F0 clear
    STA -4,X                        ; V2 clear
    STA -6,X                        ; V1 clear
    STA -8,X                        ; V0 clear
    LDA PIA1+2
    ANDA #$07                       ; the VDG's text mode
.if SPANISH
    ORA CHRSET                      ;   and the character set shown
    JMP SETVDG
.else
    STA PIA1+2
    PULS A,B,X,PC
.endif

;; Shows the graphics page: the VDG's mode for the PMODE and the color set, and the SAM's mode and page.
GRAPHSCREEN:
    PSHS A,B,X
    LDA PMODE
    ADDA #3
    LDB #$10
    MUL
    ORB #$80                        ; graphics
    ORB CSSVAL
    LDA PIA1+2
    ANDA #$07
    PSHS A
    ORB ,S+
    STB PIA1+2
    LDA BEGGRP
    LSRA                            ; in 512-byte steps
    JSR SAMOFFSET
    LDA PMODE
    ADDA #3
    CMPA #7
    BNE GRAPHSCREEN_MODE
    DECA                            ; PMODE 4 is the SAM's mode 6 too
GRAPHSCREEN_MODE:
    BSR SAMMODE
    PULS A,B,X,PC

;; Sets the SAM's video mode bits, V0 to V2.
;;
;; In:   A = the mode
SAMMODE:
    LDB #3
    LDX #SAMREG
;; Sets a run of the SAM's bits from the low bits of A.
;;
;; In:   B = how many, X = the first's clear address
SAMBITS:
    RORA
    BHS SAMBITS_CLEAR
    STA 1,X
    BRA SAMBITS_NEXT
SAMBITS_CLEAR:
    STA ,X
SAMBITS_NEXT:
    LEAX 2,X
    DECB
    BNE SAMBITS
    RTS

;; Sets the SAM's display offset bits, F0 to F6.
;;
;; In:   A = the page's address over 512
SAMOFFSET:
    LDB #7
    LDX #SAMREG+6
    BRA SAMBITS

;; Sets the VDG's color set from <CSSVAL>.
SETCSS:
    LDA PIA1+2
    ANDA #$F7
    ORA CSSVAL
    STA PIA1+2
    RTS

;; Runs PMODE [mode][,page]: sets the graphics mode, 0 to 4, and the page it starts at. A mode sets the colors to
;; their defaults and starts at the first page.
;;
;; Errors: ?FC ERROR for a mode above 4, page 0, or a page that runs into the program
PMOD:
    CMPA #','
    BEQ PMODE_PAGE
    JSR GETBYT
    CMPB #5
    BHS PMODE_FC
    LDA GRPRAM
PMOD_SET:
    STA BEGGRP
    ASLB
    LDU #PMODETAB+1
    ADDA B,U                        ; the page's size
    CMPA TXTTAB
    BHI PMODE_FC
    STA ENDGRP
    LEAU -1,U
    LDA B,U
    STA HORBYT
    LSRB
    STB PMODE
    CLRA
    STA BAKCOL
    LDA #3
    STA FORCOL
    JSR GETCCH
    BEQ PMODE_DONE
PMODE_PAGE:
    JSR COMBYT
    TSTB
    BEQ PMODE_FC
    DECB
    LDA #6
    MUL                             ; 1.5K a page
    ADDB GRPRAM
    PSHS B
    ADDB ENDGRP
    SUBB BEGGRP
    CMPB TXTTAB
    BHI PMODE_FC
    STB ENDGRP
    PULS B
    STB BEGGRP
PMODE_DONE:
    RTS
PMODE_FC:
    JMP FCERR

;; Runs SCREEN [screen][,set]: shows the text screen for 0 or the graphics page otherwise, in the first color set
;; for 0 or the second otherwise.
SCREEN:
    CMPA #','
    BEQ SCREEN_CSS
    JSR GETBYT
    TSTB
    JSR SETSCREEN
    JSR GETCCH
    BEQ PMODE_DONE
SCREEN_CSS:
    JSR COMBYT
    TSTB
    BEQ SCREEN_SET
    LDB #8
SCREEN_SET:
    STB CSSVAL
    BRA SETCSS

;; Runs PCLEAR n: keeps n 1.5K graphics pages, 1 to 8, below the program, moving the program up or down to fit and
;; clearing the variables. A program goes on after PCLEAR from where it has moved to.
;;
;; Errors: ?FC ERROR for 0 or more than 8, fewer pages than PMODE uses, or not enough memory
PCLEAR:
    JSR GETBYT
    TSTB
    BEQ PMODE_FC
    CMPB #9
    BHS PMODE_FC
    LDA #6
    MUL
    ADDB GRPRAM
    TFR B,A
    LDB #1
    TFR D,Y                         ; the program's new start
    CMPD ENDGRP
    LBLO FCERR
    SUBD TXTTAB
    ADDD VARTAB
    TFR D,X                         ; the variables' new start
    ADDD #200
    SUBD FRETOP
    BHS PMODE_FC                    ; not enough room
    LDA CURLIN
    INCA
    BEQ PCLEAR_MOVE                 ; direct mode: there is no place in the program to keep
    TFR Y,D
    SUBD TXTTAB
    ADDD CHARAD
    STD CHARAD                      ; the statement moves with the program
PCLEAR_MOVE:
    LDU VARTAB
    STX VARTAB
    CMPU VARTAB
    BHS PCLEAR_DOWN
PCLEAR_UP:
    LDA ,-U                         ; from the end
    STA ,-X
    CMPU TXTTAB
    BNE PCLEAR_UP
    STY TXTTAB
    CLR -1,Y
PCLEAR_DONE:
    JSR LINKLN
    JSR CLRHOOK
    JMP NEWSTT
PCLEAR_DOWN:
    LDU TXTTAB
    STY TXTTAB
    CLR -1,Y
PCLEAR_DOWN_BYTE:
    LDA ,U+                         ; from the start
    STA ,Y+
    CMPY VARTAB
    BNE PCLEAR_DOWN_BYTE
    BRA PCLEAR_DONE

;; Sets up graphics at power on: four pages from $0600, the program after them at $1E01, PMODE 0 on the first page.
GRINIT:
    LDB #$1E
    STB TXTTAB
    LDA #$06
GRINIT_PAGES:
    STA GRPRAM
    STA BEGGRP
    CLRA
    STA PMODE
    LDA #16
    STA HORBYT
    LDA #3
    STA FORCOL
    LDA #$0C
    STA ENDGRP
    LDX TXTTAB
    CLR -1,X
    JMP ERASEP

;; Each PMODE's bytes a row, and its page's size in 256-byte pages.
PMODETAB:
    .byte 16, $06
    .byte 32, $0C
    .byte 16, $0C
    .byte 32, $18
    .byte 32, $18

;; Finds how far <VEREND> is from <VERBEG>.
;;
;; Out:  D = the distance, carry = set when VEREND is above
DIFFY:
    LDD VEREND
    SUBD VERBEG
DIFF_SIGN:
    BHS PAGEADR_DONE
    PSHS CC
    JSR NEGD
    PULS CC,PC

;; Finds how far <HOREND> is from <HORBEG>.
;;
;; Out:  D = the distance, carry = set when HOREND is to the left
DIFFX:
    LDD HOREND
    SUBD HORBEG
    BRA DIFF_SIGN

;; Runs PCOPY page TO page: copies one 1.5K graphics page onto another.
;;
;; Errors: as <PAGEADR>'s
PCOPY:
    BSR PAGEADR
    PSHS A,B
    LDB #TK_TO
    JSR SYNCHR
    BSR PAGEADR
    PULS X
    TFR D,U
    LDY #$0300                      ; 768 words
PCOPY_WORD:
    LDD ,X++
    STD ,U++
    LEAY -1,Y
    BNE PCOPY_WORD
    RTS

;; Reads a graphics page's number and finds its address.
;;
;; The Dragon 32 compares the page's number with the high byte of the program's address, a mistake for the page's
;; address, so it lets through pages that are in the program.
;;
;; Out:  D = the page's address
;; Errors: ?FC ERROR for page 0, or for a page that starts in the program
PAGEADR:
    JSR GETBYT
    TSTB
    BEQ PAGEADR_FC
.if DRAGON = 32
    CMPB TXTTAB
    BHI PAGEADR_FC
.endif
    DECB
    LDA #6
    MUL
    ADDB GRPRAM
.if DRAGON != 32
    CMPB TXTTAB                     ; does the page start below the program?
    BHS PAGEADR_FC
.endif
    EXG A,B
PAGEADR_DONE:
    RTS
PAGEADR_FC:
    JMP FCERR

;; Runs GET (x1,y1)-(x2,y2),array[,G]: copies a rectangle of the graphics page into a numeric array, whose bytes
;; hold it. Without G, the rectangle is taken in whole bytes; with G, a pixel at a time.
GET:
    CLRB
    BRA GETPUT

;; Runs PUT (x1,y1)-(x2,y2),array[,action]: copies a rectangle GET saved onto the graphics page. Without an action
;; it goes in whole bytes; with PSET, PRESET, AND, OR or NOT, a pixel at a time, as the action says.
;;
;; Errors: ?FC ERROR for an array too small or not numeric
PUT:
    LDB #1
GETPUT:
    STB VD8                         ; zero for GET
    JSR RVEC22
GETPUT_HOOKED:
    CMPA #'@'
    BNE GETPUT_POINTS
    JSR GETNCH
GETPUT_POINTS:
    JSR LINEXY
    JSR SYNCOM
    JSR ARYFIND
    TFR X,D
    LDU ,X
    LEAU -2,U
    LEAU D,U
    STU VD1                         ; the array's end
    LEAX 2,X
    LDB ,X
    ASLB
    ABX
    STX VCF                         ; before its first element
    LDA VALTYP
    BNE PAGEADR_FC                  ; a string array
    CLR VD4                         ; whole bytes
    JSR GETCCH
    BEQ GETPUT_BYTES
    COM VD4                         ; pixels
    JSR SYNCOM
    TST VD8
    BNE GETPUT_ACTION
    LDB #'G'
    JSR SYNCHR
    BRA GETPUT_SIZE
GETPUT_ACTION:
    LDB #5
    LDX #PUTTAB
GETPUT_ACTION_NEXT:
    LDU ,X++
    LDY ,X++
    CMPA ,X+
    BEQ GETPUT_ACTION_FOUND
    DECB
    BNE GETPUT_ACTION_NEXT
    JMP SNERR
GETPUT_ACTION_FOUND:
    STY VD5                         ; for a pixel that is on in the array
    STU VD9                         ; for one that is off
    JSR GETNCH
    BRA GETPUT_SIZE
GETPUT_BYTES:
    LDB #$F8                        ; eight pixels a byte
    LDA PMODE
    RORA
    BHS GETPUT_ALIGN
    LDB #$FC                        ; four
GETPUT_ALIGN:
    TFR B,A
    ANDB HORBEG+1
    STB HORBEG+1
    ANDA HOREND+1
    STA HOREND+1
GETPUT_SIZE:
    JSR DIFFX
    BHS GETPUT_WIDTH
    LDX HOREND
    STX HORBEG
GETPUT_WIDTH:
    STD HOREND                      ; the width, less one
    JSR DIFFY
    BHS GETPUT_HEIGHT
    LDX VEREND
    STX VERBEG
GETPUT_HEIGHT:
    STD VEREND                      ; the height, less one
    LDA PMODE
    RORA
    LDD HOREND
    BHS GETPUT_SCALE
    ADDD HOREND                     ; four colors: two bits a pixel
    STD HOREND
GETPUT_SCALE:
    JSR LINESCALE
    LDD HOREND
    LDX VEREND
    LEAX 1,X
    STX VEREND                      ; the rows
    TST VD4
    BNE GETPUT_PIXELS
    LSRA
    RORB
    LSRA
    RORB
    LSRA
    RORB
    ADDD #1
    STD HOREND                      ; the bytes a row
    JSR PIXADR
GETPUT_ROW:
    LDB HOREND+1
    PSHS X
GETPUT_BYTE:
    TST VD8
    BEQ GETPUT_GETBYTE
    BSR ARYNEXT
    LDA ,U
    STA ,X+
GETPUT_BYTE_NEXT:
    DECB
    BNE GETPUT_BYTE
    PULS X
    JSR PIXDOWN
    DEC VEREND+1
    BNE GETPUT_ROW
GETPUT_DONE:
    RTS

;; Moves to the array's next byte.
;;
;; Out:  U = the byte
;; Errors: ?FC ERROR past the array's end
ARYNEXT:
    LDU VCF
    LEAU 1,U
    STU VCF
    CMPU VD1
    BNE GETPUT_DONE
ARYNEXT_FC:
    JMP FCERR

GETPUT_GETBYTE:
    LDA ,X+
    BSR ARYNEXT
    STA ,U
    BRA GETPUT_BYTE_NEXT

;; PUT's actions: the routines for a pixel off and on in the array, then the action's token.
PUTTAB:
    .dbyt PUTOFF, PUTON
    .byte TK_PSET
    .dbyt PUTON, PUTOFF
    .byte TK_PRESET
    .dbyt GETPUT_PIXEL_NEXT, PUTON
    .byte TK_OR
    .dbyt PUTOFF, GETPUT_PIXEL_NEXT
    .byte TK_AND
    .dbyt PUTNOT, PUTNOT
    .byte TK_NOT

GETPUT_PIXELS:
    ADDD #1
    STD HOREND                      ; the bits a row
    LDA VD8
    BNE GETPUT_FIRST
    LDU VD1                         ; GET: clear the array first, and by mistake the byte before it
GETPUT_CLEAR:
    STA ,-U
    CMPU VCF
    BHI GETPUT_CLEAR
GETPUT_FIRST:
    JSR PIXADR
    LDB PMODE
    RORB
    BHS GETPUT_START
    ANDA #$AA
GETPUT_START:
    LDB #$01                        ; the array's bit
    LDY VCF
GETPUT_PIXROW:
    PSHS A,X
    LDU HOREND
GETPUT_PIXEL:
    PSHS A,U
    LSRB
    BHS GETPUT_PIXEL_BIT
    RORB                            ; $80, in the array's next byte
    LEAY 1,Y
    CMPY VD1
    BEQ ARYNEXT_FC
GETPUT_PIXEL_BIT:
    TST VD8
    BEQ GETPUT_GETPIXEL
    BITB ,Y
    BEQ GETPUT_PIXEL_OFF
    JMP [VD5]
GETPUT_PIXEL_OFF:
    JMP [VD9]

;; Clears the pixel, for PUT.
PUTOFF:
    COMA
    ANDA ,X
    STA ,X
    BRA GETPUT_PIXEL_NEXT

;; Sets the pixel, for PUT.
PUTON:
    ORA ,X
    STA ,X
    BRA GETPUT_PIXEL_NEXT

;; Inverts the pixel, for PUT's NOT.
PUTNOT:
    EORA ,X
    STA ,X
    BRA GETPUT_PIXEL_NEXT

GETPUT_GETPIXEL:
    BITA ,X
    BEQ GETPUT_PIXEL_NEXT
    TFR B,A
    ORA ,Y
    STA ,Y
GETPUT_PIXEL_NEXT:
    PULS A,U
    JSR PIXRIGHT2
    LEAU -1,U
    CMPU ZERO
    BNE GETPUT_PIXEL
    LDX 1,S
    LDA HORBYT
    LEAX A,X                        ; the next row
    PULS A
    LEAS 2,S
    DEC VEREND+1
    BNE GETPUT_PIXROW
    RTS

;; Finds the array a name after GET or PUT names.
;;
;; Out:  X = the array's header, after its name
;; Errors: ?FC ERROR when there is no such array
ARYFIND:
    JSR PTRGET
    LDB ,-X
    LDA ,-X                         ; the name
    TFR D,U
    LDX ARYTAB
ARYFIND_NEXT:
    CMPX ARYEND
    LBEQ FCERR
    CMPU ,X
    BEQ ARYFIND_FOUND
    LDD 2,X
    LEAX D,X
    BRA ARYFIND_NEXT
ARYFIND_FOUND:
    LEAX 2,X
    RTS

PAINT_DONE:
    RTS

;; Runs PAINT (x,y)[,color[,border]]: fills the area around a point, up to pixels of the border color (the paint
;; color by default), a row at a time. The rows still to fill above and below go on the stack, each as its
;; direction, row, start and length.
PAINT:
    CMPA #'@'
    BNE PAINT_POINT
    JSR GETNCH
PAINT_POINT:
    JSR PARXY
    JSR GRSCALE
    LDA #1
    STA SETFLG
    JSR PSETCOLOR
    LDD WCOLOR
    PSHS A,B                        ; the paint color
    JSR GETCCH
    BEQ PAINT_BORDER
    JSR PSETCOLOR                   ; the border's
PAINT_BORDER:
    LDA ALLCOL
    STA VD8
    PULS A,B
    STD WCOLOR
    CLRA
    PSHS A,B,X,U                    ; direction 0: the end
    JSR GRLIMIT
    JSR PIXRTN
    STU VD9
    JSR PNTLEFT
    BEQ PAINT_STACK                 ; the point is on the border
    JSR PNTWIDE
    LDA #1
    STA VD7
    JSR PNTPUSH                     ; the rows below
    NEG VD7
    JSR PNTPUSH                     ;   and above
PAINT_STACK:
    STS TMPSTK
PAINT_NEXT:
    TST CHGFLG
    BNE PAINT_POP
    LDS TMPSTK                      ; nothing painted: drop what that row pushed
PAINT_POP:
    PULS A,B,X,U
    CLR CHGFLG
    STS TMPSTK
    LEAX 1,X
    STX HORBEG
    STU VD1                         ; the length
    STA VD7                         ; the direction
    BEQ PAINT_DONE
    BMI PAINT_UP
    INCB
    CMPB VD6
    BLS PAINT_ROW
    CLRB                            ; past the bottom
PAINT_UP:
    TSTB
    BEQ PAINT_NEXT                  ; past the top
    DECB
PAINT_ROW:
    STB VERBEG+1
    JSR PNTLEFT
    BEQ PAINT_REST
    CMPD #3
    BLO PAINT_RIGHT
    LEAX -2,X
    BSR PNTBACK                     ; it went past the row it came from: back that way too
PAINT_RIGHT:
    JSR PNTWIDE
PAINT_PUSH:
    BSR PNTPUSH
PAINT_REST:
    COMA
    COMB
PAINT_REST_NEXT:
    ADDD VD1
    STD VD1
    BLE PAINT_REST_END
    JSR INCX
    JSR PNTBORDER
    BNE PAINT_REST_GAP
    LDD #$FFFF
    BRA PAINT_REST_NEXT
PAINT_REST_GAP:
    JSR DECX
    BSR PNTMARK
    BSR PNTRIGHT
    BRA PAINT_PUSH
PAINT_REST_END:
    JSR INCX
    LEAX D,X
    STX HORBEG
    COMA
    COMB
    SUBD #1
    BLE PAINT_REST_DONE
    TFR D,X
    BSR PNTBACK                     ; past the row it came from: back that way too
PAINT_REST_DONE:
    JMP PAINT_NEXT

;; Pushes a row to fill in the other direction: from <HORBEG>, X long.
PNTBACK:
    STD VCB
    PULS Y
    LDD HORBEG
    PSHS A,B,X
    LDA VD7
    NEGA
PNTSAVE:
    LDB VERBEG+1
    PSHS A,B
    PSHS Y
    LDB #2
    JSR GETSTK
    LDD VCB
    RTS

;; Pushes a row to fill in the same direction: from <HOREND>, X long.
PNTPUSH:
    STD VCB
    PULS Y
    LDD HOREND
    PSHS A,B,X
    LDA VD7
    BRA PNTSAVE

;; Marks where a row's fill starts.
PNTMARK:
    LDX HORBEG
    STX HOREND
    RTS

;; Fills right after filling left, and counts the whole row.
;;
;; In:   D = the pixels filled left
;; Out:  X = the row's length, D = the pixels filled right, plus one
PNTWIDE:
    STD VCD
    LDY HOREND
    BSR PNTMARK
    STY HORBEG
    BSR PNTRIGHT
    LDX VCD
    LEAX D,X
    ADDD #1
    RTS

;; Fills left from <HORBEG> up to the border or the page's edge.
;;
;; Out:  D, X = the pixels filled, zero = set when none
PNTLEFT:
    JSR PNTMARK
    LDY #DECX
    BRA PNTSCAN

;; Fills right from the pixel after <HORBEG>, as <PNTLEFT> does.
PNTRIGHT:
    LDY #INCX
    JSR ,Y
PNTSCAN:
    LDU ZERO
    LDX HORBEG
PNTSCAN_NEXT:
    BMI PNTSCAN_DONE                ; off the left edge
    CMPX VD3
    BHI PNTSCAN_DONE                ; off the right
    PSHS Y,U
    BSR PNTBORDER
    BEQ PNTSCAN_BORDER
    JSR PIXSET
    PULS Y,U
    LEAU 1,U
    JSR ,Y
    BRA PNTSCAN_NEXT
PNTSCAN_BORDER:
    PULS Y,U
PNTSCAN_DONE:
    TFR U,D
    TFR D,X
    SUBD ZERO
    RTS

;; Checks whether the pixel at <HORBEG>, <VERBEG> is the border's color.
;;
;; Out:  X, A = the pixel, zero = set when it is the border
PNTBORDER:
    JSR [VD9]
    TFR A,B
    ANDB VD8
    PSHS A,B
    ANDA ,X
    CMPA 1,S
    PULS A,B,PC

;; Runs PLAY string: plays the notes and rests a string of commands spells out, through the DAC. The commands are
;; O octave (1-5), V volume (0-31), L note length (1-255, a quarter note 4, with dots for half as long again),
;; T tempo (1-255), P pause, N note number (1-12) or the letters A to G with # or + for sharp and - for flat,
;; and Xstring$; to play another string. A value may be +, -, > (doubled), < (halved) or =variable; instead of a
;; number. Each note plays until the IRQ handler's PLAY timer runs out (<PLAYIRQ>).
;;
;; Errors: ?FC ERROR for a value out of range or a command it does not know
PLAY:
    LDX ZERO
    LDB #1
    PSHS B,X                        ; the end, for X strings to return to
    JSR FRMEVL
    CLRB
    JSR SELMUX                      ; the DAC to the speaker
    JSR SNDON
PLAY_STRING:
    JSR FRESTR
    BRA PLAY_START
PLAY_POP:
    PULS B,X                        ; back to the string before an X string
PLAY_START:
    STB VD8                         ; the characters left
    BEQ PLAY_POP
    STX VD9                         ; the next character
    LBEQ SNDOFF                     ; the end
PLAY_NEXT:
    TST VD8
    BEQ PLAY_POP
    JSR PLAYCHR
    CMPA #';'
    BEQ PLAY_NEXT
    CMPA #$27                       ; '
    BEQ PLAY_NEXT
    CMPA #'X'
    LBEQ PLAYSUB
    BSR PLAYCMD
    BRA PLAY_NEXT

;; Runs one PLAY command.
;;
;; In:   A = the command's letter
PLAYCMD:
    CMPA #'O'
    BNE PLAYCMD_V
    LDB OCTAVE
    INCB
    BSR PLAYCMD_VALUE
    DECB
    CMPB #4
    BHI PLAYCMD_FC
    STB OCTAVE
    RTS
PLAYCMD_V:
    CMPA #'V'
    BNE PLAYCMD_L
    LDB VOLHI
    LSRB
    LSRB
    SUBB #31                        ; the volume now
    BSR PLAYCMD_VALUE
    CMPB #31
    BHI PLAYCMD_FC
    ASLB
    ASLB
    PSHS B
    LDD #$7E00+DACMID               ; the DAC's middle
    ADDA ,S
    SUBB ,S+
    STD VOLHI                       ; the wave's high and low levels
    RTS
PLAYCMD_L:
    CMPA #'L'
    BNE PLAYCMD_T
    LDB NOTELN
    BSR PLAYCMD_VALUE
    TSTB
    BEQ PLAYCMD_FC
    STB NOTELN
    CLR DOTVAL
PLAYCMD_DOTS:
    BSR PLAYDOT
    BHS PLAYCMD_DOTS
    RTS

;; Counts a dot after a note or a length.
;;
;; Out:  carry = set when there was none
PLAYDOT:
    TST VD8
    BEQ PLAYDOT_NONE
    JSR PLAYCHR
    CMPA #'.'
    BEQ PLAYDOT_ONE
    JSR PLAYBACK
PLAYDOT_NONE:
    COMA
    RTS
PLAYDOT_ONE:
    INC DOTVAL
    RTS

PLAYCMD_T:
    CMPA #'T'
    BNE PLAYCMD_P
    LDB TEMPO
    BSR PLAYCMD_VALUE
    TSTB
    BEQ PLAYCMD_FC
    STB TEMPO
    RTS
PLAYCMD_VALUE:
    JMP PLAYVAL
PLAYCMD_P:
    CMPA #'P'
    BNE PLAYCMD_N
    JSR PLAYARG
    TSTB
    BNE PLAYCMD_PAUSE
PLAYCMD_FC:
    JMP FCERR
PLAYCMD_PAUSE:
    LDA DOTVAL
    LDX VOLHI
    PSHS A,X
    LDA #DACMID
    STA VOLHI                       ; a note with no volume
    STA VOLLOW
    CLR DOTVAL
    BSR PLAYREST
    PULS A,X
    STA DOTVAL
    STX VOLHI
    RTS

;; Plays a silent note.
;;
;; In:   B = its length
PLAYREST:
    CLR ,-S
    BRA PLAYTONE

PLAYCMD_N:
    CMPA #'N'
    BNE PLAYCMD_NOTE
    JSR PLAYCHR
PLAYCMD_NOTE:
    CMPA #'A'
    BLO PLAYCMD_NUMBER
    CMPA #'G'
    BLS PLAYCMD_LETTER
PLAYCMD_NUMBER:
    JSR PLAYNUM
    BRA PLAYNOTE
PLAYCMD_LETTER:
    SUBA #'A'
    LDX #NOTETAB
    LDB A,X
    TST VD8
    BEQ PLAYNOTE
    JSR PLAYCHR
    CMPA #'#'
    BEQ PLAYCMD_SHARP
    CMPA #'+'
    BNE PLAYCMD_FLAT
PLAYCMD_SHARP:
    INCB
    BRA PLAYNOTE
PLAYCMD_FLAT:
    CMPA #'-'
    BNE PLAYCMD_NATURAL
    DECB
    BRA PLAYNOTE
PLAYCMD_NATURAL:
    JSR PLAYBACK
;; Plays a note in the octave <OCTAVE>, for <NOTELN> at <TEMPO>.
;;
;; In:   B = the note, 1 to 12 from C
;; Errors: ?FC ERROR for any other note
PLAYNOTE:
    DECB
    CMPB #11
    BHI PLAYCMD_FC
    PSHS B
    LDB NOTELN
;; Plays a tone until the PLAY timer runs out: the IRQ handler then returns from here to the caller.
;;
;; In:   B = the length, 0,S = the note, from 0
PLAYTONE:
    LDA TEMPO
    MUL
    STD VD5                         ; how much the timer counts down each field
    LEAU 1,S                        ; where the IRQ handler returns to
    LDA OCTAVE
    CMPA #1
    BHI PLAYTONE_HIGH
    LDX #PLAYLOW                    ; octaves 1 and 2: 16-bit delays
    LDB #24
    MUL
    ABX
    PULS B
    ASLB
    ABX
    LEAY ,X
    BSR PLAYTIME
    STD PLYTMR
PLAYTONE_LOW:
    BSR PLAYLOW_MID
    LDA VOLHI
    BSR PLAYLOW_LEVEL
    BSR PLAYLOW_MID
    LDA VOLLOW
    BSR PLAYLOW_LEVEL
    BRA PLAYTONE_LOW
PLAYLOW_MID:
    LDA #DACMID
    NOP
PLAYLOW_LEVEL:
    STA PIA1                        ; the DAC
    LDX ,Y
PLAYLOW_WAIT:
    LEAX -1,X
    BNE PLAYLOW_WAIT
    RTS
PLAYTONE_HIGH:
    LDX #PLAYHIGH - 24              ; octaves 3 to 5: 8-bit delays
    LDB #12
    MUL
    ABX
    PULS B
    ABX
    BSR PLAYTIME
    STD PLYTMR
PLAYTONE_HIGH_CYCLE:
    BSR PLAYHIGH_MID
    LDA VOLHI
    BSR PLAYHIGH_LEVEL
    BSR PLAYHIGH_MID
    LDA VOLLOW
    BSR PLAYHIGH_LEVEL
    BRA PLAYTONE_HIGH_CYCLE
PLAYHIGH_MID:
    LDA #DACMID
    NOP
PLAYHIGH_LEVEL:
    STA PIA1
    LDA ,X
PLAYHIGH_WAIT:
    DECA
    BNE PLAYHIGH_WAIT
    RTS

;; Finds the PLAY timer's start: 255, or half again for each dot.
;;
;; Out:  D = the time
PLAYTIME:
    LDB #$FF
    LDA DOTVAL
    BEQ PLAYTIME_DONE
    ADDA #2
    MUL
    LSRA
    RORB
PLAYTIME_DONE:
    RTS

;; Gets the next character of a PLAY or DRAW string, skipping spaces.
;;
;; Out:  A = the character
;; Errors: ?FC ERROR at the string's end
PLAYCHR:
    PSHS X
PLAYCHR_NEXT:
    TST VD8
    BEQ PLAYVAL_FC
    LDX VD9
    LDA ,X+
    STX VD9
    DEC VD8
    CMPA #' '
    BEQ PLAYCHR_NEXT
    PULS X,PC

;; Reads a command's value: + or - for one more or less, > for twice, < for half, =variable; or a number.
;;
;; In:   B = the value now
;; Out:  B = the new value
;; Errors: ?FC ERROR for a value past 255, or for - or < from 0
PLAYVAL:
    BSR PLAYCHR
    CMPA #'+'
    BEQ PLAYVAL_PLUS
    CMPA #'-'
    BEQ PLAYVAL_MINUS
    CMPA #'>'
    BEQ PLAYVAL_DOUBLE
    CMPA #'<'
    BEQ PLAYVAL_HALF
;; Reads a number, 0 to 255, or =variable;.
;;
;; In:   A = its first character
;; Out:  B = the number
PLAYNUM:
    CMPA #'='
    BEQ PLAYVAL_VAR
    JSR DIGCHK
    BLO PLAYVAL_FC
    CLRB
PLAYNUM_DIGIT:
    SUBA #'0'
    STA VD7
    LDA #10
    MUL
    TSTA
    BNE PLAYVAL_FC                  ; past 255
    ADDB VD7
    BLO PLAYVAL_FC
    TST VD8
    BEQ PLAYVAL_DONE
    JSR PLAYCHR
    JSR DIGCHK
    BHS PLAYNUM_DIGIT
;; Puts the last character back, to be read again.
PLAYBACK:
    INC VD8
    LDX VD9
    LEAX -1,X
    STX VD9
    RTS
PLAYVAL_FC:
    JMP FCERR
PLAYVAL_PLUS:
    INCB
    BEQ PLAYVAL_FC
PLAYVAL_DONE:
    RTS
PLAYVAL_MINUS:
    TSTB
    BEQ PLAYVAL_FC
    DECB
    RTS
PLAYVAL_HALF:
    TSTB
    BEQ PLAYVAL_FC
    LSRB
    RTS
PLAYVAL_DOUBLE:
    TSTB
    BMI PLAYVAL_FC
    ASLB
    RTS
PLAYVAL_VAR:
    PSHS Y,U
    BSR PLAYVAR
    JSR BYTCHK
    PULS Y,U,PC

;; Runs PLAY's Xstring$;: plays another string, then comes back.
PLAYSUB:
    JSR PLAYVAR
    LDB #2
    JSR GETSTK
    LDB VD8
    LDX VD9
    PSHS B,X                        ; where to come back to
    JMP PLAY_STRING

;; Evaluates the variable named in a PLAY or DRAW string, up to its semicolon.
;;
;; Errors: ?FC ERROR unless a letter starts it
PLAYVAR:
    LDX VD9
    PSHS X
    JSR PLAYCHR
    JSR ISLETC
    BLO PLAYVAL_FC
PLAYVAR_NAME:
    JSR PLAYCHR
    CMPA #';'
    BNE PLAYVAR_NAME
    PULS X
    LDU CHARAD
    PSHS U
    STX CHARAD                      ; read it as BASIC would
    JSR EVAL_VAR
    PULS X
    STX CHARAD
    RTS

;; PLAY's part of the IRQ handler: counts the note's timer down, and when it runs out stops the note by returning
;; from <PLAYTONE> to its caller. With no note playing, SOUND's timer is counted instead.
PLAYIRQ:
    CLRA
    TFR A,DP
    LDD PLYTMR
    LBEQ BIRQSV_SOUND
    SUBD VD5
    STD PLYTMR
    BHI PLAYIRQ_DONE
    CLR PLYTMR
    CLR PLYTMR+1
    PULS A                          ; the saved CC
    LDS 7,S                         ; the saved U: PLAYTONE's frame
    ANDA #$7F                       ; only CC and PC to restore
    PSHS A
PLAYIRQ_DONE:
    RTI

;; The notes A to G, as numbers from C.
NOTETAB:
    .byte 10, 12, 1, 3, 5, 6, 8

;; The delays of a cycle's quarters for octaves 1 and 2, twelve notes each from C.
PLAYLOW:
    .dbyt $01A8, $0190, $017A, $0164, $0150, $013D, $012B, $011A, $010A, $00FB, $00ED, $00DF
    .dbyt $00D3, $00C7, $00BB, $00B1, $00A6, $009D, $0094, $008B, $0083, $007C, $0075, $006E

;; The delays for octaves 3 to 5.
PLAYHIGH:
    .byte $A6, $9C, $93, $8B, $83, $7B, $74, $6D, $67, $61, $5B, $56
    .byte $51, $4C, $47, $43, $3F, $3B, $37, $34, $31, $2E, $2B, $28
    .byte $26, $23, $21, $1F, $1D, $1B, $19, $18, $16, $14, $13, $12

;; Runs DRAW string: draws lines a string of commands spells out, from the last point drawn.
DRAW:
    LDX ZERO
    LDB #1
    PSHS B,X
    STB SETFLG
    STX VD5
    JSR SETWORK
    JSR FRMEVL
DRAW_STRING:
    JSR FRESTR
    BRA DRAW_START

;; Reads the character after a command and a number from it, as <PLAYNUM> does.
PLAYARG:
    JSR PLAYCHR
    JMP PLAYNUM

DRAW_POP:
    PULS B,X                        ; back to the string before an X string
DRAW_START:
    STB VD8
    BEQ DRAW_POP
    STX VD9
    LBEQ NEGD_DONE                  ; the end
DRAW_NEXT:
    TST VD8
    BEQ DRAW_POP
    JSR PLAYCHR
    CMPA #';'
    BEQ DRAW_NEXT
    CMPA #$27                       ; '
    BEQ DRAW_NEXT
    CMPA #'N'
    BNE DRAW_B
    COM VD5                         ; the next move leaves the last point where it was
    BRA DRAW_NEXT
DRAW_B:
    CMPA #'B'
    BNE DRAW_OTHER
    COM VD6                         ; the next move draws nothing
    BRA DRAW_NEXT
DRAW_OTHER:
    CMPA #'X'
    LBEQ DRAW_X
    CMPA #'M'
    LBEQ DRAW_M
    PSHS A
    LDB #1                          ; no number: 1
    TST VD8
    BEQ DRAW_COMMAND
    JSR PLAYCHR
    JSR ISLETC
    PSHS CC
    JSR PLAYBACK
    PULS CC
    BHS DRAW_COMMAND                ; a letter: the next command
    BSR PLAYARG
DRAW_COMMAND:
    PULS A
    CMPA #'C'
    BEQ DRAW_C
    CMPA #'A'
    BEQ DRAW_A
    CMPA #'S'
    BEQ DRAW_S
    CMPA #'U'
    BEQ DRAW_U
    CMPA #'D'
    BEQ DRAW_D
    CMPA #'L'
    BEQ DRAW_L
    CMPA #'R'
    BEQ DRAW_R
    SUBA #'E'
    BEQ DRAW_E
    DECA
    BEQ DRAW_F
    DECA
    BEQ DRAW_G
    DECA
    BEQ DRAW_H
DRAW_FC:
    JMP FCERR
DRAW_C:
    JSR CHKCOLOR
    STB FORCOL
    JSR SETWORK
DRAW_DONE:
    BRA DRAW_NEXT
DRAW_A:
    CMPB #4
    BHS DRAW_FC
    STB ANGLE
    BRA DRAW_DONE
DRAW_S:
    CMPB #63
    BHS DRAW_FC
    STB SCALE
    BRA DRAW_DONE
DRAW_H:
    CLRA                            ; up and left
    BSR NEGB16
    .byte $21                       ; BRN: skips the CLRA below
DRAW_F:
    CLRA                            ; down and right
    TFR D,X
    BRA DRAWBY
DRAW_E:
    CLRA                            ; up and right
    TFR D,X
    BSR NEGB16
    EXG D,X
    BRA DRAWBY
DRAW_G:
    CLRA                            ; down and left
    TFR D,X
    BSR NEGB16
    BRA DRAWBY
DRAW_R:
    CLRA
DRAW_ACROSS:
    LDX ZERO
    BRA DRAWBY
DRAW_L:
    CLRA
    BSR NEGB16
    BRA DRAW_ACROSS
DRAW_D:
    CLRA
    BRA DRAW_UPRIGHT
DRAW_U:
    CLRA
    BSR NEGB16
DRAW_UPRIGHT:
    LDX ZERO
    EXG X,D
    BRA DRAWBY
DRAW_X:
    JSR PLAYVAR
    LDB #2
    JSR GETSTK
    LDB VD8
    LDX VD9
    PSHS B,X                        ; where to come back to
    JMP DRAW_STRING

;; Scales a distance by <SCALE> in quarters, 0 being unscaled.
;;
;; In:   X = the distance
;; Out:  D = it scaled
DRAWSCALE:
    LDB SCALE
    BEQ DRAWSCALE_NONE
    CLRA
    EXG D,X
    STA ,-S                         ; its sign
    BPL DRAWSCALE_MULTIPLY
    BSR NEGD
DRAWSCALE_MULTIPLY:
    JSR MUL16
    TFR U,D
    LSRA
    RORB
    LSRA
    RORB
    TST ,S+
    BPL NEGD_DONE
;; Negates D.
NEGD:
    NEGA
;; Negates B into D, with A clear, or finishes negating D.
NEGB16:
    NEGB
    SBCA #0
NEGD_DONE:
    RTS
DRAWSCALE_NONE:
    TFR X,D
    RTS

;; Draws by a distance from the last point, scaled by <SCALE> and turned by <ANGLE>.
;;
;; In:   D = the distance across, X = down
DRAWBY:
    PSHS A,B
    BSR DRAWSCALE
    PULS X
    PSHS A,B
    BSR DRAWSCALE
    PULS X
    LDY ANGLE
    PSHS Y
DRAWBY_TURN:
    TST ,S
    BEQ DRAWBY_ADD
    EXG X,D                         ; a quarter turn clockwise
    BSR NEGD
    DEC ,S
    BRA DRAWBY_TURN
DRAWBY_ADD:
    PULS Y
    LDU ZERO
    ADDD HORDEF
    BMI DRAWBY_Y                    ; off the left: 0
    TFR D,U
DRAWBY_Y:
    TFR X,D
    LDX ZERO
    ADDD VERDEF
    BMI DRAWTO                      ; off the top: 0
    TFR D,X
;; Draws a line from the last point to U, X, kept on the screen, unless B came before; it becomes the last point,
;; unless N came before.
DRAWTO:
    CMPU #256
    BLO DRAWTO_Y
    LDU #255
DRAWTO_Y:
    CMPX #192
    BLO DRAWTO_LINE
    LDX #191
DRAWTO_LINE:
    LDD HORDEF
    STD HORBEG
    LDD VERDEF
    STD VERBEG
    STX VEREND
    STU HOREND
    TST VD5
    BNE DRAWTO_DRAW
    STX VERDEF
    STU HORDEF
DRAWTO_DRAW:
    JSR LINESCALE
    TST VD6
    BNE DRAWTO_DONE
    JSR DLINE
DRAWTO_DONE:
    CLR VD5
    CLR VD6
    JMP DRAW_NEXT

;; DRAW's M x,y: a line to the point, or by the distances when x has a sign.
DRAW_M:
    JSR PLAYCHR
    PSHS A
    JSR DRAWNUM_SIGN
    PSHS A,B
    JSR PLAYCHR
    CMPA #','
    LBNE DRAW_FC
    JSR DRAWNUM
    TFR D,X
    PULS U
    PULS A
    CMPA #'+'
    BEQ DRAW_M_RELATIVE
    CMPA #'-'
    BNE DRAWTO
DRAW_M_RELATIVE:
    TFR U,D
    JMP DRAWBY

;; Reads a number with an optional sign, for DRAW's M.
;;
;; Out:  D = the number
DRAWNUM:
    JSR PLAYCHR
DRAWNUM_SIGN:
    CMPA #'+'
    BEQ DRAWNUM_PLUS
    CMPA #'-'
    BEQ DRAWNUM_READ                ; A nonzero: negative
    JSR PLAYBACK
DRAWNUM_PLUS:
    CLRA
DRAWNUM_READ:
    PSHS A
    JSR PLAYARG
    PULS A
    TSTA
    BEQ DRAWNUM_DONE
    CLRA
    NEGB
    SBCA #0
DRAWNUM_DONE:
    RTS

;; The cosines and sines of each 64th of a turn through an eighth, as 16-bit fractions plus 1, so that 0 is 1.
CIRCTAB:
    .dbyt $0000, $0001
    .dbyt $FEC5, $1919
    .dbyt $FB16, $31F2
    .dbyt $F4FB, $4A51
    .dbyt $EC84, $61F9
    .dbyt $E1C7, $78AE
    .dbyt $D4DC, $8E3B
    .dbyt $C5E5, $A269
    .dbyt $B506, $B506

;; Runs CIRCLE (x,y),r[,color[,ratio[,start[,end]]]]: draws a circle, an ellipse whose height is ratio times its
;; width, or an arc of either from start to end, as fractions of a turn clockwise from the right. It draws lines
;; between points a 64th of a turn apart.
;;
;; Errors: ?FC ERROR when the ratio makes it too tall
CIRCLE:
    CMPA #'@'
    BNE CIRCLE_CENTER
    JSR GETNCH
CIRCLE_CENTER:
    JSR GRLIMIT
    JSR PARXY
    JSR GRSCALE
    LDX ,U
    STX VCB                         ; the center
    LDX 2,U
    STX VCD
    JSR SYNCOM
    JSR GETADR
    LDU #VCF
    STX ,U                          ; the radius
    JSR GRSCALE_AT
    LDA #1
    STA SETFLG
    JSR PSETCOLOR
    LDX #$0100                      ; a ratio of 1, in 256ths
    JSR GETCCH
    BEQ CIRCLE_RATIO
    JSR SYNCOM
    JSR FRMNUM
    LDA FP0EXP
    ADDA #8
    STA FP0EXP                      ; times 256
    JSR ADRCHK
CIRCLE_RATIO:
    LDA PMODE
    BITA #$02
    BEQ CIRCLE_ARC
    TFR X,D
    LEAX D,X                        ; twice as tall in PMODEs 2 and 3
CIRCLE_ARC:
    STX VD1
    LDB #1
    STB SETFLG
    STB VD8                         ; the first point: no line to it
    JSR CIRCARG
    PSHS A,B                        ; the start
    JSR CIRCARG
    STD VD9                         ; the end
    PULS A,B
CIRCLE_POINT:
    PSHS A,B                        ; the eighth and the 64th in it
    LDX HOREND
    STX HORBEG
    LDX VEREND
    STX VERBEG                      ; from the last point
    LDU #CIRCTAB + 2
    ANDA #$01
    BEQ CIRCLE_STEP
    NEGB                            ; odd eighths go backward
    ADDB #8
CIRCLE_STEP:
    ASLB
    ASLB
    LEAU B,U
    PSHS U
    JSR CIRCMUL                     ; the sine times the radius
    PULS U
    LEAU -2,U
    PSHS X
    JSR CIRCMUL                     ; the cosine times the radius
    PULS Y
    LDA ,S
    ANDA #$03
    BEQ CIRCLE_OFFSETS
    CMPA #$03
    BEQ CIRCLE_OFFSETS
    EXG X,Y
CIRCLE_OFFSETS:
    STX HOREND
    TFR Y,X
    LDD VD1
    JSR MUL16                       ; down, times the ratio
    TFR Y,D
    TSTA
    LBNE FCERR
    STB VEREND
    TFR U,D
    STA VEREND+1
    LDA ,S
    CMPA #2
    BLO CIRCLE_RIGHT
    CMPA #6
    BHS CIRCLE_RIGHT
    LDD VCB                         ; eighths 2 to 5: left of the center
    SUBD HOREND
    BHS CIRCLE_X
    CLRA
    CLRB
    BRA CIRCLE_X
CIRCLE_RIGHT:
    LDD VCB
    ADDD HOREND
    BLO CIRCLE_RIGHT_EDGE
    CMPD VD3
    BLO CIRCLE_X
CIRCLE_RIGHT_EDGE:
    LDD VD3
CIRCLE_X:
    STD HOREND
    LDA ,S
    CMPA #4
    BLO CIRCLE_DOWN
    LDD VCD                         ; eighths 4 to 7: above it
    SUBD VEREND
    BHS CIRCLE_Y
    CLRA
    CLRB
    BRA CIRCLE_Y
CIRCLE_DOWN:
    LDD VCD
    ADDD VEREND
    BLO CIRCLE_DOWN_EDGE
    CMPD VD5
    BLO CIRCLE_Y
CIRCLE_DOWN_EDGE:
    LDD VD5
CIRCLE_Y:
    STD VEREND
    TST VD8
    BNE CIRCLE_NEXT
    BSR CIRCLINE
CIRCLE_NEXT:
    PULS A,B
    LSR VD8
    BLO CIRCLE_ADVANCE              ; the first point: past the end too
    CMPD VD9
    BEQ CIRCLE_DONE
CIRCLE_ADVANCE:
    INCB
    CMPB #8
    BNE CIRCLE_AGAIN
    INCA
    CLRB
    ANDA #$07
CIRCLE_AGAIN:
    JMP CIRCLE_POINT
CIRCLE_DONE:
    RTS

;; Multiplies the radius by a cosine or sine from <CIRCTAB>.
;;
;; In:   U = the entry
;; Out:  X = the product
CIRCMUL:
    LDX VCF
    LDD ,U
    BEQ CIRCMUL_DONE                ; 1: the radius
    SUBD #1
    BSR MUL16
    TFR Y,X
CIRCMUL_DONE:
    RTS

;; Multiplies two 16-bit numbers.
;;
;; In:   D, X = the numbers
;; Out:  Y = the product's high 16 bits, U = its low
MUL16:
    PSHS A,B,X,Y,U
    CLR 4,S
    LDA 3,S
    MUL
    STD 6,S
    LDD 1,S
    MUL
    ADDB 6,S
    ADCA #0
    STD 5,S
    LDB ,S
    LDA 3,S
    MUL
    ADDD 5,S
    STD 5,S
    BHS MUL16_HIGH
    INC 4,S
MUL16_HIGH:
    LDA ,S
    LDB 2,S
    MUL
    ADDD 4,S
    STD 4,S
    PULS A,B,X,Y,U,PC

CIRCLINE:
    JMP DLINE

;; Reads CIRCLE's start or end, a fraction of a turn, as 64ths: 0 when there is none.
;;
;; Out:  A = the eighth, B = the 64th in it
CIRCARG:
    CLRB
    JSR GETCCH
    BEQ CIRCARG_SPLIT
    JSR SYNCOM
    JSR FRMNUM
    LDA FP0EXP
    ADDA #6
    STA FP0EXP                      ; times 64
    JSR BYTCHK
    ANDB #$3F
CIRCARG_SPLIT:
    TFR B,A
    ANDB #$07
    LSRA
    LSRA
    LSRA
    RTS

.if RAM64K = 0
;; Restarts BASIC after RESET: warm starts through <RSTVEC> when <RSTFLG> holds $55 and the warm start's first
;; instruction is NOP, and otherwise cold starts.
;;
;; <RESVEC> sets up the hardware first, then comes here.
WARMCK:
    LDS #LINBUF+LBUFMX+1            ; the stack starts at the top of the line input buffer
    LDA #$37
    STA PIA1+3                      ; CB1 on its rising edge, sound off: let the cartridge's interrupt in
    LDA RSTFLG
    CMPA #$55                       ; a warm start set up?
    BNE COLDST
    LDX RSTVEC
    LDA ,X
    CMPA #$12                       ; does the warm start begin with NOP?
    BNE COLDST
    JMP ,X

;; The ROM's start: RESET and power on come here, set up the hardware, and go on at <WARMCK>.
RESVEC:
    LEAY WARMCK,PCR
    JMP HWINIT_ENTRY

;; Cold starts BASIC: clears RAM below the text screen, and the screen, finds the top of RAM,
;; copies the direct page's and page 1's starting values, points the RAM hooks at RTS, starts DragonDOS or another
;; cartridge that begins with DK when it is there, and signs on.
COLDST:
    LDX #VIDRAM+1
@clear:
    CLR ,--X                        ; down two and up one: every byte from $03FF to 0
    LEAX 1,X
    BNE @clear
    JSR CLRSCN
    CLR ,X+                         ; the zero byte before the program, which starts at $0601
    STX TXTTAB
.if SPANISH
    LDX #$7FFE                      ; the top of the lower 32K, always
    LDA #$2C
    STA CURBLK
    JMP @top
    .byte $01, $63, $01, $20, $F1   ; unused: the end of the search for the top of RAM this replaced
.else
@size:
    LDA 2,X                         ; RAM if a complemented byte reads back complemented
    COMA
    STA 2,X
    CMPA 2,X
    BNE @top                        ; the top of RAM, or ROM
    LEAX 1,X
    COM 1,X                         ; put the byte back
    BRA @size
.endif
@top:
    STX TOPRAM
    STX MEMSIZ
    STX STRTAB
    LEAX -200,X                     ; 200 bytes of string space
    STX FRETOP
    TFR X,S                         ; the stack just below it
    JSR SWINIT_ENTRY
    LDX #DPIMAG
    LDU #EXECJP
    LDB #14
    JSR MOVEXU                      ; the direct page's starting values and GETNCH
    LDU #IRQVEC
    LDB #30
    JSR MOVEXU                      ; page 1's vectors, seed, keyboard settings and command table
    LDX #SNERR
    STX 3,U                         ; a cartridge's words are ?SN ERROR until it adds them
    STX 8,U
    LDX #RVEC0
    LDD #$394B                      ; RTS in each of the hooks, 75 bytes
@hooks:
    STA ,X+
    DECB
    BNE @hooks
    STA LINHDR-1                    ; and one before <LINHDR>, which nothing uses
    JSR ERASEP
    JSR XVEC18                      ; PLAY's and DRAW's defaults
    LDX #USR0
    STX USRADR
    LDU #FCERR
    LDB #10
XBINIT_USR:
    STU ,X++                        ; USR0 to USR9 all ?FC ERROR
    DECB
    BNE XBINIT_USR
    JSR GRINIT
    LDA PIA0+3
    ORA #$01                        ; let the field sync interrupt through, for TIMER
    STA PIA0+3
    LDX #$444B                      ; "DK": the start of a cartridge like DragonDOS?
    CMPX ROMPAK
    LBEQ ROMPAK+2                   ; then it signs on instead
    ANDCC #$AF                      ; clear the interrupt and fast-interrupt masks
    LDX #SIGNON-1
    JSR STROUT1
    LDX #BAWMST
    STX RSTVEC                      ; RESET now warm starts here
COLDST_RSTFLG:
    LDA #$55
    STA RSTFLG
    BRA BAWMST_OK

;; The warm start <RSTVEC> holds: BASIC keeps its program, sends its output to the screen, clears it and
;; prompts.
;;
;; It must start with NOP, which <WARMCK> checks for.
BAWMST:
    NOP
    CLR PLYTMR
    CLR PLYTMR+1
    LDA PIA0+3
    ORA #$01
    STA PIA0+3
    CLR DEVNUM                      ; output to the screen
    JSR RSTSTK
    ANDCC #$AF                      ; clear the interrupt and fast-interrupt masks
    JSR CLRSCN
BAWMST_OK:
.else
;; Starts the 64K mode's BASIC, in RAM, where <GO64K_COPY> put it: copies the direct page's and page 1's starting
;; values, points the RAM hooks at RTS, clears the variables and signs on.
;;
;; The hardware is already set up, and the program stays: only its variables go.
COLDST64:
    LDX #DPIMAG
    LDU #EXECJP
    LDB #14
    JSR MOVEXU                      ; the direct page's starting values and GETNCH
    LDU #IRQVEC
    LDB #14
    JSR MOVEXU                      ; page 1's vectors, TIMER and seed
    LEAU 5,U                        ; not FLAG64, SUM64, LSTKEY or RPTCNT
    LDB #11
    JSR MOVEXU                      ; the repeat's rate and the command table
    LDX #SNERR
    STX 3,U                         ; a cartridge's words, if there were any, are ?SN ERROR
    STX 8,U
    LDX #RVEC0
    LDD #$394B                      ; RTS in each of the hooks, 75 bytes
@hooks:
    STA ,X+
    DECB
    BNE @hooks
    JSR CLRSCN
    JSR CLRHOOK
    ANDCC #$AF                      ; clear the interrupt and fast-interrupt masks
    LDX #SIGNON-1
    JSR STROUT1
    LDA #$55
    STA RSTFLG
    STA FLAG64                      ; the 64K mode has started
    BRA BAWMST_START

;; The 64K mode's warm start, which <GO64K_COPY> goes to after RESET: BASIC keeps its program, sends its output to the
;; screen, clears it and prompts.
BAWMST:
    JSR CLRSCN
BAWMST_START:
    CLR PLYTMR
    CLR PLYTMR+1
    LDA PIA0+3
    ORA #$01                        ; let the field sync interrupt through, for TIMER
    STA PIA0+3
    CLR DEVNUM                      ; output to the screen
    JSR RSTSTK
    ANDCC #$AF                      ; clear the interrupt and fast-interrupt masks
.endif
    JMP OKPRMT

;; The FIRQ handler: starts the ROM pack when its CART line interrupted, and otherwise returns.
FIRQSV:
    TST PIA1+3                      ; CB1's interrupt flag
    BMI CARTST
    RTI

;; Starts the ROM pack in the cartridge port: waits a moment, sets up the hardware (but for the 64K mode), then jumps to
;; $C000 with <RSTFLG> cleared, so RESET cold starts.
CARTST:
    JSR DELAY
.if RAM64K = 0
    JSR DELAY
    LEAY CARTGO,PCR
    JMP HWINIT_ENTRY
CARTGO:
.endif
    CLR RSTFLG
    JMP ROMPAK

;; Waits about half a second.
DELAY:
    LDX ZERO
@wait:
    LEAX -1,X
    BNE @wait
    RTS

;; The direct page's starting values from <EXECJP>, and the <GETNCH> routine after it: 14 bytes that the cold
;; start copies to $009D.
DPIMAG:
.if (DRAGON = 32) | RAM64K
    .dbyt FCERR                     ; EXECJP: ?FC ERROR until a program sets it
.else
    .dbyt GO64K                     ; EXECJP: EXEC alone starts the 64K mode
.endif
    .logicalorg GETNCH
    .assert * = GETNCH, "GETNCH's copy lands at GETNCH."
    INC <CHARAD+1                   ; GETNCH: step to the next character
    BNE @current
    INC <CHARAD
@current:
    .assert * = GETCCH, "GETCCH's copy lands at GETCCH."
    LDA >$0000                      ; GETCCH: the character at CHARAD, the operand here
    JMP BROMHK                      ; sets the flags for a digit, a colon or the end
    .logicalorg

;; Page 1's starting values, which the cold start copies: 30 bytes from <IRQVEC> to the end of <COMVEC>'s first table.
;; The 64K mode has 25, without the five from <FLAG64> to <RPTCNT>, which it leaves as they were.
PG1IMG:
.if RAM64K
    JMP IRQ64                       ; IRQVEC: the field sync interrupt, repeating keys, and the serial port
.else
    JMP XIRQSV                      ; IRQVEC: the field sync interrupt
.endif
    JMP FIRQSV                      ; FRQVEC: the cartridge
    .byte 0, 0, 0                   ; TIMVAL: TIMER starts at 0
    .byte $80, $4F, $C7, $52, $59   ; RVSEED
.if RAM64K = 0
    .res 5, 0                       ; FLAG64, SUM64, LSTKEY, RPTCNT
.endif
.if DRAGON = 32
    .byte 0
.else
    .byte 5                         ; RPTRATE
.endif
    .byte 78                        ; COMVEC: 78 commands
    .dbyt COMWRD                    ;   their reserved words
    .dbyt COMDSP                    ;   and their routines
    .byte 34                        ;   34 functions
    .dbyt FUNWRD                    ;   their reserved words
    .dbyt FUNDSP                    ;   and their routines

.if SPANISH
    .byte 0                         ; unused

;; Gives <BLINK> what to show at the cursor next: the character there, or the cursor's block over it, in turn.
;;
;; When the cursor has moved, the character it moved to is kept in <CURCHR>.
;;
;; In:   X = the cursor's address
;; Out:  A = what to store there
CURSWAP:
    PSHS B,Y
    LDY CURLOC
    LDB ,Y
    LDA ,X
    CMPX CURLOC
    BEQ @same
    STB ,Y                          ; the same byte back: this changes nothing
    STX CURLOC
    STA CURCHR
@same:
    ANDA #$FE
    CMPA CURBLK
    BEQ @character
    LDA CURBLK
    TST CASFLG
    BNE @upper
    INCA                            ; the other block for lower case
@upper:
    PULS B,Y,PC
@character:
    LDA CURCHR
    PULS B,Y,PC

;; Finishes a key pressed after an accent: a vowel becomes the accented one, codes $16 to $1A, a second ' is a ',
;; and any other key is dropped. <KEYIN> comes here with X = <VOWELS>-1.
;;
;; Out:  A = the character, or zero
ACCENTED:
    CMPA #$27                       ; '
    BEQ @store
    LDB #5
@vowel:
    CMPA B,X
    BEQ @found
    DECB
    BNE @vowel
    CLRA
    PULS X,PC
@found:
    TFR B,A
    ADDA #$15
@store:
    STA CURCHR
    PULS X,PC

;; Runs CLS with a number past 8: shows text in the machine's other character set.
SWAPSET:
    PSHS A,B,X
    LDA CHRSET
    EORA #$10
    STA CHRSET
    LDA PIA1+2
    EORA #$10
;; Sets the VDG's mode, the end of <TEXTSCREEN> and <SWAPSET>.
;;
;; In:   A = PIA 1's port B, A, B and X on the stack
SETVDG:
    STA PIA1+2
    PULS A,B,X,PC
.else
;; The sign-on message, ended by a zero.
SIGNON:
.if RAM64K
    .byte "(C) 1983 DRAGON DATA LTD ", Ascii::CR
.else
    .byte "(C) 1982 DRAGON DATA LTD ", Ascii::CR
.endif
    .byte "16K BASIC INTERPRETER 1.0      ", Ascii::CR

;; Microsoft's own line of the sign-on, which CLS shows for a color past 8.
MSFT:
.if RAM64K
    .byte "(C) 1983 BY MICROSOFT", Ascii::CR, Ascii::CR, 0
.else
    .byte "(C) 1982 BY MICROSOFT", Ascii::CR, Ascii::CR, 0
.endif
.endif

;; Reads a character from the console, as <CONIN> does, without bit 7.
;;
;; Out:  A = the character
INCHR:
    BSR CONIN
    ANDA #$7F
    RTS

;; Reads a character from the console: the keyboard, blinking the cursor until a key is pressed, or the next
;; character of the cassette file.
;;
;; Out:  A = the character, CINBFL = $FF at the cassette file's end
;; Calls: RVEC4
CONIN:
    JSR RVEC4
    CLR CINBFL
    TST DEVNUM
    BEQ WAITKY                      ; the screen: wait for a key
    TST CINCTR
    BNE CONIN_TAPE
    COM CINBFL                      ; nothing left: the end of the file
    RTS
CONIN_TAPE:
    PSHS B,X,Y,U
    LDX CINPTR
    LDA ,X+
    PSHS A
    STX CINPTR
    DEC CINCTR
    BNE CONIN_DONE
    LDA DEVNUM
    CMPA #$FD
    BEQ CONIN_DLOAD                 ; DLOAD's serial port
    JSR RDDATA                      ; the buffer is empty: read the next block
CONIN_DONE:
    PULS A,B,X,Y,U,PC
CONIN_DLOAD:
    JSR DLNEXT
    BRA CONIN_DONE

;; Waits for a key, blinking the cursor, then blanks the cursor.
;;
;; Out:  A = the key
WAITKY:
    PSHS B,X
WAITKY_LOOP:
    JSR BLINK_ENTRY
    JSR KEYIN_ENTRY
    BEQ WAITKY_LOOP
    LDB #$60                        ; a space, as the screen stores it
    STB [CURPOS]
    PULS B,X,PC

;; Writes a character to the device in <DEVNUM>: the screen, the printer, or the cassette file's buffer, which
;; is written as a block when it fills.
;;
;; In:   A = the character
;; Calls: RVEC3
PUTCHR:
    JSR RVEC3
    PSHS B
    LDB DEVNUM
    CMPB #$FD
    BNE PUTCHR_DEVICE
    PULS B,PC                       ; DLOAD's serial port: nothing to write
PUTCHR_DEVICE:
    INCB                            ; -2 the printer, -1 the cassette, 0 the screen
    PULS B
    LBMI PRINTR_ENTRY
    BNE PUTCHR_SCREEN
    PSHS A,B,X
    LDB FILSTA
    DECB
    BEQ PUTCHR_DONE                 ; the file is open for input: nothing to write
    LDB CINCTR
    INCB
    BNE PUTCHR_TAPE
    BSR WDATBK                      ; the buffer is full: write it
PUTCHR_TAPE:
    LDX CINPTR
    STA ,X+
    STX CINPTR
    INC CINCTR
PUTCHR_DONE:
    PULS A,B,X,PC

;; Writes the cassette buffer as a data block, then starts a new one.
;;
;; Uses: B, X
WDATBK:
    LDB #1                          ; a data block
;; Writes the cassette buffer's <CINCTR> bytes as a block, then starts a new one.
;;
;; In:   B = the block's type: 0 the header, 1 data, $FF the end of the file
;; Uses: B, X
WRBLK:
    STB BLKTYP
    LDX #CASBUF
    STX CBUFAD
    LDB CINCTR
    STB BLKLEN
    PSHS A,Y,U
    JSR WRLDBK
    PULS A,Y,U
    JMP EMPTYB
PUTCHR_SCREEN:
    JSR TEXTSCREEN                  ; show the text screen again, in case graphics are shown
    JMP SCRCHR_ENTRY

;; Sets the print parameters, <DEVCFW> to <DEVWID>, for the device in <DEVNUM>: 16-column fields on the
;; 32-column screen, the printer's own settings, or no line length for the cassette.
;;
;; Calls: RVEC2
SETPRM:
    JSR RVEC2
    PSHS A,B,X
    CLR PRTDEV
    LDA DEVNUM
    BEQ SETPRM_SCREEN
    INCA
    BEQ SETPRM_TAPE
    LDX LPTCFW                      ; the printer: its field width and last field
    LDD LPTWID                      ;   its width and position
    BRA SETPRM_STORE
SETPRM_SCREEN:
    LDB CURPOS+1
    ANDB #$1F                       ; the cursor's column
    LDX #$1010                      ; 16-column fields, the last at column 16
    LDA #32
SETPRM_STORE:
    STX DEVCFW
    STB DEVPOS
    STA DEVWID
    PULS A,B,X,PC
SETPRM_TAPE:
    COM PRTDEV
    LDX #$0100                      ; 1-column fields, no last field
    CLRA                            ; no line length, at column 0
    CLRB
    BRA SETPRM_STORE

;; Clears the screen, then reads a line as <LINEIN> does.
LINEIN_CLEAR:
    JSR CLRSCN
;; Reads a line of up to 249 characters, <LBUFMX>-1, from the console into <LINBUF>, echoing it.
;;
;; The left arrow erases a character, SHIFT-left arrow the whole line, and CLEAR the screen and the line. BREAK
;; ends the line with the carry set; ENTER, or the end of a cassette file, ends it with the carry clear. A zero
;; follows the line.
;;
;; Out:  X = <LINBUF>, carry = set when BREAK ended the line
;; Calls: RVEC12
LINEIN:
    JSR RVEC12
    CLR IKEYIM
    LDX #LINBUF+1
    LDB #1                          ; one more than the characters so far
LINEIN_KEY:
    JSR INCHR
LINEIN_READ:
    TST CINBFL
    BNE LINEIN_END                  ; the cassette file ended
    TST DEVNUM
    BNE LINEIN_ENTER                ; from the cassette: no editing keys
    CMPA #$0C
    BEQ LINEIN_CLEAR
    CMPA #$08
    BNE LINEIN_ERASE
    DECB
    BEQ LINEIN                      ; nothing to erase
    LEAX -1,X
    BRA LINEIN_ECHO
LINEIN_ERASE:
    CMPA #$15
    BNE LINEIN_BREAK
LINEIN_ERASE_LOOP:
    DECB
    BEQ LINEIN
    LDA #$08
    JSR PUTCHR
    BRA LINEIN_ERASE_LOOP
LINEIN_BREAK:
    CMPA #$03
    ORCC #$01                       ; BREAK: the carry set
    BEQ LINEIN_DONE
LINEIN_ENTER:
    CMPA #Ascii::CR
    BNE LINEIN_CHAR
LINEIN_END:
    CLRA                            ; the carry clear
LINEIN_DONE:
    PSHS CC
    JSR PRNTCR
    CLR ,X
    LDX #LINBUF
    PULS CC,PC
LINEIN_CHAR:
.if SPANISH
    NOP                             ; control codes too: the accented vowels
    NOP
    NOP
    NOP
    CMPA #$80
.else
    CMPA #$20
    BLO LINEIN_KEY                  ; other control characters
    CMPA #$7B
.endif
    BHS LINEIN_KEY
    CMPB #LBUFMX
    BHS LINEIN_KEY                  ; the line is full
    STA ,X+
    INCB
LINEIN_ECHO:
    JSR PUTCHR
    BRA LINEIN_KEY

;; Checks that the device in <DEVNUM> can be read: the screen, or the cassette when its file is open for
;; input. DragonDOS adds its files through the hook.
;;
;; Errors: ?NO ERROR when the cassette file is closed, ?FM ERROR when it is open for output
;; Calls: RVEC5
CHKIN:
    JSR RVEC5
    LDA DEVNUM
    BEQ CHKIN_DONE                  ; the screen
    INCA
    BNE CHKIN_MODE                  ; not the cassette: the printer cannot be read
    LDA FILSTA
    BNE CHKIN_OPEN
;; Raises ?NO ERROR: the file is not open.
NOTOPN:
    LDB #ERR_NO
    JMP ERROR
CHKIN_OPEN:
    DECA
    BEQ CHKIN_DONE                  ; open for input
CHKIN_MODE:
    JMP FMERR

;; Checks that the device in <DEVNUM> can be written: the screen, the printer, or the cassette when its file is
;; open for output.
;;
;; Errors: ?NO ERROR when the cassette file is closed, ?FM ERROR when it is open for input
;; Calls: RVEC6
CHKOUT:
    JSR RVEC6
    LDA DEVNUM
    INCA
    BNE CHKIN_DONE                  ; not the cassette
    LDA FILSTA
    BEQ NOTOPN
    DECA
    BEQ CHKIN_MODE                  ; open for input
CHKIN_DONE:
    RTS

;; Runs CLOSE: with no devices closes every file, and otherwise each device listed.
CLOSE:
    BEQ CLSALL
    JSR GETDEV                       ; the first device
CLOSE_NEXT:
    BSR CLSONE
    JSR GETCCH
    BEQ CLSONE_DONE
    JSR COMDEV                       ; a comma and the next device
    BRA CLOSE_NEXT

;; Closes every file: here, the cassette's.
;;
;; Calls: RVEC7
CLSALL:
    JSR RVEC7
CLSALL_CASSETTE:
    LDA #$FF                        ; the cassette
    STA DEVNUM
;; Closes the file on the device in <DEVNUM>, then sets <DEVNUM> to the screen. A cassette file open for output
;; writes what is left in its buffer, then the end of file block.
;;
;; Calls: RVEC8
CLSONE:
    JSR RVEC8
    LDA DEVNUM
    CLR DEVNUM
    INCA
    BNE CLSONE_DONE                 ; not the cassette
    LDA FILSTA
    CMPA #2
    BNE CLSONE_SHUT                 ; not open for output
    LDA CINCTR
    BEQ CLSONE_EOF                  ; nothing left in the buffer
    JSR WDATBK
CLSONE_EOF:
    LDB #$FF
    JSR WRBLK
CLSONE_SHUT:
    CLR FILSTA
CLSONE_DONE:
    RTS

;; Runs CSAVE: writes the program to the cassette as a header and then blocks of 255 bytes, or with ,A as text,
;; as LIST would show it.
CSAVE:
    CMPA #'M'
    LBEQ CSAVEM
    JSR GETNAM
    JSR GETCCH
    BEQ CSAVE_BINARY
    JSR SYNCOM                       ; ,A
    LDB #'A'
    JSR SYNCHR
    BNE CLSONE_DONE
    CLRA                            ; a BASIC program
    JSR WRHDRT                       ;   in text
    LDA #$FF
    STA DEVNUM
    CLRA
    JMP LIST                      ; LIST it to the cassette
CSAVE_BINARY:
    CLRA                            ; a BASIC program
    LDX ZERO                        ;   not in text, with no gaps
    JSR WRHDR
    CLR FILSTA
    INC BLKTYP                      ; data blocks from here
    JSR WRLDR_ENTRY
    LDX TXTTAB
CSAVE_BLOCK:
    STX CBUFAD
    LDA #255
    STA BLKLEN
    LDD VARTAB
    SUBD CBUFAD                     ; the bytes left
    BEQ CSAVE_END
    CMPD #255
    BHS CSAVE_SEND
    STB BLKLEN                      ; the last, shorter block
CSAVE_SEND:
    JSR SNDBLK
    BRA CSAVE_BLOCK
CSAVE_END:
    NEG BLKTYP                      ; $FF: the end of the file
    CLR BLKLEN
    JMP WRBLKE

;; Runs CLOAD and, with M, CLOADM: finds the named file on the cassette and loads a program, in binary or text,
;; in place of the one in memory.
CLOAD:
    CLR FILSTA
    CMPA #'M'
    LBEQ CLOADM
    LEAS 2,S                        ; not back to the interpreter: the load ends at the prompt
    JSR NAMEND
    JSR FINDFL                       ; find the file's header
    TST CASBUF+10
    BEQ CLOAD_BINARY                ; no gaps: a binary program
    LDA CASBUF+9
    BEQ CLOAD_MODE                  ; gaps but not text
    JSR ERASEP                       ; text: NEW, then read the file as typed lines
    LDA #$FF
    STA DEVNUM
    INC FILSTA                      ; open for input
    JSR RDDATA
    JMP MAINLP

;; Ends loading a program in text: closes the cassette file and prompts.
;;
;; Calls: RVEC13
LDEND:
    JSR RVEC13
    JSR CLSONE
    JMP OKPRMT
CLOAD_BINARY:
    LDA CASBUF+8
    BEQ CLOAD_PROGRAM               ; a BASIC program
CLOAD_MODE:
    JMP FMERR
CLOAD_PROGRAM:
    JSR ERASEP
    JSR CASON_ENTRY
    LDX TXTTAB
CLOAD_BLOCK:
    STX CBUFAD
    LDD CBUFAD
    INCA                            ; room for a block's 256 bytes?
    JSR CHKMEM
    JSR GETBLK
    BNE CLOAD_FAILED
    LDA BLKTYP
    BEQ CLOAD_FAILED                ; a header in the middle
    BPL CLOAD_BLOCK
    STX VARTAB                      ; the end of file block: the program ends here
    BSR CLOAD_MOTOR
    LDX #MSGOK-1
    JSR STROUT1
    JMP EDITLN_DONE
CLOAD_FAILED:
    JSR ERASEP
CLOAD_IO:
    JMP IOERR
CLOADM_OFFSET:
    LDX ZERO                        ; the offset
    JSR GETCCH
    BEQ CLOADM_HEADER
    JSR SYNCOM
    JSR GETADR
CLOADM_HEADER:
    LDA CASBUF+8
    CMPA #2
    BNE CLOAD_MODE                  ; not machine language
    LDD CASBUF+11
    LEAU D,X
    STU EXECJP
    LDD CASBUF+13
    LEAX D,X
    STX CBUFAD
    JSR CASON_ENTRY
CLOADM_BLOCK:
    JSR GETBLK
    BNE CLOAD_IO
    STX CBUFAD
    TST BLKTYP
    BEQ CLOAD_IO
    BPL CLOADM_BLOCK
CLOAD_MOTOR:
    JMP MOTOROFF_ENTRY

;; Runs EXEC: jumps to the address given, or to <EXECJP>, the last CLOADM's start, and keeps the address given.
EXEC:
    BEQ EXEC_GO
    JSR GETADR
    STX EXECJP
EXEC_GO:
    JMP [EXECJP]

;; Checks for BREAK, except when <DEVNUM> has the cassette.
;;
;; Calls: RVEC11
CHKBRK:
    JSR RVEC11
    LDA DEVNUM
    INCA
    BEQ GETNAM_DONE
    JMP ISCNTC

;; Moves the cursor for PRINT @ to the position the expression gives, 0-511.
;;
;; Errors: ?FC ERROR past 511
SETCUR:
    JSR NXTINT
    SUBD #511
    LBHI FCERR
    ADDD #VIDRAM+511
    STD CURPOS
    RTS

;; Runs the INKEY$ function: the key pressed since the last call, or the one the BREAK check saw, as a one-letter
;; string, or an empty string when none was.
INKEY:
    LDA IKEYIM
    BNE INKEY_KEY
    JSR KEYIN_ENTRY
INKEY_KEY:
    CLR IKEYIM
    STA FPA0+3
    LBNE CHRSTR
    STA STRDES
    JMP CHRSTR_DONE

;; Reads a cassette file's name, if one follows, into <CFNBUF>: its length, then the name padded with spaces to
;; eight characters.
GETNAM:
    LDX #CFNBUF
    CLR ,X+
    LDA #' '
GETNAM_BLANK:
    STA ,X+
    CMPX #CASBUF
    BNE GETNAM_BLANK
    JSR GETCCH
    BEQ GETNAM_DONE
    JSR FRMEVL
    JSR FRESTR                       ; B = its length, X = its text
    LDU #CFNBUF
    STB ,U+
    BEQ GETNAM_DONE
    .byte $8C                       ; CMPX #: skips the LDB below

;; Copies eight bytes from X to U.
MOVE8:
    LDB #8
;; Copies B bytes from X to U.
;;
;; In:   B = the count, X = from, U = to
;; Out:  X, U = just past the bytes
MOVEXU:
    LDA ,X+
    STA ,U+
    DECB
    BNE MOVEXU
GETNAM_DONE:
    RTS

;; Reads a comma, then a device number, as <GETDEV> does.
COMDEV:
    JSR SYNCOM
;; Reads a device number, with or without #, and makes it the device in <DEVNUM>.
;;
;; In:   A = the current character
GETDEV:
    CMPA #'#'
    BNE GETDEV_NUMBER
    JSR GETNCH
GETDEV_NUMBER:
    JSR FRMNUM
;; Makes the number in FPA0 the device in <DEVNUM>: -2 the printer, -1 the cassette, 0 the screen, or one
;; DragonDOS adds through the hook.
;;
;; Errors: ?DN ERROR for any other number
;; Calls: RVEC1
SETDEV:
    JSR INTCNV                      ; D = the number
    ROLB
    ADCA #0
    BNE DNERR                       ; not -128 to 127
    RORB
    STB DEVNUM
    JSR RVEC1
SETDEV_HOOKED:
    BEQ SETDEV_DONE
    BPL DNERR
    CMPB #$FE                       ; -2, the printer
    BLT DNERR
SETDEV_DONE:
    RTS

;; Reads a cassette file's name, which must end the statement.
NAMEND:
    BSR GETNAM
NAMEND_CHECK:
    JSR GETCCH
;; Raises ?SN ERROR unless the statement has ended.
;;
;; In:   zero = set at the statement's end, as <GETCCH> leaves it
ENDSTM:
    BEQ SETDEV_DONE
    JMP SNERR

;; Runs the EOF function: -1 when the cassette file being read has no characters left, else 0.
;;
;; Calls: RVEC14
EOF:
    JSR RVEC14
    LDA DEVNUM
    PSHS A
    BSR SETDEV
    JSR CHKIN
EOF_CHECK:
    CLRB
    LDA DEVNUM
    BEQ EOF_RESULT                  ; the screen never ends
    TST CINCTR
    BNE EOF_RESULT
    COMB
EOF_RESULT:
    PULS A
    STA DEVNUM
;; Returns B, sign extended, as the function's result.
;;
;; In:   B = the result
SGNB:
    SEX
    JMP GIVABF

;; Runs SKIPF: finds the named file, or the next, and reads past it.
SKIPF:
    BSR NAMEND
    BSR FINDFL
    JSR SKIPFL
    BNE IOERR
    RTS

;; Runs OPEN "I" or OPEN "O": opens the cassette for reading or writing a file of data in text. The screen and,
;; for output, the printer open too, with nothing to do.
;;
;; Calls: RVEC0
OPEN:
    JSR RVEC0
    JSR FRMEVL
    JSR FIRSTC                       ; the mode's first letter
    PSHS B
    BSR COMDEV
OPEN_NAME:
    JSR SYNCOM
    BSR NAMEND
    LDA DEVNUM
    CLR DEVNUM
    PULS B
    CMPB #'I'
    BEQ OPENIN
    CMPB #'O'
    BEQ OPENOUT
;; Raises ?FM ERROR: a file used in the wrong mode.
FMERR:
    LDB #ERR_FM
    .byte $8C                       ; CMPX #: skips the LDB below

;; Raises ?IO ERROR: the cassette could not be read.
IOERR:
    LDB #ERR_IO
    .byte $8C                       ; CMPX #: skips the LDB below

;; Raises ?AO ERROR: the file is already open.
AOERR:
    LDB #ERR_AO
    .byte $8C                       ; CMPX #: skips the LDB below

;; Raises ?DN ERROR: a device number out of range.
DNERR:
    LDB #ERR_DN
    JMP ERROR
OPENIN:
    INCA
    BMI FMERR                       ; the printer cannot be read
    BNE OPEN_DONE                   ; the screen
    BSR FINDFL
    LDA CASBUF+9
    ANDA CASBUF+10
    BEQ FMERR                       ; not text with gaps: not a data file
    INC FILSTA                      ; open for input
;; Reads the cassette file's next data block into the buffer, and sets the buffer's count and pointer.
;;
;; Errors: ?IO ERROR when the block cannot be read, or is a header
RDDATA:
    JSR RDBLK
    BNE IOERR
    TST BLKTYP
    BEQ IOERR
    BMI OPEN_DONE                   ; the end of the file: nothing left
    LDA BLKLEN
    BEQ RDDATA                      ; an empty block
RDDATA_COUNT:
    STA CINCTR
    BRA EMPTYB_PTR

;; Finds the named file's header on the cassette.
;;
;; Errors: ?AO ERROR when a file is already open, ?IO ERROR when the cassette cannot be read
FINDFL:
    TST FILSTA
    BNE AOERR
    BSR SEARCH
    BNE IOERR
;; Empties the cassette buffer.
EMPTYB:
    CLR CINCTR
EMPTYB_PTR:
    LDX #CASBUF
    STX CINPTR
OPEN_DONE:
    RTS
OPENOUT:
    INCA
    BNE OPEN_DONE                   ; the screen or the printer
    INCA                            ; a data file
;; Writes the header of a file in text with gaps, as <WRHDR> does.
;;
;; In:   A = the file's type
WRHDRT:
    LDX #$FFFF                      ; in text, with gaps between blocks
;; Writes a cassette file's header with the name in <CFNBUF>, opening the file for output.
;;
;; In:   A = the file's type: 0 a BASIC program, 1 data, 2 machine language
;;       X = the text flag in the high byte and the gap flag in the low
;; Errors: ?AO ERROR when a file is already open
WRHDR:
    TST FILSTA
    BNE AOERR
    LDU #CASBUF
    STU CBUFAD
    STA 8,U
    STX 9,U
    LDX #CFNBUF+1
    JSR MOVE8
    CLR BLKTYP                      ; a header
    LDA #15
    STA BLKLEN
    JSR WRLDBK
    LDA #2                          ; open for output
    STA FILSTA
    BRA EMPTYB

;; Searches the cassette for the header of the file named in <CFNBUF>, or for any file when no name was given.
;;
;; In direct mode the screen shows S while searching and each file's name as it passes, then F when the file
;; is found.
;;
;; Out:  zero = set when found, else <CSRERR> holds the error, or on a Dragon 32 zero for a block that is not a header
SEARCH:
    LDX #CASBUF
    STX CBUFAD
SEARCH_NEXT:
    LDA CURLIN
    INCA
    BNE SEARCH_HEADER               ; running a program: nothing shown
    JSR CLRSCN
    LDX CURPOS
    LDB #'S'
    STB ,X++
    STX CURPOS
SEARCH_HEADER:
    BSR RDBLK
    ORB BLKTYP
.if DRAGON = 32
    BNE SEARCH_DONE                 ; an error, or not a header
.else
    BNE SEARCH_HEADER               ; an error, or not a header: go on to the next block
.endif
    LDX #CASBUF
    LDU #CFNBUF+1
    LDB #8
    CLR ,-S                         ; the differences
SEARCH_COMPARE:
    LDA ,X+
    LDY CURLIN
    LEAY 1,Y
    BNE SEARCH_SHOWN
    CLR DEVNUM
    JSR PUTCHR                      ; show the name in direct mode
SEARCH_SHOWN:
    SUBA ,U+
    ORA ,S
    STA ,S
    DECB
    BNE SEARCH_COMPARE
    LDA ,S+
    BEQ SEARCH_FOUND
    TST -9,U                        ; any name given?
    BEQ SEARCH_FOUND
    BSR SKIPFL
    BNE SEARCH_DONE
    BRA SEARCH_NEXT
SEARCH_FOUND:
    LDA #'F'
    BSR SHOWIND
    CLRA
SEARCH_DONE:
    RTS

;; Reads past the rest of a cassette file, its blocks with or without gaps, to its end.
;;
;; Out:  zero = set at the end of the file, else <CSRERR> is nonzero
SKIPFL:
    TST CASBUF+10
    BNE SKIPFL_GAPS
    JSR CASON_ENTRY
SKIPFL_CONTINUOUS:
    BSR GETBLK
    BSR SKIPFL_CHECK
    BRA SKIPFL_CONTINUOUS
SKIPFL_GAPS:
    BSR RDBLK
    BSR SKIPFL_CHECK
    BRA SKIPFL_GAPS
SKIPFL_CHECK:
    BNE SKIPFL_END                  ; an error
    LDA BLKTYP
    NEGA
    BMI SHOWIND_DONE                ; a data block: read on
    DECA                            ; the end of the file: 0; a header: -1
SKIPFL_END:
    STA CSRERR
    LEAS 2,S                        ; out of the loop
    BRA RDBLK_END

;; Inverts the character at the top left of the screen, the cassette's activity indicator, in direct mode.
FLPIND:
    LDA VIDRAM
    EORA #$40
;; Shows a character at the top left of the screen in direct mode.
;;
;; In:   A = the character, as the screen stores it
SHOWIND:
    LDB CURLIN
    INCB
    BNE SHOWIND_DONE                ; a program is running
    STA VIDRAM
SHOWIND_DONE:
    RTS

;; Starts the motor, reads a block as <GETBLK> does, and stops the motor, for files with gaps between blocks.
;;
;; Out:  B = <CSRERR>, zero = set when the block was read
RDBLK:
    JSR CASON_ENTRY
    BSR GETBLK
RDBLK_END:
    JSR MOTOROFF_ENTRY
    LDB CSRERR
    RTS

;; Reads a cassette block into the buffer at <CBUFAD>: waits for the $3C sync byte, then reads the block's type,
;; length, data and checksum. The motor must already be running and the leader found.
;;
;; Out:  BLKTYP, BLKLEN = the block's type and length, X = just past its data
;;       zero = set when read, else <CSRERR> = 1 for a bad checksum or 2 when RAM did not hold a byte
GETBLK:
    ORCC #$50                       ; no interrupts while the cycles are timed
    BSR FLPIND
    LDX CBUFAD
    CLRA
GETBLK_SYNC:
    JSR RDBIT_ENTRY                 ; shift bits in until they make $3C
    RORA
    CMPA #$3C
    BNE GETBLK_SYNC
    JSR RDBYTE_ENTRY
    STA BLKTYP
    JSR RDBYTE_ENTRY
    STA BLKLEN
    ADDA BLKTYP
    STA CCKSUM
    LDA BLKLEN
    STA CSRERR                      ; counts the data bytes
    BEQ GETBLK_SUM
GETBLK_DATA:
    JSR RDBYTE_ENTRY
    STA ,X
    CMPA ,X+
    BNE GETBLK_MEMORY
    ADDA CCKSUM
    STA CCKSUM
    DEC CSRERR
    BNE GETBLK_DATA
GETBLK_SUM:
    JSR RDBYTE_ENTRY
    SUBA CCKSUM
    BEQ GETBLK_DONE
    LDA #1                          ; a bad checksum
    .byte $8C                       ; CMPX #: skips the LDA below
GETBLK_MEMORY:
    LDA #2                          ; the byte did not stay in RAM
GETBLK_DONE:
    STA CSRERR
    RTS

;; Runs MOTOR ON and MOTOR OFF.
MOTOR:
    TFR A,B
    JSR GETNCH
    CMPB #TK_OFF
    BEQ MOTOROFF
    CMPB #TK_ON
    JSR ENDSTM
    JMP MOTORON_ENTRY

;; Writes a leader and then a block, then stops the motor.
WRLDBK:
    JSR WRLDR_ENTRY
;; Writes a block, then stops the motor.
WRBLKE:
    BSR SNDBLK
;; Stops the cassette motor and lets interrupts in again.
MOTOROFF:
    JMP MOTOROFF_ENTRY

;; Writes a cassette block from the buffer at <CBUFAD>: $55, the $3C sync byte, the block's type and length, its
;; data, its checksum and $55 again.
;;
;; In:   BLKTYP, BLKLEN = the block's type and length
SNDBLK:
    ORCC #$50
    LDB BLKLEN
    STB CSRERR
    LDA BLKLEN
    BEQ SNDBLK_HEADER
    LDX CBUFAD
SNDBLK_SUM:
    ADDA ,X+
    DECB
    BNE SNDBLK_SUM
SNDBLK_HEADER:
    ADDA BLKTYP
    STA CCKSUM                      ; the checksum: type, length and data
    LDX CBUFAD
    BSR SND55
    LDA #$3C
    BSR SNDBYT
    LDA BLKTYP
    BSR SNDBYT
    LDA BLKLEN
    BSR SNDBYT
    TSTA
    BEQ SNDBLK_END
SNDBLK_DATA:
    LDA ,X+
    BSR SNDBYT
    DEC CSRERR
    BNE SNDBLK_DATA
SNDBLK_END:
    LDA CCKSUM
    BSR SNDBYT
;; Writes a $55 byte to the cassette.
SND55:
    LDA #$55
SNDBYT:
    JMP SNDBYTE_ENTRY

;; Runs SET(x,y,c): lights a graphics block on the text screen, in color c (1-8), or with c = 0 in the color the
;; character cell already has.
;;
;; Errors: ?FC ERROR for a color past 8 (?SN ERROR in the 200-E's 32K mode: see <GETB1>)
.if SPANISH & RAM64K
SET:
    BSR GRPAREN
    PSHS X
    .byte $BD, $CE                  ; the rest of this was lost to a copy of TEXTSCREEN's end, so SET fails here
    ORA CHRSET
    JMP SETVDG
    BHI GRCELL_RANGE
.else
;; Inherit:
SET:
    BSR GRPAREN                     ; X = the cell, GRBLOK = the block's bit
    PSHS X
    JSR COMBYT                       ; B = the color
    PULS X
    CMPB #8
    BHI GRCELL_RANGE
.endif
    DECB
    BMI SET_KEEP
    LDA #$10
    MUL                             ; the color in bits 4-6
    BRA SET_COLOR
SET_KEEP:
    LDB ,X
    BPL SET_GREEN                   ; not graphics: green, color 1
    ANDB #$70                       ; the cell's color
    .byte $21                       ; BRN: skips the CLRB below
SET_GREEN:
    CLRB
SET_COLOR:
    PSHS B
    BSR CKRPAR
    LDA ,X
    BMI SET_PIXELS
    CLRA                            ; text: start with no blocks lit
SET_PIXELS:
    ANDA #$0F
    ORA GRBLOK
    ORA ,S+
;; Stores a graphics character, with bit 7 set, in its screen cell.
;;
;; In:   A = the character, X = the cell
SETGR:
    ORA #$80
    STA ,X
    RTS

;; Runs RESET(x,y): turns off a graphics block on the text screen, making the cell an empty graphics character
;; if it held text.
RESET:
    BSR GRPAREN
    BSR CKRPAR
    CLRA
    LDB ,X
    BPL SETGR                       ; text: an empty block
    COM GRBLOK
    ANDB GRBLOK
    STB ,X
    RTS

;; Reads (x,y, as SET and RESET start, and finds the graphics block, as <GRCELL> does.
GRPAREN:
    JSR SYNLPR
;; Reads x,y and finds the graphics block on the text screen: 64 by 32 blocks, four to a character cell.
;;
;; Out:  X = the cell, GRBLOK = the block's bit in it: 8 top left, 4 top right, 2 bottom left, 1 bottom right
;; Errors: ?FC ERROR for x past 63 or y past 31 (?SN ERROR on the 200-E: see <GETB1>)
GRCELL:
    JSR GETBYT
    CMPB #63
    BHI GRCELL_RANGE
    PSHS B
    JSR COMBYT
    CMPB #31
GRCELL_RANGE:
    BHI FCERR1
    PSHS B
    LSRB                            ; the cell's row
    LDA #32
    MUL
    LDX #VIDRAM
    LEAX D,X
    LDB 1,S
    LSRB                            ; the cell's column
    ABX
    PULS A,B
    ANDA #1                         ; the block within the cell: y's low bit
    RORB                            ;   and x's
    ROLA
    LDB #$10
GRCELL_BIT:
    LSRB
    DECA
    BPL GRCELL_BIT
    STB GRBLOK
    RTS

;; Runs the POINT(x,y) function: -1 when the cell holds text, 0 when the block is off, and its color (1-8) when on.
POINT:
    BSR GRCELL
    LDB #$FF
    LDA ,X
    BPL POINT_RESULT                ; text
    ANDA GRBLOK
    BEQ POINT_LIT                   ; off: 0
    LDB ,X
    LSRB
    LSRB
    LSRB
    LSRB
    ANDB #7                         ; the color, less one
POINT_LIT:
    INCB
POINT_RESULT:
    JSR SGNB
;; Checks for ), as <SYNRPR> does.
CKRPAR:
    JMP SYNRPR

;; Runs CLS: clears the screen to spaces, or to graphics blocks of color 0-8. A color past 8 shows a message, or on the
;; 200-E changes the character set.
;;
;; Calls: RVEC22
CLS:
    JSR RVEC22
CLS_HOOKED:
    BEQ CLRSCN
    JSR GETBYT
    CMPB #8
    BHI CLS_MSFT
    TSTB
    BEQ CLS_FILL                    ; 0: black
    DECB
    LDA #$10
    MUL
    ORB #$0F                        ; all four blocks lit in the color
CLS_FILL:
    ORB #$80
    .byte $8C                       ; CMPX #: skips the LDB below

;; Clears the screen to spaces and puts the cursor at the top left.
;;
;; Out:  X = the end of the screen plus one
CLRSCN:
    LDB #$60
    LDX #VIDRAM
;; Fills the screen from X to its end, and puts the cursor at X.
;;
;; In:   B = the character, X = where to start
SCRFIL:
    STX CURPOS
SCRFIL_LOOP:
    STB ,X+
    CMPX #VIDRAM+511
    BLS SCRFIL_LOOP
    RTS
.if SPANISH
CLS_MSFT:
    LDA CHRSET
    BNE @other
    LDA #4
@other:
    ADDA #$1C
    STA CURBLK                      ; the cursor's block in the other set: $20 or $2C
    JMP SWAPSET
.if RAM64K
    .byte $12                       ; unused
.else
    .byte $5E                       ; unused
.endif

;; Reads a comma, then a byte.
COMB1:
    JSR SYNCOM
;; Reads a byte.
;;
;; <GRCELL> still branches here for ?FC ERROR, which is gone, so a block off the screen reads another number instead,
;; and the comma or parenthesis there gives ?SN ERROR.
;;
;; Out:  B = the byte
GETB1:
FCERR1:
.if RAM64K
    JSR GETBYT                      ; a mistake: it goes on into SOUND, which looks for more numbers until an error
.else
    JMP GETBYT
.endif

;; Runs SOUND tone,duration: plays a stepped wave through the DAC, its pitch rising with the tone, for the duration
;; in fours of the video's fields. A zero is allowed for either.
SOUND:
    BSR GETB1
    STB SNDTON
    BSR COMB1
.else
CLS_MSFT:
    BSR CLRSCN
    LDX #MSFT-1
    JMP STROUT1

;; Reads a comma, then a byte from 1 to 255, as <GETB1> does.
COMB1:
    JSR SYNCOM
;; Reads a byte from 1 to 255.
;;
;; Out:  B = the byte
;; Errors: ?FC ERROR for 0
GETB1:
    JSR GETBYT
    TSTB
    BNE SNDON_DONE
;; Raises ?FC ERROR.
FCERR1:
    JMP FCERR

;; Runs SOUND tone,duration: plays a stepped wave through the DAC, its pitch rising with the tone (1-255), for
;; the duration in fours of the video's fields, which the field sync interrupt counts down.
SOUND:
    BSR GETB1
    STB SNDTON
    BSR COMB1
.endif
SOUND_DURATION:
    LDA #4
    MUL                             ; the duration in fields
    STD SNDDUR
    LDA PIA0+3
    ORA #$01                        ; let the field sync interrupt in, to count the duration
    STA PIA0+3
.if DRAGON = 32
    CLR ARYDIS
.else
    NOP
    CLRB
.endif
    BSR SELMUX                      ; B's low two bits are 0: the DAC to the sound output
    BSR SNDON
SOUND_CYCLE:
    BSR SNDHI
    LDA #$FC
    BSR SNDOUT
    BSR SNDHI
    LDA #$00
    BSR SNDOUT
    LDX SNDDUR
    BNE SOUND_CYCLE
;; Turns the sound output off.
SNDOFF:
    CLRA
    .byte $8C                       ; CMPX #: skips the LDA below

;; Turns the sound output on: PIA 1's CB2 high.
SNDON:
    LDA #$08
    STA ,-S
    LDA PIA1+3
    ANDA #$F7
    ORA ,S+
    STA PIA1+3
SNDON_DONE:
    RTS

;; Sends the DAC's middle value, then waits, as <SNDOUT> does.
SNDHI:
    LDA #DACMID
;; Sends a value to the DAC, then waits a quarter of the tone's cycle.
;;
;; In:   A = the value
SNDOUT:
    STA PIA1
    LDA SNDTON
SNDOUT_WAIT:
    INCA
    BNE SNDOUT_WAIT
    RTS

;; Runs AUDIO ON and AUDIO OFF: plays the cassette's input through the sound output, or stops it.
AUDIO:
    TFR A,B
    JSR GETNCH
    CMPB #TK_OFF
    BEQ SNDOFF
    SUBB #TK_ON
    JSR ENDSTM
    INCB                            ; 1: the cassette
AUDIO_SELECT:
    BSR SELMUX
    BRA SNDON

;; Selects the analog multiplexer's input, which the joystick comparator and the sound output take: 0 the DAC,
;; 1 the cassette, 2 the cartridge, 3 none, or the joystick axis to read.
;;
;; In:   B = the input: bit 0 goes to PIA 0's CA2, bit 1 to its CB2
;; Uses: A, B, U
SELMUX:
    LDU #PIA0+1
    BSR SELMUX_BIT
SELMUX_BIT:
    LDA ,U
    ANDA #$F7
    ASRB
    BCC SELMUX_STORE
    ORA #$08
SELMUX_STORE:
    STA ,U++
    RTS
BIRQSV_SOUND:
    LDX >SNDDUR
    BEQ BIRQSV_DONE
    LEAX -1,X
    STX >SNDDUR
BIRQSV_DONE:
    RTI

;; Runs the JOYSTK(n) function: a joystick axis, 0-63. JOYSTK(0) reads all four; the others give what that read
;; found: 0 and 1 the right joystick's horizontal and vertical, 2 and 3 the left's.
;;
;; Errors: ?FC ERROR past 3
JOYSTK:
    JSR BYTCHK
    CMPB #3
    LBHI FCERR
    TSTB
    BNE JOYSTK_READ
    JSR GETJOY_ENTRY
JOYSTK_READ:
    LDX #POTVAL
    LDB FPA0+3
    LDB B,X
    JMP GIVB

;; The end of <GETNCH> and <GETCCH>: sets the flags for the character, skipping spaces.
;;
;; In:   A = the character
;; Out:  carry = set for a digit, zero = set at the end of a statement: a zero or a colon
BROMHK:
    CMPA #':'
    BHS BROMHK_DONE                 ; a colon or past it: zero set for a colon, carry clear
    CMPA #' '
    BNE BROMHK_DIGIT
    JMP GETNCH                      ; skip the space
BROMHK_DIGIT:
    SUBA #'0'
    SUBA #$D0                       ; carry set for '0'-'9', A unchanged
BROMHK_DONE:
    RTS
.if RAM64K = 0
.if DRAGON = 32
    .repeat 7
    RTS                             ; unused
    .endrepeat
    JMP ,Y                          ; unused
    RTS
    RTS
.elseif SPANISH
    .byte 0                         ; unused

;; The vowels an accent goes on.
VOWELS:
    .byte "aeiou"
    .byte 0                         ; unused
.else
    .res 7, 0                       ; unused
.endif

;; Sets up the PIAs and the SAM as at power on, and the Dragon 64's serial port, then goes on at Y.
;;
;; The Dragon 32 also gives the SAM the RAM's size: 64K chips when bit 2 of PIA 1's port B reads low, and otherwise
;; 16K chips, in one or two banks.
;;
;; In:   Y = where to go next
;; Out:  DP = 0
HWINIT:
    LDD #$0034
    LDX #PIA0
    STA 1,X                         ; the control registers: reach the direction registers
    STA 3,X
    STA ,X                          ; port A, the rows, all inputs
    COMA
    STA 2,X                         ; port B, the columns and the printer's data, all outputs
    STB 1,X                         ; both control registers: data registers, interrupts off
    STB 3,X
    LDX #PIA1
    CLR 1,X
    CLR 3,X
    DECA                            ; A = $FE
    STA ,X                          ; port A: bit 0, the cassette, in; the DAC and the printer's strobe out
    LDA #$F8
    STA 2,X                         ; port B: bits 0-2 in, the VDG's mode bits out
    STB 1,X
    STB 3,X
    CLR ,X
    CLR 2,X                         ; the VDG in its text mode
.if DRAGON = 32
    LDA 2,X                         ; the RAM's size, in bit 2
.else
    LDD #$0A98                      ; no parity or interrupts, DTR off; 2 stop bits, 8 data bits and 1200 baud
    STD ACIACMD
    LDA SERACIA                        ; drop anything received
.endif
    LDX #SAMREG
    LDB #16                         ; clear all sixteen of the SAM's bits
@sam:
    STA ,X++
    DECB
    BNE @sam
    STB SAMREG+9                    ; set display offset bit 1: the text screen at $0400
.if DRAGON = 32
    BITA #$04
    BEQ @small
    STB SAMREG+27                   ; 16K chips: set M0
    BRA HWINIT_DP
@small:
    STB SAMREG+29                   ; 64K chips: set M1
HWINIT_DP:
.else
    STB SAMREG+29                   ; 64K chips: set M1
    BRA HWINIT_DP

;; EXEC 48000: moves BASIC to the top 16K of RAM, on a Dragon 64.
;;
;; The number is a fixed address, so the code before this ends where it does.
;; See: <GO64K>
EXEC64K:
    .assert * = 48000, "EXEC 48000 starts the 64K mode."
    JMP GO64K
HWINIT_DP:
    CLRB
.endif
    TFR B,DP
    TFR Y,PC

;; Copies the starting values of the RAM that the hardware's routines use: the direct page's from <BLKCNT> to
;; <LPTWID>, and page 1's from <LPTAUTO>.
SWINIT:
    LDX #HWIMAG
    LDU #BLKCNT
    LDB #13
    BSR MOVEXB
.if DRAGON = 32
    LDU #LPTAUTO
.else
    JSR LPTINIT                     ; the printer port and its delay, then U = LPTAUTO
.endif
    LDB #9
;; Copies B bytes from X to U.
MOVEXB:
    LDA ,X+
    STA ,U+
    DECB
    BNE MOVEXB
    RTS

;; What <SWINIT> copies: 13 bytes for the direct page, then 9 for page 1.
HWIMAG:
    .byte 50                        ; BLKCNT
.if DRAGON = 32
    .dbyt 128                       ; SYNCLN
.else
    .dbyt 256                       ; SYNCLN
.endif
    .byte 18                        ; CMPMID
    .byte 10                        ; CMP1
    .byte 18                        ; CMP0
    .dbyt $DA5C                     ; MOTDLY: about half a second
    .dbyt $045E                     ; KEYDLY
    .byte 16                        ; LPTCFW
    .byte 116                       ; LPTLCF
    .byte 132                       ; LPTWID
    .byte $FF                       ; LPTAUTO: the printer goes to a new line by itself at the end of one
    .byte $FF                       ; CASFLG: upper case
.if DRAGON = 32
    .byte 1, Ascii::CR, Ascii::LF, ' ', 'D', 'N', 'S'
.else
    .byte 1, Ascii::CR, Ascii::LF, 0, 0, 0, 0
.endif

.endif

;; Blinks the cursor: every fiftieth call inverts it, or in the 64K mode changes a block's color, or on the 200-E shows
;; a block and the character in turn. Then it waits a moment.
;;
;; Uses: A, X
BLINK:
    DEC BLKCNT
    BNE BLINK_WAIT
    LDA #50
    STA BLKCNT
    LDX CURPOS
.if SPANISH & RAM64K
    .repeat 5
    NOP
    .endrepeat
    JSR CURSWAP
    NOP
    NOP
.elseif SPANISH
    JSR CURSWAP
    NOP
.elseif RAM64K = 0
    LDA ,X
    EORA #$40                       ; normal to inverse, or back
.else
    LDA ,X
    CMPA #$AF                       ; a blue block, or else
    BEQ @flip
    LDA #$8F                        ;   a green one
@flip:
    EORA #$20                       ; to the other
.endif
    STA ,X
BLINK_WAIT:
.if SPANISH & (RAM64K = 0)
    LDX #$0380
.else
    LDX #$045E
.endif
;; Waits while X counts down to zero.
;;
;; In:   X = the count
WAITX:
    LEAX -1,X
    BNE WAITX
    RTS

;; Reads the keyboard's rows with the joystick comparator's bit set, and SHIFT's row set too when its column is
;; strobed, so SHIFT never counts as a key.
;;
;; Out:  B = the rows, a 0 bit for each key down
KEYRD:
    LDB PIA0
    ORB #$80
    TST PIA0+2
    BMI KEYRD_DONE                  ; SHIFT's column not strobed
    ORB #$40
KEYRD_DONE:
    RTS

;; Tests the SHIFT key.
;;
;; Out:  B = zero when SHIFT is down, else $40
SHIFTQ:
    LDB #$7F                        ; strobe SHIFT's column
    STB PIA0+2
    LDB PIA0
    ANDB #$40                       ; SHIFT's row
    RTS

;; Scans the keyboard for a key newly pressed, debounces it and turns it into ASCII.
;;
;; Every column is strobed at once first, so a scan with nothing changed ends there. Then each column is strobed in
;; turn and its rows compared with what <KEYBUF> held, so only a key that has just gone down counts. The key's
;; number, eight for each row plus the column, gives a digit or a letter directly, and the other keys through
;; <CONTAB>. SHIFT-0, or SHIFT-ENTER on the 200-E, toggles <CASFLG> instead of returning a key. The key must still be
;; down after <KEYDLY>'s delay.
;;
;; Out:  A = the key, or zero, zero = set when none
KEYIN:
    PSHS B,X
    BSR KEYIN_SCAN
.if DRAGON = 32
    TSTA
    PULS B,X,PC
.else
    JMP KEYRPT                      ; repeats a key held down, in the 64K mode and on the 200-E
.endif
KEYIN_SCAN:
    LEAS -2,S                       ; 0,S the column, 1,S its rows
    LDX #KEYROW
    CLR PIA0+2                      ; strobe every column
    LDB PIA0
    ORB #$80
    CMPB ,X
    BEQ KEYIN_NONE                  ; the same keys as the last scan
    TFR B,A
    COM PIA0+2                      ; no column strobed: only a joystick button reads low
    BSR KEYRD
    CMPB #$FF
    BNE KEYIN_NONE                  ; a button is down
    STA ,X+
    CLR ,S
    LDB #$FE                        ; the first column
    STB PIA0+2
KEYIN_COLUMN:
    BSR KEYRD
    STB 1,S
    EORB ,X                         ; the rows that changed
    ANDB ,X                         ;   and are down now
    LDA 1,S
    STA ,X+
    TSTB
    BNE KEYIN_FOUND
    INC ,S
    COMA                            ; the carry set
    ROL PIA0+2                      ; strobe the next column
    BCS KEYIN_COLUMN
    BRA KEYIN_NONE                  ; all eight done
KEYIN_FOUND:
    LDX KEYDLY
    BSR WAITX
    EXG A,B
    BSR KEYRD
    CMPB 1,S                        ; is the key still down?
    EXG A,B
    BNE KEYIN_NONE
    LDA ,S
    SUBA #8
KEYIN_ROW:
    ADDA #8                         ; eight for each row, plus the column: the key's number, 0-50
    LSRB
    BCC KEYIN_ROW
    TSTA
    BEQ KEYIN_CONTROL               ; 0
.if SPANISH
    CMPA #11
    BLS KEYIN_NUMBER                ; 1 to 9, : and the N with a tilde
.else
    CMPA #12
    BLO KEYIN_DIGIT                 ; 1 to 9, : and ;
.endif
    CMPA #17
    BLO KEYIN_PUNCTUATION           ; , - . / and @, or ; on the 200-E
    CMPA #42
    BHI KEYIN_LAST                  ; the arrows, the space bar, ENTER, CLEAR and BREAK
    ADDA #$30                       ; A to Z, keys 17 to 42
KEYIN_LETTER:
    BSR SHIFTQ
    BEQ KEYIN_CASE                  ; SHIFT down: upper case
    TST CASFLG
    BNE KEYIN_CASE
    ORA #$20
    BRA KEYIN_CASE
KEYIN_DIGIT:
    ADDA #'0'
.if SPANISH
    JSR SHIFTQ
.else
    LBSR SHIFTQ
.endif
    BNE KEYIN_CASE
    SUBA #$10                       ; shifted: ! to +
KEYIN_CASE:
    CMPA #$12                       ; SHIFT-0, or SHIFT-ENTER on the 200-E?
    BNE KEYIN_EXIT
    COM CASFLG
KEYIN_NONE:
    CLRA
KEYIN_EXIT:
.if SPANISH
    BEQ KEYIN_DONE
    LDB ACCKEY                      ; after an accent, a vowel gets it
    LDX #VOWELS-1
    CMPB #$67
    LBEQ ACCENTED
    CMPA #$27                       ; ' is the accent: wait for the vowel
    BNE KEYIN_DONE
    LDA #$67
    STA ACCKEY
    CLRA
KEYIN_DONE:
.endif
    PULS X,PC
KEYIN_LAST:
    SUBA #26
KEYIN_PUNCTUATION:
    SUBA #11
KEYIN_CONTROL:
    ASLA                            ; two entries a key: unshifted, then shifted
.if SPANISH
    JSR SHIFTQ
.else
    LBSR SHIFTQ
.endif
    BNE KEYIN_TABLE
    INCA
KEYIN_TABLE:
    LDX #CONTAB
    LDA A,X
    BRA KEYIN_CASE
.if SPANISH
KEYIN_NUMBER:
    BNE KEYIN_DIGIT
    ADDA #$51                       ; the N with a tilde: $5C, or $7C for lower case
    BRA KEYIN_LETTER
.else

;; The codes of the keys whose shifted codes follow no pattern, unshifted and then shifted.
CONTAB:
    .byte "0", $12                  ; 0, shifted for the case toggle
    .byte ",<"
    .byte "-="
    .byte ".>"
    .byte "/?"
    .byte $40, $13                  ; @, shifted Control-S
    .byte $5E, $5F                  ; up arrow, shifted _
    .byte $0A, $5B                  ; down arrow, shifted [
    .byte $08, $15                  ; left arrow (backspace), shifted Control-U
    .byte $09, $5D                  ; right arrow, shifted ]
    .byte $20, $20                  ; space bar
    .byte Ascii::CR, Ascii::CR      ; ENTER
    .byte $0C, $5C                  ; CLEAR, shifted \
    .byte $03, $03                  ; BREAK
.endif

;; Blanks the screen from X to the start of the next line.
;;
;; In:   X = where to start
;; Out:  X = the next line's start
BLANKLN:
    LDA #$60
    STA ,X+
    TFR X,D
    ANDB #$1F
    BNE BLANKLN
    RTS

;; Writes a character to the screen at the cursor and scrolls when the cursor passes the bottom.
;;
;; Backspace erases the character before the cursor, a carriage return blanks the rest of the line, and other
;; control characters are ignored, or on the 200-E shown, as its accented vowels. Text is
;; stored as the VDG shows it: $40-$5F upper case, $60-$7F punctuation and digits, and lower case as inverse upper case.
;; Graphics characters, with bit 7 set, are stored as they are.
;;
;; In:   A = the character
SCRCHR:
    PSHS A,B,X
SCRCHR_SAVED:
    LDX CURPOS
    CMPA #$08
    BNE SCRCHR_ENTER
    CMPX #VIDRAM
    BEQ SCRCHR_DONE                 ; nothing before the top left
    LDA #$60
    STA ,-X
    BRA SCRCHR_CURSOR
SCRCHR_ENTER:
    CMPA #Ascii::CR
    BNE SCRCHR_TEXT
    BSR BLANKLN
    BRA SCRCHR_CURSOR
SCRCHR_TEXT:
.if SPANISH
    TSTA
    BMI SCRCHR_STORE                ; graphics
    CMPA #$60
    BHS SCRCHR_FLIP                 ; lower case
    CMPA #$20
    BLO SCRCHR_ACCENT               ; the accented vowels, which stay codes $36 to $3A
    ADDA #$A0
SCRCHR_ACCENT:
    ADDA #$C0
SCRCHR_FLIP:
    ANDA #$7F
    EORA #$60
.else
    CMPA #$20
    BLO SCRCHR_DONE
    TSTA
    BMI SCRCHR_STORE                ; graphics
    CMPA #$40
    BLO SCRCHR_FLIP                 ; digits and punctuation
    CMPA #$60
    BLO SCRCHR_STORE                ; upper case
    ANDA #$DF                       ; lower case: inverse upper case
SCRCHR_FLIP:
    EORA #$40
.endif
SCRCHR_STORE:
    STA ,X+
SCRCHR_CURSOR:
    STX CURPOS
    CMPX #VIDRAM+511
    BLS SCRCHR_DONE
    LDX #VIDRAM                     ; past the bottom: move every line up one
SCRCHR_SCROLL:
    LDD 32,X
    STD ,X++
    CMPX #VIDRAM+480
    BLO SCRCHR_SCROLL
    STX CURPOS
    BSR BLANKLN                     ; blank the bottom line, the cursor at its start
SCRCHR_DONE:
    PULS A,B,X,PC

;; Sends a byte to the printer, once it is not busy: the parallel port, or on a Dragon 64 the serial port when
;; <LPTPORT> says so.
;;
;; The parallel port shares its data lines with the keyboard's columns. The printer's busy line is bit 0 of PIA 1's
;; port B, and a pulse of bit 1 of its port A strobes the byte in.
;;
;; In:   A = the byte
LPTSND:
    PSHS B
.if DRAGON = 32
LPTSND_BUSY:
    LDB PIA1+2
    RORB
    BCS LPTSND_BUSY
.else
    TST LPTPORT
    JMP LPTSND64
.endif
LPTSND_READY:
    STA PIA0+2
    LDB #$02                        ; the strobe
    STB PIA1
    CLR PIA1
    PULS B,PC

;; Sends the printer's end of line, the <LPTEOLN> bytes, and on a Dragon 64 waits <LPTDLY>.
;;
;; Uses: A, B, X
LPTNL:
    LDX #LPTEOLN
    LDB ,X+
LPTNL_BYTE:
.if RAM64K = 0
    TSTB
.endif
    BEQ LPTNL_DONE
    LDA ,X+
    BSR LPTSND
.if DRAGON = 32
    DECB
    BRA LPTNL_BYTE
.else
    JMP LPTNL_NEXT
.endif
LPTNL_DONE:
    RTS

;; Prints a character, counting its column: a carriage return or a full line (<LPTWID>) ends the line. After a full line
;; nothing is sent when the printer goes to a new line by itself (<LPTAUTO>).
;;
;; In:   A = the character
PRINTR:
    PSHS A,B,X
    CMPA #Ascii::CR
    BEQ PRINTR_CR
    CMPA #' '
    BLO PRINTR_CONTROL
    INC LPTPOS
PRINTR_CONTROL:
    BSR LPTSND
    LDB LPTPOS
    CMPB LPTWID
    BLO PRINTR_DONE
    TST LPTAUTO
    BNE PRINTR_FULL                 ; the printer goes to the new line itself
PRINTR_CR:
    TST LPTPOS
    BNE PRINTR_NEWLINE
    LDA #' '                        ; an empty line: a space, as some printers ignore a bare carriage return
    BSR LPTSND
PRINTR_NEWLINE:
    BSR LPTNL
PRINTR_FULL:
    CLR LPTPOS
PRINTR_DONE:
    PULS A,B,X,PC

;; Selects the analog multiplexer's input, as <SELMUX> does.
;;
;; In:   B = the input: bit 0 goes to PIA 0's CA2, bit 1 to its CB2
;; Uses: A, B, U
HWMUX:
    LDU #PIA0+1
    BSR HWMUX_BIT
HWMUX_BIT:
    LDA ,U
    ANDA #$F7
    RORB
    BCC HWMUX_STORE
    ORA #$08
HWMUX_STORE:
    STA ,U++
    RTS

;; Reads the four joystick axes into <POTVAL>: for each, a six-bit search with the DAC against the
;; comparator, repeated up to ten times until it gives what the last call did.
GETJOY:
    LEAS -3,S                       ; 0,S the search's step, 1,S the tries left, 2,S the axis
    LDX #POTVAL+4
    LDB #3                          ; the axis, 3 down to 0
GETJOY_STICK:
    LDA #10                         ; the tries left
    STD 1,S
    BSR HWMUX
GETJOY_TRY:
    LDD #$4080                      ; A, the bit being found; B, the trial value, halfway
GETJOY_BIT:
    STA ,S                          ; the step: half the current difference
    STB PIA1
    TST PIA0
    BMI GETJOY_HIGH                 ; the joystick is above the DAC
    SUBB ,S
    BRA GETJOY_HALVE
GETJOY_HIGH:
    ADDB ,S
GETJOY_HALVE:
    LSRA
    CMPA #$01
    BNE GETJOY_BIT
    LSRB                            ; the six bits, down from the DAC's 2-7
    LSRB
    CMPB -1,X                       ; the same as the last call's?
    BEQ GETJOY_SAVE
    DEC 1,S
    BNE GETJOY_TRY
GETJOY_SAVE:
    STB ,-X
    LDB 2,S
    DECB
    BPL GETJOY_STICK
    PULS A,X,PC

;; Samples the cassette input, counting the sample in <CPERTM>.
;;
;; Out:  carry = the input
CASIN:
    INC CPERTM
    LDB PIA1
    RORB
    RTS

;; Times one cycle of the cassette signal, starting on the transition <CBTPHA> chose when the leader was found.
;;
;; Out:  CPERTM = the cycle's length
RDCYC:
    CLR CPERTM
    TST CBTPHA
    BNE WAITHI2
;; Waits for the cassette input to go low, then high, counting in <CPERTM>.
WAITLO:
    BSR WAITLO2
;; Waits for the cassette input to go high, counting in <CPERTM>.
WAITHI:
    BSR CASIN
    BCC WAITHI
    RTS

;; Waits for the cassette input to go high, then low, counting in <CPERTM>.
WAITHI2:
    BSR WAITHI
;; Waits for the cassette input to go low, counting in <CPERTM>.
WAITLO2:
    BSR CASIN
    BCS WAITLO2
    RTS

;; Reads a bit from the cassette: a cycle shorter than <CMPMID> is a 1 (2400 Hz), a longer one a 0 (1200 Hz).
;;
;; Out:  carry = the bit
RDBIT:
    BSR RDCYC
    LDB CPERTM
    DECB
    CMPB CMPMID
    RTS

;; Reads a byte from the cassette, low bit first.
;;
;; Out:  A = the byte
RDBYTE:
    LDA #8
    STA CPULWD
RDBYTE_BIT:
    BSR RDBIT
    RORA
    DEC CPULWD
    BNE RDBYTE_BIT
    RTS

;; Times the cassette input until it goes low, then compares the time with the 1200 and 2400 Hz limits.
;;
;; The flags are left from comparing the time with <CMP1>: a branch on higher finds a time too long for 2400 Hz,
;; and one on lower a time short enough for it. A time too long even for 1200 Hz clears <CPULWD>,
;; which leaves the flags for neither.
;;
;; Out:  B = the time, carry = set when short enough for 2400 Hz
PERLO:
    CLR CPERTM
    BSR WAITLO2
    BRA PERCMP

;; Times the cassette input until it goes high, as <PERLO> does.
PERHI:
    CLR CPERTM
    BSR WAITHI
PERCMP:
    LDB CPERTM
    CMPB CMP0
    BHI PERCMP_DROPOUT              ; too long even for 1200 Hz: start the count again
    CMPB <CMP1
    RTS
PERCMP_DROPOUT:
    CLR CPULWD
    RTS

;; Starts the cassette motor and waits <MOTDLY> for it to come up to speed.
MOTORGO:
    LDA PIA1+1
    ORA #$08                        ; CA2 high: the motor's relay
    STA PIA1+1
    LDX MOTDLY
    LBRA WAITX

;; Stops the cassette motor and lets interrupts in again.
MOTORSTOP:
    LDA PIA1+1
    ANDA #$F7                       ; CA2 low
    STA PIA1+1
    ANDCC #$AF
    RTS

;; Starts the cassette motor and finds a leader: 96 pairs of cycles in a row, one of 1200 Hz and one of 2400, as a
;; leader's $55 bytes make. The transition they were timed from, high to low or low to high, goes in <CBTPHA>
;; for <RDCYC>.
CASON:
    ORCC #$50
    BSR MOTORGO
    CLR CPULWD                      ; counts the pattern found so far
CASON_RISE:
    BSR WAITLO
CASON_FALL:
    BSR PERLO
    BHI CASON_FALL_LONG             ; a 1200 Hz half cycle
CASON_RISE_SHORT:
    BSR PERHI
    BLO CASON_FALL_SHORT            ; two 2400 Hz half cycles together
    INC CPULWD                      ; one more pair found of cycles that start on a falling edge
    LDA CPULWD
    CMPA #96
    BRA CASON_COUNT
CASON_FALL_LONG:
    BSR PERHI
    BHI CASON_FALL                  ; two 1200 Hz half cycles together
CASON_FALL_SHORT:
    BSR PERLO
    BLO CASON_RISE_SHORT
    DEC CPULWD                      ; one more pair found of cycles that start on a rising edge
    LDA CPULWD
    ADDA #96
CASON_COUNT:
    BNE CASON_RISE
    STA CBTPHA                      ; 0 for the rising edge, 96 for the falling
    RTS

;; Writes a byte to the cassette, low bit first: a 0 as one cycle of 1200 Hz, a 1 as one of 2400 Hz, each cycle
;; played through the DAC from <SINTAB>.
;;
;; In:   A = the byte
SNDBYTE:
    PSHS A
    LDB #1                          ; the bit being sent
SNDBYTE_BIT:
    LDY #SINTAB
    LDA CLSTSN
    STA PIA1
    BITB ,S
    BNE SNDBYTE_HIGH
SNDBYTE_LOW:
    LDA ,Y+                         ; a 0: every entry
    CMPY #SINTAB+36
    BHS SNDBYTE_NEXT
    STA PIA1
    BRA SNDBYTE_LOW
SNDBYTE_HIGH:
    LDA ,Y++                        ; a 1: every other entry, twice the frequency
    CMPY #SINTAB+36
    BHS SNDBYTE_NEXT
    STA PIA1
    BRA SNDBYTE_HIGH
SNDBYTE_NEXT:
    STA CLSTSN
    ASLB
    BCC SNDBYTE_BIT
    PULS A,PC

;; One cycle of a sine wave in 36 steps, as PIA 1's port A writes it: the DAC's value in bits 2-7.
SINTAB:
    .byte $80, $90, $A8, $B8, $C8, $D8, $E8, $F0, $F8, $F8, $F8, $F0, $E8, $D8, $C8, $B8
    .byte $A8, $90, $78, $68, $50, $40, $30, $20, $10, $08, $00, $00, $00, $08, $10, $20
    .byte $30, $40, $50, $68

;; Starts the cassette motor and writes a leader of <SYNCLN> $55 bytes.
WRLDR:
    PSHS B,Y
    ORCC #$50
    LBSR MOTORGO
    LDA #$55
    LDX SYNCLN
WRLDR_BYTE:
    BSR SNDBYTE
    LEAX -1,X
    BNE WRLDR_BYTE
    PULS B,Y,PC

.if DRAGON = 32
;; The Dragon 32 has no serial port: nothing is read.
SERIN:
    RTS

;; The Dragon 32 has no serial port: nothing is written.
SEROUT:
    RTS

;; The Dragon 32 has no serial port: every speed is refused.
;;
;; Out:  carry = set
SERSET:
    COMB
    RTS
.else
;; Reads a byte from the serial port, waiting for one, with DTR asserted while it waits.
;;
;; Out:  A = the byte
SERIN:
    PSHS CC,B
    ORCC #$50
    LDA #$08                        ; the receiver's full bit
    LDB ACIACMD
    ORB #$01                        ; DTR on: ready for a byte
    STB ACIACMD
    ANDB #$FE
SERIN_WAIT:
    BITA ACIASTAT
    BEQ SERIN_WAIT
    STB ACIACMD                     ; DTR off again
    LDA SERACIA
    PULS CC,B,PC

;; Writes a byte to the serial port, waiting until the last one has gone.
;;
;; In:   A = the byte
SEROUT:
    PSHS CC,B
    LDB #$10                        ; the transmitter's empty bit
SEROUT_WAIT:
    BITB ACIASTAT
    BEQ SEROUT_WAIT
    STA SERACIA
    PULS CC,B,PC

;; Sets the serial port's speed.
;;
;; In:   B = 0 for 110 baud, 1 for 300, 2 for 600, 3 for 1200, 4 for 2400, 5 for 4800 and 6 for 9600
;; Out:  carry = set for any other number
;; Uses: B, X
SERSET:
    CMPB #7
    BHS SERSET_BAD
    LDX #SERRATE
    ABX
    LDB ACIACTL
    ANDB #$F0
    ORB ,X
    STB ACIACTL
    ANDCC #$FE
    BRA SERSET_DONE
SERSET_BAD:
    COMB
SERSET_DONE:
    RTS

;; The ACIA's rate codes for <SERSET>'s speeds.
SERRATE:
    .byte 3, 6, 7, 8, 10, 12, 14

;; Sends a byte to the printer on the port <LPTPORT> names. <LPTSND> comes here with B saved.
;;
;; The parallel port also waits until no key is down, as the keyboard's columns take the printer's data.
;;
;; In:   A = the byte, zero = set for the parallel port
LPTSND64:
    BNE LPTSND_SERIAL
@busy:
    LDB PIA1+2
    RORB
    BCS @busy
@keys:
    CLR PIA0+2                      ; strobe every column
    LDB PIA0
    ORB #$80
    INCB
    BNE @keys                       ; a key is down
    JMP LPTSND_READY
LPTSND_SERIAL:
    PULS B
    JMP SEROUT

;; The end of <KEYIN>: sets how long the key found has to be down before it repeats.
;;
;; A key's first repeat takes eight times <RPTRATE>'s interrupts, and each after it <RPTRATE>. <IRQ64> makes a key
;; repeat by forgetting what <KEYBUF> holds.
;;
;; In:   A = the key, or zero
;; Out:  A = the key, or zero, zero = set when none
KEYRPT:
    LDB KEYROW
    INCB
    BNE KEYRPT_DOWN
    STB LSTKEY                      ; no key is down: the next one starts again
KEYRPT_DOWN:
    TSTA
    BEQ KEYRPT_DONE
    LDB RPTRATE
    CMPA LSTKEY
    BEQ KEYRPT_AGAIN
    ASLB
    ASLB
    ASLB
KEYRPT_AGAIN:
    STB RPTCNT
    STA LSTKEY
KEYRPT_DONE:
    PULS B,X,PC

.if RAM64K = 0
;; The part of <SWINIT> for the printer: the parallel port, and no delay after a line.
;;
;; Out:  U = <LPTAUTO>
LPTINIT:
    CLR LPTPORT
    CLR LPTDLY
    CLR LPTDLY+1
    LDU #LPTAUTO
    RTS
.endif

;; The end of <LPTNL>'s loop: goes back for the next byte, and after the last waits <LPTDLY> times <BLINK_WAIT>.
LPTNL_NEXT:
    DECB
    BEQ @last
    JMP LPTNL_BYTE
@last:
    LDY LPTDLY
    BEQ @done
@wait:
    JSR BLINK_WAIT
    LEAY -1,Y
    BNE @wait
@done:
    RTS

;; The IRQ handler: quietens the serial port when it interrupted, and otherwise makes the key held down repeat,
;; then goes on to <XIRQSV>.
IRQ64:
    LDB ACIASTAT
    BPL IRQ64_FIELD
    ANDB #$08
    BEQ IRQ64_DONE
    LDA ACIACMD
    ANDA #$FE                       ; a byte came: DTR and the receiver's interrupt off
    STA ACIACMD
IRQ64_DONE:
    RTI
IRQ64_FIELD:
    LSR KEYROW                      ; make the next scan look at every column
    DEC RPTCNT
    BNE IRQ64_EXIT
    LDA #$FF
    LDX #KEYROW                     ; time to repeat: no key was down
@row:
    STA ,X+
    CMPX #KEYBUF+8
    BLO @row
IRQ64_EXIT:
.if SPANISH & (RAM64K = 0)
    JMP XIRQSV_LOAD
.else
    JMP XIRQSV
.endif

.if RAM64K = 0
;; Starts the 64K mode, or goes back to it: EXEC 48000 comes here, and so does RESET once the mode has started.
;;
;; It runs from <CASBUF>, as the ROM it is in goes away while it looks at the RAM above.
GO64K:
    NOP                             ; <RSTVEC>'s mark of a warm start
    ORCC #$50
    LDX #GO64K_COPY
    LDU #CASBUF
    LDB #GO64K_END-GO64K_COPY
    LBSR MOVEXB
    JMP CASBUF

;; What <GO64K> copies to <CASBUF> and runs there.
;;
;; When <FLAG64> says the mode has started and the RAM from $C000 still adds up to <SUM64>, it warm starts the
;; BASIC there. Otherwise it switches to the second ROM, with bit 2 of PIA 1's port B, copies it to $C000-$FEFF,
;; and starts it.
;;
;; Errors: ?FC ERROR when the second ROM is not there: it holds "64" at $BFF0
GO64K_COPY:
    LDA FLAG64
    CMPA #$55
    BNE GO64K_LOAD
    STA SAMREG+31                   ; all RAM
    LDX #$C000
    LDD #0
@add:
    ADDD ,X++
    CMPX #$FF00
    BLO @add
    CMPD SUM64
    BEQ GO64K_WARM
GO64K_LOAD:
    STA SAMREG+30                   ; the ROM again
    LDA PIA1+3
    ANDA #$FB
    STA PIA1+3
    LDB PIA1+2                      ; make port B's bit 2, the ROM select, an output
    ORB #$04
    STB PIA1+2
    ORA #$04
    STA PIA1+3
    LDA PIA1+2
    ANDA #$FB                       ; the second ROM
    STA PIA1+2
    LDU ROMMARK
    CMPU #$3634                     ; "64"
    BEQ @load
    ORA #$04                        ; not there: this ROM again
    STA PIA1+2
    JMP FCERR
@load:
    CLR SUM64
    CLR SUM64+1
    LDX #$8000
    LDY #$C000
@copy:
    LDD ,X++
    STA SAMREG+31                   ; the RAM
    STD ,Y++
    ADDD SUM64
    STD SUM64
    CMPY #$FF00
    BHS @start
    STA SAMREG+30                   ; the ROM
    BRA @copy
@start:
    LDX #ROMMARK                    ; BASIC's RAM now goes up to here
    STX TOPRAM
    STX MEMSIZ
    STX STRTAB
    LEAX -200,X                     ; CLEAR's string space
    STX FRETOP
    TFR X,S                         ; the stack just below it
    LDX #GO64K
    STX RSTVEC                      ; RESET comes back to the 64K mode
    JMP $C000                       ; <HWINIT_ENTRY> of the ROM's copy: its cold start
GO64K_WARM:
    JMP $C003                       ; <SWINIT_ENTRY> of the ROM's copy: its warm start
GO64K_END:
.endif
.endif

.if SPANISH & (RAM64K = 0)
;; The start of <XIRQSV>, moved here for the JMP to <IRQ64> in its place.
XIRQSV_LOAD:
    LDA PIA0+3
    JMP XIRQSV_TEST
.elseif SPANISH
;; The vowels an accent goes on.
VOWELS:
    .byte "aeiou"

;; The 64K mode's start: forgets the cartridge's words, which had room in <COMVEC>, first.
COLDSTE:
    CLR COMVEC+10
    CLR COMVEC+15
    JMP COLDST64

;; What the 64K mode prompts with.
    OKEY = *-1
    .byte "OKEY", Ascii::CR, 0
    .res ROMBASE+$3FF0-*, $FF       ; unused
.endif
    .res ROMBASE+$3FF0-*, 0         ; unused

;; The Dragon 64's mark, "64" on its ROMs, which the copy to the 64K mode looks for on the second.
ROMMARK:
.if (DRAGON = 64) | RAM64K
    .byte "64"
.else
    .byte 0, 0
.endif
;; The CPU's interrupt vectors, which point into page 1, but for RESET's.
VECTRS:
    .dbyt SW3VEC                    ; SWI3
    .dbyt SW2VEC                    ; SWI2
    .dbyt FRQVEC                    ; FIRQ
    .dbyt IRQVEC                    ; IRQ
    .dbyt SWIVEC                    ; SWI
    .dbyt NMIVEC                    ; NMI
.if RAM64K = 0
    .dbyt RESVEC                    ; RESET
.else
    .dbyt HWINIT_ENTRY              ; RESET
.endif
