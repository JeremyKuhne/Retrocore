;; CODIMEX CD-6809 DISK BASIC: THE CODE OF ADOS, WHICH IT ADDS TO DISK EXTENDED COLOR BASIC 1.0 ($D7DD-$DFFF)
;;
;; ADOS is A. J. Flexser's enhanced Disk BASIC, which SpectroSystems sold on a disk, to load into RAM or to put in an
;; EPROM. Codimex's disk controller for its CD-6809 has it, set for 40 tracks and to start with capitals, and with
;; other messages and abbreviations. A few places in Disk BASIC 1.0 call the code here, which fills the part of the ROM
;; that 1.0 doesn't use. It adds the commands <DOS>, <AUTO>, <RAM>, <ROM>, <CAT>, <SCAN>, <DISABLE>, <MON>, <PRT> and
;; <PEEP>, and RUNM, which runs a machine language file (<ADOS_RUN>).
;;
;; In direct mode, a slash by itself edits the last line again (<ADOS_LINE>), and the down arrow held with a letter
;; types a command (<ADOS_KEY>). Commands and file names may be typed in small letters (<ADOS_CRUNCH>). COPY takes a
;; drive's number for its destination, and COPY and RENAME ask before they replace a file.
;;
;; [ADOS86] describes the commands. The names are our own, but for the commands'. DiskBasic.asm includes this file when
;; CLONE is <CLONE_CD6809>.
;;
;; Maintained by hand. CocoRomSourceTests check that the ROM assembles byte-identically.

;; <FLAG_ON> while PRT ON sends the screen's text to the printer too.
PRTFLG = $F3

;; The address <MON> shows, which it keeps.
MONADR = $F4

;; <FLAG_ON> when an error should go to a program's own line, in the versions of ADOS that have the command ERROR.
;; Codimex's has <PEEP> in its place, and only clears this.
ERRTRP = $F6

;; What <PRTFLG> and <ERRTRP> hold when they are on.
FLAG_ON = $55

;; Disk BASIC's own count of commands in <COMVEC>'s third table, which <DISABLE> puts back.
DISK_COMMANDS = TK_DSKO-TK_DIR+1

;; Where <RAM> runs <RAM_COPY>: the end of the cassette buffer, which stays RAM in both map types.
RAMRUN = $02B0

;; The addresses in <RVEC3>, <RVEC4>, <RVEC12>, <RVEC18> and <RVEC23>, after each one's JMP.
CHROUT_HOOK = RVEC3+1
CHRIN_HOOK = RVEC4+1                ;; <RVEC4>'s
LINEIN_HOOK = RVEC12+1              ;; <RVEC12>'s
RUN_HOOK = RVEC18+1                 ;; <RVEC18>'s
CRUNCH_HOOK = RVEC23+1              ;; <RVEC23>'s

; What Color and Extended BASIC call the parts of their routines that ADOS uses.
ISOUT = $A2BF                       ;; <PRINTR>
CONIN_UNHOOKED = $A179              ;; <CONIN>, past its hook
LINEIN_UNHOOKED = $A393             ;; <LINEIN>, past its hook
LINEIN_MORE = $A39A                 ;; <LINEIN>, with X and B set for a line that has some characters already
MAINLP_LINE = $AC7F                 ;; where <MAINLP>'s call of <LINEIN> returns to
FINDLN_NUMBER = $AD03               ;; <FINDLN>, for the number in D
CRUNCH_UNHOOKED = $B824             ;; <CRUNCH>, past its hook
XCRUNCH = $8304                     ;; Extended BASIC's own routine for <RVEC23>
EDIT_COMMAND_KEY = $8560            ;; where EDIT's call for a subcommand's key returns to
EDIT_SKIP = $85B3                   ;; EDIT's space, which moves the cursor
EDIT_TO_END = $85B4                 ;; shows the rest of the line that EDIT works on
EDIT_CUT = $85C7                    ;; EDIT's D, which deletes
EDIT_CUT_ONE = $85D1                ;; deletes the character at the cursor
EDIT_REPLACE = $8613                ;; EDIT's C, which changes
EDIT_REMAINING = $8646              ;; EDIT's subcommands from backspace on
EDIT_BACKSPACE = $8650              ;; moves EDIT's cursor left
EDIT_WAITKEY = $8687                ;; waits for a key for EDIT
HEX_DIGITS = $8821                  ;; reads the digits after &H, past their first call of <GETNCH>
HEX_TEXT = $8BE0                    ;; HEX$: turns a number into text at <STRBUF>+2
IS_DIGIT = $90AA                    ;; the carry set when A isn't a digit
SHOW_PAGE = $960F                   ;; points the display at the 512 bytes that are page A
END_STATEMENT = $A5C7               ;; ?SN ERROR unless the statement has ended
PRINT_COUNT = $B9A6                 ;; prints the B characters at X, which are at least one

;; What <ADOS_KEY> types for a letter: its place in <ADOS_WORDS>.
.macro ABBREVIATION key, word
    .byte key, word-ADOS_WORDS
.endmacro

;; The commands' routines, in token order from <TK_DIR>.
ADOS_COMDSP:
    .dbyt ADOS_DIR
    .dbyt DRIVE
    .dbyt FIELD
    .dbyt FILES
    .dbyt KILL
    .dbyt LOAD
    .dbyt LSET
    .dbyt MERGE
    .dbyt RENAME
    .dbyt RSET
    .dbyt SAVE
    .dbyt WRITE
    .dbyt VERIFY
    .dbyt UNLOAD
    .dbyt DSKINI
    .dbyt BACKUP
    .dbyt COPY
    .dbyt DSKI
    .dbyt DSKO
    .dbyt DOS
    .dbyt AUTO
    .dbyt RAM
    .dbyt ROM
    .dbyt CAT
    .dbyt SCAN
    .dbyt DISABLE
    .dbyt MON
    .dbyt PRT
    .dbyt PEEP

;; ADOS's warm start, which RESET jumps to: turns the printing off, then does Disk BASIC's.
;;
;; It must start with a NOP, as <DKWMST> does.
ADOS_WARM:
    NOP
    CLR PRTFLG
    JMP DKWMST+1

