; retrocore: style=strict

;; Dr. LOGO's screen, keyboard, printer, joysticks and sound. It calls the firmware through <Extended::CallFirmware>,
;; and the BIOS by the addresses in its jump table.
;;
;; The graphics are at the top of the screen, and the text's window below them.

.scope LogoDevices continued

;; Ends LOGO: restores what <Start> has changed, and starts CP/M again.
.proc End
    LD A,[ModeBefore]
    CALL Extended::CallFirmware
    .word Screen::SetMode
    LD A,[SaveBefore]
    CALL Extended::CallFirmware
    .word Extended::SetRegisterSave
    RST $00                             ; it doesn't return
.endproc

;; Prepares the screen for LOGO.
.proc Start
    XOR A
    LD [IsCursorOff],A
    DEC A                               ; $FF: nothing is known about the text
    LD [TextStart],A
    CALL Extended::CallFirmware
    .word Screen::GetMode
    LD [ModeBefore],A
    XOR A
    CALL Extended::CallFirmware
    .word Extended::SetRegisterSave
    LD [SaveBefore],A
    RET
.endproc

;; Shows a screen of text only.
.proc ShowText
    PUSH BC
    LD A,[TextMode]
    CALL SetMode
    LD A,$81                            ; text from the first line on, and no graphics
    LD [TextStart],A
    CALL ShowCursor
    POP BC
    RET
.endproc

;; Sets the first line of the text on a screen with graphics, and the parts of the screen for both.
;; In: SP = the stack, which after the return address has the line, counted from 1, or 0 for no text
.proc SetTextStart
    PUSH BC
    LD HL,4
    ADD HL,SP
    LD A,[TextStart]
    CP [HL]
    JP Z,Done                           ; it is the same
    PUSH HL
    PUSH AF
    CALL HideCursor
    POP AF
    OR A
    LD A,[GraphicsMode]
    CALL M,SetMode                      ; there was text only: goes to the mode for graphics

    ; Keeps the cursor on the line of the screen where it is. This is wrong if there was no text, or at the start.
    CALL Extended::CallFirmware
    .word Text::GetCursor
    LD A,[TextStart]
    AND $7F
    DEC A
    ADD A,L                             ; counted from the screen's top
    LD L,A
    EX [SP],HL
    LD A,[HL]
    LD [TextStart],A
    SUB 1
    LD L,A                              ; the window's top row, counted from 0
    JP NC,SetWindow
    LD L,TEXT_LINES-1                   ; no text: only the last line
    SetWindow:
    LD A,[RightColumn]
    LD H,A
    LD D,0
    LD E,TEXT_LINES-1
    CALL Extended::CallFirmware
    .word Text::SetWindow
    POP HL
    CALL PutCursor
    LD HL,SCREEN_HEIGHT/2-1
    LD [HalfHeight],HL
    LD HL,0
    LD DE,SCREEN_HEIGHT-1
    LD A,[TextStart]
    OR A
    JP Z,SetGraphics
    LD L,A
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    DEC HL
    LD [HalfHeight],HL                  ; a text line is 16 points of graphics high: half of it for each, less 1
    INC HL
    ADD HL,HL                           ; the height with the text's first line, less 1
    DEC HL
    CALL Negate
    ADD HL,DE                           ; the lowest y, that of the text's first line
    SetGraphics:
    LD [BottomY],HL
    CALL Extended::CallFirmware
    .word Graphics::SetWindowHeight

    ; The origin is the center of this window.
    LD HL,[HalfHeight]
    INC HL
    CALL Negate
    LD DE,SCREEN_HEIGHT
    ADD HL,DE
    LD DE,SCREEN_WIDTH/2
    CALL Extended::CallFirmware
    .word Graphics::SetOrigin
    LD A,[TextStart]
    OR A
    CALL NZ,ShowCursor
    Done:
    POP BC
    RET
.endproc

