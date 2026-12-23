; retrocore: style=strict
;; Macintosh Plus and SE ROMs: QuickDraw's calls for pictures ($40D8D0-$40DC17 and $41804C-$418393)
;;
;; Between <OpenPicture> and <ClosePicture>, the drawing in a port goes to a picture. Each call becomes a code of
;; <PictureCode> and its data. <DrawPicture> does the calls again, moved and scaled to a rectangle. *Inside Macintosh*,
;; Volume III (INSIDEMAC3), lists the calls, and Volume V (INSIDEMAC5) a picture's data.

;; The version of a picture's data, in its first two bytes.
PICTURE_VERSION = 1

;; What a new picture's block has, and how much it grows by.
PICTURE_ROOM = $0100

;; The memory that there must be to open a picture.
OPEN_PICTURE_MEMORY = 500

;; The parameters of <StdComment>, from A6.
.enum StdCommentCall
    ;; A handle to the comment's data.
    DATA = 8
    ;; How many bytes that is: a word, 0 or less for none.
    BYTES = 12
    ;; The comment's kind: a word.
    KIND = 14
.endenum

;; The parameters of <StdPutPic>, from A6.
.enum StdPutPicCall
    ;; How many bytes there are: a word.
    COUNT = 8
    ;; Where they are.
    DATA = 10
.endenum

;; The parameters of <OpenPicture>, from A6.
.enum OpenPictureCall
    ;; The rectangle that the picture is for.
    FRAME = 8
    ;; The result: a handle to the <Picture>, or 0.
    RESULT = 12
.endenum

;; What the calls of a picture that is drawn have set, for the ones after them: a part of <DrawPicture>'s frame.
.enum PictureWalk
    ;; The rectangle of the last shape.
    RECTANGLE = 0
    ;; Where the last line ended, a point.
    LINE_PEN = 8
    ;; Where the last text started, a point.
    TEXT_PEN = 12
    ;; The size of a round rectangle's corners, a point.
    OVAL_SIZE = 16
    ;; The rectangle that the picture was drawn for. It moves with the picture's origin.
    FROM = 20
    ;; The rectangle that it is drawn in.
    TO = 28
    ;; What text is enlarged by, a point: the height and the width of <PictureWalk::TO>, or what the picture says.
    NUMERATORS = 36
    ;; What that is divided by, a point: the size of <PictureWalk::FROM>, or what the picture says.
    DENOMINATORS = 40
    ;; A handle to the picture's clipping region, as the picture has it.
    CLIP = 44
    ;; A handle to the port's own clipping region.
    PORT_CLIP = 48
.endenum

;; The bytes of a <PictureWalk>.
PICTURE_WALK_BYTES = 52

;; The frame and the parameters of <DrawPicture>, from A6.
.enum DrawPictureFrame
    ;; A <PictureWalk>.
    WALK = -52
    ;; The port as it was.
    SAVED_PORT = -160
    LOCALS = -160
    ;; The rectangle to draw in.
    TO = 8
    ;; A handle to the <Picture>.
    PICTURE = 12
.endenum

;; Puts a comment in the picture that is kept, if there is one: the StdComment trap. A comment is for programs that read
;; pictures, and draws nothing.
;; In: 4(a7) = a handle to its data, 8(a7) = how many bytes that is, a word, 10(a7) = its kind, a word, a5 = where the
;;   address of <QuickDrawGlobals> is
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc StdComment
    link a6,#0
    movem.l d6-d7,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    tst.l [DrawingPort::PICTURE,a0]
    beq Done
    move.w [StdCommentCall::KIND,a6],d6
    move.w [StdCommentCall::BYTES,a6],d7
    bgt HasData
    moveq #PictureCode::COMMENT - $0100,d0
    jsr [KeepByte,pc]
    move.w d6,-[a7]
    jsr [KeepWord,pc]
    bra Done
    HasData:
    moveq #PictureCode::LONG_COMMENT - $0100,d0
    jsr [KeepByte,pc]
    move.w d6,-[a7]
    jsr [KeepWord,pc]
    move.w d7,-[a7]
    jsr [KeepWord,pc]
    movea.l [StdCommentCall::DATA,a6],a0
    Trap HLock
    movea.l [StdCommentCall::DATA,a6],a0
    move.l [a0],-[a7]
    move.w d7,-[a7]
    jsr [KeepData,pc]
    movea.l [StdCommentCall::DATA,a6],a0
    Trap HUnlock
    Done:
    movem.l [a7]+,d6-d7
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Gets the next bytes of the picture that is drawn: the StdGetPic trap. The program can have a routine of its own for
;; this in <DrawingRoutines::GET_PICTURE>.
;; In: 4(a7) = how many bytes, a word, 6(a7) = where they go, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the two
;; Keeps: d2-d7, a2-a6
.proc StdGetPic
    movea.l [a7]+,a0
    move.w [a7]+,d1
    movea.l [a7]+,a1
    move.l a0,-[a7]
    movea.l [a5],a0
    move.l [QuickDrawGlobals::PLAYED_BYTES,a0],d0
    ext.l d1
    add.l d1,[QuickDrawGlobals::PLAYED_BYTES,a0]
    movea.l [QuickDrawGlobals::PLAYED_PICTURE,a0],a0
    movea.l [a0],a0
    adda.l d0,a0
    bra CountByte
    NextByte:
    move.b [a0]+,[a1]+
    CountByte:
    dbf d1,NextByte
    rts
