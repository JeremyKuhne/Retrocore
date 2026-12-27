; retrocore: style=strict

;; The graphics statements `PSET`, `PRESET` and `LINE`, and `POINT`, drawing in the color adapter's memory at segment
;; $B800. Each byte there holds eight pixels in high resolution and four in medium resolution, the leftmost in the high
;; bits. A row has 80 bytes. The even rows start at offset 0 and the odd rows at $2000.

;; Runs PRESET: plots a point in color 0, unless the statement names another color.
;;
;; In: BX = the text after PRESET
;; Out: BX = the text after the statement
;; Errors: those of <PlotStatement>
.proc PresetStatement
    xor al, al
    jmps PlotStatement
.endproc

;; Runs PSET: plots a point in color 3, unless the statement names another color.
;;
;; In: BX = the text after PSET
;; Out: BX = the text after the statement
;; Errors: those of <PlotStatement>
.proc PsetStatement
    mov al, 3
    ; Falls into <PlotStatement>.
.endproc

;; Plots the point that a statement names. A point off the screen is not plotted.
;;
;; In: BX = the text, AL = the color when the statement names none
;; Out: BX = the text after the statement
;; Errors: Illegal function call in a text mode, Syntax error, Overflow, Type mismatch
;; Also: PSETC (GWBAS)
.proc PlotStatement
    push ax
    call ScanCoordinates                ; CX = x, DX = y
    pop ax
    call ScanColorWithDefault
    push bx
    call ClipPoint
    jae OffScreen
    call LocatePixel
    call PlotPixel

    ;; Also: PSTNOT (GWBAS)
    OffScreen:
    pop bx
    ret
.endproc

;; Returns `POINT(x,y)`: the color of a pixel, or -1 for a point off the screen. The point becomes the last point.
;;
;; In: BX = the text, at POINT
;; Out: AccumulatorLow = the color, BX = the text after the function
;; Errors: Illegal function call in a text mode, Syntax error, Overflow, Type mismatch
;; Also: POINT (GWBAS)
.proc PointFunction
    call GetNextCharacter
    call ScanCoordinates
    push bx
    call ClipPoint
    mov bx, $FFFF                       ; -1
    jae ReturnColor
    call LocatePixel
    call ReadPixel
    mov bl, al
    mov bh, 0

    ;; Also: PNTNOT (GWBAS)
    ReturnColor:
    call StoreInteger
    pop bx

    Return:
    ret
.endproc

;; Reads the color of a graphics statement, color 3 if it names none, and makes it the one to plot in.
;;
;; In: BX = the text, after the coordinates
;; Out: BX = the text after the color, AL = the character there, zero = set at the end of the statement
;; Errors: those of <ScanColorWithDefault>
;; Keeps: CX, DX
;; Also: ATRSCN (GWBAS)
.proc ScanColor
    mov al, 3
    ; Falls into <ScanColorWithDefault>.
.endproc

;; Reads the color of a graphics statement, if there is one, and makes it the one to plot in.
;;
;; The color may be left out before another comma.
;;
;; In: BX = the text, after the coordinates, AL = the color if none is named
;; Out: BX = the text after the color, AL = the character there, zero = set at the end of the statement
;; Errors: Illegal function call past 255 or negative, Syntax error, Overflow, Type mismatch
;; Keeps: CX, DX
;; Also: ATRENT (GWBAS)
.proc ScanColorWithDefault
    push cx
    push dx
    mov dl, al                          ; DL = the color
    dec bx
    call GetNextCharacter
    je UseColor
    call CheckCharacter
    .byte ','
    cmp al, ','                         ; left out?
    je UseColor
    call EvaluateByte                   ; into DL

    ;; Also: ATRFIN (GWBAS)
    UseColor:
    mov al, dl
    push bx
    call SetPixelColor
    jae ColorSet
    jmp IllegalFunctionCall             ; never: SetPixelColor always clears carry

    ColorSet:
    pop bx
    pop dx
    pop cx
    jmp CurrentCharacter
.endproc

