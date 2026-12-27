; retrocore: style=strict

;; Copies a rectangle of a bitmap screen from and to the screen, an array and a disk file, for `COPY` and for programs.
;;
;; An array and a file begin with the width and the height, a word each. The pixels follow, packed as the screen has
;; them, but the rows aren't filled up to whole bytes. What the routines take is in <CopyFromX> and after it.

;; Copies a rectangle of the screen to another place.
;; In: CopyFromX = the places, the size, the directions and the operation, up to <CopyOperation>
;; Out: carry = set if the size is 0 or larger than the screen
.proc CopyScreenToScreen
    LD BC,[CopyWidth]
    LD DE,[CopyHeight]
    CALL CheckCopySize
    RET C
    CALL WaitCommand

    ; Registers 32 to 45 come from the work area.
    LD A,32
    CALL SelectColorRegister::SelectRegister
    LD HL,CopyFromX
    LD BC,14 << 8 | VdpIndirect
    OTIR
    LD A,[HL]
    AND $0F
    OR COMMAND_COPY_PIXELS
    OUT [C],A
    EI
    AND A
    RET
.endproc

;; Copies a rectangle of the screen to memory.
;; In: CopyFromX, CopyFromY, CopyFromPage, CopyWidth, CopyHeight, CopyDirections = the rectangle; <CopyToX> = the
;;   address
;; Out: carry = clear
.proc CopyScreenToArray
    CALL StartToMemory
    LD A,[ScreenMode]
    SUB 6
    JR C,NextOf2
    JR Z,NextOf4
    DEC A
    JR Z,NextOf2

    ; Screen 8: a byte a pixel.
    NextByte:
    CALL ReadPixelColor
    LD [HL],A
    INC HL
    DEC BC
    LD A,C
    OR B
    JP NZ,NextByte
    RET

    ; Screens 5 and 7: two pixels a byte, the left one in the high half.
    NextOf2:
    LD D,2
    LD [HL],0
    NextPixel2:
    CALL ShiftHalf
    CALL ReadPixelColor
    OR [HL]
    LD [HL],A
    DEC BC
    LD A,C
    OR B
    JR Z,End2
    DEC D
    JR NZ,NextPixel2
    INC HL
    JR NextOf2
    End2:
    DEC D
    RET Z
    ShiftHalf:
    LD A,[HL]
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD [HL],A
    AND A
    RET

    ; Screen 6: four pixels a byte. E and BC count them.
    NextOf4:
    LD D,4
    LD [HL],0
    NextPixel4:
    LD A,[HL]
    ADD A,A
    ADD A,A
    LD [HL],A
    CALL ReadPixelColor
    OR [HL]
    LD [HL],A
    DEC BC
    LD A,C
    OR B
    JR NZ,PixelDone
    OR E
    JR Z,End4
    DEC E
    PixelDone:
    DEC D
    JR NZ,NextPixel4
    INC HL
    JR NextOf4
    End4:
    DEC D
    RET Z
    LD A,[HL]

    ; The last byte's pixels go to its left end.
    ShiftLeft:
    ADD A,A
    ADD A,A
    DEC D
    JR NZ,ShiftLeft
    LD [HL],A
    AND A
    RET
.endproc