;; Tells the controller which track the drive's head is on. Before the drive's first use nobody knows, so it restores
;; the head to track 0. Disk BASIC 1.0 takes it to be on track 0, and runs the head into its stop.
;;
;; In:   B = the track, or $FF
;; Out:  B = the track
;; Keeps: X
ADOS_HEAD:
    CMPB #$FF
    PSHS X
    BNE ADOS_HEAD_KNOWN
    JSR DSKREST
    CLRB
ADOS_HEAD_KNOWN:
    STB FDCREG+1
    PULS X,PC

;; Selects a drive, and waits for its head to settle when it wasn't the one selected.
;;
;; In:   A = what goes in <DSKREG>
;; Keeps: A
ADOS_SELECT:
    STA DSKREG
    EORA DRGRAM                     ; what changes
    BITA #$47                       ; the drives' bits
    BEQ ADOS_SELECT_SAME
    JSR FDCDELAY
ADOS_SELECT_SAME:
    EORA DRGRAM
    RTS

;; Gives the controller a command that moves the head, at the drive's step rate from <ADOS_STEP>.
;;
;; In:   A = the command, for the slowest rate
ADOS_SEEK:
    LDB DCDRV
;; As <ADOS_SEEK>, with the drive in B.
ADOS_SEEK_DRIVE:
    LDX #ADOS_STEP
    SUBA B,X
    STA FDCREG
ADOS_RETURN:
    RTS

;; Tells whether <DISABLE> has turned ADOS's commands off.
;;
;; Out:  zero = set when it has
;; Keeps: A
ADOS_OFF:
    PSHS A
    LDA #DISK_COMMANDS
    CMPA COMVEC+20
    PULS A,PC

;; Runs DIR, or Disk BASIC's own after <DISABLE>.
ADOS_DIR:
    BSR ADOS_OFF
    LBEQ DIR
    JMP DIR_FREE

;; Prints a file's type for <DIR>, or for <CAT> what comes in its place.
ADOS_TYPE:
    BSR ADOS_OFF
    LBEQ LINPRT
    JMP CAT_TYPE

; Unused, and a jump into the middle of <PEEP>'s loop: with the command ERROR, that is where errors are handled.
    LDA ERRTRP
    CMPA #FLAG_ON
    BNE ADOS_RETURN
    JMP PEEP_DOWN+1

;; Reads a file's name, whose default extension is the one of the name before it: RENAME's two names use this.
ADOS_NAME:
    LDX #DEXTBF
    JMP GETFNAM_DEF

;; Clears a byte after the FAT in the sector that <FATWRITE> writes. Disk BASIC 1.0 clears the wrong one.
;;
;; In:   U = the byte
;; Out:  U = the next one, zero = set at the sector's end
ADOS_CLEAR:
    CLR ,U+
    CMPU #DBUF0+SECLEN
    RTS

;; Reads what COPY copies to: a file's name, or a drive's number, for a file with the same name there.
ADOS_COPY_TO:
    BSR ADOS_OFF
    BEQ ADOS_NAME
    BRA COPY_DRIVE

;; Evaluates a file's name, and makes its small letters capitals.
;;
;; Out:  X = the name, B = its length
ADOS_FILE_NAME:
    BSR ADOS_OFF
    LBEQ FRMSTR
    BRA NAME_CAPITALS

;; Asks if a file that exists may be replaced: Y deletes it, and N or BREAK goes back to direct mode.
;;
;; In:   zero = clear, B = <ERR_AE>
ADOS_REPLACE:
    BSR ADOS_OFF
    LBEQ ERROR
    LDB #REPLACE_END-REPLACE_TEXT
    LDX #REPLACE_TEXT
    JSR PRINT_COUNT
REPLACE_KEY:
    JSR WAITKY
    ANDA #$DF                       ; a small letter's capital
    CMPA #Ascii::ETX                ; BREAK
    BEQ REPLACE_NO
    CMPA #'N'
    BNE REPLACE_NOT_N
    JSR PUTCHR
REPLACE_NO:
    JMP OKPRMT
REPLACE_NOT_N:
    CMPA #'Y'
    BNE REPLACE_KEY
    JSR PUTCHR
    JMP KILL_NAMED
;; What <ADOS_REPLACE> asks.
REPLACE_TEXT:
    .byte Ascii::CR, "FILE EXISTS - REPLACE? (Y/N) "
REPLACE_END:

;; Evaluates a file's name, and makes its letters capitals where they are, in the program or the string space.
;; RENAME's old name keeps its small letters when it comes from <RENAME_OLD>'s or <RENAME_AGAIN>'s call, so that a file
;; with some can be renamed.
;;
;; Out:  X = the name, B = its length
NAME_CAPITALS:
    JSR FRMSTR
    PSHS A,B,X
    LDX 7,S                         ; where <GETFNAM> returns to
    CMPX #RENAME_OLD
    BEQ NAME_DONE
    CMPX #RENAME_AGAIN
    BEQ NAME_DONE
    TSTB
    BEQ NAME_DONE
    LDX 2,S
NAME_LETTER:
    LDA ,X+
    BSR CAPITAL
    STA -1,X
    DECB
    BNE NAME_LETTER
NAME_DONE:
    PULS A,B,X,PC

;; Makes a small letter a capital.
;;
;; In:   A = a character
;; Out:  A = it, or its capital
CAPITAL:
    CMPA #'a'
    BLO CAPITAL_DONE
    CMPA #'z'
    BHI CAPITAL_DONE
    ANDA #$DF
CAPITAL_DONE:
    RTS

;; Reads what COPY copies to: a number is a drive's, and a string a file's name.
;;
;; Errors: ?DN ERROR past drive 3
COPY_DRIVE:
    LDX CHARAD
    PSHS X
    JSR FRMEVL
    LDX #STRSTK
    STX TEMPPT                      ; forget the string
    PULS X
    TST VALTYP
    BMI COPY_NAME
    JSR INTCNV
    CMPD #3
    LBHI DNERR
    STB DCDRV
    RTS