;; Returns the horizontal distance between a point and <PointX>.
;;
;; In: CX = the point's x
;; Out: BX = the distance, carry = set when the point is to the right of <PointX>
;; Keeps: CX, DX
;; Also: XDELT (GWBAS)
.proc MeasureDeltaX
    mov bx, [PointX]
    mov al, bl
    sub al, cl
    mov bl, al
    mov al, bh
    sbb al, ch
    mov bh, al
    ; Falls into <TakeMagnitude>.
.endproc

;; Makes a difference positive.
;;
;; In: BX = the difference, carry = set when it is negative
;; Out: BX = its magnitude, carry = as it was
;; Keeps: CX, DX
;; Also: CNEGHL (GWBAS)
.proc TakeMagnitude
    jae PointFunction::Return
    xor al, al
    sub al, bl
    mov bl, al
    sbb al, bh                          ; AL = 0 - BH - borrow, once BL is taken off again
    sub al, bl
    mov bh, al
    stc
    ret
.endproc

;; Returns the vertical distance between a point and <PointY>.
;;
;; In: DX = the point's y
;; Out: BX = the distance, carry = set when the point is below <PointY>
;; Keeps: CX, DX
;; Also: YDELT (GWBAS)
.proc MeasureDeltaY
    mov bx, [PointY]
    mov al, bl
    sub al, dl
    mov bl, al
    mov al, bh
    sbb al, dh
    mov bh, al
    jmps TakeMagnitude
.endproc

;; Exchanges DX with <PointY>.
;;
;; In: DX = a y
;; Out: DX = the old <PointY>, PointY = the old DX
;; Keeps: AL, BX, CX
;; Also: XCHGY (GWBAS)
.proc SwapEndY
    push bx
    mov bx, [PointY]
    xchg bx, dx
    mov [PointY], bx
    pop bx
    ret
.endproc

;; Exchanges the point in CX and DX with <PointX> and <PointY>: the two ends of a line or box.
;;
;; In: CX = x, DX = y
;; Out: CX, DX = the old <PointX> and <PointY>
;; Keeps: AL, BX
;; Also: XCHGAC (GWBAS)
.proc SwapEnds
    call SwapEndY
    ; Falls into <SwapEndX>.
.endproc

;; Exchanges CX with <PointX>.
;;
;; In: CX = an x
;; Out: CX = the old <PointX>, PointX = the old CX
;; Keeps: AL, BX, DX
;; Also: XCHGX (GWBAS)
.proc SwapEndX
    push bx
    push cx
    mov bx, [PointX]
    pop si                              ; swap it with the CX on the stack
    xchg bx, si
    push si
    mov [PointX], bx
    pop cx
    pop bx
    ret
.endproc

;; Runs the graphics LINE statement: `LINE [(x1,y1)]-(x2,y2)[,[color][,B[F]]]` draws a line, with B a box, and with BF a
;; filled box.
;;
;; Without the first point, the line starts at the last point. The parts off the screen are not cut off: each end is
;; moved to the nearest point on the screen instead, so a line may change its slope.
;;
;; In: BX = the text after LINE
;; Out: BX = the text after the statement
;; Errors: Illegal function call in a text mode, Syntax error, Overflow, Type mismatch
;; Also: GLINE (GWBAS)
.proc DrawLineStatement
    call ScanLineStart
    push cx                             ; the first point
    push dx
    call CheckCharacter
    .byte TOKEN_MINUS
    call ScanCoordinates                ; the second goes to PointX and PointY
    call ScanColor
    pop dx
    pop cx
    je DrawSide                         ; only a line
    call CheckCharacter
    .byte ','
    call CheckCharacter
    .byte 'B'
    jne FilledBox
    jmp DrawBox

    FilledBox:
    call CheckCharacter
    .byte 'F'

    ; Clip both corners, and make CX and DX the top left one.
    push bx
    call ClipPoint
    call SwapEnds
    call ClipPoint
    call MeasureDeltaY
    jae CountRows
    call SwapEndY

    CountRows:
    inc bx                              ; the rows
    push bx
    call MeasureDeltaX
    jae CountColumns
    call SwapEndX

    CountColumns:
    inc bx                              ; the pixels in a row
    push bx
    call LocatePixel
    pop dx                              ; DX = the pixels in a row
    pop cx                              ; CX = the rows

    ;; Also: BOXLOP (GWBAS)
    FillRow:
    push dx
    push cx
    call GetPixelPosition               ; keep the start of the row
    push ax
    push bx
    xchg bx, dx
    call FillPixels
    pop bx
    pop ax
    call SetPixelPosition
    call MoveDown
    pop cx
    pop dx
    dec cx
    mov al, ch
    or al, cl
    jne FillRow
    pop bx
    ret