;; Copies a rectangle from memory to the screen. What would be beyond the screen's side is left out.
;; In: CopyFromX = the address, CopyToX = where, with what follows it, CopyDirections/CopyOperation = how
;; Out: carry = set if the size is 0 or larger than the screen
.proc CopyArrayToScreen
    CALL StartFromMemory
    RET C
    CALL WaitCommand
    LD A,32
    CALL SelectColorRegister::SelectRegister
    PUSH BC
    LD HL,CopyFromX
    LD BC,14 << 8 | VdpIndirect
    OTIR
    POP BC
    LD A,[HL]
    AND $0F
    OR COMMAND_SEND_PIXELS
    POP HL                              ; the data's address
    PUSH AF
    LD A,[ScreenMode]
    SUB 6
    JR C,By2
    JR Z,By4
    DEC A
    JR Z,By2

    ; Screen 8. The first pixel goes along with the command, the others follow through register 44.
    CALL SelectColorRegister
    LD A,[CopyIsClipped]
    LD E,A
    AND A
    CALL NZ,CheckInside::Count
    LD A,[HL]
    OUT [VdpIndirect],A
    POP AF
    OUT [VdpControl],A
    LD A,$80 | 46
    OUT [VdpControl],A
    EI
    NextByte:
    DEC BC
    LD A,C
    OR B
    RET Z
    INC HL
    LD A,E
    AND A
    CALL NZ,CheckInside::Count
    JR C,NextByte
    LD A,[HL]
    OUT [VdpIndirect],A
    JR NextByte

    ; Screens 5 and 7.
    By2:
    CALL SelectColorRegister
    LD D,%1111
    LD A,[CopyIsClipped]
    LD E,A
    AND A
    CALL NZ,CheckInside::Count
    LD A,[HL]
    RRCA
    RRCA
    RRCA
    RRCA
    AND D
    OUT [VdpIndirect],A
    POP AF
    OUT [VdpControl],A
    LD A,$80 | 46
    OUT [VdpControl],A
    EI
    NextOf2:
    DEC BC
    LD A,C
    OR B
    RET Z
    LD A,E
    AND A
    CALL NZ,CheckInside::Count
    JR C,SecondPixel
    LD A,[HL]
    AND D
    OUT [VdpIndirect],A
    SecondPixel:
    INC HL
    DEC BC
    LD A,C
    OR B
    RET Z
    LD A,E
    AND A
    CALL NZ,CheckInside::Count
    JR C,NextOf2
    LD A,[HL]
    RRCA
    RRCA
    RRCA
    RRCA
    AND D
    OUT [VdpIndirect],A
    JR NextOf2

    ; Screen 6.
    By4:
    CALL SelectColorRegister
    LD D,%11
    LD A,[CopyIsClipped]
    AND A
    CALL NZ,CheckInside::Count
    LD A,[HL]
    .if MODEL < MODEL_FSA1WX
    RRCA                                ; a mistake: the first pixel gets the third's color
    RRCA
    .else
    RLCA
    RLCA
    .endif
    AND D
    OUT [VdpIndirect],A
    POP AF
    OUT [VdpControl],A
    LD A,$80 | 46
    OUT [VdpControl],A
    EI
    NextOf4:
    DEC BC
    LD A,C
    OR B
    JP NZ,Pixel2
    OR E
    RET Z
    DEC E
    Pixel2:
    LD A,[CopyIsClipped]
    AND A
    CALL NZ,CheckInside::Count
    JR C,Pixel2Done
    LD A,[HL]
    RRCA
    RRCA
    RRCA
    RRCA
    AND D
    OUT [VdpIndirect],A
    Pixel2Done:
    DEC BC
    LD A,C
    OR B
    JP NZ,Pixel3
    OR E
    RET Z
    DEC E
    Pixel3:
    LD A,[CopyIsClipped]
    AND A
    CALL NZ,CheckInside::Count
    JR C,Pixel3Done
    LD A,[HL]
    RRCA
    RRCA
    AND D
    OUT [VdpIndirect],A
    Pixel3Done:
    DEC BC
    LD A,C
    OR B
    JP NZ,Pixel4
    OR E
    RET Z
    DEC E
    Pixel4:
    LD A,[CopyIsClipped]
    AND A
    CALL NZ,CheckInside::Count
    JR C,Pixel4Done
    LD A,[HL]
    AND D
    OUT [VdpIndirect],A
    Pixel4Done:
    DEC BC
    LD A,C
    OR B
    JP NZ,Pixel1
    OR E
    RET Z
    DEC E
    Pixel1:
    INC HL
    LD A,[CopyIsClipped]
    AND A
    CALL NZ,CheckInside::Count
    JR C,NextOf4
    LD A,[HL]
    RLCA
    RLCA
    AND D
    OUT [VdpIndirect],A
    JP NextOf4
.endproc

;; Multiplies two numbers.
;; In: BC, DE = the numbers
;; Out: HL = the product's low 16 bits, carry = set if it has more
;; Keeps: BC
.proc Multiply
    LD HL,0
    LD A,16
    AND A
    NextBit:
    PUSH AF
    ADD HL,HL
    JR NC,ShiftOther
    POP AF
    SCF
    PUSH AF
    ShiftOther:
    EX DE,HL
    ADD HL,HL
    EX DE,HL
    JR NC,BitDone
    ADD HL,BC
    JR NC,BitDone
    POP AF
    SCF
    PUSH AF
    BitDone:
    POP AF
    DEC A
    JR NZ,NextBit
    RET
.endproc

