; retrocore: style=strict
;; The Toolbox managers' records in the Macintosh Plus's ROM
;;
;; The layouts are those of *Inside Macintosh*, Volume III (INSIDEMAC3), and Volume IV (INSIDEMAC4) for what the 128K
;; ROM added. The 64K ROM's source uses this file too.

;; A type of resource, 'WDEF': a window's definition procedure, a Pascal function that is called with one of
;; <WindowMessage>.
WINDOW_RESOURCE = 'W' << 24 | 'D' << 16 | 'E' << 8 | 'F'

;; A type of resource, 'CDEF': a control's definition procedure.
CONTROL_RESOURCE = 'C' << 24 | 'D' << 16 | 'E' << 8 | 'F'

;; A type of resource, 'MDEF': a menu's definition procedure.
MENU_RESOURCE = 'M' << 24 | 'D' << 16 | 'E' << 8 | 'F'

;; A window. A <DrawingPort>, the window's own, comes first, and the rest follows it.
.enum WindowRecord
    ;; What kind of window it is, a word: negative for a desk accessory's, whose driver's number it is, <DIALOG_WINDOW>,
    ;; or <PROGRAM_WINDOW> and above.
    ;; Also: windowKind (INSIDEMAC3)
    KIND = 108
    ;; Nonzero while the window is shown, even where others cover it: a byte.
    ;; Also: wVisible (INSIDEMAC3)
    VISIBLE = 110
    ;; Nonzero while it is drawn as the active window: a byte.
    ;; Also: wHilited (INSIDEMAC3)
    HILITED = 111
    ;; Nonzero if it has a close box: a byte.
    ;; Also: wGoAway (INSIDEMAC3)
    GOES_AWAY = 112
    ;; Nonzero if it has a zoom box: a byte.
    ;; Also: spareFlag (INSIDEMAC4)
    ZOOMS = 113
    ;; A handle to the region of the whole window with its frame, in the screen's coordinates.
    ;; Also: structRgn (INSIDEMAC3)
    STRUCTURE = 114
    ;; A handle to the region that the program draws in, in the screen's coordinates.
    ;; Also: contRgn (INSIDEMAC3)
    CONTENT = 118
    ;; A handle to the region that has to be drawn again, in the screen's coordinates.
    ;; Also: updateRgn (INSIDEMAC3)
    UPDATE = 122
    ;; A handle to the window's definition procedure, a resource of the type <WINDOW_RESOURCE>. The first byte is the
    ;; variation of the kind of window.
    ;; Also: windowDef (INSIDEMAC3)
    DEFINITION = 126
    ;; A handle for the definition procedure's use. For a window with a zoom box it has a <ZoomData>.
    ;; Also: wDataHandle (INSIDEMAC3)
    DATA = 130
    ;; A handle to the title.
    ;; Also: wTitleHandle (INSIDEMAC3)
    TITLE = 134
    ;; The title's width in points: a word.
    ;; Also: wTitleWidth (INSIDEMAC3)
    TITLE_WIDTH = 138
    ;; A handle to the first of the window's controls, a <ControlRecord>, or 0.
    ;; Also: wControlList (INSIDEMAC3)
    CONTROLS = 140
    ;; The next window behind this one, or 0.
    ;; Also: nextWindow (INSIDEMAC3)
    NEXT = 144
    ;; A handle to the picture that the window shows, or 0 if the program draws what is in it.
    ;; Also: windowPic (INSIDEMAC3)
    PICTURE = 148
    ;; A long for the program's use.
    ;; Also: wRefCon (INSIDEMAC3)
    REFERENCE = 152
.endenum

;; The bytes of a <WindowRecord>.
;; Also: windowSize (INSIDEMAC3)
WINDOW_RECORD_BYTES = 156

;; What <WindowRecord::KIND> has for a dialog's or an alert's window.
;; Also: dialogKind (INSIDEMAC3)
DIALOG_WINDOW = 2

;; What <WindowRecord::KIND> has for a window that <NewWindow> has made.
;; Also: userKind (INSIDEMAC3)
PROGRAM_WINDOW = 8

;; What <WindowRecord::DATA> has for a window with a zoom box: the two rectangles that <ZoomWindow> gives its content,
;; in the screen's coordinates.
.enum ZoomData
    ;; The one that the user has given it.
    ;; Also: userState (INSIDEMAC4)
    USER = 0
    ;; The one that the program gives it.
    ;; Also: stdState (INSIDEMAC4)
    STANDARD = 8