.endproc

;; Adds bytes to the picture that is kept, if there is one: the StdPutPic trap. If there is no memory for them, the
;; picture is made empty, and nothing more goes in it.
;; In: 4(a7) = how many bytes, a word, 6(a7) = where they are, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc StdPutPic
    link a6,#0
    movem.l d7/a3-a4,-[a7]
    movea.l [a5],a4
    movea.l [a4],a4
    tst.l [DrawingPort::PICTURE,a4]
    beq Done
    movea.l [DrawingPort::PICTURE,a4],a4
    movea.l [a4],a1
    move.l [PictureSave::USED,a1],d7
    beq Done
    movea.l [a1],a3
    move.w [StdPutPicCall::COUNT,a6],d0
    ext.l d0
    add.l d7,d0
    move.l d0,[PictureSave::USED,a1]
    movea.l [a3],a0
    move.w d0,[a0]
    cmp.l [PictureSave::ROOM,a1],d0
    ble HasRoom
    addi.l #PICTURE_ROOM,d0
    move.l d0,[PictureSave::ROOM,a1]
    movea.l a3,a0
    Trap SetHandleSize
    movea.l [a4],a1
    beq HasRoom

    ; There is no memory: the picture's size is -1, and its rectangle empty.
    clr.l [PictureSave::USED,a1]
    moveq #Picture::DATA,d0
    movea.l a3,a0
    Trap SetHandleSize
    movea.l [a3],a0
    move.w #$FFFF,[a0]+
    clr.l [a0]+
    clr.l [a0]+
    bra Done
    HasRoom:
    movea.l [a1],a1
    movea.l [a1],a1
    adda.l d7,a1
    movea.l [StdPutPicCall::DATA,a6],a0
    move.w [StdPutPicCall::COUNT,a6],d0
    bra CountByte
    NextByte:
    move.b [a0]+,[a1]+
    CountByte:
    dbf d0,NextByte
    Done:
    movem.l [a7]+,d7/a3-a4
    unlk a6
    movea.l [a7]+,a0
    addq.w #6,a7
    jmp [a0]
.endproc

;; Puts a comment in the picture that is kept, if there is one: the PicComment trap. It goes to the port's own routine,
;; or to <StdComment>.
;; In: 4(a7) = a handle to its data, 8(a7) = how many bytes that is, a word, 10(a7) = its kind, a word, a5 = where the
;;   address of <QuickDrawGlobals> is
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc PicComment
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    movea.l [StdCommentVector].w,a0
    beq Call
    movea.l d0,a0
    movea.l [DrawingRoutines::COMMENT,a0],a0
    Call:
    jmp [a0]
.endproc