;; Copies a disk file to memory.
;; In: HL = the address of CopyFromX, CopyFromX = the address of the name's text, CopyToX = the first byte, CopyToY =
;;   the last one
;; Out: carry = clear
.proc CopyFileToArray
    PUSH HL
    CALL ParseCopyFile
    POP HL

    ; The memory's addresses are 4 bytes on.
    INC HL
    INC HL
    INC HL
    INC HL
    LD E,0
    JR CopyArrayToFile::Copy
.endproc

;; Copies memory to a disk file.
;; In: HL = the address of CopyFromX, CopyFromX = the first byte, CopyFromY = the last one, CopyToX = the address of the
;;   name's text
;; Out: carry = clear
.proc CopyArrayToFile
    PUSH HL
    INC HL
    INC HL
    INC HL
    INC HL
    CALL ParseCopyFile
    POP HL
    LD E,1

    ; The file is one block of the memory's size.
    Copy:
    PUSH DE
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    AND A
    SBC HL,BC
    INC HL
    POP DE
    PUSH DE
    CALL OpenCopyFile
    POP DE
    DEC E
    PUSH AF
    CALL NZ,ReadCopyBlock
    POP AF
    CALL Z,WriteCopyBlock
    CALL CloseCopyFile
    AND A
    RET
.endproc

;; Copies a rectangle from a disk file to the screen. What would be beyond the screen's side is left out.
;; In: HL = the address of CopyFromX, CopyFromX = the address of the name's text; <CopyToX>, <CopyToY>, <CopyToPage>,
;;   <CopyDirections>, CopyOperation = where and how
;; Out: carry = set if the size is 0 or larger than the screen
.proc CopyFileToScreen
    PUSH HL

    ; Use whatever memory is free for the file's blocks.
    CALL ParseCopyFile
    LD HL,0
    LD E,L
    CALL OpenCopyFile
    CALL ReadCopyBlock
    LD [CopyBytesRead],HL
    LD DE,[CopyBuffer]
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    DEC HL
    CALL StartFromMemory
    JR C,CloseAndReturn
    CALL WaitCommand
    LD A,32
    CALL SelectColorRegister::SelectRegister
    PUSH BC
    LD HL,CopyFromX
    LD BC,14 << 8 | VdpIndirect
    OTIR
    POP BC
    LD A,[HL]
    AND $0F
    OR COMMAND_SEND_PIXELS

    ; What follows returns to <Finish>. HL = the data, which <StartFromMemory> left on the stack.
    LD HL,Finish
    EX [SP],HL
    PUSH AF
    LD A,[ScreenMode]
    SUB 6
    JR C,By2
    JP Z,By4
    DEC A
    JR Z,By2
    JR By1
    Finish:
    AND A
    CloseAndReturn:
    PUSH AF
    CALL CloseCopyFile
    POP AF
    RET

    ; Screen 8. The first pixel goes along with the command.
    By1:
    CALL SelectColorRegister
    CALL CheckInside
    LD A,[HL]
    OUT [VdpIndirect],A
    POP AF
    OUT [VdpControl],A
    LD A,$80 | 46
    OUT [VdpControl],A
    EI
    NextByte:
    DEC BC
    LD A,C
    OR B
    RET Z
    INC HL
    CALL ReadMore
    CALL CheckInside
    JR C,NextByte
    LD A,[HL]
    OUT [VdpIndirect],A
    JR NextByte

    ; Screens 5 and 7. D's bit 0 is set for a byte's second pixel.
    By2:
    CALL SelectColorRegister
    LD D,0
    CALL CheckInside
    LD A,[HL]
    RRCA
    RRCA
    RRCA
    RRCA
    AND %1111
    OUT [VdpIndirect],A
    POP AF
    OUT [VdpControl],A
    LD A,$80 | 46
    OUT [VdpControl],A
    EI
    NextOf2:
    INC D
    DEC BC
    LD A,C
    OR B
    JR NZ,GetPixel2
    OR E
    RET Z
    DEC E
    GetPixel2:
    CALL ReadMore
    LD A,D
    RRCA
    LD A,[HL]
    INC HL
    JR C,SendPixel2
    DEC HL
    RRCA
    RRCA
    RRCA
    RRCA
    SendPixel2:
    PUSH AF
    CALL CheckInside
    JR C,Skip2
    POP AF
    AND %1111
    OUT [VdpIndirect],A
    JR NextOf2
    Skip2:
    POP AF
    JR NextOf2

    ; Screen 6. D's bits 0 and 1 tell which of a byte's pixels it is.
    By4:
    CALL SelectColorRegister
    LD D,0
    CALL CheckInside
    LD A,[HL]
    .if MODEL < MODEL_FSA1WX
    RRCA                                ; a mistake: the first pixel gets the third's color
    RRCA
    .else
    RLCA
    RLCA
    .endif
    AND %11
    OUT [VdpIndirect],A
    POP AF
    OUT [VdpControl],A
    LD A,$80 | 46
    OUT [VdpControl],A
    EI
    NextOf4:
    INC D
    DEC BC
    LD A,C
    OR B
    JR NZ,GetPixel4
    OR E
    RET Z
    DEC E
    GetPixel4:
    CALL ReadMore
    LD A,D
    AND %11
    JR Z,Pixel1
    DEC A
    JR Z,Pixel2
    DEC A
    JR Z,Pixel3
    CALL CheckInside
    JR C,NextByte4
    LD A,[HL]
    AND %11
    OUT [VdpIndirect],A
    NextByte4:
    INC HL
    JR NextOf4
    Pixel1:
    LD A,[HL]
    JR Rotate2
    Pixel3:
    LD A,[HL]
    RRCA
    RRCA
    JR SendPixel4
    Pixel2:
    LD A,[HL]
    RLCA
    RLCA
    Rotate2:
    RLCA
    RLCA
    SendPixel4:
    PUSH AF
    CALL CheckInside
    JR C,Skip4
    POP AF
    AND %11
    OUT [VdpIndirect],A
    JR NextOf4
    Skip4:
    POP AF
    JR NextOf4
