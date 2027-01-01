; retrocore: style=strict
;; The portable macros' routines on the IBM PC, the PC XT, the PC AT, the PCjr and the Tandy 1000: DOS's console, or the
;; BIOS's
;;
;; `rc/8088.inc` includes it inside <Rc> on those machines. An `msdos` program writes and reads through DOS, which
;; edits a line as it edits a command: Backspace rubs out, Escape gives the line up for a new one, and keys past the
;; line's room beep. Ctrl+C ends the program there, as it ends any that reads through DOS. A `bare` program has the
;; BIOS alone, whose services write a character and read a key but no line, so <GetLine> edits one itself: Backspace
;; rubs out, Escape rubs out the whole line, and keys past its room are dropped, unseen. DOS has no call that clears
;; the screen, so <Clear> uses the BIOS in both.

.if .defined(RC_ENV_MSDOS)
;; The most characters DOS's line editor takes, as its buffer's length is a byte and counts the Return.
LINE_MOST = 254

.section BSS

;; The buffer of DOS's `DOS_READ_LINE`: the most characters it takes, the count it read, then the characters.
.struct ConsoleBuffer
    ;; The most characters the line takes, the Return among them, which <GetLine> sets.
    MAXIMUM_LENGTH .byte
    ;; The characters that DOS read, without the Return.
    LENGTH .byte
    ;; The characters, and then the Return.
    CHARACTERS .res LINE_MOST + 1
.endstruct

;; The line DOS reads, before <GetLine> copies it to the program's buffer.
LineBlock:
    .res .sizeof(ConsoleBuffer)

.section CODE

;; Writes a character through DOS; <RC_NEWLINE> writes a Return and a line feed.
;; In: AL = the character, in ASCII
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
.proc PutChar
    push ax
    push dx
    mov  dl,al
    mov  ah,DOS_WRITE_CHARACTER
    int  INT_DOS
    cmp  dl,RC_NEWLINE
    jne  Written
    mov  dl,LINE_FEED
    mov  ah,DOS_WRITE_CHARACTER
    int  INT_DOS

    Written:
    pop  dx
    pop  ax
    ret
.endproc

;; Waits for a key, without showing it. A key with no character is passed over, with the code that DOS gives after
;; its 0.
;; Out: AL = its character, in ASCII; <RC_NEWLINE> for Enter
;; Changes: AH
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc GetKey
    mov  ah,DOS_READ_KEY
    int  INT_DOS
    or   al,al
    jnz  Read
    mov  ah,DOS_READ_KEY
    int  INT_DOS
    jmps GetKey

    Read:
    ret
.endproc

;; Reads a line through DOS's line editor, copies it to the program's buffer and ends it with its 0, then starts a
;; new line, as DOS leaves the cursor on the line read.
;; Out: AX = the line's characters, without the 0
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc GetLine
    push bx
    push dx
    push si
    push di
    mov  al,[LineRoom]
    cmp  al,LINE_MOST
    jbe  Fits
    mov  al,LINE_MOST

    Fits:
    ; The Return takes a place too.
    inc  al
    mov  [LineBlock + ConsoleBuffer::MAXIMUM_LENGTH],al
    mov  dx,LineBlock
    mov  ah,DOS_READ_LINE
    int  INT_DOS
    mov  al,RC_NEWLINE
    call PutChar

    mov  bl,[LineBlock + ConsoleBuffer::LENGTH]
    xor  bh,bh
    push bx
    mov  si,LineBlock + ConsoleBuffer::CHARACTERS
    mov  di,[LineBuffer]
    mov  BYTE [bx + di],0

    ; From the last character to the first.
    NextCharacter:
    or   bx,bx
    jz   Copied
    dec  bx
    mov  al,[bx + si]
    mov  [bx + di],al
    jmps NextCharacter

    Copied:
    pop  ax
    pop  di
    pop  si
    pop  dx
    pop  bx
    ret
.endproc

;; Goes back to DOS's prompt, with no error for a batch file. It never returns.
.proc Exit
    mov  al,0
    mov  ah,DOS_EXIT
    int  INT_DOS
.endproc
.else
;; Writes a character through the BIOS on the page shown; <RC_NEWLINE> writes a Return and a line feed.
;; In: AL = the character, in ASCII
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
.proc PutChar
    push ax
    cmp  al,RC_NEWLINE
    jne  Write
    call WriteCharacter
    mov  al,Ascii::LF

    Write:
    call WriteCharacter
    pop  ax
    ret
.endproc

;; Writes a character as it is, in a graphics mode in the color of <TEXT_ATTRIBUTE>.
;; In: AL = the character
;; Changes: AX
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc WriteCharacter
    push bx
    push bp
    push ax
    mov  ah,VIDEO_GET_MODE
    int  INT_VIDEO
    pop  ax
    mov  bl,TEXT_ATTRIBUTE
    mov  ah,VIDEO_TELETYPE
    int  INT_VIDEO
    pop  bp
    pop  bx
    ret
