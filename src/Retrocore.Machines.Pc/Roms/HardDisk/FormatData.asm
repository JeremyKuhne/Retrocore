; retrocore: style=strict

;; The formatting program's variables, in the stack's segment.

; The parameters that the drive gets, as <WholeTrackDrives> has them.

;; The cylinders, or those of the first part.
NewCylinders = $0100

;; The heads.
NewHeads = $0102

;; The first cylinder that is written with less current.
NewLowCurrent = $0103

;; The first cylinder with precompensation.
NewPrecompensation = $0105

;; The longest error that is corrected.
NewErrorLength = $0107

;; The step rate.
NewStepRate = $0108

;; All cylinders.
NewAllCylinders = $0109

;; The heads that the drive really has, when it has 27 sectors a track that look like 17.
RealHeads = $010B

;; What <KindMark> is on the drive.
NewMark = $0110

; The rest of what it knows.

;; The highest cylinder that <ReadCylinder> takes.
CylinderLimit = $0111

;; The highest number that <ReadHeads> takes.
HeadLimit = $0113

;; The interleave.
Interleave = $0114

;; The drive, from 0.
DriveNumber = $0115

;; Meant for the stack's pointer at the program's end. <RunFormat> stores it, but then clears it with the variables
;; around it, so it is 0.
ProgramStack = $0116

;; How many parts of the drive the user may still give, counted down to 0 with the one that is too many.
PartsLeft = $0118

;; How many parts there are. Nothing reads it.
PartCount = $0119

;; The cylinders of the parts that the user gives, added up, or else all cylinders. <AskForPart> expects one part, the
;; first one, but takes two.
SplitCylinders = $011A

;; The stack's pointer for <BadCharacter>.
ProblemStack = $011C

;; Where the number begins that is being read.
NumberPlace = $0120

;; What <ReadSwitches> says.
SwitchesNow = $0122

;; The answers so far: <OWN_PARAMETERS>, <MAY_SPLIT> and <HALF_CYLINDERS>.
Answers = $0123

;; In <Answers>: the user gives the parameters.
OWN_PARAMETERS = $10

;; In <Answers>: the first drive may be split. Without a split <AskForSplit> clears it.
MAY_SPLIT = $20

;; In <Answers>: more than 1024 cylinders. Later cylinders count half, and heads twice.
HALF_CYLINDERS = $40

;; How many lines fit on the screen before the user has to press a key.
LinesLeft = $0128

;; Where the list of the bad tracks begins. Each has five bytes: <TRACK_BAD> or <SECTOR_BAD>, with the number of a
;; reason in bits 0 to 3; the cylinder, a word; the sector; and the head.
FirstBadTrack = $0129

;; The last byte of the list.
BadTracksEnd = $012B

;; Where the list has to end.
BadTracksLimit = $012D

;; Bit 4: the user has typed bad tracks.
TracksTyped = $012F

;; For <TracksTyped>.
TRACKS_TYPED = $10

;; A line for the screen or from the keyboard, and the memory for a sector.
Line = $0130

;; In a line from the keyboard, the DOS puts its length here. The room for it is in the byte before.
LineLength = Line+1

;; In a line from the keyboard, the text.
LineText = Line+2

;; Nothing reads this: the cylinders that the user has given.
UnusedCylinders = $0180

;; How many mistakes the line has. Each has three bytes from <ProblemCodes> on: its code, and its place in the line.
ProblemCount = $0184

;; The mistakes' codes.
ProblemCodes = $0186

;; Their places, a word each.
ProblemPlaces = $0187

;; The bad track that the user types, as in <FirstBadTrack>'s list.
NewTrack = $019E

;; The list of the bad tracks.
BadTracks = $0330

;; The cylinders of the drive's parts. Nothing reads them.
PartCylinders = $1F80

;; In a bad track: the cylinder.
TRACK_CYLINDER = 1

;; In a bad track: the sector.
TRACK_SECTOR = 3

;; In a bad track: the head.
TRACK_HEAD = 4

;; In a bad track's first byte: all of the track.
TRACK_BAD = $80

;; In a bad track's first byte: a sector.
SECTOR_BAD = $40

; The mistakes' codes, places in <ProblemTexts>.

PROBLEM_SPLIT = 0
PROBLEM_DRIVE = 2
PROBLEM_PARTS = 4
PROBLEM_INTERLEAVE_16 = 6
PROBLEM_INTERLEAVE_25 = 8
PROBLEM_STEP_RATE = 10
PROBLEM_CHARACTER = 12
PROBLEM_ERROR_LENGTH = 14
PROBLEM_SECTOR = 16
PROBLEM_CYLINDER = 18
PROBLEM_HEADS = 20

; The kinds of a character, for <NextCharacter>.

;; 0 to 9.
IS_DIGIT = $01

;; 0 to 9, or A to F.
IS_HEXADECIMAL = $02

;; A blank or a comma.
IS_SEPARATOR = $04

;; The line's end.
IS_END = $08