.endproc

;; Copies a rectangle of the screen to a disk file.
;; In: HL = the address of CopyFromX; <CopyFromX>, <CopyFromY>, <CopyFromPage>, <CopyWidth>, <CopyHeight>,
;;   <CopyDirections> = the rectangle; <CopyToX> = the address of the name's text
;; Out: carry = clear
.proc CopyScreenToFile
    PUSH HL
    INC HL
    INC HL
    INC HL
    INC HL
    PUSH HL
    CALL ParseCopyFile
    LD HL,0
    LD E,1
    CALL OpenCopyFile
    LD DE,[CopyBuffer]
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    POP HL
    CALL StartToMemory
    LD A,[ScreenMode]
    SUB 6
    JR C,By2
    JR Z,By4
    DEC A
    JR Z,By2

    ; Screen 8.
    NextByte:
    CALL WriteFull
    CALL ReadPixelColor
    LD [HL],A
    INC HL
    DEC BC
    LD A,C
    OR B
    JR NZ,NextByte
    JP BackToLastByte

    ; Screens 5 and 7. D's bit 0 is set for a byte's second pixel.
    By2:
    LD D,0
    NextOf2:
    CALL WriteFull
    LD A,7                              ; the pixel's color
    DI
    OUT [VdpControl],A
    LD A,$80 | 15
    OUT [VdpControl],A
    PUSH HL
    POP HL
    LD A,D
    RRCA
    IN A,[VdpControl]
    JR NC,FirstOf2
    OR [HL]
    LD [HL],A
    INC HL
    JR PixelDone2
    FirstOf2:
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD [HL],A
    PixelDone2:
    XOR A
    OUT [VdpControl],A
    LD A,$80 | 15
    OUT [VdpControl],A
    EI
    INC D
    DEC BC
    LD A,C
    OR B
    JR NZ,NextOf2
    OR E
    JR Z,End2
    DEC E
    JR NextOf2
    End2:
    LD A,D
    RRCA
    JR C,WriteRest
    JR BackToLastByte

    ; Screen 6. D's bits 0 and 1 tell which of a byte's pixels it is.
    By4:
    LD D,0
    NextOf4:
    CALL WriteFull
    LD A,7
    DI
    OUT [VdpControl],A
    LD A,$80 | 15
    OUT [VdpControl],A
    PUSH HL
    POP HL
    LD A,D
    AND %11
    JR Z,Pixel1
    DEC A
    JR Z,Pixel2
    DEC A
    IN A,[VdpControl]
    JR Z,Pixel3
    OR [HL]
    LD [HL],A
    INC HL
    JR PixelDone4
    Pixel1:
    IN A,[VdpControl]
    RRCA
    RRCA
    JR Store4
    Pixel2:
    IN A,[VdpControl]
    RLCA
    RLCA
    Pixel3:
    RLCA
    RLCA
    OR [HL]
    Store4:
    LD [HL],A
    PixelDone4:
    XOR A
    OUT [VdpControl],A
    LD A,$80 | 15
    OUT [VdpControl],A
    EI
    INC D
    DEC BC
    LD A,C
    OR B
    JR NZ,NextOf4
    OR E
    JR Z,End4
    DEC E
    JR NextOf4
    End4:
    LD A,D
    AND %11
    JR NZ,WriteRest
    BackToLastByte:
    DEC HL
    WriteRest:
    CALL WriteLast
    CALL CloseCopyFile
    AND A
    RET