;; Clears lines of the screen, over its whole width. For all 25 lines it clears only the text's window.
;; In: SP = the stack, which after the return address has the first and the last line on the screen, counted from 1
.proc ClearLines
    PUSH BC
    CALL HideCursor
    CALL GetTwoArguments
    CALL GetBox
    JP C,Done
    JP NZ,Part                          ; only a part of the screen
    CALL Extended::CallFirmware
    .word Text::ClearWindow
    JP Done
    Part:
    LD A,B
    CALL Extended::CallFirmware
    .word Screen::FillBox
    Done:
    CALL ShowCursor
    POP BC
    RET
.endproc

;; Moves lines of the text up by one.
;; In: SP = the stack, which after the return address has the first and the last line, counted from 1
.proc ScrollLines
    LD A,[TextStart]
    OR A
    RET Z                               ; there is no text
    PUSH BC
    CALL HideCursor
    CALL GetTwoArguments
    CALL GetBox
    JP C,Done
    LD A,B
    LD B,$FF                            ; up
    JP NZ,Part                          ; only a part of the screen
    CALL Extended::CallFirmware
    .word Screen::HardwareRoll
    JP Done
    Part:
    CALL Extended::CallFirmware
    .word Screen::SoftwareRoll
    Done:
    CALL ShowCursor
    POP BC
    RET
.endproc

;; Gives the place of text lines for the firmware.
;; In: L, E = the first and the last line, counted from 1
;; Out: H, D, L, E = the columns and rows of the box, from 0; B = the byte for the paper; carry = set if a line is too
;;   large; zero = set if it is the whole screen
.proc GetBox
    CALL Extended::CallFirmware
    .word Text::GetPaper
    CALL Extended::CallFirmware
    .word Screen::EncodeInk
    LD B,A
    DEC E
    DEC L
    LD H,0
    LD A,[RightColumn]
    LD D,A
    LD A,TEXT_LINES-1
    CP L
    RET C
    CP E
    RET C
    LD A,E
    XOR TEXT_LINES-1
    RET NZ
    LD A,L
    OR A
    RET
.endproc

;; Moves the text cursor.
;; In: SP = the stack, which after the return address has the column and the line on the screen, counted from 1
.proc SetCursor
    PUSH BC
    CALL GetTwoArguments
    POP BC
    LD H,L
    LD L,E
    ; Falls into PutCursor.
.endproc

;; Moves the text cursor.
;; In: H, L = the column and the line on the screen, counted from 1
.proc PutCursor
    LD A,[TextStart]
    AND $7F
    DEC A                               ; the lines above the window
    LD E,A
    LD A,L
    SUB E
    LD L,A
    CALL Extended::CallFirmware
    .word Text::SetCursor
    RET
.endproc

;; Sets the screen mode, and notes the last column.
;; In: A = the mode
.proc SetMode
    CALL Extended::CallFirmware
    .word Screen::SetMode
    CALL Extended::CallFirmware
    .word Text::GetWindow
    LD A,D
    LD [RightColumn],A
    RET
.endproc

;; Turns the text cursor off, if it is on.
.proc HideCursor
    LD HL,$48
    LD A,[HL]
    OR A
    RET NZ
    DEC [HL]
    CALL Extended::CallFirmware
    .word Text::DisableCursor
    RET
.endproc

;; Turns the text cursor on, if it is off.
.proc ShowCursor
    LD HL,$48
    LD A,[HL]
    OR A
    RET Z
    INC [HL]
    CALL Extended::CallFirmware
    .word Text::EnableCursor
    RET
.endproc

;; Gets the low bytes of two arguments for a routine that has pushed BC.
;; In: SP = the stack, with the return address, BC, the caller's return address and the two arguments
;; Out: L, E = the arguments
.proc GetTwoArguments
    LD HL,8
    ADD HL,SP
    LD E,[HL]
    DEC HL
    DEC HL
    LD L,[HL]
    RET
.endproc