COPY_NAME:
    STX CHARAD                      ; a string: read it again as a name
    LBRA ADOS_NAME

;; Runs DIR or CAT, and prints the disk's free granules. DIRP and CATP print on the printer too.
DIR_FREE:
    BSR PRINTER_TOO
    JSR DIR
    LDX #FREE_TEXT
    LDB #FREE_END-FREE_TEXT
    JSR PRINT_COUNT
    JSR FREE_DRIVE
    JSR INTCNV
    BSR PRINT_NUMBER
    NOP                             ; ADOS waits for a key here: JSR WAITKY
    NOP
    NOP
;; Ends a line, and what PRT ON or a command's P started.
END_PRINTING:
    JSR PRNTCR
    CLR PRTFLG
    RTS
;; What <DIR_FREE> prints before the granules.
FREE_TEXT:
    .byte " FREE = "
FREE_END:

;; Runs CAT, a directory in two columns, with each file's name and granules.
CAT:
    CLR HOREND                      ; the first column
    BSR DIR_FREE
CAT_RETURN:
    RTS

;; Prints a file's type for DIR. For CAT it prints the file's granules, and goes on to the next column or line, and
;; to <DIR>'s next file.
CAT_TYPE:
    LDX 6,S                         ; who called <DIR_FREE>
    CMPX #CAT_RETURN
    BEQ CAT_GRANULES
PRINT_NUMBER:
    JMP LINPRT
CAT_GRANULES:
    LDX 2,S                         ; the directory entry
    LDB DIRGRN,X
    JSR GRANCNT
    TFR A,B
    CMPB #10
    BHS CAT_COUNT
    JSR OUTSPC
CAT_COUNT:
    CLRA
    BSR PRINT_NUMBER
    COM HOREND                      ; the other column
    BNE CAT_SECOND
    JSR PRNTCR
    BRA CAT_NEXT
CAT_SECOND:
    JSR OUTSPC
CAT_NEXT:
    LEAS 2,S
    JMP DIR_LISTED

;; Turns the printer on when a P follows a command.
;;
;; In:   A = the character after the command
PRINTER_TOO:
    CMPA #'P'
    BNE CAT_RETURN
    JMP PRT_ON

;; ADOS's routine for <RVEC3>, console out: prints what goes to the screen on the printer too while PRT is on.
ADOS_CHROUT:
    TST DEVNUM
    BNE ADOS_CHROUT_DISK
    PSHS A
    LDA PRTFLG
    CMPA #FLAG_ON
    PULS A
    BNE ADOS_CHROUT_DISK
    JSR ISOUT
ADOS_CHROUT_DISK:
    JMP DVEC3

;; ADOS's routine for <RVEC4>, console in: makes the letter of EDIT's subcommand a capital, and while a line is typed
;; in direct mode or for AUTO, types the commands of <ADOS_KEY>.
ADOS_CHRIN:
    TST DEVNUM
    LBNE DVEC4
    PSHS X
    LDX 8,S                         ; the caller of <EDIT_WAITKEY>
    CMPX #EDIT_COMMAND_KEY
    BNE ADOS_CHRIN_LINE
    PULS X
    LEAS 2,S                        ; past the hook
    JSR CONIN_UNHOOKED
    JMP CAPITAL
ADOS_CHRIN_LINE:
    CMPX #LINE_TYPED                ; the caller of <LINEIN>
    BEQ ADOS_CHRIN_ABBREVIATED
    CMPX #AUTO_TYPED
ADOS_CHRIN_ABBREVIATED:
    PULS X
    BNE ADOS_KEY_RETURN
    JSR WAITKY
;; Types a command for a letter while the down arrow is held, from <ADOS_KEYS>. The last character is only returned, for
;; <LINEIN> to take as a key.
;;
;; In:   A = the key, B = the line's length and one, X = where its next character goes
;; Out:  A = the key, a capital with the down arrow, or the command's last character; B, X = moved on by the rest
ADOS_KEY:
    CMPB #240
    BHS ADOS_KEY_LONG               ; there may be no room
    PSHS A,U
    LDA #$EF                        ; the down arrow's column, 4
    STA PIA0+2
    LDA PIA0
    ANDA #$08                       ;   and row
    PULS A
    BNE ADOS_KEY_DONE               ; it's up
    JSR CAPITAL
    LDU #ADOS_KEYS
ADOS_KEY_NEXT:
    TST ,U
    BNE ADOS_KEY_CHECK
ADOS_KEY_DONE:
    PULS U
ADOS_KEY_LONG:
    LEAS 2,S                        ; past the hook, and <CONIN>
    CLR CINBFL
ADOS_KEY_RETURN:
    RTS
ADOS_KEY_CHECK:
    CMPA ,U++
    BNE ADOS_KEY_NEXT
    LDA -1,U
    LDU #ADOS_WORDS
    LEAU A,U
ADOS_KEY_CHARACTER:
    LDA ,U+
    BMI ADOS_KEY_LAST
    BSR ADOS_KEY_TYPE
    BRA ADOS_KEY_CHARACTER
ADOS_KEY_LAST:
    ANDA #$7F
    BRA ADOS_KEY_DONE
ADOS_KEY_TYPE:
    INCB
    STA ,X+
    JMP PUTCHR

;; The letters that <ADOS_KEY> types commands for, ended by a zero.
ADOS_KEYS:
    ABBREVIATION 'A', WORD_AUTO
    ABBREVIATION 'B', WORD_BACKUP
    ABBREVIATION 'C', WORD_CAT
    ABBREVIATION 'D', WORD_DIR
    ABBREVIATION 'E', WORD_EXEC
    ABBREVIATION 'F', WORD_FREE
    ABBREVIATION 'G', WORD_SAVE
    ABBREVIATION 'H', WORD_SAVEM
    ABBREVIATION 'I', WORD_DSKINI
    ABBREVIATION 'J', WORD_LIST
    ABBREVIATION 'K', WORD_KILL
    ABBREVIATION 'L', WORD_LOAD
    ABBREVIATION 'M', WORD_MON
    ABBREVIATION 'N', WORD_RENAME
    ABBREVIATION 'O', WORD_DOS
    ABBREVIATION 'P', WORD_PEEP
    ABBREVIATION 'Q', WORD_DRIVE
    ABBREVIATION 'R', WORD_RUNM
    ABBREVIATION 'S', WORD_SCAN
    ABBREVIATION 'T', WORD_PRT
    ABBREVIATION 'U', WORD_RUN
    ABBREVIATION 'V', WORD_VERIFY
    ABBREVIATION 'X', WORD_MERGE
    ABBREVIATION 'Y', WORD_COPY
    ABBREVIATION 'W', WORD_LOADM
    .byte 0
    .byte $FF, $FF                  ; unused

;; ADOS's routine for <RVEC23>, the crunch hook: makes a line's small letters capitals, but for strings and what follows
;; an apostrophe, and crunches it. Then it does the same to the strings that follow a command in <NAME_COMMANDS>, which
;; are file names.
ADOS_CRUNCH:
    TST DEVNUM
    BEQ ADOS_CRUNCH_TYPED
    JMP XCRUNCH                     ; a line from a file stays as it is
ADOS_CRUNCH_TYPED:
    LEAS 2,S                        ; past the hook
    CLR ,-S                         ; nonzero in a string or a comment
    LDX CHARAD
CRUNCH_CHARACTER:
    LDA ,X+
    BEQ CRUNCH_CAPITALS_DONE
    CMPA #'"'
    BNE CRUNCH_NOT_QUOTE
    COM ,S
    BRA CRUNCH_CHARACTER
CRUNCH_NOT_QUOTE:
    TST ,S
    BNE CRUNCH_CHARACTER
    CMPA #$27                       ; '
    BNE CRUNCH_LETTER
    STA ,S                          ; a comment, to the line's end: a quote's COM leaves it nonzero
    BRA CRUNCH_CHARACTER
CRUNCH_LETTER:
    BSR CAPITAL_STORE
    BRA CRUNCH_CHARACTER
CRUNCH_CAPITALS_DONE:
    LEAS 1,S
    JSR CRUNCH_UNHOOKED

    ; the names in the crunched line
    LDX CHARAD
    LEAX 1,X
CRUNCH_FIND_NAME:
    LDA ,X+
    BEQ CRUNCH_DONE
    CMPA #'"'
    BNE CRUNCH_FIND_NAME
    PSHS B,X
    LEAX -1,X
CRUNCH_FIND_TOKEN:
    LDA ,-X                         ; back to the last token before the string
    CMPX CHARAD
    BEQ CRUNCH_NOT_NAME
    CMPA #$80
    BLO CRUNCH_FIND_TOKEN
    LDB ,-X
    CMPX CHARAD
    BEQ CRUNCH_COMMAND
    CMPB #$FF
    BEQ CRUNCH_NOT_NAME             ; a function's
CRUNCH_COMMAND:
    LDU #NAME_COMMANDS
CRUNCH_COMMAND_NEXT:
    CMPA ,U+
    BEQ CRUNCH_NAME
    CMPU #NAME_COMMANDS_END
    BNE CRUNCH_COMMAND_NEXT
CRUNCH_NOT_NAME:
    PULS B,X
    BRA CRUNCH_FIND_NAME
CRUNCH_NAME:
    PULS B,X
CRUNCH_NAME_LETTER:
    LDA ,X+
    BEQ CRUNCH_DONE
    CMPA #'"'
    BEQ CRUNCH_FIND_NAME
    BSR CAPITAL_STORE
    BRA CRUNCH_NAME_LETTER
CRUNCH_DONE:
    JSR XCRUNCH                     ; Extended BASIC's own part
    RTS

;; Makes the character before X a capital.
;;
;; In:   A = the character
CAPITAL_STORE:
    JSR CAPITAL
    STA -1,X
CAPITAL_STORE_DONE:
    RTS

;; The commands whose strings are file names.
NAME_COMMANDS:
    .byte TK_LOAD, TK_SAVE, TK_RUN, TK_RENAME, TK_COPY, TK_TO, TK_KILL, TK_OPEN, TK_MERGE, TK_SCAN, TK_CSAVE, TK_CLOAD
    .byte TK_SKIPF
NAME_COMMANDS_END:

;; ADOS's routine for <RVEC18>, RUN: RUNM "name"[,offset] loads a machine language file, turns the drives' motors off
;; and runs it. RUN goes to Disk BASIC's.
;;
;; In:   A = the character after RUN
ADOS_RUN:
    CMPA #'M'
    BEQ RUNM
    CLR ERRTRP
    JMP DVEC18
RUNM:
    JSR LOADM
    CLR DSKREG
    LEAS 2,S
    JMP [EXECJP]

;; ADOS's routine for <RVEC12>, a line's input. In direct mode it keeps each line in the cassette buffer, <CASBUF>, with
;; its length first. A slash by itself edits the last one with EDIT's subcommands, and then runs it; Q leaves it.
;;
;; Out:  carry = set for BREAK, or Q
ADOS_LINE:
    LDX 2,S
    CMPX #MAINLP_LINE
    BNE CAPITAL_STORE_DONE          ; not in direct mode
    TST DEVNUM
    BNE CAPITAL_STORE_DONE
    LEAS 2,S                        ; past the hook
    JSR LINEIN_UNHOOKED
LINE_TYPED:
    BLO CAPITAL_STORE_DONE          ; BREAK
    PSHS CC,A,X,U
    LDA 1,X
    BEQ LINE_RETURN                 ; nothing typed
    CMPA #'/'
    BNE LINE_KEEP
    LDA 2,X
    BNE LINE_KEEP

    ; edit the last line, as Extended BASIC's EDIT does
LINE_AGAIN:
    LDX #CASBUF+1
    LDU #LINBUF+1
    LDB CASBUF
    STB VD7
    BSR LINE_MOVE
    LDA #1
    STA VD8                         ; show the line first
LINE_START:
    LDA #'<'
    JSR PUTCHR
    LDX #LINBUF+1
    LDB VD8
    BNE LINE_LIST
LINE_COMMAND:
    CLRB                            ; no count yet