.endproc

;; Reads the file's next block when HL is at the end of the last one.
;; In: HL = the place in the buffer
;; Out: HL = the place, now perhaps the buffer's start
;; Keeps: BC, DE
.proc ReadMore
    PUSH DE
    PUSH HL
    LD HL,[CopyBuffer]
    LD DE,[CopyBytesRead]
    ADD HL,DE
    EX DE,HL
    POP HL
    RST $20
    POP DE
    RET C
    PUSH BC
    PUSH DE
    CALL ReadCopyBlock
    LD [CopyBytesRead],HL
    JR WriteFull::FromStart
.endproc

;; Writes a block to the file when HL is at the buffer's end.
;; In: HL = the place in the buffer
;; Out: HL = the place, now perhaps the buffer's start
;; Keeps: BC, DE
.proc WriteFull
    PUSH DE
    PUSH HL
    LD HL,[CopyBuffer]
    LD DE,[CopyBlockSize]
    ADD HL,DE
    EX DE,HL
    POP HL
    RST $20
    POP DE
    RET C
    LD HL,[CopyBlockSize]
    PUSH BC
    PUSH DE
    CALL WriteCopyBlock::WriteBytes
    AND A
    FromStart:
    POP DE
    POP BC
    LD HL,[CopyBuffer]
    RET
.endproc

;; Writes what the buffer has to the file.
;; In: HL = the last byte
.proc WriteLast
    LD DE,[CopyBuffer]
    AND A
    SBC HL,DE
    INC HL
    JP WriteCopyBlock::WriteBytes
.endproc

;; Reads a disk file's name.
;; In: HL = the address of the text's address
;; Out: D = the drive
;; Errors: a device that isn't a drive: bad file name
.proc ParseCopyFile
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    CALL ParseFileName
    LD A,D
    CP 8 + 1
    RET C
    JP BadFileNameError
.endproc

;; Gets a rectangle's size from the data, and checks which of its pixels are on the screen.
;; In: CopyFromX = the data's address; <CopyToX> and CopyDirections = where and how to draw
;; Out: carry = set if the size is 0 or larger than the screen; otherwise the address of the pixels is on the stack, and
;;   E and BC = the number of pixels, E the high part
.proc StartFromMemory
    LD HL,[CopyFromX]
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    CALL CheckCopySize
    RET C
    PUSH HL
    PUSH BC
    PUSH DE

    ; How many pixels have room to the side they're drawn to?
    LD HL,[CopyToX]
    LD A,[CopyDirections]
    AND %0100
    JR NZ,ToTheLeft
    EX DE,HL
    CALL GetScreenWidth
    AND A
    SBC HL,DE
    .byte $3E                           ; LD A,n: skips the next byte
    ToTheLeft:
    INC HL
    LD [CopyInside],HL
    LD [CopyInsideLeft],HL
    LD D,B
    LD E,C
    EX DE,HL
    SBC HL,DE
    JR NC,HaveOutside
    LD HL,0
    HaveOutside:
    LD [CopyOutside],HL
    LD [CopyOutsideLeft],HL
    LD A,H
    OR L
    LD [CopyIsClipped],A
    POP DE
    POP BC
    LD [CopyWidth],BC
    LD [CopyHeight],DE
    CALL Multiply
    LD B,H
    LD C,L
    LD A,0
    ADC A,A
    LD E,A
    AND A

    ; Leave the pixels' address on the stack.
    POP HL
    EX [SP],HL
    JP [HL]
.endproc