.endproc

;; Draws a line, and sets <PointX> and <PointY> back to the last point, for the next side of a box.
;;
;; In: CX, DX = one end, PointX = the x of the other end, PointY = its y
;; Out: PointX, PointY = <LastX> and <LastY>
;; Errors: Illegal function call in a text mode
;; Keeps: BX, CX, DX
;; Also: DOLINE (GWBAS)
.proc DrawSide
    push cx
    push dx
    push bx
    call DrawLine                       ; which exchanges and clips the ends
    mov bx, [LastX]
    mov [PointX], bx
    mov bx, [LastY]
    mov [PointY], bx
    pop bx
    pop dx
    pop cx
    ret
.endproc

;; Draws the outline of a box.
;;
;; In: CX, DX = one corner, x1 and y1, PointX = x2 of the opposite corner, PointY = its y2
;; Errors: Illegal function call in a text mode
;; Keeps: BX
;; Also: BOXLIN (GWBAS)
.proc DrawBox
    push bx
    mov bx, [PointY]
    push bx                             ; y2
    push dx                             ; y1
    xchg bx, dx
    call DrawSide                       ; from x1,y2 to x2,y2
    pop bx
    mov [PointY], bx
    xchg bx, dx
    call DrawSide                       ; from x1,y1 to x2,y1
    pop bx
    mov [PointY], bx
    mov bx, [PointX]
    push cx                             ; x1
    mov cx, bx
    call DrawSide                       ; from x2,y1 to x2,y2
    pop bx
    mov [PointX], bx
    mov cx, bx
    call DrawSide                       ; from x1,y1 to x1,y2
    pop bx
    ret
.endproc

;; Draws a line between two points, both of them included.
;;
;; The line goes one pixel at a time along its longer direction. The shorter distance is added up at each step, and
;; whenever the sum reaches the longer distance, the line also moves one pixel along the shorter direction
;; (<PlotLinePixels>). It always runs down the screen.
;;
;; In: CX, DX = one end, PointX = the x of the other end, PointY = its y
;; Errors: Illegal function call in a text mode
.proc DrawLine
    int $B8                             ; a hook for Disk and Advanced BASIC

    ; Clip both ends, and start at the upper one.
    call ClipPoint
    call SwapEnds
    call ClipPoint
    call MeasureDeltaY                  ; BX = the height
    jae MeasureWidth
    call SwapEnds

    MeasureWidth:
    push dx
    push bx
    call MeasureDeltaX
    xchg bx, dx                         ; DX = the width, carry kept
    mov bx, MoveRight-ROM_BASE
    jae ChooseLonger
    mov bx, MoveLeft-ROM_BASE

    ;; Also: LINCN2 (GWBAS)
    ChooseLonger:
    pop si                              ; BX = the height, and push the horizontal step
    xchg bx, si
    push si
    cmp bx, dx
    jae StepDown

    ; Wider than high: every step goes sideways, and some go down as well.
    mov [LineShortDelta], bx
    pop bx
    mov [LineLongStep], bx
    mov bx, MoveDown-ROM_BASE
    mov [LineShortStep], bx
    xchg bx, dx                         ; BX = the width
    jmps StartLine

    ; Higher than wide, or as high: every step goes down, and some go sideways as well.
    ;; Also: YDLTBG (GWBAS)
    StepDown:
    pop si                              ; BX = the horizontal step, and push the height
    xchg bx, si
    push si
    mov [LineShortStep], bx
    mov bx, MoveDown-ROM_BASE
    mov [LineLongStep], bx
    xchg bx, dx
    mov [LineShortDelta], bx
    pop bx                              ; BX = the height

    ;; Also: LINCN3 (GWBAS)
    StartLine:
    pop dx                              ; the upper end's y
    push bx
    mov [LineLongDelta], bx
    call LocatePixel
    pop dx
    push dx
    call HalveDx                        ; the sum starts at half the longer distance
    pop cx
    inc cx                              ; one pixel more than the distance
    jmp PlotLinePixels