;; Starts to keep a picture of what is drawn in the current port, and hides the pen: the OpenPicture trap. If the port
;; has a picture open, or there isn't enough memory, the result is 0. That second one leaves the pen hidden.
;; In: 4(a7) = the rectangle that the picture is for, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the rectangle's address, (a7) = a handle to the <Picture>, or 0, a long that the caller has made room
;;   for
;; Keeps: d3-d7, a2-a6
.proc OpenPicture
    link a6,#0
    movem.l a3-a4,-[a7]
    clr.l [OpenPictureCall::RESULT,a6]
    movea.l [a5],a4
    movea.l [a4],a3
    tst.l [DrawingPort::PICTURE,a3]
    bne.w Done
    jsr [HidePen,pc]

    ; Is there memory at all?
    move.l #OPEN_PICTURE_MEMORY,d0
    Trap NewHandle
    bne.w Done
    Trap DisposHandle
    moveq #PICTURE_SAVE_BYTES,d0
    Trap NewHandle
    movea.l a0,a4
    move.l a4,[DrawingPort::PICTURE,a3]
    clr.l -[a7]
    jsr [NewRgn,pc]
    move.l #PICTURE_ROOM,d0
    Trap NewHandle
    movea.l a0,a1
    move.l a1,[OpenPictureCall::RESULT,a6]
    movea.l [a4],a4
    move.l a1,[a4]+
    movea.l [a1],a1
    move.w #Picture::DATA,[a1]+
    movea.l [OpenPictureCall::FRAME,a6],a0
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+

    ; The <PictureSave> starts with what <DrawPicture> starts with, too.
    move.l #PICTURE_ROOM,[a4]+
    move.l #Picture::DATA,[a4]+
    move.l [a7]+,[a4]+ ; an empty region, so that the port's one goes in the picture first
    clr.l [a4]+ ; a white background
    clr.l [a4]+
    clr.l [a4]+ ; the system's font, plain
    move.w #Mode::OR,[a4]+
    clr.w [a4]+ ; the usual size
    clr.l [a4]+ ; no more space
    move.l #ONE_BY_ONE,d0 ; text isn't scaled
    move.l d0,[a4]+
    move.l d0,[a4]+
    clr.l [a4]+ ; no text and no line so far
    clr.l [a4]+
    move.l d0,[a4]+ ; the pen's size
    move.w #Mode::PATTERN | Mode::COPY,[a4]+
    moveq #-1,d0
    move.l d0,[a4]+ ; a black pen
    move.l d0,[a4]+
    move.l d0,[a4]+ ; a black filling
    move.l d0,[a4]+
    clr.l [a4]+ ; no rectangle so far
    clr.l [a4]+
    clr.l [a4]+ ; no corners
    move.l [DrawingPort::RECTANGLE,a3],[a4]+
    move.l #BLACK_COLOR,[a4]+
    move.l #WHITE_COLOR,[a4]+
    move.w #PictureCode::VERSION << 8 | PICTURE_VERSION,-[a7]
    jsr [KeepWord,pc]
    Done:
    movem.l [a7]+,a3-a4
    unlk a6
    move.l [a7]+,[a7]
    rts
.endproc

;; Ends the picture that is kept, if there is one, and shows the pen again: the ClosePicture trap.
;; In: a5 = where the address of <QuickDrawGlobals> is
;; Keeps: d3-d7, a2-a6
.proc ClosePicture
    movem.l d6-d7/a3,-[a7]
    movea.l [a5],a3
    movea.l [a3],a3
    move.l [DrawingPort::PICTURE,a3],d7
    beq Done
    st -[a7] ; <PictureCode::END>
    jsr [KeepStackByte,pc]
    movea.l d7,a0
    movea.l [a0],a0
    move.l [PictureSave::CLIP,a0],d6
    move.l [PictureSave::USED,a0],d0
    beq Sized
    movea.l [a0],a0
    Trap SetHandleSize
    Sized:
    movea.l d6,a0
    Trap DisposHandle
    movea.l d7,a0
    Trap DisposHandle
    clr.l [DrawingPort::PICTURE,a3]
    jsr [ShowPen,pc]
    Done:
    movem.l [a7]+,d6-d7/a3
    rts
.endproc

;; Frees a picture's memory: the KillPicture trap.
;; In: 4(a7) = a handle to the <Picture>
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc KillPicture
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    Trap DisposHandle
    jmp [a1]
.endproc