LINE_COUNT:
    JSR EDIT_WAITKEY
    JSR IS_DIGIT
    BLO LINE_SUBCOMMAND
    SUBA #'0'
    PSHS A
    LDA #10
    MUL
    ADDB ,S+
    BRA LINE_COUNT
LINE_SUBCOMMAND:
    SUBB #1
    ADCB #1                         ; a count of 0 is 1
    CMPA #' '
    BEQ LINE_OTHER
    ANDA #$DF
    CMPA #'A'
    BNE LINE_L
    BSR LINE_CR
    BRA LINE_AGAIN
LINE_KEEP:
    BSR KEEP_LINE
LINE_RETURN:
    PULS CC,A,X,U,PC

;; Keeps the line at <LINBUF>+1 in <CASBUF>.
;;
;; In:   B = how many of its bytes to keep
KEEP_LINE:
    STB CASBUF
    LDX #LINBUF+1
    LDU #CASBUF+1
LINE_MOVE:
    JMP MOVEXU
LINE_L:
    CMPA #'L'
    BNE LINE_ENTER
LINE_LIST:
    JSR EDIT_TO_END
    CLR VD8
    BSR LINE_CR
    BRA LINE_START
LINE_ENTER_INSERT:
    LEAS 2,S                        ; ENTER while inserting: leave the insert
LINE_ENTER:
    CMPA #Ascii::CR
    BNE LINE_E
    JSR EDIT_TO_END
LINE_RUN:
    BSR LINE_CR
    LDB VD7
    BRA LINE_KEEP
LINE_CR:
    JMP PRNTCR
LINE_E:
    CMPA #'E'
    BEQ LINE_RUN
    CMPA #'Q'
    BNE LINE_OTHER
    BSR LINE_CR
    PULS CC,A,X,U
    COMA                            ; the carry set, as for BREAK
LINE_DONE:
    RTS
LINE_OTHER:
    BSR LINE_SPACE
    BRA LINE_COMMAND
;; Does what <LINE_SUBCOMMAND> leaves of EDIT's subcommands: space, D, C, I, X, H, backspace, K and S.
;;
;; In:   A = the subcommand, B = its count, X = the cursor
LINE_SPACE:
    CMPA #' '
    BNE LINE_D
    JMP EDIT_SKIP
LINE_D:
    CMPA #'D'
    BNE LINE_C
    JMP EDIT_CUT
LINE_I:
    CMPA #'I'
    BEQ LINE_INSERT
    CMPA #'X'
    BEQ LINE_EXTEND
    CMPA #'H'
    BNE LINE_REMAINING
    CLR ,X                          ; delete the rest
    TFR X,D
    SUBD #LINBUF+2
    STB VD7
LINE_EXTEND:
    JSR EDIT_TO_END
LINE_INSERT:
    JSR EDIT_WAITKEY
    CMPA #Ascii::CR
    BEQ LINE_ENTER_INSERT
    CMPA #Ascii::ESC
    BEQ LINE_DONE
    CMPA #Ascii::BS
    BNE LINE_INSERT_CHARACTER
    CMPX #LINBUF+1
    BEQ LINE_INSERT                 ; at the start: nothing to rub out
    JSR EDIT_BACKSPACE
    JSR EDIT_CUT_ONE
    BRA LINE_INSERT
LINE_C:
    CMPA #'C'
    BNE LINE_I
    JMP EDIT_REPLACE
LINE_INSERT_CHARACTER:
    LDB VD7
    CMPB #249
    BEQ LINE_INSERT                 ; the line is full
    PSHS X
LINE_FIND_END:
    TST ,X+
    BNE LINE_FIND_END
LINE_INSERT_MOVE:
    LDB ,-X
    STB 1,X
    CMPX ,S
    BNE LINE_INSERT_MOVE
    LEAS 2,S
    STA ,X+
    JSR PUTCHR
    INC VD7
    BRA LINE_INSERT
LINE_REMAINING:
    JMP EDIT_REMAINING

;; Runs RAM: copies the ROMs, from $8000 to $DFFF, to the RAM at the same addresses, and goes on in RAM, in map type 1.
;; Then it changes the copy: the prompt is >, PCLEAR takes up to 18 pages, and a branch in Color BASIC's addition is
;; mended as versions 1.2 and 1.3 have it.
RAM:
    LBNE SNERR
    LDB #RAM_COPY_END-RAM_COPY
    LDX #RAM_COPY
    LDU #RAMRUN
    JSR MOVEXU
    JSR RAMRUN
    LDD #'>'<<8
    STD $ABEE                       ; "OK" in <MAINLP>'s prompt
    LDA #$25                        ; BLO
    STA $B9D6                       ; for a BMI
    LDA #19
    STA $9692                       ; PCLEAR's limit, one more than the pages
    RTS

;; Copies the ROMs to RAM. <RAM> runs it at <RAMRUN>.
RAM_COPY:
    LDX #EXBAS
    ORCC #$50
RAM_COPY_WORD:
    BSR ROM                         ; map type 0: read the ROM
    LDU ,X
    CLR SAMREG+31                   ; map type 1: write the RAM
    STU ,X++
    CMPX #$E000
    BLO RAM_COPY_WORD
    ANDCC #$AF
    RTS

;; Runs ROM: goes back to the ROMs, in map type 0.
ROM:
    CLR SAMREG+30
    RTS
RAM_COPY_END:

;; Runs DISABLE: puts Disk BASIC's own routines back in the RAM hooks and in RESET's, takes ADOS's commands away, and
;; goes back to capitals.
DISABLE:
    LDX #DVEC4
    STX CHRIN_HOOK
    LDX #DVEC12
    STX LINEIN_HOOK
    LDX #DVEC18
    STX RUN_HOOK
    LDX #XCRUNCH
    STX CRUNCH_HOOK
    LDX #DVEC3
    STX CHROUT_HOOK
    CLR ERRTRP
    LDA #DISK_COMMANDS
    STA COMVEC+20
    LDA #$FF
    STA CASFLG
    LDX #DKWMST
    STX RSTVEC
    RTS