.endenum

;; A control.
.enum ControlRecord
    ;; A handle to the window's next control, or 0.
    ;; Also: nextControl (INSIDEMAC3)
    NEXT = 0
    ;; The window that it is in, a <WindowRecord>.
    ;; Also: contrlOwner (INSIDEMAC3)
    WINDOW = 4
    ;; Its rectangle, in the window's coordinates.
    ;; Also: contrlRect (INSIDEMAC3)
    RECTANGLE = 8
    ;; 255 while the control is shown, and 0 while it isn't: a byte.
    ;; Also: contrlVis (INSIDEMAC3)
    VISIBLE = 16
    ;; The part that is drawn as pressed, or 0, or <INACTIVE_CONTROL> or 254 for a control that can't be used: a byte.
    ;; Also: contrlHilite (INSIDEMAC3)
    HILITED = 17
    ;; Its setting: a word.
    ;; Also: contrlValue (INSIDEMAC3)
    VALUE = 18
    ;; The least setting: a word.
    ;; Also: contrlMin (INSIDEMAC3)
    LOWEST = 20
    ;; The greatest setting: a word.
    ;; Also: contrlMax (INSIDEMAC3)
    HIGHEST = 22
    ;; A handle to its definition procedure, a resource of the type <CONTROL_RESOURCE>. The first byte is the variation
    ;; of the kind of control.
    ;; Also: contrlDefHandle (INSIDEMAC3)
    DEFINITION = 24
    ;; For the definition procedure's use.
    ;; Also: contrlData (INSIDEMAC3)
    DATA = 28
    ;; The routine that is called while the mouse's button is held in it, 0 for none, or -1 for the definition
    ;; procedure's own.
    ;; Also: contrlAction (INSIDEMAC3)
    ACTION = 32
    ;; A long for the program's use.
    ;; Also: contrlRfCon (INSIDEMAC3)
    REFERENCE = 36
    ;; Its title: a string, for which the block has room.
    ;; Also: contrlTitle (INSIDEMAC3)
    TITLE = 40
.endenum

;; What <ControlRecord::HILITED> has for a control that can't be used.
INACTIVE_CONTROL = 255

;; A menu.
.enum MenuRecord
    ;; The menu's number: a word, negative for a desk accessory's.
    ;; Also: menuID (INSIDEMAC3)
    NUMBER = 0
    ;; Its width in points: a word.
    ;; Also: menuWidth (INSIDEMAC3)
    WIDTH = 2
    ;; Its height: a word.
    ;; Also: menuHeight (INSIDEMAC3)
    HEIGHT = 4
    ;; A handle to its definition procedure, a resource of the type <MENU_RESOURCE>.
    ;; Also: menuDefHandle (INSIDEMAC3)
    DEFINITION = 6
    ;; Bit 0 is set while the menu can be used, and bits 1 to 31 while its first 31 items can: a long.
    ;; Also: menuEnable (INSIDEMAC3)
    ENABLED = 10
    ;; Its title, a string. The items come after it, each a string and an <ItemMarks>, and then a 0.
    ;; Also: menuData (INSIDEMAC3)
    TITLE = 14
.endenum

;; What follows the text of a menu's item.
.enum ItemMarks
    ;; The number of its icon, less 256, or 0: a byte.
    ICON = 0
    ;; The key that chooses it with the Command key, or 0: a byte.
    COMMAND = 1
    ;; The character that is drawn before it, or 0: a byte.
    MARK = 2
    ;; Its text's style, <TextStyle>'s bits: a byte.
    STYLE = 3
.endenum