;; Starts reading a rectangle of the screen, and stores its size.
;; In: CopyFromX = the rectangle, with what follows it, CopyToX = the address for the data
;; Out: HL = the address after the size; E and BC = the number of pixels, E the high part
.proc StartToMemory
    CALL WaitCommand
    LD A,32
    CALL SelectColorRegister::SelectRegister
    LD HL,CopyFromX
    LD BC,14 << 8 | VdpIndirect
    OTIR
    LD A,COMMAND_READ_PIXELS
    OUT [C],A
    EI
    LD BC,[CopyWidth]
    LD DE,[CopyHeight]
    LD HL,[CopyToX]
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    PUSH HL
    CALL Multiply
    LD B,H
    LD C,L
    LD A,0
    ADC A,A
    LD E,A
    POP HL
    RET
.endproc

;; Reads the next pixel of a rectangle, from status register 7.
;; Out: A = the color
;; Keeps: BC, DE, HL
.proc ReadPixelColor
    DI
    LD A,7
    OUT [VdpControl],A
    LD A,$80 | 15
    OUT [VdpControl],A
    PUSH HL                             ; a pause for the chip
    POP HL
    IN A,[VdpControl]
    PUSH AF
    XOR A
    OUT [VdpControl],A
    LD A,$80 | 15
    OUT [VdpControl],A
    POP AF
    EI
    RET
.endproc

;; Lets <VdpIndirect> write to register 44, and to none after it. Interrupts are off when it returns.
;; Keeps: BC, DE, HL
.proc SelectColorRegister
    LD A,VDP_FIXED | 44
    ;; Selects the register that <VdpIndirect> writes to.
    ;; In: A = the register
    ;; Keeps: BC, DE, HL
    SelectRegister:
    DI
    OUT [VdpControl],A
    LD A,$80 | 17
    OUT [VdpControl],A
    RET
.endproc

;; Checks a rectangle's size.
;; In: BC = the width, DE = the height
;; Out: carry = set if one of them is 0, or larger than the screen
;; Keeps: BC, DE, HL
.proc CheckCopySize
    LD A,B
    OR C
    SCF
    RET Z
    LD A,D
    OR E
    SCF
    RET Z
    PUSH HL
    PUSH DE
    LD E,C
    LD D,B
    CALL GetScreenWidth
    RST $20
    POP DE
    POP HL
    RET C
    PUSH HL

    .if MODEL < MODEL_FSA1WX
    LD HL,212
    .else
    ; A screen of 256 lines ends at 256.
    LD A,[ScreenFlags]
    AND %10000
    LD HL,212
    JR Z,Compare
    LD HL,256
    Compare:
    .endif
    RST $20
    POP HL
    RET
.endproc

;; Gets the number of pixels across a bitmap screen.
;; Out: HL = 512 for the screens 6 and 7, 256 for the others
;; Keeps: BC, DE
.proc GetScreenWidth
    LD HL,256
    LD A,[ScreenMode]
    AND %110
    CP %110
    RET NZ
    INC H
    RET
.endproc

;; Tells for the next pixel of a rectangle if it is on the screen.
;; Out: carry = set if it isn't
;; Keeps: BC, DE, HL
.proc CheckInside
    LD A,[CopyIsClipped]
    AND A
    RET Z
    ;; Counts the pixels of a row that has some beyond the screen.
    ;; Out: carry = set if the pixel isn't on the screen
    ;; Keeps: BC, DE, HL
    Count:
    PUSH HL
    LD HL,[CopyInsideLeft]
    LD A,L
    OR H
    JR Z,Outside
    DEC HL
    LD [CopyInsideLeft],HL
    POP HL
    RET
    Outside:
    LD HL,[CopyOutsideLeft]
    DEC HL
    LD A,L
    OR H
    JR NZ,StoreOutside

    ; The row's last pixel: count again for the next one.
    LD HL,[CopyInside]
    LD [CopyInsideLeft],HL
    LD HL,[CopyOutside]
    StoreOutside:
    LD [CopyOutsideLeft],HL
    POP HL
    SCF
    RET
.endproc

