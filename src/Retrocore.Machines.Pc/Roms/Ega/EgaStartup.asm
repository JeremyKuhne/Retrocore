; retrocore: style=strict

;; The EGA's own startup, which the PC's BIOS calls in the middle of its tests, before those of the memory above 16K and
;; the keyboard: the vectors, the switches, and the two displays' modes.

;; What the PC's BIOS of October 1982 looks for from $C0000 to $C7FFF to find a display adapter's ROM: these two bytes,
;; and then the ROM's size in units of 512 bytes. All its bytes must add up to 0. <Checksum> makes them.
Signature:
    .byte $55, $AA
    .byte 32

;; Where the PC's BIOS calls the ROM, with a far call.
;; Out: BP = 0, or 1 when a test failed
;; Also: VIDEO_SETUP (EGATR84)
.proc StartAdapter
    jmps SetUpAdapter
.endproc

;; The ROM's part number, the copyright and the date.
PartNumber:
    .byte "2400"
    .byte "6277356 (C)COPYRIGHT IBM 1984"
    .byte "9/13/84"

;; Takes the display's interrupts over, reads the switches, sets a mode on each display and tests the EGA.
;; Out: BP = 0, or 1 when a test failed
;; Also: L1 (EGATR84)
.proc SetUpAdapter
    ; Reading both statuses makes the attribute controller take a register's number next. With 0 as that, there is no
    ; picture.
    mov dh, EGA_PORTS
    mov dl, <ColorStatus
    in al, dx
    mov dl, <MonochromeStatus
    in al, dx
    mov dl, <AttributeController
    mov al, 0
    out dx, al

    ; The vectors. The PC's own services, which always start at $F000:$F065, become interrupt $42.
    sub dx, dx
    mov ds, dx
    cli
    mov word [DisplayVector], DisplayServices-EGA_BASE
    mov [DisplayVector+2], cs
    mov word [OtherDisplayVector], $F065
    mov word [OtherDisplayVector+2], $F000
    mov word [SaveTable], DefaultSaveTable-EGA_BASE
    mov [SaveTable+2], cs
    mov word [UpperFontVector], UpperFont-EGA_BASE
    mov [UpperFontVector+2], cs
    mov word [FontVector], SmallFont-EGA_BASE
    mov [FontVector+2], cs
    sti

    ; The switches and the feature connector, which stay in <EgaSwitches>.
    mov byte [EgaState], WAIT_FOR_RETRACE
    call ReadSwitches
    mov [EgaSwitches], bl
    call ReadFeatures
    or [EgaSwitches], al
    mov bl, [EgaSwitches]
    call SetUpDisplays
    jmp TestAdapters
.endproc

;; Ends <StartAdapter>.
;; Also: SKIP (EGATR84)
.proc ReturnToStartup
    retf
.endproc

;; Reads a switch.
;; In: AL = what goes to <MiscellaneousOutput>, whose bits 2 and 3 choose the switch; DX = its port
;; Out: AL = 8, or 0
;; Keeps: DX
;; Also: POR_1 (EGATR84)
.proc ReadSwitch
    out dx, al
    push ax                             ; this and the next only take time
    pop ax
    in al, dx
    and al, $10
    shr al, 1
    ret
.endproc

;; Reads the four switches. Bit 0 of what goes to the port keeps the CRT controller at $3D4.
;; Out: BL = the switches in bits 0 to 3, the other bits 0
;; Also: RD_SWS (EGATR84)
.proc ReadSwitches
    mov dh, EGA_PORTS
    mov dl, <MiscellaneousOutput

    ; Switch 1.
    mov al, 1
    out dx, al
    mov al, $0D
    call ReadSwitch
    shr al, 1
    shr al, 1
    shr al, 1
    mov bl, al

    ; Switch 2.
    mov al, 9
    call ReadSwitch
    shr al, 1
    shr al, 1
    or bl, al

    ; Switch 3.
    mov al, 5
    call ReadSwitch
    shr al, 1
    or bl, al

    ; Switch 4.
    mov al, 1
    call ReadSwitch
    or bl, al
    and bl, $0F
    ret
