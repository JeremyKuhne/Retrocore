; retrocore: style=strict
;; MBASIC 5.21: THE LINE EDITOR (INLIN)
;;
;; Reads a line typed at the console into the input buffer, <InputBuffer>, for commands and program lines, AUTO,
;; INPUT, LINE INPUT and RANDOMIZE. It is MBASIC's own CP/M code, which GW-BASIC replaced with its screen editor.
;; In order:
;;
;; - <PromptAndReadLine> prints "? " and reads a line, for RANDOMIZE's prompt; <ReadLine> reads one;
;;   <ReadLine::KeepFlag> is the entry of INPUT and LINE INPUT, which can keep the cursor on the line afterwards
;;   (<CheckSemicolon> notes the semicolon).
;; - The keys: a rubout echoes the characters it deletes between backslashes, backspace erases one, Control-U and
;;   Control-X cancel the line, Control-R retypes it, Control-A edits it, or at its start the previous line, with EDIT's
;;   commands (<EditBuffer>, Console.asm), and Control-C ends the line with carry set. A line feed is stored and starts
;;   a new screen line. Past 255 characters the bell rings, or, loading a program from a file, Line buffer overflow is
;;   the error.
;;
;; Runs at $4B0D-$4C57. The characters come from <ReadLineCharacter> and are echoed through <PrintCharacter>
;; (Console.asm).

;; Prints "? " and reads a line from the console.
;;
;; Out:   HL = the input buffer, less one; or carry = set if Control-C was typed
;; See:   <ReadLine>
;; Also: QINLIN (GWBAS)
.proc PromptAndReadLine
    LD A,$3F
    CALL PrintCharacter
    LD A,$20
    CALL PrintCharacter
    JP ReadLine
.endproc

;; Reads the next character of the line <ReadLine> is reading and handles it.
;;
;; A Control-A ends the line and edits it, as EDIT does a program line; anything else goes to <HandleCharacter>.
;;
;; In:    HL = the next place in the buffer, B = the count of characters in it, plus one
;; Also: INLLOP (GWBAS)
.proc ReadNextCharacter
    CALL ReadLineCharacter
    CP $01                          ; Control-A
    JP NZ,HandleCharacter
    LD [HL],$00                     ; end the line, to edit it
    JP ReadLine::EditPrevious
    Emptied:
    LD [HL],B                       ; rubbed out to the start: B = 0 ends the line, and it starts again
.endproc

;; Reads a line from the console into the input buffer, ending it with a zero.
;;
;; Remarks: the characters are echoed as typed. A rubout echoes the characters it deletes between
;; backslashes; backspace erases one; Control-U and Control-X cancel the line; Control-R retypes it;
;; Control-A edits it, or at its start the previous line; Control-C ends with carry set. A line feed is stored and
;; starts a new screen line. Past 255 characters it rings the bell, or, loading a program from a file, gives
;; Line buffer overflow for that line.
;;
;; Out:   HL = the input buffer, less one; or carry = set if Control-C was typed
;; Errors: Line buffer overflow (23)
;; Entry: KeepFlag = INPUT's and LINE INPUT's, keeping <CheckSemicolon>'s flag to leave the cursor after the line
;; Also: INLIN (GWBAS)
.proc ReadLine
    XOR A
    LD [HeldKey],A                  ; no typed-ahead character
    XOR A
    LD [WorkA],A                    ; echo the carriage return
    ;; Also: SINLIN (GWBAS)
    KeepFlag:
    CALL ReadLineCharacter
    CP $01                          ; Control-A: edit the buffer's line
    JP NZ,StartLine
    ;; Also: INLHLP (GWBAS)
    EditPrevious:
    CALL PrintNewLine
    LD HL,$FFFF                     ; a direct line, shown with "!"
    JP EditBuffer                   ; edit the buffer, as EDIT
    Rubout:
    LD A,[RuboutEcho]               ; already echoing rubouts?
    OR A
    LD A,$5C                        ; the backslash that opens them
    LD [RuboutEcho],A
    JP NZ,EchoDeleted
    DEC B
    JP Z,ReadNextCharacter::Emptied ; an empty line
    CALL PrintCharacter
    INC B
    EchoDeleted:
    DEC B
    DEC HL
    JP Z,Cancel                     ; rubbed out to the start
    LD A,[HL]                       ; echo the deleted character
    CALL PrintCharacter
    JP ReadNextCharacter
    DEC B                           ; never reached
    EchoBackspace:
    DEC HL                          ; the backspace's character is gone
    CALL PrintCharacter
    JP NZ,ReadNextCharacter
    Cancel:
    CALL PrintCharacter             ; the cancel's mark
    CALL PrintNewLine
    StartLine:
    LD HL,InputBuffer               ; an empty buffer
    LD B,$01
    PUSH AF
    XOR A
    LD [RuboutEcho],A               ; not echoing rubouts
    POP AF