;; Opens a disk file for `COPY`, or makes a new one.
;; In: D = the drive, E = 0 to open it, 1 to make a new one, FileName = the name, HL = the size of the blocks, with BC =
;;   their address, or 0 for whatever memory is free; with MSX-DOS2, PathPointer = the path, and D and FileName aren't
;;   used
;; Out: CopyBuffer, CopyBlockSize = the blocks' place and size
;; Errors: no disk ROM: illegal function call; no such file: file not found; no room in the directory: too many files
.proc OpenCopyFile
    LD A,[HookDiskSectors]
    CP OPCODE_RET
    JP Z,IllegalFunctionCall
    PUSH BC
    PUSH HL

    .if MODEL >= MODEL_FSA1ST
    ; MSX-DOS2 has files with a number of their own, a handle.
    XOR A
    LD [CopyIsDos2],A
    LD C,DOS2_VERSION
    PUSH DE
    CALL CloseCopyFile::CallDisk
    POP DE
    OR A
    JR NZ,OpenByBlock
    LD A,B
    CP 2
    JR C,OpenByBlock
    LD A,1
    LD [CopyIsDos2],A
    JP CloseCopyFile::OpenDos2File
    OpenByBlock:
    .endif
    LD HL,CopyFileControl
    PUSH HL
    LD [HL],D
    LD A,E
    AND A
    PUSH AF
    EX DE,HL
    INC DE
    LD HL,FileName
    LD BC,11
    LDIR
    XOR A
    LD B,25
    ClearNext:
    LD [DE],A
    INC DE
    DJNZ ClearNext
    POP AF
    POP DE
    PUSH AF
    LD C,DISK_OPEN_FILE
    JR Z,Open
    LD C,DISK_CREATE_FILE
    Open:
    CALL CloseCopyFile::CallDisk
    INC A
    JR NZ,IsOpen
    POP AF
    JP Z,FileNotFoundError
    LD E,ERROR_TOO_MANY_FILES
    JR ReadCopyBlock::Report

    ; The records are of one byte.
    IsOpen:
    LD HL,1
    LD [CopyFileControl + 14],HL
    .if MODEL >= MODEL_FSA1ST
    HaveFile:
    .endif
    POP AF
    POP HL
    POP DE
    LD A,H
    OR L
    JR NZ,HaveBuffer

    ; From the end of BASIC's arrays to 512 bytes below the stack, if that's 256 bytes or more; or else file 0's buffer.
    LD HL,(-$0200) & $FFFF
    ADD HL,SP
    JR NC,UseFile0
    LD DE,[ArraysEnd]
    AND A
    SBC HL,DE
    JR C,UseFile0
    LD A,H
    AND A
    JR NZ,HaveBuffer
    UseFile0:
    LD DE,[File0Buffer]
    LD HL,256
    HaveBuffer:
    LD [CopyBuffer],DE
    LD [CopyBlockSize],HL
    LD C,DISK_SET_TRANSFER
    JR CloseCopyFile::CallDisk
.endproc

;; Writes the block to the file.
;; Errors: disk full
.proc WriteCopyBlock
    LD HL,[CopyBlockSize]
    ;; Writes bytes from the block to the file.
    ;; In: HL = how many
    ;; Errors: disk full
    WriteBytes:
    .if MODEL >= MODEL_FSA1ST
    LD A,[CopyIsDos2]
    OR A
    JP NZ,WriteDos2Block
    .endif
    LD DE,CopyFileControl
    LD C,DISK_WRITE_RECORDS
    CALL CloseCopyFile::CallDisk
    AND A
    RET Z
    LD E,ERROR_DISK_FULL
    JR ReadCopyBlock::Report
.endproc

;; Reads the next block of the file.
;; Out: HL = the bytes read
;; Errors: nothing left: input past end
.proc ReadCopyBlock
    .if MODEL >= MODEL_FSA1ST
    LD A,[CopyIsDos2]
    OR A
    JP NZ,ReadDos2Block
    .endif
    LD HL,[CopyBlockSize]
    LD DE,CopyFileControl
    LD C,DISK_READ_RECORDS
    CALL CloseCopyFile::CallDisk
    LD A,L
    OR H
    RET NZ
    LD E,ERROR_INPUT_PAST_END
    Report:
    JP ReportError
.endproc

