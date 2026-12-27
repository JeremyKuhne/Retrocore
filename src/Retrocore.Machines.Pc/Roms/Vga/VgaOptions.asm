; retrocore: style=strict

;; Interrupt $10's AH = 15 and $12: the mode, and the VGA's options.

;; Interrupt $10, AH = 15: reads the mode.
;; Out: AL = the mode, with bit 7 set when the last mode was set without clearing the memory; AH = the columns, BH = the
;;     page shown
.proc ReadMode
    mov ah, [Columns]
    mov bh, [DisplayPage]
    mov al, [EgaState]
    and al, MEMORY_KEPT
    or al, [DisplayMode]

    ; BX goes back as it is now.
    pop di
    pop si
    pop cx
    pop cx
    pop dx
    pop ds
    pop es
    pop bp
    iret
.endproc

;; Interrupt $10, AH = $12: tells what the EGA's variables say, or sets one of the VGA's options.
;; In: BL = $10 to read the state, $20 to make <PrintScreen> the one that prints the screen; $30 for the lines of the
;;     text modes from the next mode on: AL = 0 for 200, 1 for 350, 2 for 400; $31 for setting the palette and the
;;     colors with a mode: AL = 0 to do it, 1 not to; $32 for the processor's use of the adapter: AL = 0 to allow it, 1
;;     not to; $33 for gray colors: AL = 0 to make them, 1 not to; $34 for the change of the cursor's lines from a
;;     CGA's: AL = 0 to do it, 1 not to; $35 to switch between the board's display and the VGA: AL = 0 to switch the VGA
;;     off the first time, 1 to switch the board's display on then, 2 to switch the display in use off, 3 to switch the
;;     other one on, ES:DX = 128 bytes for its variables; $36 for the picture: AL = 0 to show it, 1 not to
;; Out: for BL = $10, BH = 1 at the monochrome ports, else 0; BL = the memory, 0 for 64K to 3 for 256K; CH = the feature
;;     connector's inputs, CL = the switches; for BL = $30 to $36, AL = $12 when it was done, or 0
.proc SetOptions
    cmp bl, $10
    je ReadEgaState
    cmp bl, $20
    je InstallPrintScreen
    cmp bl, $30
    jne Not30
    jmps SetTextLines
    nop
    Not30:
    cmp bl, $31
    jne Not31
    jmp SetPaletteLoading
    Not31:
    cmp bl, ADAPTER_ACCESS
    jne Not32
    jmp AllowAccess
    Not32:
    cmp bl, $33
    jne Not33
    jmp SetGrayColors
    Not33:
    cmp bl, $34
    jne Not34
    jmp SetCursorChange
    Not34:
    cmp bl, $35
    jne Not35
    jmp SwitchDisplays
    Not35:
    cmp bl, $36
    jne RefuseOption
    jmp SwitchPicture
.endproc

;; <SetOptions> with BL = $10: tells what an EGA would have.
;; Out: BH = 1 at the monochrome ports, else 0; BL = the memory, 0 for 64K to 3 for 256K; CH = the feature connector's
;;     inputs, CL = the switches, AL = BL
.proc ReadEgaState
    mov bh, [EgaState]
    and bh, MONOCHROME_PORTS
    shr bh, 1
    mov al, [EgaState]
    and al, MEMORY_BITS
    shr al, 1
    shr al, 1
    shr al, 1
    shr al, 1
    shr al, 1
    mov bl, al
    mov cl, [EgaSwitches]
    mov ch, cl
    and cl, SWITCH_BITS
    shr ch, 1
    shr ch, 1
    shr ch, 1
    shr ch, 1

    ; BX and CX go back as they are now.
    pop di
    pop si
    pop dx
    pop dx
    pop dx
    pop ds
    pop es
    pop bp
    iret
.endproc

;; Ends <SetOptions> for what isn't there, with AL = 0.
;; Out: AL = 0
.proc RefuseOption
    xor al, al
    jmp ReturnFromDisplay
.endproc