;; Runs AUTO [line][,increment]: gives the numbers of a program's lines as they are typed. Both start as
;; 10. With a comma, a number left out on either side of it is 0.
AUTO:
    LDX #10
    STX HOREND                      ; the line
    STX VEREND                      ; the increment
    LDX LINEIN_HOOK
    STX LSTTXT
    JSR GETCCH
    BEQ AUTO_START
    JSR LINGET
    LDD BINVAL
    STD HOREND
    JSR GETCCH
    BEQ AUTO_START
    JSR SYNCOM
    JSR LINGET
    LDD BINVAL
    STD VEREND
AUTO_START:
    LDX #AUTO_LINE
    STX LINEIN_HOOK
    LEAS 2,S
    JMP MAINLP

;; AUTO's routine for <RVEC12>, a line's input: puts the number and a space at the line's start, shows a * in place of
;; the space when the program has that line, and reads the rest. BREAK, or ENTER by itself, ends AUTO.
AUTO_LINE:
    TST DEVNUM
    BNE AUTO_OFF
    LEAS 2,S
    LDD HOREND
    JSR LINPRT
    LDX #STRBUF+4                   ; the digits, past the sign's place
    LDU #LINBUF+1
    LDB STRDES                      ; how many
    JSR MOVEXU
    LDB STRDES
    INCB
    TFR U,X
    LDA #' '
    STA ,X+
    INCB
    PSHS A,B,X
    LDD HOREND
    JSR FINDLN_NUMBER
    PULS A,B,X
    BLO AUTO_MARK
    LDA #'*'
AUTO_MARK:
    JSR PUTCHR
    PSHS B
    JSR LINEIN_MORE
AUTO_TYPED:
    BLO AUTO_BREAK
    CMPB ,S+
    BEQ AUTO_END                    ; nothing typed
    PSHS CC,A,B,X,U
    LBSR KEEP_LINE
    LDD HOREND
    ADDD VEREND
    BLO AUTO_LINE_DONE              ; past the last line: the same number again
    CMPD #63999
    BHI AUTO_LINE_DONE
    STD HOREND
AUTO_LINE_DONE:
    PULS CC,A,B,X,U,PC
AUTO_BREAK:
    LEAS 1,S
AUTO_END:
    COMA                            ; the carry set, as for BREAK
AUTO_OFF:
    LDX LSTTXT
    STX LINEIN_HOOK
    RTS

;; What <ADOS_KEY> types for each letter, with bit 7 set in the last character.
ADOS_WORDS:
WORD_AUTO:
    KEYWORD "AUTO"
WORD_BACKUP:
    KEYWORD "BACKUP"
WORD_CAT:
    KEYWORD "CAT"
WORD_DIR:
    KEYWORD "DIR"
WORD_EXEC:
    KEYWORD "EXEC"
WORD_FREE:
    KEYWORD "?FREE("
WORD_SAVE:
    .byte "SAVE", '"'|$80
WORD_SAVEM:
    .byte "SAVEM", '"'|$80
WORD_DSKINI:
    KEYWORD "DSKINI"
WORD_LIST:
    KEYWORD "LIST"
WORD_KILL:
    .byte "KILL", '"'|$80
WORD_LOAD:
    .byte "LOAD", '"'|$80
WORD_MON:
    KEYWORD "MON"
WORD_RENAME:
    .byte "RENAME", '"'|$80
WORD_DOS:
    KEYWORD "DOS"
WORD_PEEP:
    KEYWORD "PEEP"
WORD_DRIVE:
    KEYWORD "DRIVE"
WORD_RUNM:
    .byte "RUNM", '"'|$80
WORD_SCAN:
    .byte "SCAN", '"'|$80
WORD_PRT:
    KEYWORD "PRT "
WORD_RUN:
    .byte "RUN", '"'|$80
WORD_VERIFY:
    KEYWORD "VERIFY"
WORD_MERGE:
    .byte "MERGE", '"'|$80
WORD_COPY:
    .byte "COPY", '"'|$80
WORD_LOADM:
    .byte "LOADM", '"'|$80
    .byte $FF, $FF                  ; unused

; PEEP's loop. PEEP starts at <PEEP>, with page 0.
PEEP_KEY:
    JSR [$A000]                     ; <POLCAT>
    CMPA #'^'                       ; the up arrow
    BNE PEEP_NOT_UP
    INCB
    BRA PEEP_SHOW
PEEP_NOT_UP:
    CMPA #Ascii::LF                 ; the down arrow
PEEP_DOWN:
    BNE PEEP_NOT_DOWN
    DECB
    BRA PEEP_SHOW
PEEP_NOT_DOWN:
    CMPA #'_'                       ; SHIFT-up arrow
    BNE PEEP_NOT_SHIFT_UP
    ADDB #8
    BRA PEEP_SHOW
PEEP_NOT_SHIFT_UP:
    CMPA #'['                       ; SHIFT-down arrow
    BNE PEEP_NOT_SHIFT_DOWN
    SUBB #8
    BRA PEEP_SHOW
PEEP_NOT_SHIFT_DOWN:
    CMPA #'\'                       ; SHIFT-CLEAR
    BNE PEEP_OTHER
;; Runs PEEP: shows memory on the screen, 512 bytes at a time. The arrows go to the next or the last page, with SHIFT
;; eight pages on, and SHIFT-CLEAR goes to page 0. BREAK ends it.
PEEP:
    CLRB
PEEP_SHOW:
    PSHS B
    TFR B,A
    JSR SHOW_PAGE
    PULS B
    BRA PEEP_KEY
PEEP_OTHER:
    CMPA #Ascii::ETX                ; BREAK
    BNE PEEP_SHOW
    RTS

;; Runs MON [address]: shows and changes memory, in hexadecimal. A colon asks for an address, ended by a slash. An
;; address and its byte wait for a new byte. The down arrow goes to the next byte and the up arrow to the one before it,
;; repeating with SHIFT. ENTER goes back to the colon, and BREAK ends MON.
MON:
    LDX CHRIN_HOOK
    STX VEREND
    LDX #MON_CHRIN
    STX CHRIN_HOOK
    TSTA
    BEQ MON_COLON
    BSR MON_FIRST
    BRA MON_INPUT