;; Closes the file.
.proc CloseCopyFile
    .if MODEL >= MODEL_FSA1ST
    LD A,[CopyIsDos2]
    OR A
    JP NZ,CloseDos2File
    .endif
    LD DE,CopyFileControl
    LD C,DISK_CLOSE_FILE
    ;; Calls a function of the disk ROM, through the place that the main ROM has for it.
    ;; In: C = the function, A, B, DE, HL = what it takes
    ;; Out: A, B, HL = what it gives
    CallDisk:
    LD IX,Basic::CallDos
    JP CallSlot
    .if MODEL >= MODEL_FSA1ST
    ;; Opens a file of MSX-DOS2, for <OpenCopyFile>, whose stack it takes on.
    ;; In: E = 0 to open the file, or not 0 to make it new; the path is at the address in <PathPointer>
    OpenDos2File:
    LD A,E
    OR A
    PUSH AF
    LD C,DOS2_OPEN
    JR Z,Call
    LD BC,0 << 8 | DOS2_CREATE          ; no attributes
    Call:
    XOR A                               ; read and write
    LD DE,[PathPointer]
    CALL CallDisk
    OR A
    LD HL,CopyHandle
    LD [HL],B
    JP Z,OpenCopyFile::HaveFile
    POP DE
    ;; Reports the error of BASIC for one of MSX-DOS2.
    ;; In: A = the error
    ReportDos2Error:
    LD E,ERROR_INTERNAL
    SUB FIRST_DOS2_ERROR
    JP C,ReportError
    CP 40
    JP NC,ReportError
    LD C,A
    LD B,0
    LD HL,Dos2Errors
    ADD HL,BC
    LD E,[HL]
    JP ReportError
    .endif
.endproc

.if MODEL >= MODEL_FSA1ST
;; BASIC's errors for those of MSX-DOS2 from <FIRST_DOS2_ERROR> on. 72 and 74 are Disk BASIC 2's: a file that can only
;; be read, and a directory that isn't there.
Dos2Errors:
    .byte ERROR_INTERNAL, ERROR_INTERNAL, ERROR_INTERNAL, ERROR_INTERNAL
    .byte ERROR_INTERNAL, ERROR_INTERNAL, ERROR_INTERNAL, ERROR_INTERNAL
    .byte ERROR_INTERNAL, ERROR_INTERNAL, ERROR_INTERNAL, ERROR_INTERNAL
    .byte ERROR_ILLEGAL_FUNCTION_CALL                       ; no more handles
    .byte ERROR_INTERNAL
    .byte ERROR_FILE_ALREADY_EXISTS                         ; the handle is for something else
    .byte ERROR_INPUT_PAST_END
    .byte ERROR_BAD_FAT
    .byte ERROR_INTERNAL
    .byte ERROR_FILE_ALREADY_OPEN
    .byte ERROR_INTERNAL
    .byte ERROR_ILLEGAL_FUNCTION_CALL                       ; a directory has the name
    .byte ERROR_ILLEGAL_FUNCTION_CALL                       ; a file of the system has it
    .byte ERROR_BAD_FILE_NAME                               ; "." or ".."
    .byte ERROR_INTERNAL, ERROR_INTERNAL
    .byte 72                                                ; the file can only be read
    .byte ERROR_INTERNAL, ERROR_INTERNAL
    .byte ERROR_DISK_FULL
    .byte ERROR_TOO_MANY_FILES                              ; the root directory is full
    .byte 74                                                ; no such directory
    .byte ERROR_FILE_NOT_FOUND
    .byte ERROR_BAD_FILE_NAME, ERROR_FILE_NOT_FOUND, ERROR_BAD_FILE_NAME
    .byte ERROR_BAD_DRIVE_NAME
    .byte ERROR_INTERNAL, ERROR_INTERNAL, ERROR_INTERNAL, ERROR_INTERNAL

;; Writes bytes to a file of MSX-DOS2, for <WriteCopyBlock>.
;; In: HL = how many; the buffer is <CopyBuffer>
.proc WriteDos2Block
    LD A,[CopyHandle]
    LD B,A
    LD DE,[CopyBuffer]
    LD C,DOS2_WRITE
    CALL CloseCopyFile::CallDisk
    OR A
    RET Z
    CloseAndReport:
    PUSH AF
    CALL CloseDos2File
    POP AF
    JR CloseCopyFile::ReportDos2Error
.endproc

;; Reads bytes from a file of MSX-DOS2, for <ReadCopyBlock>.
;; Out: HL = how many were read, A = 0
.proc ReadDos2Block
    LD A,[CopyHandle]
    LD B,A
    LD DE,[CopyBuffer]
    LD HL,[CopyBlockSize]
    LD C,DOS2_READ
    CALL CloseCopyFile::CallDisk
    OR A
    JR NZ,WriteDos2Block::CloseAndReport
    RET
.endproc

;; Closes a file of MSX-DOS2, for <CloseCopyFile>.
.proc CloseDos2File
    LD A,[CopyHandle]
    LD B,A
    LD C,DOS2_CLOSE
    JP CloseCopyFile::CallDisk
.endproc
.endif