;; <SetOptions> with BL = $20: makes <PrintScreen> interrupt 5.
.proc InstallPrintScreen
    cli
    mov word [PrintScreenVector], PrintScreen-VGA_BASE
    mov [PrintScreenVector+2], cs
    sti
    jmp ReturnFromDisplay
.endproc

;; <SetOptions> with BL = $30: chooses the lines for the text modes. It writes the switches that an EGA with those lines
;; would have, and <LINES_400>, and with the VGA alone <LINES_200>. The next mode that is set uses them.
;; In: AL = 0 for 200 lines, 1 for 350, 2 for 400
;; Out: AL = $12, or 0 when the other adapter is in use, for another AL, or for 200 lines at the monochrome ports beside
;;     a second adapter
.proc SetTextLines
    test byte [EgaState], OTHER_ADAPTER
    jne RefuseOption
    test byte [VgaState], ONLY_ADAPTER
    jne OnlyAdapter
    cmp al, 0
    jne Not200
    test byte [EgaState], MONOCHROME_PORTS
    OrRefuse:
    jne RefuseOption
    mov al, 8                           ; BH = the bits of <VgaState> that stay, BL = those that are set
    mov bx, (<~LINES_400)*256
    jmps Store
    nop
    Not200:
    dec al
    jne Not350
    mov al, 9
    mov bx, (<~LINES_400)*256
    test byte [EgaState], MONOCHROME_PORTS
    je Store
    mov al, $0B
    jmps Store
    nop
    Not350:
    dec al
    jne RefuseOption
    mov al, 9
    mov bx, (<~LINES_400)*256+LINES_400
    test byte [EgaState], MONOCHROME_PORTS
    je Store
    mov al, $0B

    ; AL = the switches.
    Store:
    and [VgaState], bh
    or [VgaState], bl
    and byte [EgaSwitches], <~SWITCH_BITS
    or [EgaSwitches], al
    jmps AcceptOption
    nop

    ; With the VGA alone, the mode can go from the color ports to the monochrome ones or back. <SetMode> uses
    ; <LINES_200> to choose the switches then.
    OnlyAdapter:
    cmp al, 0
    jne OnlyNot200
    mov al, 8
    mov bx, (<~LINES_400)*256+LINES_200
    test byte [EgaState], MONOCHROME_PORTS
    je Store
    mov al, $0B
    jmps Store
    OnlyNot200:
    dec al
    jne OnlyNot350
    mov al, 9
    mov bx, (<~(LINES_200|LINES_400))*256
    test byte [EgaState], MONOCHROME_PORTS
    je Store
    mov al, $0B
    jmps Store
    OnlyNot350:
    dec al
    jne OrRefuse
    mov al, 9
    mov bx, (<~(LINES_200|LINES_400))*256+LINES_400
    test byte [EgaState], MONOCHROME_PORTS
    je Store
    mov al, $0B
    jmps Store
.endproc

;; Ends <SetOptions> for what was done, with AL = $12.
;; Out: AL = $12
.proc AcceptOption
    mov al, $12
    jmp ReturnFromDisplay
.endproc

;; <SetOptions> with BL = $31: tells whether <SetMode> sets the palette and the colors.
;; In: AL = 0 when it does, 1 when not
;; Out: AL = $12, or 0 for another AL
.proc SetPaletteLoading
    cmp al, 1
    jne NotOff
    or byte [VgaState], KEEP_COLORS
    jmps AcceptOption
    NotOff:
    cmp al, 0
    jne SetCursorChange::Refuse
    and byte [VgaState], <~KEEP_COLORS
    jmps AcceptOption
.endproc

;; <SetOptions> with BL = $32: lets the processor use the adapter's memory and ports, or not.
;; In: AL = 0 to let it, 1 not to
;; Out: AL = $12, or 0 for another AL
.proc AllowAccess
    mov dx, DisplayEnable
    cmp al, 0
    jne NotOn
    mov al, DISPLAY_ENABLED
    out dx, al
    jmps AcceptOption
    NotOn:
    cmp al, 1
    jne SetCursorChange::Refuse
    xor al, al
    out dx, al
    jmps AcceptOption