.endproc

;; Waits for a key, without showing it. A key with no character is passed over.
;; Out: AL = its character, in ASCII; <RC_NEWLINE> for Enter
;; Changes: AH
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc GetKey
    mov  ah,KEYBOARD_READ
    int  INT_KEYBOARD
    or   al,al
    jz   GetKey
    ret
.endproc

;; Reads a line into the program's buffer, showing it as it is typed, and ends it with its 0. Of the keys with a
;; character, those of ASCII's printing ones go in the line.
;; Out: AX = the line's characters, without the 0
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc GetLine
    push bx
    push si
    mov  si,[LineBuffer]
    xor  bx,bx

    NextKey:
    call GetKey
    cmp  al,RC_NEWLINE
    je   Ended
    cmp  al,Ascii::BS
    je   Backspace
    cmp  al,Ascii::ESC
    je   Cancel
    cmp  al,' '
    jb   NextKey
    cmp  al,Ascii::DEL
    jae  NextKey
    cmp  bl,[LineRoom]
    jae  NextKey
    mov  [bx + si],al
    inc  bx
    call PutChar
    jmps NextKey

    Backspace:
    or   bx,bx
    jz   NextKey
    dec  bx
    call RubOut
    jmps NextKey

    Cancel:
    or   bx,bx
    jz   NextKey
    dec  bx
    call RubOut
    jmps Cancel

    Ended:
    mov  BYTE [bx + si],0
    call PutChar
    mov  ax,bx
    pop  si
    pop  bx
    ret
.endproc

;; Blanks the character before the cursor, which goes there: at the start of a row, to the end of the row above.
;; Changes: AX
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc RubOut
    push bx
    push cx
    push dx
    push bp
    mov  ah,VIDEO_GET_MODE
    int  INT_VIDEO
    push ax
    mov  ah,VIDEO_GET_CURSOR
    int  INT_VIDEO
    pop  ax
    sub  dl,1
    jnc  SameRow
    mov  dl,ah
    dec  dl
    dec  dh

    SameRow:
    mov  ah,VIDEO_SET_CURSOR
    int  INT_VIDEO
    mov  cx,1
    mov  bl,TEXT_ATTRIBUTE
    mov  al,' '
    mov  ah,VIDEO_WRITE_CHARACTER_ONLY
    int  INT_VIDEO
    pop  bp
    pop  dx
    pop  cx
    pop  bx
    ret
.endproc

;; Waits for good, as a bare program has no system to go back to.
.proc Exit
    jmps Exit
.endproc
.endif

;; A character's attribute, light gray on black, which is how DOS and the BIOS start the screen. In a graphics mode the
;; low bits are the color: light gray of 16, and the last of 4 or 2.
TEXT_ATTRIBUTE = $07

;; The mode of the monochrome adapter, the one text mode after <MODE_GRAPHICS_320>.
MODE_MONOCHROME = 7

;; The BIOS's service, for AX, that tells how many rows there are, which only the EGA's and the VGA's BIOS has. The
;; others change nothing.
READ_ROWS = $1130

;; Clears the page shown, through the BIOS, and puts the cursor at its top left. With an EGA or a VGA it clears all of
;; the rows, which can be 43 or 50.
;; Changes: AX
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc Clear
    push bx
    push cx
    push dx
    push bp
    push es
    mov  ah,VIDEO_GET_MODE
    int  INT_VIDEO
    push bx

    ; The last row, in DL, which stays as it is without the service. The service changes CX, BP and ES too.
    push ax
    mov  dl,SCREEN_ROWS - 1
    mov  bh,0
    mov  ax,READ_ROWS
    int  INT_VIDEO
    pop  ax
    mov  dh,dl

    ; The rows are cleared to the attribute in text and to the background, 0, in graphics. The EGA's BIOS and the VGA's
    ; give bit 7 with a mode that was set without clearing the memory.
    and  al,$7F
    mov  bh,TEXT_ATTRIBUTE
    cmp  al,MODE_GRAPHICS_320
    jb   Fill
    cmp  al,MODE_MONOCHROME
    je   Fill
    xor  bh,bh

    Fill:
    xor  cx,cx
    mov  dl,ah
    dec  dl
    mov  al,0
    mov  ah,VIDEO_SCROLL_UP
    int  INT_VIDEO
    pop  bx
    xor  dx,dx
    mov  ah,VIDEO_SET_CURSOR
    int  INT_VIDEO
    pop  es
    pop  bp
    pop  dx
    pop  cx
    pop  bx
    ret
.endproc