;; Draws a point.
;; In: SP = the stack, which after the return address has x and y of the point, the pen in the low byte, and one of
;;   <Pens> in the high one
.proc PlotDot
    PUSH BC
    LD HL,9                             ; the high byte of the third argument
    ADD HL,SP
    CALL UsePen
    CALL GetY
    PUSH DE                             ; y, and x comes next
    CALL GetX
    POP HL
    CALL Extended::CallFirmware
    .word Graphics::PlotAbsolute
    POP BC
    RET
.endproc

;; Draws a line.
;; In: SP = the stack, which after the return address has x and y of the start, and of the end, the pen in the low byte,
;;   and one of <Pens> in the high one
.proc PlotLine
    PUSH BC
    LD HL,$0D                           ; the high byte of the last argument
    ADD HL,SP
    CALL UsePen
    CALL GetY                           ; the end
    PUSH DE
    CALL GetX
    EX [SP],HL
    CALL Extended::CallFirmware
    .word Graphics::MoveAbsolute
    POP HL
    CALL GetY                           ; the start
    PUSH DE
    CALL GetX
    POP HL
    CALL Extended::CallFirmware
    .word Graphics::LineAbsolute
    POP BC
    RET
.endproc

;; Clears the graphics.
;; In: SP = the stack, which after the return address has the background's pen, which isn't used, the highest y of a
;;   point, counted from the top
.proc ClearGraphics
    PUSH BC
    LD HL,7                             ; the second argument
    ADD HL,SP
    CALL GetArgument
    EX DE,HL
    CALL Negate
    LD DE,SCREEN_HEIGHT-1
    PUSH DE
    ADD HL,DE
    EX DE,HL                            ; DE = the lowest line, as the firmware counts it
    LD HL,[BottomY]
    EX DE,HL
    CALL Compare
    JP NC,Clear                         ; but not under the graphics
    EX DE,HL
    Clear:
    POP DE
    PUSH DE
    CALL Extended::CallFirmware
    .word Graphics::SetWindowHeight
    CALL Extended::CallFirmware
    .word Graphics::ClearWindow
    POP DE
    LD HL,[BottomY]                     ; as it was
    CALL Extended::CallFirmware
    .word Graphics::SetWindowHeight
    POP BC
    RET
.endproc

; retrocore: ignore=keeps:BC -- the firmware's two routines keep it
;; Sets the pen for graphics, and how it changes the points.
;; In: HL = the high byte of an argument with the pen and one of <Pens>
;; Out: HL = the high byte of the argument before it
;; Keeps: BC
.proc UsePen
    CALL GetArgument
    LD A,D
    DEC A
    CP Pens::REVERSE-1                  ; A = 1 for <Pens::REVERSE>: exclusive-or
    JP Z,Set
    XOR A                               ; 0 for the others: the pen's color
    Set:
    PUSH HL
    CALL Extended::CallFirmware
    .word Screen::SetAccess
    POP HL
    LD A,E
    CALL Extended::CallFirmware
    .word Graphics::SetPen
    RET
.endproc

;; Gives 0. Nothing calls it.
;; Out: HL = 0
.proc GetZero
    LD HL,0
    RET
.endproc

;; Gets an argument that is y of a point, for the firmware.
;; In: HL = its high byte
;; Out: DE = y from the center up; HL = the high byte of the argument before it
;; Keeps: BC
.proc GetY
    CALL GetArgument
    PUSH HL
    LD HL,[HalfHeight]
    EX DE,HL
    CALL Negate
    ADD HL,DE
    EX DE,HL
    POP HL
    RET
.endproc

;; Gets an argument that is x of a point, for the firmware.
;; In: HL = its high byte
;; Out: DE = x from the center; HL = the high byte of the argument before it
;; Keeps: BC
.proc GetX
    CALL GetArgument
    PUSH HL
    LD HL,-SCREEN_WIDTH/2 & $FFFF
    ADD HL,DE
    EX DE,HL
    POP HL
    RET
.endproc