.endproc

;; Divides DX by 2.
;;
;; In: DX = a number without sign
;; Out: DX = half of it
;; Keeps: BX, CX
;; Also: HLFDE (GWBAS)
.proc HalveDx
    mov al, dh
    or al, al                           ; clear carry
    rcr al, 1
    mov dh, al
    mov al, dl
    rcr al, 1
    mov dl, al
    ret
.endproc

;; Returns the current pixel, for <SetPixelPosition> later.
;;
;; Out: BX = <PixelAddress>, AL = <PixelMask>
;; Keeps: CX, DX
.proc GetPixelPosition
    mov bx, [PixelAddress]
    mov al, [PixelMask]
    ret
.endproc

;; Makes a pixel the current one again.
;;
;; In: BX = its <PixelAddress>, AL = its <PixelMask>
;; Keeps: AL, BX, CX, DX
.proc SetPixelPosition
    mov [PixelAddress], bx
    mov [PixelMask], al
    ret
.endproc

;; Moves the current pixel up one row, but only from an odd row. Nothing in this ROM calls it.
;;
;; From an even row it goes three rows down instead: it adds $2050 where $1FB0 is right.
;;
;; Out: BX = <PixelAddress>
;; Keeps: AL, CX, DX
.proc MoveUp
    mov bx, [PixelAddress]
    cmp bx, $2000
    jb FromEvenRow
    sub bx, $2000
    mov [PixelAddress], bx
    ret

    FromEvenRow:
    add bx, $2050
    mov [PixelAddress], bx
    ret
.endproc

;; Moves the current pixel down one row.
;;
;; Out: BX = <PixelAddress>
;; Keeps: AL, CX, DX
.proc MoveDown
    mov bx, [PixelAddress]
    cmp bx, $2000
    jb FromEvenRow
    sub bx, $1FB0                       ; back to the even rows, and 80 bytes on
    mov [PixelAddress], bx
    ret

    FromEvenRow:
    add bx, $2000
    mov [PixelAddress], bx
    ret
.endproc

;; Moves the current pixel right by one.
;;
;; Keeps: BX, CX, DX
.proc MoveRight
    mov al, cl
    mov cl, [BitsPerPixel]
    ror byte [PixelMask], cl
    mov cl, al
    jb NextByte                         ; round to the byte's left end
    ret

    NextByte:
    inc word [PixelAddress]
    ret
.endproc

;; Moves the current pixel left by one.
;;
;; Keeps: BX, CX, DX
.proc MoveLeft
    mov al, cl
    mov cl, [BitsPerPixel]
    rol byte [PixelMask], cl
    mov cl, al
    jb PreviousByte                     ; round to the byte's right end
    ret

    PreviousByte:
    dec word [PixelAddress]
    ret
.endproc

;; Returns the current pixel's color.
;;
;; Out: AL = the color, 0 to 3, or 0 or 1 in high resolution
.proc ReadPixel
    mov si, es
    mov di, $B800
    mov es, di
    mov bx, [PixelAddress]
    es
    mov al, [bx]
    mov dl, [PixelMask]
    and al, dl
    mov cl, [BitsPerPixel]

    ; Shift the pixel to the right end of AL, until the mask falls out of DL.
    ShiftDown:
    shr dl, cl
    jb Shifted
    shr al, cl
    jmps ShiftDown

    Shifted:
    mov es, si
    ret
.endproc

;; Plots the current pixel in <PixelColor>.
;;
;; Keeps: CX, DX
.proc PlotPixel
    mov si, es
    mov di, $B800
    mov es, di
    mov bx, [PixelAddress]
    mov bp, cx
    mov al, [PixelMask]
    not al
    es
    and al, [bx]                        ; the byte's other pixels
    mov cl, [PixelColor]
    and cl, [PixelMask]
    or al, cl
    es
    mov [bx], al
    mov cx, bp
    mov es, si
    ret