;; Reads an address and shows it.
MON_FIRST:
    BSR MON_ADDRESS
;; Shows the address <MONADR> and its byte, and gets ready for a new byte. It returns as <MON_START> does.
MON_SHOW:
    LDD MONADR
    JSR PRINT_HEX
;; Shows the byte at <MONADR>, after its address. It returns as <MON_START> does.
MON_BYTE:
    LDA #'/'
    BSR MON_PRINT
    BSR MON_SPACE
    LDB [MONADR]
    CMPB #' '
    BLS MON_BYTE_CHARACTER          ; not a character: another space
    CMPB #$80
    BHS MON_BYTE_CHARACTER
    TFR B,A
MON_BYTE_CHARACTER:
    BSR MON_PRINT
    BSR MON_SPACES
    CMPB #$10
    BHS MON_BYTE_HEX
    LDA #'0'
    BSR MON_PRINT
MON_BYTE_HEX:
    CLRA
    JSR PRINT_HEX
    BSR MON_SPACES
    LDD #$FF02
    STD HOREND                      ; a byte, of two digits
    BRA MON_START

;; Reads a hexadecimal number at <CHARAD> into <MONADR>.
MON_ADDRESS:
    LDX #MONADR
;; Reads a hexadecimal number at <CHARAD>.
;;
;; In:   X = where it goes, two bytes
MON_NUMBER:
    CLR ,X
    CLR 1,X
    JSR GETCCH
    JMP HEX_DIGITS

MON_ENTER:
    BSR MON_STORE
MON_COLON:
    LDD #4
    STD HOREND                      ; an address, of four digits
    LDA #':'
    BSR MON_PRINT
MON_INPUT:
    JSR LINEIN
MON_TYPED:
    BHS MON_ENTER
    BSR MON_STORE                   ; BREAK
MON_END:
    LDX VEREND
    STX CHRIN_HOOK
    JMP OKPRMT

;; Puts the byte that was typed, if one was, in memory.
;;
;; In:   B = the line's length and one, HOREND = nonzero for a byte
MON_STORE:
    CMPB #1
    BEQ MON_STORE_DONE
    TST HOREND
    BEQ MON_STORE_DONE
    BSR MON_START
    LDX #LSTTXT-1                   ; a place for two bytes
    BSR MON_NUMBER
    LDB LSTTXT
    STB [MONADR]
MON_STORE_DONE:
    RTS

;; Prints two spaces.
MON_SPACES:
    BSR MON_SPACE
;; Prints a space.
MON_SPACE:
    LDA #' '
;; Prints a character.
MON_PRINT:
    JMP PUTCHR

;; Starts a line, or reads one from its start.
;;
;; Out:  X = <LINBUF>+1, B = 1, CHARAD = the line
MON_START:
    LDX #LINBUF+1
    STX CHARAD
    LDB #1
    RTS

;; MON's routine for <RVEC4>, console in. It takes hexadecimal digits, a slash and the arrows, and beeps for other keys.
;; Input for anything but MON's own line ends MON, as after an error.
;;
;; In:   B, X = as for <ADOS_KEY>
MON_CHRIN:
    LDY 6,S                         ; the caller of <LINEIN>
    CMPY #MON_TYPED
    LEAS 2,S
    BNE MON_END
MON_KEY:
    JSR WAITKY
    CMPA #Ascii::ETX                ; BREAK
    BEQ MON_KEY_DONE
    CMPA #Ascii::CR
    BEQ MON_KEY_DONE
    CMPA #Ascii::BS
    BEQ MON_KEY_DONE
    CMPA #Ascii::LF                 ; the down arrow
    BNE MON_NOT_DOWN
MON_DOWN:
    CLR ,X
    BSR MON_STORE
    LDD MONADR
    ADDD #1
MON_MOVE:
    STD MONADR
    JSR PRNTCR
MON_AGAIN:
    LBSR MON_SHOW
    BRA MON_KEY
MON_NOT_DOWN:
    CMPA #'['                       ; SHIFT-down arrow
    BNE MON_NOT_SHIFT_DOWN
    BSR MON_REPEAT
    BRA MON_DOWN
MON_NOT_SHIFT_DOWN:
    CMPA #'^'                       ; the up arrow
    BNE MON_NOT_UP
MON_UP:
    CMPB #1
    BNE MON_BEEP                    ; after digits
    BSR MON_PRINT
    LDD MONADR
    SUBD #1
    BRA MON_MOVE
MON_NOT_UP:
    CMPA #'_'                       ; SHIFT-up arrow
    BNE MON_NOT_SHIFT_UP
    BSR MON_REPEAT
    DECA                            ; ^
    BRA MON_UP
MON_NOT_SHIFT_UP:
    CMPA #'/'
    BEQ MON_SLASH
    JSR IS_DIGIT
    BHS MON_DIGIT
    ANDA #$DF
    JSR ISLETC
    BLO MON_BEEP
    CMPA #'G'
    BHS MON_BEEP
MON_DIGIT:
    CMPB HOREND+1
    BHI MON_BEEP                    ; enough digits
MON_KEY_DONE:
    CLR ,X                          ; the line's end, for now
    RTS
MON_SLASH:
    TST HOREND
    BNE MON_BEEP                    ; not after an address
    CMPB #1
    BEQ MON_AGAIN                   ; by itself: the last address
    CLR ,X
    LBSR MON_START
    LBSR MON_ADDRESS
    LBSR MON_BYTE
MON_KEY_AGAIN:
    BRA MON_KEY
MON_BEEP:
    PSHS A,B,X
    LDD #100<<8|1
    STA SNDTON
    JSR SOUND_DURATION
    PULS A,B,X
    BRA MON_KEY_AGAIN

;; Lets the up and down arrows repeat: forgets that they're down, and waits a little.
MON_REPEAT:
    PSHS X
    LDX #$FFFF
    STX KEYBUF+3                    ; columns 3 and 4
    LDX #$0F00
    JSR WAITX
    PULS X,PC