;; Gets an argument.
;; In: HL = its high byte
;; Out: DE = the argument; A = its low byte; HL = the high byte of the argument before it
;; Keeps: BC
.proc GetArgument
    LD D,[HL]
    DEC HL
    LD E,[HL]
    DEC HL
    LD A,E
    RET
.endproc

;; TT: shows text at the turtle's place in the graphics.
;; In: SP = the stack, which after the return address has x and y of the point, the text, with 0 at its end, the pen in
;;   the low byte, and one of <Pens> in
;;   the high one
.proc ShowTurtleText
    PUSH BC
    LD HL,$0B                           ; the high byte of the last argument
    ADD HL,SP
    CALL UsePen
    CALL GetArgument
    PUSH DE                             ; the text
    CALL GetY
    PUSH DE
    CALL GetX
    POP HL
    CALL Extended::CallFirmware
    .word Graphics::MoveAbsolute
    LD A,$FF                            ; characters go to the graphics cursor
    CALL Extended::CallFirmware
    .word Text::SetGraphicCharacters
    POP HL
    Next:
    LD A,[HL]
    INC HL
    OR A
    CALL NZ,Text::Output                ; not through <Extended::CallFirmware>
    JP NZ,Next
    XOR A                               ; characters go to the text cursor again
    CALL Extended::CallFirmware
    .word Text::SetGraphicCharacters
    POP BC
    RET
.endproc

;; Does nothing. <Turtle::SetBackground> calls it.
.proc BackgroundChanged
    RET
.endproc

;; SETPAL: sets the color of a pen.
;; In: SP = the stack, which after the return address has the pen, the levels of red, green and blue, from 0 to 2
.proc SetPalette
    PUSH BC
    LD HL,$0B                           ; the high byte of the last argument
    ADD HL,SP
    CALL GetLevel
    LD B,A                              ; blue
    CALL GetLevel
    LD C,A
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,C                             ; 9 times green
    ADD A,B
    LD B,A
    CALL GetLevel
    LD C,A
    ADD A,A
    ADD A,C                             ; 3 times red
    ADD A,B
    LD B,A
    LD C,A                              ; both colors for flashing are the same
    CALL GetArgument
    CALL Extended::CallFirmware
    .word Screen::SetInk
    POP BC
    RET
.endproc

;; Gets an argument that is the level of a color.
;; In: HL = its high byte
;; Out: A = the level, with 0 for 3; HL = the high byte of the argument before it
;; Keeps: BC
.proc GetLevel
    CALL GetArgument
    AND 3
    CP 3
    RET C
    XOR A
    RET
.endproc

;; PAL: gives the color of a pen.
;; In: SP = the stack, which after the return address has the pen
;; Out: HL = <InkLevels>
.proc GetPalette
    PUSH BC
    LD HL,5
    ADD HL,SP
    CALL GetArgument
    CALL Extended::CallFirmware
    .word Screen::GetInk
    LD HL,InkLevels
    LD A,6
    Next:
    LD [HL],0
    INC HL
    DEC A
    JP NZ,Next
    LD L,B
    LD H,9
    CALL Divide                         ; A = green
    LD [InkLevels+2],A
    LD H,3
    CALL Divide
    LD [InkLevels],A                    ; red
    LD A,L                              ; blue
    LD [InkLevels+4],A
    LD HL,InkLevels
    POP BC
    RET
.endproc

;; Reads a character from the console.
;; Out: HL = the character
.proc ReadKey
    LD DE,BiosEntry::CONSOLE_INPUT
    LD HL,4                             ; no argument, but <CallBiosWith> gets one
    CALL CallBiosWith
    LD H,0
    RET
.endproc

;; Tells if the console has a character.
;; Out: L = $FF if it has, or 0
.proc KeyReady
    LD DE,BiosEntry::CONSOLE_STATUS
    JP CallBios
.endproc

;; Writes a character to the console, unless there is no text on the screen.
;; In: SP = the stack, which after the return address has the character
.proc WriteCharacter
    LD A,[TextStart]
    OR A
    RET Z
    LD DE,BiosEntry::CONSOLE_OUTPUT
    JP CallBios