.endproc

;; Makes a point the current pixel: finds its byte and its bits there.
;;
;; In: CX = x, DX = y, on the screen
;; Out: PixelAddress = the byte's offset, PixelMask = the pixel's bits
.proc LocatePixel
    mov bp, cx

    ; The row starts at 80 * (y / 2), plus $2000 for an odd row.
    shr dx, 1
    lahf                                ; carry = set for an odd row
    mov bx, dx
    mov cl, 2
    shl dx, cl
    add dx, bx                          ; times 5
    mov cl, 4
    shl dx, cl                          ; times 16
    sahf
    jae AddColumn
    add dx, $2000

    AddColumn:
    mov [PixelAddress], dx
    mov dx, bp                          ; x
    mov cl, dl
    test byte [BitsPerPixel], 1
    je MediumResolution

    ; High resolution: eight pixels in a byte.
    mov al, 7
    and cl, al
    mov al, $80
    shr al, cl
    mov [PixelMask], al
    mov cl, 3
    shr dx, cl
    add [PixelAddress], dx
    ret

    ; Four pixels in a byte, of two bits each.
    MediumResolution:
    mov al, 3
    and cl, al
    add cl, cl
    mov al, $C0
    shr al, cl
    mov [PixelMask], al
    mov cl, 2
    shr dx, cl
    add [PixelAddress], dx
    ret
.endproc

;; Sets <BitsPerPixel> for the screen mode, and puts the last point in the middle of the screen.
;;
;; Modes 4 and 5 are medium resolution, mode 6 is high resolution, and the others are text modes. The PCjr's version
;; does nothing in modes 8 and up, which are the PCjr's own.
.proc SetUpGraphics
    mov al, [ScreenMode]                ; the BIOS's screen mode
.if VERSION = 3
    cmp al, 8
    jae Return
    mov word [LastY], 100
    mov word [LastX], 320
    mov byte [BitsPerPixel], 1
    cmp al, 6
    je Return
    jae TextMode
    cmp al, 4
    jb TextMode
    shl byte [BitsPerPixel], 1          ; medium resolution: 2 bits
    shr word [LastX], 1                 ; and 160

    Return:
    ret

    TextMode:
    shr byte [BitsPerPixel], 1          ; 0
    ret
.else
    mov word [LastY], 100
    cmp al, 6
    je HighResolution
    jae TextMode
    cmp al, 4
    jb TextMode
    mov byte [BitsPerPixel], 2
    mov word [LastX], 160
    ret

    HighResolution:
    mov byte [BitsPerPixel], 1
    mov word [LastX], 320
    ret

    TextMode:
    mov byte [BitsPerPixel], 0
.endif
    ret                                 ; not reached in the PCjr's version
.endproc

;; Sets the color to plot in.
;;
;; A color of 4 or more is ignored, without an error: the color used last stays. In high resolution only the lowest bit
;; of the color counts.
;;
;; In: AL = the color
;; Out: PixelColor = the color, repeated for every pixel of a byte, carry = clear
;; Keeps: BX, DX
.proc SetPixelColor
    cmp al, 4
    jae Return                          ; carry is clear
    test byte [BitsPerPixel], 1
    je MediumResolution
    and al, 1
    neg al                              ; 0 or $FF
    mov [PixelColor], al
    clc

    Return:
    ret

    ;; Reports an Illegal function call for <ClipPoint>, in a text mode.
    NotGraphics:
    jmp IllegalFunctionCall

    MediumResolution:
    and al, 3
    mov cl, $55
    mul cl                              ; the two bits four times
    mov [PixelColor], al
    clc
    ret
.endproc