;; Runs SCAN "name"[,offset]: lists a file of text, or shows where a machine language file loads and starts. SCANP
;; prints it on the printer too.
;;
;; Errors: ?FM ERROR for another kind of file
SCAN:
    JSR PRINTER_TOO
    JSR BINNAM
    JSR SYSIN
    LDA DEVNUM
    STA LSTTXT
    LDD DFLTYP
    CMPD #$0200                     ; machine language, not text
    BEQ SCAN_BINARY
    CMPB #$FF
    LBNE FMERR
SCAN_CHARACTER:
    JSR DCONIN
    TST CINBFL
    BEQ SCAN_PRINT
    JSR CLSONE                      ; the end
SCAN_END:
    JMP END_PRINTING
SCAN_PRINT:
    CLR DEVNUM
    JSR PUTCHR
    BSR SCAN_FILE
    BRA SCAN_CHARACTER

SCAN_BINARY:
    LDX ZERO
    JSR GETCCH
    BEQ SCAN_OFFSET
    JSR SYNCOM
    JSR GETADR
SCAN_OFFSET:
    STX VD3
    JSR END_STATEMENT
SCAN_BLOCK:
    BSR SCAN_FILE
    JSR DGETCH
    PSHS A                          ; the block's type: 0 for one to load
    JSR INWORD
    TFR D,X
    STD VEREND                      ; its length
    JSR INWORD
    ADDD VD3
    STD HOREND                      ; its address
    LDA ,S+
    BNE SCAN_EXEC
SCAN_SKIP:
    JSR DCONIN
    LDB CINBFL
    LBNE IEERR
    LEAX -1,X
    BNE SCAN_SKIP
    LDX #START_TEXT
    BSR SCAN_ADDRESS
    LDX #END_TEXT
    LDD HOREND
    ADDD VEREND
    SUBD #1
    BSR PRINT_ADDRESS
    BRA SCAN_BLOCK
SCAN_EXEC:
    JSR CLSONE
    LDX #EXEC_TEXT
    BSR SCAN_ADDRESS
    BRA SCAN_END

;; Goes back to the file from the screen, and looks for BREAK or a pause at the keyboard.
SCAN_FILE:
    LDA LSTTXT
    STA DEVNUM
    JMP ISCNTC

;; Prints a text and the address in <HOREND>.
;;
;; In:   X = the text, ended by a zero
SCAN_ADDRESS:
    LDD HOREND
;; Prints a text and an address on the screen.
;;
;; In:   X = the text, ended by a zero, D = the address
PRINT_ADDRESS:
    CLR DEVNUM
    BSR PRINT_TEXT
;; Prints a number in hexadecimal.
;;
;; In:   D = the number
PRINT_HEX:
    STD FPA0+2
    BSR HEX_TO_TEXT
    LDX #STRSTK
    STX TEMPPT                      ; forget the string
    LDX #STRBUF+2
;; Prints a text.
;;
;; In:   X = the text, ended by a zero
;; Keeps: A
PRINT_TEXT:
    PSHS A
PRINT_TEXT_NEXT:
    LDA ,X+
    BEQ PRINT_TEXT_DONE
    JSR PUTCHR
    BRA PRINT_TEXT_NEXT
PRINT_TEXT_DONE:
    PULS A,PC
HEX_TO_TEXT:
    JSR HEX_TEXT                    ; which returns to <HEX_TO_TEXT>'s caller, as a function does

; What <SCAN> prints before a file's addresses.
START_TEXT:
    .byte Ascii::CR, "START:", 0
END_TEXT:
    .byte " END:", 0
EXEC_TEXT:
    .byte " EXEC:", 0

;; Runs PRT ON and PRT OFF: prints what goes to the screen on the printer too, or no longer.
PRT:
    CMPA #TK_ON
    BEQ PRT_ON
    CMPA #TK_OFF
    LBNE SNERR
    CLR PRTFLG
    BRA PRT_DONE
;; Turns the printing on, and reads the next character.
PRT_ON:
    LDA #FLAG_ON
    STA PRTFLG
PRT_DONE:
    JMP GETNCH

;; Runs DOS: reads track 34 of drive 0 into memory from <DOSBUF>, and runs it at <DOSBUF>+2 when it starts with OS, as
;; an OS-9 boot track does. Otherwise it starts BASIC cold.
;;
;; Errors: ?IO ERROR when a sector cannot be read
DOS:
    LDX DSKVAR
    LDD #$0200
    STD ,X                          ; read, from drive 0
    LDB #34
    STB 2,X                         ; DCTRK
    LDD #DOSBUF
    STD 4,X                         ; DCBPT
    LDA #1
    STA 3,X                         ; DSEC
DOS_SECTOR:
    JSR DSKCON
    LDA 6,X                         ; DCSTA
    LBNE IOERR
    INC 4,X
    INC 3,X
    LDA 3,X
    CMPA #SECMAX+1
    BLO DOS_SECTOR
    LDD DOSBUF
    CMPD #'O'<<8|'S'
    BNE ADOS_COLD
    JMP DOSBUF+2
;; Starts BASIC cold, from the ROMs.
ADOS_COLD:
    CLR RSTFLG
    CLR SAMREG+30                   ; map type 0
    .byte $3E                       ; an instruction Motorola doesn't document, which resets the CPU

;; The end of <DKINIT>: sets what ADOS starts with, and starts BASIC. No drive's head is on a known track, VERIFY is ON,
;; and the printer gets 9600 bits a second.
ADOS_INIT:
    LDD #$FFFF
    STD DR0TRK
    STD DR0TRK+2
    STA DVERFL
    LDA #1
    STA LPTBTD+1
    LDX #ADOS_CRUNCH
    STX CRUNCH_HOOK
    NOP                             ; other copies of ADOS have CLR CASFLG here, to start with small letters
    NOP
    NOP
    JMP COLDST_RSTFLG

; Unused: " ADOS (C) 1984 AJ FLEXSER" in the VDG's codes, for the text screen.
    .byte $60, $41, $44, $4F, $53, $60, $68, $03, $69, $60, $71, $79, $78, $74, $60, $41
    .byte $4A, $60, $46, $0C, $05, $18, $13, $05, $12