.endproc

;; Reads the feature connector's two inputs, twice: with its outputs 1, and with 2.
;; Out: AL = the first two in bits 4 and 5, the second two in bits 6 and 7, the other bits 0
;; Also: F_BTS (EGATR84)
.proc ReadFeatures
    ; A 1 on the first output, at the address for either monitor.
    mov dh, EGA_PORTS
    mov dl, <MonochromeStatus
    mov al, 1
    out dx, al
    mov dl, <ColorStatus
    out dx, al
    mov dl, <MiscellaneousOutput
    in al, dx
    and al, $60
    shr al, 1
    mov bl, al

    ; A 1 on the second.
    mov dl, <MonochromeStatus
    mov al, 2
    out dx, al
    mov dl, <ColorStatus
    out dx, al
    mov dl, <MiscellaneousOutput
    in al, dx
    and al, $60
    shl al, 1
    or al, bl
    ret
.endproc

;; Sets a mode on each of the two displays, as the EGA's switches say. The one that is set last is the first display,
;; which the machine then uses.
;; In: BL = the switches in bits 0 to 3
;; Also: MK_ENV (EGATR84)
.proc SetUpDisplays
    sub bh, bh
    and bl, $0F
    shl bx, 1

    ; AH comes to $FD, which turns <MONOCHROME_MONITOR> off. The routines that need it on invert AH.
    push dx
    mov dh, EGA_PORTS
    mov ah, dh
    pop dx
    and ah, 1
    inc ah
    not ah
    cs
    jmp word [bx+DisplaySetups-EGA_BASE]
.endproc

;; What <SaveTable> points to until a program changes it. Each entry is an address, the offset first, or 0 when there is
;; no such table:
;;
;; - The modes' values, as <ModeTables>.
;; - 17 bytes in RAM where the BIOS writes the palette whenever it changes, with the border's color at the end.
;; - A font for text: its height, the block, the characters, the first one, the address, the rows, and then the modes
;;   that it is for, with $FF at the end.
;; - A font for graphics: the rows, its height, the address, and then the modes that it is for, with $FF at the end.
;; - Three that aren't used.
;; Also: SAVE_TBL (EGATR84)
DefaultSaveTable:
    .word ModeTables-EGA_BASE, EGA_SEGMENT
    .word 0, 0
    .word 0, 0
    .word 0, 0
    .word 0, 0
    .word 0, 0
    .word 0, 0

;; What <SetUpDisplays> jumps to, by the switches. The last four settings aren't used.
;; Also: T5 (EGATR84)
DisplaySetups:
    .word MdaThenEga40-EGA_BASE
    .word MdaThenEga80-EGA_BASE
    .word MdaThenEga80-EGA_BASE
    .word MdaThenEnhanced-EGA_BASE
    .word Cga40ThenEga-EGA_BASE
    .word Cga80ThenEga-EGA_BASE
    .word Ega40ThenMda-EGA_BASE
    .word Ega80ThenMda-EGA_BASE
    .word Ega80ThenMda-EGA_BASE
    .word EnhancedThenMda-EGA_BASE
    .word EgaThenCga40-EGA_BASE
    .word EgaThenCga80-EGA_BASE
    .word NoDisplays-EGA_BASE
    .word NoDisplays-EGA_BASE
    .word NoDisplays-EGA_BASE
    .word NoDisplays-EGA_BASE

;; Makes the first display a color one with 40 columns, and sets mode 1.
;; Also: ENV_X (EGATR84)
.proc StartColor40
    and byte [Equipment], <~DISPLAY_BITS
    or byte [Equipment], DISPLAY_COLOR_40
    mov ax, 1
    int $10
    ret
.endproc

;; Makes the first display a color one with 80 columns, and sets mode 3.
;; Also: ENV_0 (EGATR84)
.proc StartColor80
    and byte [Equipment], <~DISPLAY_BITS
    or byte [Equipment], DISPLAY_COLOR_80
    mov ax, 3
    int $10
    ret
.endproc

