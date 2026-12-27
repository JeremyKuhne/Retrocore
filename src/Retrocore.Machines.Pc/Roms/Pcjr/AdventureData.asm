; retrocore: style=strict

;; The Keyboard Adventure's variables.

;; The segment of the Adventure's variables. The names from <StepRight> to <ManLeft2> are offsets in it.
ADVENTURE_DATA = $0060

;; The segment of the tunes' variables. The names from <NoteTicks> on are offsets in it.
MUSIC_DATA = $004C

;; The segment of the first of the two pictures that the display's memory holds: its fourth 16K.
FIRST_PICTURE = $0C00

;; The segment of the second: its third 16K.
SECOND_PICTURE = $0800

; The pictures.

;; 0 when the man's next step to the right is his second, and 1 when it is his first.
StepRight = $0000

;; 1 when the man's next step to the left is his second.
StepLeft = $0001

;; 1 when the second picture is the one that is being drawn, and the first shows.
DrawingPicture = $0002

;; $FF when Fn and Break have been pressed.
BreakHit = $0003

;; Where the man is in the second picture: his column, and then his row.
ManPlace = $0006

;; 1 to have <FillAt> fill 8 dots across, and not 16.
NarrowBlock = $0008

;; 1 to have <FillAt> clear the block.
ClearBlock = $0009

;; 1 to have <FillAt> fill only the left half of each 8 dots.
HalfBlock = $000A

;; What is behind the man in the first picture: 40 by 32 dots.
Behind1 = $000B

;; Where <Behind1> is from: the column and the row.
Behind1Place = $015F

;; What is behind the man in the second picture.
Behind2 = $0161

;; Where <Behind2> is from.
Behind2Place = $02B5

; The second picture.

;; A word for each of 86 scan codes: where its key is in the picture, or 0 once it is done.
KeyPlaces = $02B7

;; The line that Enter has read from the picture.
TypedLine = $0363

;; The picture of the man with a key's block in front of him.
ManWithKey = $0386

;; 1 while the man is at the top, between two keys.
ManAway = $04C6

;; 1 when all of the keys have been done.
AllDone = $04C7

;; 1 in the second picture.
OnKeyboard = $04C8

;; 1 when the arrow keys move the man, and not the cursor.
ManWalks = $04C9

;; The color of the typed line.
TextColor = $04CA

;; The other shift keys' bytes are 1 when they have been down. This is Fn's.
FnSeen = $04CB

;; 1 to start again, and 2 to end.
Ending = $04CC

; The secret message: each is 1 when its letter shows.

;; The I.
Letter1 = $04CD

;; The B.
Letter2 = $04CE

;; The M.
Letter3 = $04CF

;; The blank after the M.
Letter4 = $04D0

;; The P.
Letter5 = $04D1

;; The C.
Letter6 = $04D2

; The other shift keys, and what was there before.

;; Caps Lock has been down.
CapsLockSeen = $04D3

;; Alt has been down.
AltSeen = $04D4

;; Ctrl has been down.
CtrlSeen = $04D5

;; The left Shift has been down.
LeftShiftSeen = $04D6

;; The right Shift has been down.
RightShiftSeen = $04D7

;; 1 when the man has taken the piece that opens the first picture's box.
BoxOpen = $04D8

;; Num Lock has been down.
NumLockSeen = $04D9

;; Scroll Lock has been down.
ScrollLockSeen = $04DA

;; <FontVector> as it was.
OldFontOffset = $04DB

;; Its segment.
OldFontSegment = $04DD

;; 1 for a keyboard with the PC's 83 keys.
PcKeyboard = $04DF

;; $FF when the Adventure is a test.
TestMode = $04E0

;; $B3 when the man has been at the first picture's hidden place.
SecretBegun = $04E1

;; <BreakVector> as it was.
OldBreakVector = $04E2

;; Its segment.
OldBreakSegment = $04E4

;; The man from the front, 40 by 32 dots with 2 bits for a dot. The rest are as large.
Man = $04E6

;; His first step to the right.
ManRight1 = $0626

;; His second step to the right.
ManRight2 = $0766

;; His first step to the left.
ManLeft1 = $08A6

;; His second step to the left.
ManLeft2 = $09E6

; The tunes.

;; The ticks until the next note.
NoteTicks = $0000

;; 1 while a tune plays, and 2 when it is asked to stop.
MusicState = $0001

;; Where the next note is.
NextNote = $0002

;; The tune's segment.
TuneSegment = $0004

;; Where the address of the tune's next piece is.
NextPiece = $0006

;; <TickVector> as it was.
OldTickVector = $0008

;; Its segment.
OldTickSegment = $000A

;; What was in <BoardControl> before the tune.
OldBoardControl = $000C