;; A text that the user can edit. A place in it counts the characters before that place.
.enum TextRecord
    ;; The rectangle that the text is laid out in.
    ;; Also: teDestRect (INSIDEMAC3)
    DESTINATION = 0
    ;; The rectangle that it is seen in.
    ;; Also: teViewRect (INSIDEMAC3)
    VIEW = 8
    ;; A rectangle for the routines' use while they draw.
    ;; Also: teSelRect (INSIDEMAC3)
    SELECTION = 16
    ;; The height of a line: a word.
    ;; Also: teLineHite (INSIDEMAC3)
    LINE_HEIGHT = 24
    ;; How far under a line's top its base line is: a word.
    ;; Also: teAscent (INSIDEMAC3)
    ASCENT = 26
    ;; Where the mouse was clicked, or was last while the button is held, in the port's coordinates.
    ;; Also: teSelPoint (INSIDEMAC3)
    MOUSE = 28
    ;; The place where the selection starts: a word.
    ;; Also: teSelStart (INSIDEMAC3)
    START = 32
    ;; The place where it ends, the same for just a caret: a word.
    ;; Also: teSelEnd (INSIDEMAC3)
    END = 34
    ;; Nonzero while the selection is shown: a word.
    ;; Also: active (INSIDEMAC3)
    ACTIVE = 36
    ;; The routine that finds if a character ends a word.
    ;; Also: teWordBreak (INSIDEMAC3)
    WORD_BREAK = 38
    ;; The routine that is called while the mouse's button is held, or 0.
    ;; Also: teClikProc (INSIDEMAC3)
    CLICK_LOOP = 42
    ;; The tick of the last click.
    ;; Also: clickTime (INSIDEMAC3)
    CLICK_TICKS = 46
    ;; The place of the last click: a word.
    ;; Also: clickLoc (INSIDEMAC3)
    CLICK_PLACE = 50
    ;; The tick at which the caret changes next.
    ;; Also: caretTime (INSIDEMAC3)
    CARET_TICKS = 52
    ;; Whether the caret is drawn, a byte, and whether it is to blink, a byte.
    ;; Also: caretState (INSIDEMAC3)
    CARET_STATE = 56
    ;; Where the lines are put: a word, 0 for the left, 1 for the middle, or -1 for the right.
    ;; Also: teJust (INSIDEMAC3)
    JUSTIFICATION = 58
    ;; The characters in the text: a word.
    ;; Also: teLength (INSIDEMAC3)
    LENGTH = 60
    ;; A handle to the characters.
    ;; Also: teTextH (INSIDEMAC3)
    TEXT = 62
    ;; A word, of which the 128 KB ROM uses only <SCROLLS_BIT> in the high byte, and the 64 KB ROM nothing.
    ;; Also: recalBack (INSIDEMAC3)
    RECALCULATE = 66
    ;; Not used: a word.
    ;; Also: recalLines (INSIDEMAC3)
    RECALCULATED = 68
    ;; For a place where a line ends and the next one starts, which of the two it is: a byte for the last click, and a
    ;; byte for the caret. Not 0 for the next line's start.
    ;; Also: clikStuff (INSIDEMAC3)
    CLICK_KIND = 70
    ;; Negative if only a return ends a line: a word.
    ;; Also: teCROnly (INSIDEMAC3)
    RETURN_ONLY = 72
    ;; The text's font: a word.
    ;; Also: teFont (INSIDEMAC3)
    FONT = 74
    ;; Its style, <TextStyle>'s bits: a byte.
    ;; Also: teFace (INSIDEMAC3)
    STYLE = 76
    ;; How it changes the image: a word.
    ;; Also: teMode (INSIDEMAC3)
    MODE = 78
    ;; Its size in points: a word.
    ;; Also: teSize (INSIDEMAC3)
    SIZE = 80
    ;; The <DrawingPort> it is drawn in.
    ;; Also: teGrafPort (INSIDEMAC3)
    PORT = 82
    ;; The routine that inverts a selected rectangle, or 0.
    ;; Also: teHiHook (INSIDEMAC3)
    HILITE_HOOK = 86
    ;; The routine that draws the caret, or 0.
    ;; Also: teCarHook (INSIDEMAC3)
    CARET_HOOK = 90
    ;; How many lines it has: a word.
    ;; Also: teNLines (INSIDEMAC3)
    LINES = 94
    ;; The place where each line starts, a word each, and then the text's end.
    ;; Also: teLines (INSIDEMAC3)
    LINE_STARTS = 96
.endenum

;; A dialog. A <WindowRecord>, the dialog's own window, comes first, and the rest follows it.
.enum DialogRecord
    ;; A handle to the list of its items, an <ItemList>.
    ;; Also: items (INSIDEMAC3)
    ITEMS = 156
    ;; A handle to the <TextRecord> of the item that text is typed in.
    ;; Also: teHandle (INSIDEMAC3)
    TEXT = 160
    ;; That item's number, less 1, or -1 for none: a word.
    ;; Also: editField (INSIDEMAC3)
    TEXT_ITEM = 164
    ;; Not used: a word.
    TEXT_OPEN = 166
    ;; The number of the button that the Return key presses: a word.
    DEFAULT_ITEM = 168
.endenum

;; The bytes of a <DialogRecord>.
;; Also: dWindLen (INSIDEMAC3)
DIALOG_RECORD_BYTES = 170