;; Makes the first display a monochrome one, and sets mode 7.
;; Also: ENV_3 (EGATR84)
.proc StartMonochrome
    or byte [Equipment], DISPLAY_MONOCHROME
    mov ax, 7
    int $10
    ret
.endproc

;; Switches 0: an MDA, and the EGA with a color monitor in 40 columns.
;; In: AH = $FD, the mask that turns <MONOCHROME_MONITOR> off
;; Also: PST_0 (EGATR84)
.proc MdaThenEga40
    and [EgaState], ah
    call StartColor40
    call StartMonochrome
    ret
.endproc

;; Switches 1 and 2: an MDA, and the EGA with a color monitor in 80 columns.
;; In: AH = $FD
;; Also: PST_1 (EGATR84), PST_2 (EGATR84)
.proc MdaThenEga80
    and [EgaState], ah
    call StartColor80
    call StartMonochrome
    ret
.endproc

;; Switches 3: an MDA, and the EGA with an Enhanced Color Display in its 350 lines, which <IsEnhanced> tells.
;; In: AH = $FD
;; Also: PST_3 (EGATR84)
.proc MdaThenEnhanced
    and [EgaState], ah
    call StartColor80
    call StartMonochrome
    ret
.endproc

;; Switches 4: a CGA in 40 columns, and the EGA with a monochrome monitor.
;; In: AH = $FD
;; Also: PST_4 (EGATR84)
.proc Cga40ThenEga
    ; The EGA's CRT controller goes to $3B4, out of the CGA's way.
    mov dh, EGA_PORTS
    mov dl, <MiscellaneousOutput
    mov al, 0
    out dx, al
    not ah
    or [EgaState], ah
    call StartMonochrome
    call StartColor40
    ret
.endproc

;; Switches 5: a CGA in 80 columns, and the EGA with a monochrome monitor.
;; In: AH = $FD
;; Also: PST_5 (EGATR84)
.proc Cga80ThenEga
    mov dh, EGA_PORTS
    mov dl, <MiscellaneousOutput
    mov al, 0
    out dx, al
    not ah
    or [EgaState], ah
    call StartMonochrome
    call StartColor80
    ret
.endproc

;; Switches 6: the EGA with a color monitor in 40 columns, and an MDA.
;; In: AH = $FD
;; Also: PST_6 (EGATR84)
.proc Ega40ThenMda
    and [EgaState], ah
    call StartMonochrome
    call StartColor40
    ret
.endproc

;; Switches 7 and 8: the EGA with a color monitor in 80 columns, and an MDA.
;; In: AH = $FD
;; Also: PST_7 (EGATR84), PST_8 (EGATR84)
.proc Ega80ThenMda
    and [EgaState], ah
    call StartMonochrome
    call StartColor80
    ret
.endproc

;; Switches 9: the EGA with an Enhanced Color Display in its 350 lines, and an MDA.
;; In: AH = $FD
;; Also: PST_9 (EGATR84)
.proc EnhancedThenMda
    and [EgaState], ah
    call StartMonochrome
    call StartColor80
    ret
.endproc

;; Switches 10: the EGA with a monochrome monitor, and a CGA in 40 columns.
;; In: AH = $FD
;; Also: PST_A (EGATR84)
.proc EgaThenCga40
    mov dh, EGA_PORTS
    mov dl, <MiscellaneousOutput
    mov al, 0
    out dx, al
    not ah
    or [EgaState], ah
    call StartColor40
    call StartMonochrome
    ret
.endproc

;; Switches 11: the EGA with a monochrome monitor, and a CGA in 80 columns.
;; In: AH = $FD
;; Also: PST_B (EGATR84)
.proc EgaThenCga80
    mov dh, EGA_PORTS
    mov dl, <MiscellaneousOutput
    mov al, 0
    out dx, al
    not ah
    or [EgaState], ah
    call StartColor80
    call StartMonochrome
    ; Falls into <NoDisplays>.
.endproc

;; Switches 12 to 15: no mode is set.
;; Also: PST_OUT (EGATR84)
.proc NoDisplays
    ret
.endproc