.endproc

;; Sounds the bell, unless there is no text on the screen.
.proc Beep
    LD L,Ascii::BEL
    PUSH HL
    CALL WriteCharacter
    POP HL
    RET
.endproc

;; Gives the address of the <BDOS>'s entry, which LOGO takes as the end of its memory.
;; Out: HL = the address
.proc GetMemoryEnd
    LD HL,[BDOS_JUMP+1]
    RET
.endproc

;; Tells if the printer can take a character.
;; Out: L = $FF if it can, or 0
.proc PrinterReady
    LD DE,BiosEntry::LIST_STATUS
    JP CallBios
.endproc

;; Writes a character to the printer.
;; In: SP = the stack, which after the return address has the character
.proc WritePrinter
    LD DE,BiosEntry::LIST_OUTPUT
    ; Falls into CallBios.
.endproc

;; Calls a routine of the BIOS.
;; In: DE = the address in the BIOS's jump table, less that of the warm start; on the stack: the argument
;; Out: L, H = A of the routine; zero = set for 0
.proc CallBios
    LD HL,2
    ; Falls into CallBiosWith.
.endproc

;; Calls a routine of the BIOS.
;; In: DE = as for <CallBios>; HL = the distance of the argument on the stack
;; Out: L, H = A of the routine; zero = set for 0
.proc CallBiosWith
    ADD HL,SP
    PUSH BC
    LD C,[HL]
    LD HL,[WARM_START_JUMP+1]           ; the BIOS's second jump
    ADD HL,DE
    LD A,[HL]                           ; HL = the routine
    INC HL
    LD H,[HL]
    LD L,A
    CALL GoToHl
    LD L,A
    LD H,A
    OR A
    POP BC
    RET
.endproc

;; Goes to the address in HL.
;; In: HL = the address
.proc GoToHl
    JP [HL]
.endproc

;; PADDLE: gives the direction of a joystick.
;; In: SP = the stack, which after the return address has 0 for the first joystick
;; Out: HL = 0 for up, and so on clockwise to 7; or 255 if it isn't moved
.proc GetPaddle
    LD HL,2
    ADD HL,SP
    CALL GetJoystick
    LD HL,Directions
    AND %1111
    LD E,A
    LD D,0
    ADD HL,DE
    LD L,[HL]
    LD H,0
    RET
.endproc

;; The directions for the joystick's four contacts, in bits 0 to 3: up, down, left and right.
Directions:
    .byte 255, 0, 4, 255, 6, 7, 5, 6    ; without the right one
    .byte 2, 1, 3, 2, 255, 0, 4, 255    ; with it

;; BUTTONP: tells if a button of a joystick is pressed.
;; In: SP = the stack, which after the return address has 0 for the first joystick
;; Out: HL = 1 if one is, or 0
.proc IsButtonPressed
    LD HL,2
    ADD HL,SP
    CALL GetJoystick
    LD HL,0
    AND %110000
    RET Z
    INC HL
    RET
.endproc

; retrocore: ignore=keeps:BC -- the firmware's routine keeps it
;; Gets the state of a joystick.
;; In: HL = the address of the number, 0 for the first one
;; Out: A = the contacts, as the firmware gives them
;; Keeps: BC, HL
.proc GetJoystick
    EX DE,HL
    CALL Extended::CallFirmware
    .word Keyboard::GetJoysticks
    EX DE,HL
    LD A,[HL]
    OR A
    LD A,D
    RET Z
    LD A,E
    RET
.endproc