.endproc

;; <SetOptions> with BL = $33: tells whether the BIOS makes the colors that it sets gray.
;; In: AL = 0 when it does, 1 when not
;; Out: AL = $12, or 0 for another AL
.proc SetGrayColors
    cmp al, 1
    jne NotOff
    and byte [VgaState], <~GRAY_COLORS
    jmps AcceptOption
    NotOff:
    cmp al, 0
    jne SetCursorChange::Refuse
    or byte [VgaState], GRAY_COLORS
    jmps AcceptOption
.endproc

;; <SetOptions> with BL = $34: tells whether <SetCursorShape> changes the lines from a CGA's.
;; In: AL = 0 when it does, 1 when not
;; Out: AL = $12, or 0 for another AL
.proc SetCursorChange
    cmp al, 1
    jne NotOff
    or byte [EgaState], PLAIN_CURSOR
    jmps AcceptOption
    NotOff:
    cmp al, 0
    jne Refuse
    and byte [EgaState], <~PLAIN_CURSOR
    jmps AcceptOption
    Refuse:
    xor al, al
    jmp ReturnFromDisplay
.endproc

;; <SetOptions> with BL = $35: switches between the VGA and a display that the board has itself, as a PS/2's, when their
;; addresses are the same.
;;
;; Switching the board's display on the first time, AL = 1, is for the board's own services: the VGA's are off then.
;; In: AL = 0 to switch the VGA off the first time, 2 to switch the display in use off, 3 to switch the other one on;
;;     ES:DX = 128 bytes for its variables
;; Out: AL = $12, or 0 for another AL, when the board can't switch, or for AL = 0 when it already did
.proc SwitchDisplays
    or al, al
    jne NotFirst
    test byte [VgaState], DISPLAY_SWITCH
    jne SetCursorChange::Refuse

    ; The board's own services answer whether they can switch: they set <DISPLAY_SWITCH>. The PC's and the AT's don't
    ; know the function.
    or al, $80
    int $42
    test byte [VgaState], DISPLAY_SWITCH
    je SetCursorChange::Refuse
    call SwitchOff
    jmps AcceptOption
    NotFirst:
    cmp al, 1
    je SetCursorChange::Refuse
    test byte [VgaState], DISPLAY_SWITCH
    je SetCursorChange::Refuse
    cmp al, 2
    jne NotOff
    call SwitchOff
    jmp AcceptOption
    NotOff:
    cmp al, 3
    jne SetCursorChange::Refuse
    cli
    mov bx, dx                          ; what <RestoreVariables> takes
    call RestoreVariables
    mov dx, DisplayEnable
    mov al, DISPLAY_ENABLED
    out dx, al
    sti
    jmp AcceptOption
.endproc

;; Switches the VGA off, for <SwitchDisplays>: saves the variables and the vectors, puts the board's services at
;; <VgaDisplayVector> and its own at <OtherDisplayVector>, and stops answering.
;; In: ES:DX = 128 bytes for the variables, DS = 0
.proc SwitchOff
    cli
    mov bx, dx
    call SaveVariables
    cli
    les bx, [OtherDisplayVector]
    mov [VgaDisplayVector], bx
    mov [VgaDisplayVector+2], es
    mov word [OtherDisplayVector], HandleServices-VGA_BASE
    mov [OtherDisplayVector+2], cs
    sti
    mov dx, DisplayEnable
    mov al, DISPLAY_DISABLED
    out dx, al
    sti
    ret
.endproc

;; <SetOptions> with BL = $36: shows the picture, or not.
;; In: AL = 0 to show it, 1 not to
;; Out: AL = $12, for any AL
.proc SwitchPicture
    mov ah, HIDE_PICTURE
    cmp al, 1
    je Set
    mov ah, SHOW_PICTURE
    cmp al, 0
    jne Done
    Set:
    call SetPicture
    Done:
    jmp AcceptOption
.endproc
