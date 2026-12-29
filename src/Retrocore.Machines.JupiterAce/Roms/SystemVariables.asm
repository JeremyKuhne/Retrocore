; retrocore: style=strict

;; The variables of FORTH, from $3C00 to $3C3F, and the start of the RAM's dictionary, in the order of their addresses.
;; After each one with flags are the numbers of its bits. The names of the manual are under `Also:`.

;; The first variable. IX always has this address, and some of the variables are reached through it.
SystemVariables = $3C00

;; The <FloatWorkspace> of the floating point words.
;; Also: FP_WS (ACEMAN)
FloatWork = SystemVariables

;; The <Layout> of `LIST` and `EDIT`.
;; Also: LISTS (ACEMAN)
ListLayout = $3C13

;; The byte after the memory that FORTH uses. The return stack starts below it. `QUIT` takes a new value.
;; Also: RAM (ACEMAN), RAMTOP (ACEUSER)
MemoryEnd = $3C18

;; The last character that `HOLD` put in the pad.
;; Also: HOLD (ACEMAN)
NumberText = $3C1A

;; Where the next character goes on the screen.
;; Also: SCRAPS (ACEMAN), SCRPOS (ACEUSER)
PrintAddress = $3C1C

;; The 0 before the logical line that the cursor is in, or that is read.
;; Also: INSCRN (ACEMAN)
InputLine = $3C1E

;; Where the cursor is, in the line that is typed.
;; Also: CURSOR (ACEMAN)
Cursor = $3C20

;; The byte after the logical line's text.
;; Also: ENDBUF (ACEMAN)
InputLineEnd = $3C22

;; The start of the line that is typed: a 0.
;; Also: L_HALF (ACEMAN)
InputBuffer = $3C24

;; The character of the key that was down in the last frame, or 0.
;; Also: KEYCOD (ACEMAN)
LastKey = $3C26

;; The frames until that key counts again.
;; Also: KEYCNT (ACEMAN)
KeyDelay = $3C27

;; How keys are taken into the line that is typed, from <TAKES_KEYS> to <LINE_DONE>.
;; Also: STATIN (ACEMAN)
InputState = $3C28
;; Bit 0 of <InputState>. Keys go into the line.
TAKES_KEYS = 0
;; Bit 1 of <InputState>. Letters are capitals.
CAPS_LOCK = 1
;; Bit 2 of <InputState>. Keys give mosaic characters.
GRAPHICS = 2
;; Bit 3 of <InputState>. Characters are inverse.
INVERSE_VIDEO = 3
;; Bit 5 of <InputState>. ENTER ended the line.
LINE_DONE = 5

;; A program's routine for printing a character, or 0. It gets the character in A, and ends with `EXX` and `RET`.
;; Also: EXWRCH (ACEMAN)
OutputRoutine = $3C29

;; The frames since the start, four bytes, the lowest first.
;; Also: FRAMES (ACEMAN)
FrameCounter = $3C2B

;; The column of the last `PLOT`.
;; Also: XCOORD (ACEMAN)
PlotX = $3C2F

;; The row of the last `PLOT`, from the bottom.
;; Also: YCOORD (ACEMAN)
PlotY = $3C30

;; The vocabulary that new words go to: the address of its word's parameter field.
;; Also: CURRENT (ACEMAN)
CurrentVocabulary = $3C31

;; The vocabulary in which words are looked for.
;; Also: CONTEXT (ACEMAN)
ContextVocabulary = $3C33

;; The fourth byte in the parameter field of the newest vocabulary, where the way to the one before it is.
;; Also: VOCLNK (ACEMAN)
VocabularyLink = $3C35

;; The byte after the dictionary.
;; Also: STKBOT (ACEMAN)
DictionaryEnd = $3C37

;; The length field of the newest word, or 0 if the length is there already.
;; Also: DICT (ACEMAN)
NewestWord = $3C39

;; The byte after the data stack.
;; Also: SPARE (ACEMAN)
StackEnd = $3C3B

;; The <ErrorCode> that `ABORT` prints.
;; Also: ERR_NO (ACEMAN)
ErrorNumber = $3C3D
;; Bit 7 of <ErrorNumber>. There was no error.
NO_ERROR = 7

;; What FORTH is doing, from <INCOMPLETE> to <COMPILING>.
;; Also: FLAGS (ACEMAN)
Flags = $3C3E
;; Bit 2 of <Flags>. The newest word isn't finished.
INCOMPLETE = 2
;; Bit 3 of <Flags>. Characters are printed into the line that is typed.
TO_INPUT = 3
;; Bit 4 of <Flags>. The words of the typed line aren't printed again, and neither is OK.
INVISIBLE = 4
;; Bit 6 of <Flags>. Words are compiled.
COMPILING = 6

;; The number base, a byte.
;; Also: BASE (ACEMAN)
NumberBase = $3C3F

;; The start of the RAM's dictionary, with the word `FORTH`.
DictionaryStart = $3C40

;; The parameter field of `FORTH`: the address of the newest word's name length, a 0 for a word with no name, and the
;; way to the vocabulary that was made before it.
ForthVocabulary = $3C4C

;; Where the program's first word goes.
FirstWord = $3C51

;; The bytes that <Start> copies to <InputBuffer> and what follows it.
INITIAL_SIZE = FirstWord - InputBuffer