.endproc

;; Handles a character typed into the line <ReadLine> is reading.
;;
;; In:    A = the character, HL = the next place in the buffer, B = the count of characters in it, plus one
.proc HandleCharacter
    LD C,A
    CP $7F                          ; rubout
    JP Z,ReadLine::Rubout
    LD A,[RuboutEcho]
    OR A
    JP Z,NotRubout
    LD A,$5C                        ; close the rubouts' echo
    CALL PrintCharacter
    XOR A
    LD [RuboutEcho],A
    NotRubout:
    LD A,C
    CP $07                          ; bell: stored
    JP Z,StoreTypedCharacter
    CP $03                          ; Control-C: echo "^C", return carry
    CALL Z,EchoControlCharacter
    SCF
    RET Z
    CP Ascii::CR                    ; Return: the end
    JP Z,EndTypedLine
    CP Ascii::HT                    ; tab: stored
    JP Z,StoreTypedCharacter
    CP Ascii::LF                    ; line feed
    JP NZ,NotLineFeed
    DEC B
    JP Z,ReadLine                   ; ignored first
    INC B
    JP StoreTypedCharacter
    NotLineFeed:
    CP $15                          ; Control-U: echo "^U" and start again
    CALL Z,EchoControlCharacter
    JP Z,ReadLine
    CP Ascii::BS                    ; backspace
    JP NZ,NotBackspace
    DEC B
    JP Z,ReadLine::KeepFlag         ; nothing to erase
    CALL PrintCharacter             ; back, a space, and back
    LD A,$20
    CALL PrintCharacter
    LD A,$08
    JP ReadLine::EchoBackspace
    NotBackspace:
    CP $18                          ; Control-X: "#" and start again
    JP NZ,NotControlX
    LD A,$23
    JP ReadLine::Cancel
    NotControlX:
    CP $12                          ; Control-R: retype the line
    JP NZ,NotControlR
    PUSH BC
    PUSH DE
    PUSH HL
    LD [HL],$00
    CALL PrintNewLine
    LD HL,InputBuffer
    CALL PrintExpandedLine          ; print the line
    POP HL
    POP DE
    POP BC
    JP ReadNextCharacter
    NotControlR:
    CP Ascii::SP                    ; other control characters are ignored
    JP C,ReadNextCharacter
.endproc

;; Stores and echoes a character of the line <ReadLine> is reading, or rings the bell if the buffer is full.
;;
;; In:    C = the character, HL = the next place in the buffer, B = the count of characters in it, plus one
;; Errors: Line buffer overflow (23), when the line comes from a file
.proc StoreTypedCharacter
    LD A,B
    OR A
    JP NZ,Store                     ; room
    PUSH HL
    LD HL,[ActiveFile]              ; reading a file?
    LD A,H
    OR L
    POP HL
    LD A,$07                        ; no: ring the bell
    JP Z,Echo
    LD HL,InputBuffer
    CALL ReadLineNumber             ; DE = the line's number
    EX DE,HL
    LD [CurrentLine],HL             ; for the error message
    JP LineBufferOverflow           ; Line buffer overflow
    Store:
    LD A,C
    LD [HL],C
    INC HL
    INC B
    Echo:
    CALL PrintCharacter
    SUB Ascii::LF                   ; a line feed?
    JP NZ,ReadNextCharacter
    LD [CursorColumn],A             ; the column is 0
    LD A,Ascii::CR                  ; and a carriage return to go with it
    CALL PrintCharacter
    SkipNull:
    CALL ReadLineCharacter          ; skip nulls
    OR A
    JP Z,SkipNull
    CP Ascii::CR                    ; and the Return that follows the line feed
    JP Z,ReadNextCharacter
    JP HandleCharacter
.endproc

;; Ends the line <ReadLine> is reading, at a Return.
;;
;; Out:   HL = the input buffer, less one, carry = clear
;; Also: INLRET (GWBAS)
.proc EndTypedLine
    LD A,[WorkA]                    ; INPUT;?
    OR A
    JP Z,FinishTypedLine            ; end it and echo the Return
    XOR A
    LD [HL],A
    LD HL,InputBuffer-1
    RET
.endproc

;; Notes a semicolon after INPUT or LINE INPUT, which leaves the cursor after the typed line.
;;
;; In:    A = the character at HL, HL = the text
;; Out:   WorkA = ';' after a semicolon, else 0; HL = after it, A = the character there, both unchanged
;;   without one
;; Also: SCNSEM (GWBAS)
.proc CheckSemicolon
    PUSH AF
    LD A,$00
    LD [WorkA],A
    POP AF
    CP $3B
    RET NZ
    LD [WorkA],A
    JP GetNextCharacter
.endproc