;; Tells whether a point is on the screen, and moves it to the nearest point that is.
;;
;; The right limit is meant to be 640 pixels in high resolution and 320 in medium resolution, but it is always 640. The
;; test uses the byte at <MisreadModeMask>, which is 0. The right one is for bit 1 of <BitsPerPixel>: the constant 1,
;; which was probably meant, would give the two limits the wrong way round. In medium resolution, points 320 to 639
;; therefore count as on the screen, and show up two rows lower, 320 pixels to the left.
;;
;; In: CX = x, DX = y, both signed
;; Out: CX = x from 0 to 639, DX = y from 0 to 199, carry = set when the point is on the screen
;; Errors: Illegal function call in a text mode
.proc ClipPoint
    mov al, [BitsPerPixel]
    or al, al
    je SetPixelColor::NotGraphics
    or ch, ch
    js LeftOfScreen
    mov bx, 640
    test [MisreadModeMask], al          ; always zero
    je CheckRight
    mov bx, 320

    CheckRight:
    cmp cx, bx
    lahf                                ; carry = set when x is on the screen
    jb CheckTop
    dec bx
    mov cx, bx

    CheckTop:
    or dh, dh
    js AboveScreen                      ; carry is clear
    cmp dx, 200
    jb OnRow
    mov dx, 199                         ; carry is clear
    ret

    OnRow:
    sahf
    ret

    AboveScreen:
    xor dx, dx                          ; carry is clear
    ret

    LeftOfScreen:
    xor cx, cx
    lahf                                ; carry = clear
    jmps CheckTop
.endproc

;; Plots a row of pixels in <PixelColor>, from the current pixel to the right, whole bytes at once where it can.
;;
;; In: BX = the number of pixels
.proc FillPixels
    mov si, es
    mov di, $B800
    mov es, di
    mov dx, bx                          ; DX = the pixels left

    NextPart:
    or dx, dx
    je Done
    mov bx, [PixelAddress]
    es
    mov ch, [bx]
    mov al, [PixelMask]
    mov ah, al                          ; AH = the pixel's bits
    not al                              ; and AL = the others
    mov cl, [BitsPerPixel]
    mov bl, [PixelColor]

    ; Single pixels, up to the end of the byte.
    NextPixel:
    and ch, al
    mov bh, ah
    and bh, bl
    or ch, bh
    dec dx
    je StoreLast
    ror al, cl
    ror ah, cl
    jae NextPixel
    mov bx, [PixelAddress]
    es
    mov [bx], ch
    inc word [PixelAddress]
    mov [PixelMask], ah                 ; the next byte's leftmost pixel

    ; Whole bytes: CX = their number, DX = the pixels left after them.
    mov cx, dx
    shr cx, 1
    shr cx, 1
    test byte [BitsPerPixel], 1
    jne EightPerByte
    and dx, $0003
    jmps FillBytes

    EightPerByte:
    and dx, $0007
    shr cx, 1

    FillBytes:
    jcxz NextPart
    cld
    mov al, [PixelColor]
    mov di, [PixelAddress]
    rep
    stosb
    mov [PixelAddress], di
    jmps NextPart

    StoreLast:
    mov bx, [PixelAddress]
    es
    mov [bx], ch
    mov [PixelMask], ah

    Done:
    mov es, si
    ret
.endproc

;; Plots the pixels of a line, from the current pixel on. See <DrawLine>.
;;
;; In: CX = the number of pixels, DX = the sum to start with, <LineLongDelta>, <LineShortDelta>, <LineLongStep> and
;;     <LineShortStep> set
.proc PlotLinePixels
    call PlotPixel
    add dx, [LineShortDelta]
    cmp dx, [LineLongDelta]
    jb TakeLongStep
    sub dx, [LineLongDelta]
    ds
    call word [LineShortStep]

    ;; Also: LINLOP (GWBAS)
    TakeLongStep:
    ds
    call word [LineLongStep]
    loop PlotLinePixels
    ret
.endproc

;; Returns the byte in AL as an integer in the accumulator, like <ReturnByte>, but keeps BX, the text pointer.
;;
;; In: AL = the byte
;; Out: AccumulatorLow = the integer
;; Keeps: BX, CX, DX
.proc ReturnByteKeepingBx
    push bx
    call ReturnByte
    pop bx
    ret
.endproc

;; Returns the signed byte in AL as an integer in the accumulator, like <ByteToInteger>, but keeps BX, the text pointer.
;;
;; In: AL = the byte
;; Out: AccumulatorLow = the integer
;; Keeps: BX, CX, DX
.proc ByteToIntegerKeepingBx
    push bx
    call ByteToInteger
    pop bx
    ret
.endproc