;; SOUND: puts a sound into the queues, and waits while they are full.
;; In: SP = the stack, which after the return address has the address of the sound's 9 bytes
.proc QueueSound
    PUSH BC
    LD HL,5
    ADD HL,SP
    CALL GetArgument
    LD HL,-10 & $FFFF
    ADD HL,SP
    LD SP,HL
    PUSH HL
    LD B,9                              ; a copy, because the firmware needs it in the middle of the memory
    Next:
    LD A,[DE]
    LD [HL],A
    INC DE
    INC HL
    DEC B
    JP NZ,Next
    POP HL
    PUSH HL
    Wait:
    CALL Extended::CallFirmware
    .word Sound::QueueSound
    JP NC,Wait
    POP HL
    LD DE,10
    ADD HL,DE
    LD SP,HL
    POP BC
    RET
.endproc

;; ENT: sets a tone envelope.
;; In: SP = the stack, which after the return address has the address of its number, and then its bytes
.proc SetToneEnvelope
    PUSH BC
    LD HL,5
    ADD HL,SP
    CALL GetArgument
    LD HL,-18 & $FFFF
    ADD HL,SP
    LD SP,HL
    PUSH HL
    LD B,17
    Next:
    LD A,[DE]
    LD [HL],A
    INC DE
    INC HL
    DEC B
    JP NZ,Next
    POP HL
    PUSH HL
    LD A,[HL]                           ; A = the number
    INC HL
    CALL Extended::CallFirmware
    .word Sound::SetToneEnvelope
    POP HL
    LD DE,18
    ADD HL,DE
    LD SP,HL
    POP BC
    RET
.endproc

;; ENV: sets a volume envelope.
;; In: SP = the stack, which after the return address has the address of its number, and then its bytes
.proc SetVolumeEnvelope
    PUSH BC
    LD HL,5
    ADD HL,SP
    CALL GetArgument
    LD HL,-18 & $FFFF
    ADD HL,SP
    LD SP,HL
    PUSH HL
    LD B,17
    Next:
    LD A,[DE]
    LD [HL],A
    INC DE
    INC HL
    DEC B
    JP NZ,Next
    POP HL
    PUSH HL
    LD A,[HL]                           ; A = the number
    INC HL
    CALL Extended::CallFirmware
    .word Sound::SetVolumeEnvelope
    POP HL
    LD DE,18
    ADD HL,DE
    LD SP,HL
    POP BC
    RET
.endproc

;; RELEASE: lets sounds go on that wait with the hold bit.
;; In: SP = the stack, which after the return address has a bit for each channel
.proc ReleaseSound
    PUSH BC
    LD HL,4
    ADD HL,SP
    LD A,[HL]
    CALL Sound::ReleaseChannels         ; not through <Extended::CallFirmware>
    POP BC
    RET
.endproc

;; Compares two numbers without a sign.
;; In: HL, DE = the numbers
;; Out: carry = set if HL is lower; zero = set if they are the same
;; Keeps: A, BC, DE, HL
.proc Compare
    PUSH BC
    LD B,A
    LD A,H
    CP D
    JP NZ,Done
    LD A,L
    CP E
    Done:
    LD A,B
    POP BC
    RET
.endproc

;; Changes the sign of a number.
;; In: HL = the number
;; Out: HL = the opposite number
;; Keeps: A, F, BC, DE
.proc Negate
    PUSH AF
    LD A,H
    CPL
    LD H,A
    LD A,L
    CPL
    LD L,A
    INC HL
    POP AF
    RET
.endproc

;; Divides a byte.
;; In: L = the dividend; H = the divisor
;; Out: carry = set; A = the quotient; L = the remainder; or carry = clear if the divisor is 0
;; Changes: F, H
;; Keeps: BC, DE
.proc Divide
    LD A,H
    OR A
    RET Z
    PUSH BC
    LD B,8
    LD C,H
    LD H,0
    Next:
    OR A
    LD A,L
    RLA
    LD L,A
    LD A,H
    RLA
    LD H,A
    CP C
    JP C,Smaller
    SUB C
    LD H,A
    LD A,L
    OR 1
    LD L,A
    Smaller:
    DEC B
    JP NZ,Next
    LD A,L
    LD L,H
    POP BC
    SCF
    RET
.endproc

.endscope