;; Draws a picture in the current port, moved and scaled to a rectangle: the DrawPicture trap. If one of the rectangles
;; is empty, or the handle is 0, it draws nothing. The port is the same again after it.
;; In: 4(a7) = the rectangle to draw in, 8(a7) = a handle to the <Picture>, or 0, a5 = where the address of
;; <QuickDrawGlobals> is
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc DrawPicture
    link a6,#DrawPictureFrame::LOCALS
    movem.l d3-d7/a2-a4,-[a7]
    movea.l [a5],a4
    movea.l [a4],a3
    tst.l [DrawPictureFrame::PICTURE,a6]
    beq.w Done
    movea.l [DrawPictureFrame::TO,a6],a0
    move.w [Rectangle::RIGHT,a0],d0
    sub.w [Rectangle::LEFT,a0],d0
    ble.w Done
    move.w d0,[DrawPictureFrame::WALK + PictureWalk::NUMERATORS + Point::ACROSS,a6]
    move.w [Rectangle::BOTTOM,a0],d0
    sub.w [a0],d0
    ble.w Done
    move.w d0,[DrawPictureFrame::WALK + PictureWalk::NUMERATORS,a6]
    lea [DrawPictureFrame::WALK + PictureWalk::TO,a6],a1
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    movea.l [DrawPictureFrame::PICTURE,a6],a0
    movea.l [a0],a0
    lea [Picture::FRAME,a0],a0
    move.w [Rectangle::RIGHT,a0],d0
    sub.w [Rectangle::LEFT,a0],d0
    ble.w Done
    move.w d0,[DrawPictureFrame::WALK + PictureWalk::DENOMINATORS + Point::ACROSS,a6]
    move.w [Rectangle::BOTTOM,a0],d0
    sub.w [a0],d0
    ble.w Done
    move.w d0,[DrawPictureFrame::WALK + PictureWalk::DENOMINATORS,a6]
    lea [DrawPictureFrame::WALK + PictureWalk::FROM,a6],a1
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+

    ; Saves the port, and sets it up as the picture expects it.
    movea.l a3,a0
    lea [DrawPictureFrame::SAVED_PORT,a6],a1
    moveq #DRAWING_PORT_BYTES / 2 - 1,d0
    NextSaved:
    move.w [a0]+,[a1]+
    dbf d0,NextSaved
    clr.l [QuickDrawGlobals::PATTERN_ORIGIN,a4]
    move.l [DrawPictureFrame::PICTURE,a6],[QuickDrawGlobals::PLAYED_PICTURE,a4]
    move.l #Picture::DATA,[QuickDrawGlobals::PLAYED_BYTES,a4]
    lea [DrawPictureFrame::WALK,a6],a0
    clr.l [a0]+ ; the last rectangle, the pens for lines and text, and the corners' size
    clr.l [a0]+
    clr.l [a0]+
    clr.l [a0]+
    clr.l [a0]+
    move.l [DrawingPort::CLIP,a3],[-4,a6]
    clr.l -[a7]
    jsr [NewRgn,pc]
    move.l [a7]+,[-8,a6]
    clr.l -[a7] ; nothing can be seen before the picture sets its region
    jsr [NewRgn,pc]
    move.l [a7]+,[DrawingPort::CLIP,a3]
    lea [DrawingPort::BACK_PATTERN,a3],a0
    clr.l [a0]+
    clr.l [a0]+
    moveq #-1,d0
    move.l d0,[a0]+ ; a black filling
    move.l d0,[a0]+
    clr.l [a0]+ ; the pen's place
    move.l #ONE_BY_ONE,d1 ; and its size
    move.l d1,[a0]+
    move.w #Mode::PATTERN | Mode::COPY,[a0]+
    move.l d0,[a0]+ ; a black pen
    move.l d0,[a0]+
    addq.w #2,a0 ; not <DrawingPort::PEN_VISIBLE>
    clr.l [a0]+ ; the system's font, plain
    move.w #Mode::OR,[a0]+
    clr.w [a0]+ ; the usual size
    clr.l [a0]+ ; no more space
    move.l #BLACK_COLOR,[a0]+
    move.l #WHITE_COLOR,[a0]+
    NextCall:
    clr.b -[a7]
    pea [DrawPictureFrame::WALK,a6]
    jsr [PlayCall,pc]
    move.b [a7]+,d0
    bne NextCall
    movea.l [-8,a6],a0
    Trap DisposHandle
    movea.l [DrawingPort::CLIP,a3],a0
    Trap DisposHandle
    lea [DrawPictureFrame::SAVED_PORT,a6],a0
    moveq #DRAWING_PORT_BYTES / 2 - 1,d0
    NextRestored:
    move.w [a0]+,[a3]+
    dbf d0,NextRestored
    clr.l [QuickDrawGlobals::PATTERN_ORIGIN,a4]
    clr.l [QuickDrawGlobals::PLAYED_PICTURE,a4]
    clr.l [QuickDrawGlobals::PLAYED_BYTES,a4]
    Done:
    movem.l [a7]+,d3-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc
