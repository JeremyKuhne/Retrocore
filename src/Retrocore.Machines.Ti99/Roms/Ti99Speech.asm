; retrocore: style=strict
;
; TI Solid State Speech Synthesizer: the resident vocabulary, 32K in two TMS 6100 speech ROMs
;
;; The vocabulary of TI's Speech Synthesizer: a table of its words and phrases, and the speech of each.
;;
;; A program that knows a word's speech address gives it to the synthesizer, and then the command to speak. One that
;; does not looks the word up in <Words>, which begins at address 1 (TIEA81, section 22.2.2).
;;
;; The speech is what the TMS 5220 takes, a stream of bits with a frame for each 25 ms (its data manual, section 8.1).
;; Each number of a frame is an index in one of the chip's tables:
;;
;; - The energy, 1 to 14, is the loudness.
;; - The pitch, 1 to 63, is the voice's period.
;; - K1 to K10 are the filter, which does what the throat and the mouth do.
;;
;; The chip goes from one frame's numbers to the next's in eight steps.
;;
;; The chips' dumps have each byte's bits in the other order than the console sees them in, so each byte here goes
;; through <ChipByte>. The speech goes on from bit 7 of a byte to bit 0, as the console sees it.
;;
;; The names are our own: a word's in <Words> is the word, and its speech is the word with `Say`. Words that sound the
;; same share one, as BY, BYE and BUY do <SayBuy>.
;;
;; Maintained by hand. Ti99RomSourceTests check that it assembles byte-identically to the ROMs.

.cpu tms9900
.org $0000

;; The size of the two chips.
VOCABULARY_SIZE = $8000

;; For a word in <Words> with none before it, or none after it.
NO_WORD = 0

;; Writes a byte with its bits in the other order.
;; Parameters:
;;   n = the byte, in parentheses when it is more than one term
.macro ChipByte n
    .byte n << 7 & $80 | n << 5 & $40 | n << 3 & $20 | n << 1 & $10 | n >> 1 & 8 | n >> 3 & 4 | n >> 5 & 2 | n >> 7 & 1
.endmacro

;; A word in the table: its length and characters, the words before and after it, its speech's address, and how many
;; bytes that has.
;; Parameters:
;;   text = the word or phrase
;;   before = the word to go to for one that is less, or <NO_WORD>
;;   after = the word to go to for one that is greater, or <NO_WORD>
;;   speech = the word's speech
.macro Word text, before, after, speech
    ChipByte (.strlen(text))
    .repeat .strlen(text), place
        ChipByte (.strat(text, place))
    .endrepeat
    ChipByte (before >> 8)
    ChipByte (before)
    ChipByte (after >> 8)
    ChipByte (after)
    .byte 0
    ChipByte (speech >> 8)
    ChipByte (speech)
    ChipByte (.sizeof(speech))
.endmacro

;; Begins a word's speech, in its procedure: no bits wait for a whole byte.
.macro BeginSpeech
    SpeechBits .set 0
    SpeechBitCount .set 0
.endmacro

;; Adds bits to the speech, and writes the bytes that are full.
;; Parameters:
;;   value = the bits
;;   count = how many there are
.macro AddBits value, count
    SpeechBits .set SpeechBits << (count) | (value)
    SpeechBitCount .set SpeechBitCount + (count)
    .repeat SpeechBitCount / 8
        SpeechBitCount .set SpeechBitCount - 8
        ChipByte (SpeechBits >> SpeechBitCount & $FF)
    .endrepeat
    SpeechBits .set SpeechBits & ((1 << SpeechBitCount) - 1)
.endmacro

;; A frame of the voice.
;; Parameters:
;;   energy = the loudness
;;   pitch = the voice's period
;;   k1, k2, k3, k4, k5, k6, k7, k8, k9, k10 = the filter
.macro Voiced energy, pitch, k1, k2, k3, k4, k5, k6, k7, k8, k9, k10
    AddBits (energy) << 7 | (pitch), 11
    AddBits (k1) << 13 | (k2) << 8 | (k3) << 4 | (k4), 18
    AddBits (k5) << 17 | (k6) << 13 | (k7) << 9 | (k8) << 6 | (k9) << 3 | (k10), 21
.endmacro

;; A frame of noise, as in S or F, for which four numbers of the filter are enough.
;; Parameters:
;;   energy = the loudness
;;   k1, k2, k3, k4 = the filter
.macro Unvoiced energy, k1, k2, k3, k4
    AddBits (energy) << 25 | (k1) << 13 | (k2) << 8 | (k3) << 4 | (k4), 29
.endmacro

;; A frame with the filter of the one before it.
;; Parameters:
;;   energy = the loudness
;;   pitch = the voice's period, or 0 for noise
.macro Again energy, pitch
    AddBits (energy) << 7 | 1 << 6 | (pitch), 11
.endmacro

;; A frame without a sound.
.macro Silence
    AddBits 0, 4
.endmacro

;; The end of a word's speech, and zeros up to a whole byte.
.macro EndSpeech
    AddBits 15, 4
    .if SpeechBitCount != 0
        AddBits 0, 8 - SpeechBitCount
    .endif
.endmacro

;; What a program reads to see whether there is a Speech Synthesizer (TIEA81, section 22.1.6). The console gets $AA.
Presence:
    ChipByte $AA

;; The table of the words. Each has the words before it in the alphabet at its left and those after it at its right, so
;; a program finds one from the first in at most 9 steps.
.scope Words
;; The word "MORE".
More:
    Word "MORE", Find, Start, SayMore

;; The word "-".
Minus:
    Word "-", Plus, Dot, SayNegative

;; The word ".".
Dot:
    Word ".", NO_WORD, Digit0, SayPoint

;; The word "0".
Digit0:
    Word "0", NO_WORD, NO_WORD, SayZero

;; The word "1".
Digit1:
    Word "1", Minus, Digit4, SayOne

;; The word "2".
Digit2:
    Word "2", NO_WORD, Digit3, SayTwo

;; The word "3".
Digit3:
    Word "3", NO_WORD, NO_WORD, SayThree

;; The word "4".
Digit4:
    Word "4", Digit2, Digit5, SayFour

;; The word "5".
Digit5:
    Word "5", NO_WORD, Digit6, SayFive

;; The word "6".
Digit6:
    Word "6", NO_WORD, NO_WORD, SaySix

;; The word "7".
Digit7:
    Word "7", Digit1, After, SaySeven

;; The word "8".
Digit8:
    Word "8", NO_WORD, Digit9, SayEight

;; The word "9".
Digit9:
    Word "9", NO_WORD, NO_WORD, SayNine

;; The word "A".
LetterA:
    Word "A", Digit8, A1, SayLetterA

;; The word "A1".
A1:
    Word "A1", NO_WORD, About, SayA1

;; The word "ABOUT".
About:
    Word "ABOUT", NO_WORD, NO_WORD, SayAbout

;; The word "AFTER".
After:
    Word "AFTER", LetterA, Am, SayAfter

;; The word "AGAIN".
Again:
    Word "AGAIN", NO_WORD, All, SayAgain

;; The word "ALL".
All:
    Word "ALL", NO_WORD, NO_WORD, SayAll

;; The word "AM".
Am:
    Word "AM", Again, An, SayAm

;; The word "AN".
An:
    Word "AN", NO_WORD, And, SayAn

;; The word "AND".
And:
    Word "AND", NO_WORD, NO_WORD, SayAnd

;; The word "ANSWER".
Answer:
    Word "ANSWER", Digit7, Black, SayAnswer

;; The word "ANY".
Any:
    Word "ANY", NO_WORD, NO_WORD, SayAny

;; The word "ARE".
Are:
    Word "ARE", Any, As, SayAre

;; The word "AS".
As:
    Word "AS", NO_WORD, Assume, SayAs

;; The word "ASSUME".
Assume:
    Word "ASSUME", NO_WORD, NO_WORD, SayAssume

;; The word "AT".
At:
    Word "AT", Are, Base, SayAt

;; The word "B".
LetterB:
    Word "B", NO_WORD, Back, SayBe

;; The word "BACK".
Back:
    Word "BACK", NO_WORD, NO_WORD, SayBack

;; The word "BASE".
Base:
    Word "BASE", LetterB, Be, SayBase

;; The word "BE".
Be:
    Word "BE", NO_WORD, Between, SayBe

;; The word "BETWEEN".
Between:
    Word "BETWEEN", NO_WORD, NO_WORD, SayBetween

;; The word "BLACK".
Black:
    Word "BLACK", At, By, SayBlack

;; The word "BLUE".
Blue:
    Word "BLUE", NO_WORD, Both, SayBlue

;; The word "BOTH".
Both:
    Word "BOTH", NO_WORD, NO_WORD, SayBoth

;; The word "BOTTOM".
Bottom:
    Word "BOTTOM", Blue, But, SayBottom

;; The word "BUT".
But:
    Word "BUT", NO_WORD, Buy, SayBut

;; The word "BUY".
Buy:
    Word "BUY", NO_WORD, NO_WORD, SayBuy

;; The word "BY".
By:
    Word "BY", Bottom, Can, SayBuy

;; The word "BYE".
Bye:
    Word "BYE", NO_WORD, LetterC, SayBuy

;; The word "C".
LetterC:
    Word "C", NO_WORD, NO_WORD, SaySee

;; The word "CAN".
Can:
    Word "CAN", Bye, Cassette, SayCan

;; The word "CASSETTE".
Cassette:
    Word "CASSETTE", NO_WORD, Center, SayCassette

;; The word "CENTER".
Center:
    Word "CENTER", NO_WORD, NO_WORD, SayCenter

;; The word "CHECK".
Check:
    Word "CHECK", Answer, Do, SayCheck

;; The word "CHOICE".
Choice:
    Word "CHOICE", NO_WORD, NO_WORD, SayChoice

;; The word "CLEAR".
Clear:
    Word "CLEAR", Choice, Color, SayClear

;; The word "COLOR".
Color:
    Word "COLOR", NO_WORD, Come, SayColor

;; The word "COME".
Come:
    Word "COME", NO_WORD, NO_WORD, SayCome

;; The word "COMES".
Comes:
    Word "COMES", Clear, Complete, SayComes

;; The word "COMMA".
Comma:
    Word "COMMA", NO_WORD, Command, SayComma

;; The word "COMMAND".
Command:
    Word "COMMAND", NO_WORD, NO_WORD, SayCommand

;; The word "COMPLETE".
Complete:
    Word "COMPLETE", Comma, Completed, SayComplete

;; The word "COMPLETED".
Completed:
    Word "COMPLETED", NO_WORD, Computer, SayCompleted

;; The word "COMPUTER".
Computer:
    Word "COMPUTER", NO_WORD, NO_WORD, SayComputer

;; The word "CONNECTED".
Connected:
    Word "CONNECTED", Comes, Data, SayConnected

;; The word "CONSOLE".
Console:
    Word "CONSOLE", NO_WORD, Correct, SayConsole

;; The word "CORRECT".
Correct:
    Word "CORRECT", NO_WORD, NO_WORD, SayCorrect

;; The word "COURSE".
Course:
    Word "COURSE", Console, Cyan, SayCourse

;; The word "CYAN".
Cyan:
    Word "CYAN", NO_WORD, LetterD, SayCyan

;; The word "D".
LetterD:
    Word "D", NO_WORD, NO_WORD, SayLetterD

;; The word "DATA".
Data:
    Word "DATA", Course, Did, SayData

;; The word "DECIDE".
Decide:
    Word "DECIDE", NO_WORD, Device, SayDecide

;; The word "DEVICE".
Device:
    Word "DEVICE", NO_WORD, NO_WORD, SayDevice

;; The word "DID".
Did:
    Word "DID", Decide, Different, SayDid

;; The word "DIFFERENT".
Different:
    Word "DIFFERENT", NO_WORD, Diskette, SayDifferent

;; The word "DISKETTE".
Diskette:
    Word "DISKETTE", NO_WORD, NO_WORD, SayDiskette

;; The word "DO".
Do:
    Word "DO", Connected, Eleven, SayDo

;; The word "DOES".
Does:
    Word "DOES", NO_WORD, Doing, SayDoes

;; The word "DOING".
Doing:
    Word "DOING", NO_WORD, NO_WORD, SayDoing

;; The word "DONE".
Done:
    Word "DONE", Does, Double, SayDone

;; The word "DOUBLE".
Double:
    Word "DOUBLE", NO_WORD, Down, SayDouble

;; The word "DOWN".
Down:
    Word "DOWN", NO_WORD, NO_WORD, SayDown

;; The word "DRAW".
Draw:
    Word "DRAW", Done, Each, SayDraw

;; The word "DRAWING".
Drawing:
    Word "DRAWING", NO_WORD, LetterE, SayDrawing

;; The word "E".
LetterE:
    Word "E", NO_WORD, NO_WORD, SayLetterE

;; The word "EACH".
Each:
    Word "EACH", Drawing, Eight, SayEach

;; The word "EIGHT".
Eight:
    Word "EIGHT", NO_WORD, Eighty, SayEight

;; The word "EIGHTY".
Eighty:
    Word "EIGHTY", NO_WORD, NO_WORD, SayEighty

;; The word "ELEVEN".
Eleven:
    Word "ELEVEN", Draw, Exactly, SayEleven

;; The word "ELSE".
Else:
    Word "ELSE", NO_WORD, End, SayElse

;; The word "END".
End:
    Word "END", NO_WORD, NO_WORD, SayEnd

;; The word "ENDS".
Ends:
    Word "ENDS", Else, Enter, SayEnds

;; The word "ENTER".
Enter:
    Word "ENTER", NO_WORD, Error, SayEnter

;; The word "ERROR".
Error:
    Word "ERROR", NO_WORD, NO_WORD, SayError

;; The word "EXACTLY".
Exactly:
    Word "EXACTLY", Ends, Fifteen, SayExactly

;; The word "EYE".
Eye:
    Word "EYE", NO_WORD, LetterF, SayLetterI

;; The word "F".
LetterF:
    Word "F", NO_WORD, NO_WORD, SayLetterF

;; The word "FIFTEEN".
Fifteen:
    Word "FIFTEEN", Eye, Fifty, SayFifteen

;; The word "FIFTY".
Fifty:
    Word "FIFTY", NO_WORD, Figure, SayFifty

;; The word "FIGURE".
Figure:
    Word "FIGURE", NO_WORD, NO_WORD, SayFigure

;; The word "FIND".
Find:
    Word "FIND", Check, Hurry, SayFind

;; The word "FINE".
Fine:
    Word "FINE", NO_WORD, NO_WORD, SayFine

;; The word "FINISH".
Finish:
    Word "FINISH", Fine, Finished, SayFinish

;; The word "FINISHED".
Finished:
    Word "FINISHED", NO_WORD, First, SayFinished

;; The word "FIRST".
First:
    Word "FIRST", NO_WORD, NO_WORD, SayFirst

;; The word "FIT".
Fit:
    Word "FIT", Finish, Forty, SayFit

;; The word "FIVE".
Five:
    Word "FIVE", NO_WORD, For, SayFive

;; The word "FOR".
For:
    Word "FOR", NO_WORD, NO_WORD, SayFour

;; The word "FORTY".
Forty:
    Word "FORTY", Five, Four, SayForty

;; The word "FOUR".
Four:
    Word "FOUR", NO_WORD, Fourteen, SayFour

;; The word "FOURTEEN".
Fourteen:
    Word "FOURTEEN", NO_WORD, NO_WORD, SayFourteen

;; The word "FOURTH".
Fourth:
    Word "FOURTH", Fit, Getting, SayFourth

;; The word "FROM".
From:
    Word "FROM", NO_WORD, Front, SayFrom

;; The word "FRONT".
Front:
    Word "FRONT", NO_WORD, NO_WORD, SayFront

;; The word "G".
LetterG:
    Word "G", From, Games, SayLetterG

;; The word "GAMES".
Games:
    Word "GAMES", NO_WORD, Get, SayGames

;; The word "GET".
Get:
    Word "GET", NO_WORD, NO_WORD, SayGet

;; The word "GETTING".
Getting:
    Word "GETTING", LetterG, Go, SayGetting

;; The word "GIVE".
Give:
    Word "GIVE", NO_WORD, Gives, SayGive

;; The word "GIVES".
Gives:
    Word "GIVES", NO_WORD, NO_WORD, SayGives

;; The word "GO".
Go:
    Word "GO", Give, Goes, SayGo

;; The word "GOES".
Goes:
    Word "GOES", NO_WORD, Going, SayGoes

;; The word "GOING".
Going:
    Word "GOING", NO_WORD, NO_WORD, SayGoing

;; The word "GOOD".
Good:
    Word "GOOD", Fourth, Has, SayGood

;; The phrase "GOOD WORK".
GoodWork:
    Word "GOOD WORK", NO_WORD, NO_WORD, SayGoodWork

;; The word "GOODBYE".
Goodbye:
    Word "GOODBYE", GoodWork, Got, SayGoodbye

;; The word "GOT".
Got:
    Word "GOT", NO_WORD, Gray, SayGot

;; The word "GRAY".
Gray:
    Word "GRAY", NO_WORD, NO_WORD, SayGray

;; The word "GREEN".
Green:
    Word "GREEN", Goodbye, Had, SayGreen

;; The word "GUESS".
Guess:
    Word "GUESS", NO_WORD, LetterH, SayGuess

;; The word "H".
LetterH:
    Word "H", NO_WORD, NO_WORD, SayLetterH

;; The word "HAD".
Had:
    Word "HAD", Guess, Hand, SayHad

;; The word "HAND".
Hand:
    Word "HAND", NO_WORD, HandheldUnit, SayHand

;; The phrase "HANDHELD UNIT".
HandheldUnit:
    Word "HANDHELD UNIT", NO_WORD, NO_WORD, SayHandheldUnit

;; The word "HAS".
Has:
    Word "HAS", Green, Here, SayHas

;; The word "HAVE".
Have:
    Word "HAVE", NO_WORD, Head, SayHave

;; The word "HEAD".
Head:
    Word "HEAD", NO_WORD, NO_WORD, SayHead

;; The word "HEAR".
Hear:
    Word "HEAR", Have, Hello, SayHere

;; The word "HELLO".
Hello:
    Word "HELLO", NO_WORD, Help, SayHello

;; The word "HELP".
Help:
    Word "HELP", NO_WORD, NO_WORD, SayHelp

;; The word "HERE".
Here:
    Word "HERE", Hear, Home, SayHere

;; The word "HIGHER".
Higher:
    Word "HIGHER", NO_WORD, Hit, SayHigher

;; The word "HIT".
Hit:
    Word "HIT", NO_WORD, NO_WORD, SayHit

;; The word "HOME".
Home:
    Word "HOME", Higher, How, SayHome

;; The word "HOW".
How:
    Word "HOW", NO_WORD, Hundred, SayHow

;; The word "HUNDRED".
Hundred:
    Word "HUNDRED", NO_WORD, NO_WORD, SayHundred

;; The word "HURRY".
Hurry:
    Word "HURRY", Good, Learn, SayHurry

;; The word "I".
LetterI:
    Word "I", NO_WORD, NO_WORD, SayLetterI

;; The phrase "I WIN".
IWin:
    Word "I WIN", LetterI, If, SayIWin

;; The word "IF".
If:
    Word "IF", NO_WORD, In, SayIf

;; The word "IN".
In:
    Word "IN", NO_WORD, NO_WORD, SayIn

;; The word "INCH".
Inch:
    Word "INCH", IWin, Instructions, SayInch

;; The word "INCHES".
Inches:
    Word "INCHES", NO_WORD, Instruction, SayInches

;; The word "INSTRUCTION".
Instruction:
    Word "INSTRUCTION", NO_WORD, NO_WORD, SayInstruction

;; The word "INSTRUCTIONS".
Instructions:
    Word "INSTRUCTIONS", Inches, Is, SayInstructions

;; The word "IS".
Is:
    Word "IS", NO_WORD, It, SayIs

;; The word "IT".
It:
    Word "IT", NO_WORD, NO_WORD, SayIt

;; The word "J".
LetterJ:
    Word "J", Inch, Know, SayLetterJ

;; The word "JOYSTICK".
Joystick:
    Word "JOYSTICK", NO_WORD, Just, SayJoystick

;; The word "JUST".
Just:
    Word "JUST", NO_WORD, NO_WORD, SayJust

;; The word "K".
LetterK:
    Word "K", Joystick, Key, SayLetterK

;; The word "KEY".
Key:
    Word "KEY", NO_WORD, Keyboard, SayKey

;; The word "KEYBOARD".
Keyboard:
    Word "KEYBOARD", NO_WORD, NO_WORD, SayKeyboard

;; The word "KNOW".
Know:
    Word "KNOW", LetterK, Larger, SayNo

;; The word "L".
LetterL:
    Word "L", NO_WORD, Large, SayLetterL

;; The word "LARGE".
Large:
    Word "LARGE", NO_WORD, NO_WORD, SayLarge

;; The word "LARGER".
Larger:
    Word "LARGER", LetterL, Largest, SayLarger

;; The word "LARGEST".
Largest:
    Word "LARGEST", NO_WORD, Last, SayLargest

;; The word "LAST".
Last:
    Word "LAST", NO_WORD, NO_WORD, SayLast

;; The word "LEARN".
Learn:
    Word "LEARN", LetterJ, LetterM, SayLearn

;; The word "LEFT".
Left:
    Word "LEFT", NO_WORD, Less, SayLeft

;; The word "LESS".
Less:
    Word "LESS", NO_WORD, NO_WORD, SayLess

;; The word "LET".
Let:
    Word "LET", Left, Like, SayLet

;; The word "LIKE".
Like:
    Word "LIKE", NO_WORD, Likes, SayLike

;; The word "LIKES".
Likes:
    Word "LIKES", NO_WORD, NO_WORD, SayLikes

;; The word "LINE".
Line:
    Word "LINE", Let, Look, SayLine

;; The word "LOAD".
Load:
    Word "LOAD", NO_WORD, Long, SayLoad

;; The word "LONG".
Long:
    Word "LONG", NO_WORD, NO_WORD, SayLong

;; The word "LOOK".
Look:
    Word "LOOK", Load, Looks, SayLook

;; The word "LOOKS".
Looks:
    Word "LOOKS", NO_WORD, Lower, SayLooks

;; The word "LOWER".
Lower:
    Word "LOWER", NO_WORD, NO_WORD, SayLower

;; The word "M".
LetterM:
    Word "M", Line, Memory, SayLetterM

;; The word "MADE".
Made:
    Word "MADE", NO_WORD, Magenta, SayMade

;; The word "MAGENTA".
Magenta:
    Word "MAGENTA", NO_WORD, NO_WORD, SayMagenta

;; The word "MAKE".
Make:
    Word "MAKE", Made, Me, SayMake

;; The word "ME".
Me:
    Word "ME", NO_WORD, Mean, SayMe

;; The word "MEAN".
Mean:
    Word "MEAN", NO_WORD, NO_WORD, SayMean

;; The word "MEMORY".
Memory:
    Word "MEMORY", Make, Middle, SayMemory

;; The word "MESSAGE".
Message:
    Word "MESSAGE", NO_WORD, Messages, SayMessage

;; The word "MESSAGES".
Messages:
    Word "MESSAGES", NO_WORD, NO_WORD, SayMessages

;; The word "MIDDLE".
Middle:
    Word "MIDDLE", Message, Might, SayMiddle

;; The word "MIGHT".
Might:
    Word "MIGHT", NO_WORD, Module, SayMight

;; The word "MODULE".
Module:
    Word "MODULE", NO_WORD, NO_WORD, SayModule

;; The word "+".
Plus:
    Word "+", NO_WORD, NO_WORD, SayPositive

;; The word "MOST".
Most:
    Word "MOST", NO_WORD, NO_WORD, SayMost

;; The word "MOVE".
Move:
    Word "MOVE", Most, Must, SayMove

;; The word "MUST".
Must:
    Word "MUST", NO_WORD, LetterN, SayMust

;; The word "N".
LetterN:
    Word "N", NO_WORD, NO_WORD, SayLetterN

;; The word "NAME".
Name:
    Word "NAME", Move, Negative, SayName

;; The word "NEAR".
Near:
    Word "NEAR", NO_WORD, Need, SayNear

;; The word "NEED".
Need:
    Word "NEED", NO_WORD, NO_WORD, SayNeed

;; The word "NEGATIVE".
Negative:
    Word "NEGATIVE", Near, Next, SayNegative

;; The word "NEXT".
Next:
    Word "NEXT", NO_WORD, NiceTry, SayNext

;; The phrase "NICE TRY".
NiceTry:
    Word "NICE TRY", NO_WORD, NO_WORD, SayNiceTry

;; The word "NINE".
Nine:
    Word "NINE", Name, LetterO, SayNine

;; The word "NINETY".
Ninety:
    Word "NINETY", NO_WORD, No, SayNinety

;; The word "NO".
No:
    Word "NO", NO_WORD, NO_WORD, SayNo

;; The word "NOT".
Not:
    Word "NOT", Ninety, Now, SayNot

;; The word "NOW".
Now:
    Word "NOW", NO_WORD, Number, SayNow

;; The word "NUMBER".
Number:
    Word "NUMBER", NO_WORD, NO_WORD, SayNumber

;; The word "O".
LetterO:
    Word "O", Not, Oh, SayLetterO

;; The word "OF".
Of:
    Word "OF", NO_WORD, Off, SayOf

;; The word "OFF".
Off:
    Word "OFF", NO_WORD, NO_WORD, SayOff

;; The word "OH".
Oh:
    Word "OH", Of, On, SayLetterO

;; The word "ON".
On:
    Word "ON", NO_WORD, One, SayOn

;; The word "ONE".
One:
    Word "ONE", NO_WORD, NO_WORD, SayOne

;; The word "ONLY".
Only:
    Word "ONLY", Nine, Plays, SayOnly

;; The word "OR".
Or:
    Word "OR", NO_WORD, Order, SayOr

;; The word "ORDER".
Order:
    Word "ORDER", NO_WORD, NO_WORD, SayOrder

;; The word "OTHER".
Other:
    Word "OTHER", Or, Out, SayOther

;; The word "OUT".
Out:
    Word "OUT", NO_WORD, Over, SayOut

;; The word "OVER".
Over:
    Word "OVER", NO_WORD, NO_WORD, SayOver

;; The word "P".
LetterP:
    Word "P", Other, Parts, SayLetterP

;; The word "PART".
Part:
    Word "PART", NO_WORD, Partner, SayPart

;; The word "PARTNER".
Partner:
    Word "PARTNER", NO_WORD, NO_WORD, SayPartner

;; The word "PARTS".
Parts:
    Word "PARTS", Part, Period, SayParts

;; The word "PERIOD".
Period:
    Word "PERIOD", NO_WORD, Play, SayPeriod

;; The word "PLAY".
Play:
    Word "PLAY", NO_WORD, NO_WORD, SayPlay

;; The word "PLAYS".
Plays:
    Word "PLAYS", LetterP, Print, SayPlays

;; The word "PLEASE".
Please:
    Word "PLEASE", NO_WORD, Point, SayPlease

;; The word "POINT".
Point:
    Word "POINT", NO_WORD, NO_WORD, SayPoint

;; The word "POSITION".
Position:
    Word "POSITION", Please, Positive, SayPosition

;; The word "POSITIVE".
Positive:
    Word "POSITIVE", NO_WORD, Press, SayPositive

;; The word "PRESS".
Press:
    Word "PRESS", NO_WORD, NO_WORD, SayPress

;; The word "PRINT".
Print:
    Word "PRINT", Position, Problems, SayPrint

;; The word "PRINTER".
Printer:
    Word "PRINTER", NO_WORD, Problem, SayPrinter

;; The word "PROBLEM".
Problem:
    Word "PROBLEM", NO_WORD, NO_WORD, SayProblem

;; The word "PROBLEMS".
Problems:
    Word "PROBLEMS", Printer, Program, SayProblems

;; The word "PROGRAM".
Program:
    Word "PROGRAM", NO_WORD, Put, SayProgram

;; The word "PUT".
Put:
    Word "PUT", NO_WORD, NO_WORD, SayPut

;; The word "PUTTING".
Putting:
    Word "PUTTING", Only, Sees, SayPutting

;; The word "Q".
LetterQ:
    Word "Q", NO_WORD, NO_WORD, SayLetterQ

;; The word "R".
LetterR:
    Word "R", LetterQ, Randomly, SayAre

;; The word "RANDOMLY".
Randomly:
    Word "RANDOMLY", NO_WORD, Read, SayRandomly

;; The word "READ".
Read:
    Word "READ", NO_WORD, NO_WORD, SayRead

;; The word "READ1".
Read1:
    Word "READ1", LetterR, Red, SayRed

;; The phrase "READY TO START".
ReadyToStart:
    Word "READY TO START", NO_WORD, Recorder, SayReadyToStart

;; The word "RECORDER".
Recorder:
    Word "RECORDER", NO_WORD, NO_WORD, SayRecorder

;; The word "RED".
Red:
    Word "RED", ReadyToStart, Refer, SayRed

;; The word "REFER".
Refer:
    Word "REFER", NO_WORD, Remember, SayRefer

;; The word "REMEMBER".
Remember:
    Word "REMEMBER", NO_WORD, NO_WORD, SayRemember

;; The word "RETURN".
Return:
    Word "RETURN", Read1, Save, SayReturn

;; The word "REWIND".
Rewind:
    Word "REWIND", NO_WORD, Right, SayRewind

;; The word "RIGHT".
Right:
    Word "RIGHT", NO_WORD, NO_WORD, SayRight

;; The word "ROUND".
Round:
    Word "ROUND", Rewind, LetterS, SayRound

;; The word "S".
LetterS:
    Word "S", NO_WORD, Said, SayLetterS

;; The word "SAID".
Said:
    Word "SAID", NO_WORD, NO_WORD, SaySaid

;; The word "SAVE".
Save:
    Word "SAVE", Round, Screen, SaySave

;; The word "SAY".
Say:
    Word "SAY", NO_WORD, Says, SaySay

;; The word "SAYS".
Says:
    Word "SAYS", NO_WORD, NO_WORD, SaySays

;; The word "SCREEN".
Screen:
    Word "SCREEN", Say, Second, SayScreen

;; The word "SECOND".
Second:
    Word "SECOND", NO_WORD, See, SaySecond

;; The word "SEE".
See:
    Word "SEE", NO_WORD, NO_WORD, SaySee

;; The word "SEES".
Sees:
    Word "SEES", Return, Six, SaySees

;; The word "SET".
Set:
    Word "SET", NO_WORD, Seven, SaySet

;; The word "SEVEN".
Seven:
    Word "SEVEN", NO_WORD, NO_WORD, SaySeven

;; The word "SEVENTY".
Seventy:
    Word "SEVENTY", Set, Shape, SaySeventy

;; The word "SHAPE".
Shape:
    Word "SHAPE", NO_WORD, Shapes, SayShape

;; The word "SHAPES".
Shapes:
    Word "SHAPES", NO_WORD, NO_WORD, SayShapes

;; The word "SHIFT".
Shift:
    Word "SHIFT", Seventy, Should, SayShift

;; The word "SHORT".
Short:
    Word "SHORT", NO_WORD, Shorter, SayShort

;; The word "SHORTER".
Shorter:
    Word "SHORTER", NO_WORD, NO_WORD, SayShorter

;; The word "SHOULD".
Should:
    Word "SHOULD", Short, Side, SayShould

;; The word "SIDE".
Side:
    Word "SIDE", NO_WORD, Sides, SaySide

;; The word "SIDES".
Sides:
    Word "SIDES", NO_WORD, NO_WORD, SaySides

;; The word "SIX".
Six:
    Word "SIX", Shift, Some, SaySix

;; The word "SIXTY".
Sixty:
    Word "SIXTY", NO_WORD, Small, SaySixty

;; The word "SMALL".
Small:
    Word "SMALL", NO_WORD, NO_WORD, SaySmall

;; The word "SMALLER".
Smaller:
    Word "SMALLER", Sixty, Smallest, SaySmaller

;; The word "SMALLEST".
Smallest:
    Word "SMALLEST", NO_WORD, So, SaySmallest

;; The word "SO".
So:
    Word "SO", NO_WORD, NO_WORD, SaySo

;; The word "SOME".
Some:
    Word "SOME", Smaller, Spaces, SaySome

;; The word "SORRY".
Sorry:
    Word "SORRY", NO_WORD, Space, SaySorry

;; The word "SPACE".
Space:
    Word "SPACE", NO_WORD, NO_WORD, SaySpace

;; The word "SPACES".
Spaces:
    Word "SPACES", Sorry, Spell, SaySpaces

;; The word "SPELL".
Spell:
    Word "SPELL", NO_WORD, Square, SaySpell

;; The word "SQUARE".
Square:
    Word "SQUARE", NO_WORD, NO_WORD, SaySquare

;; The word "START".
Start:
    Word "START", Putting, LetterU, SayStart

;; The word "STEP".
Step:
    Word "STEP", NO_WORD, NO_WORD, SayStep

;; The word "STOP".
Stop:
    Word "STOP", Step, Sum, SayStop

;; The word "SUM".
Sum:
    Word "SUM", NO_WORD, Supposed, SaySome

;; The word "SUPPOSED".
Supposed:
    Word "SUPPOSED", NO_WORD, NO_WORD, SaySupposed

;; The phrase "SUPPOSED TO".
SupposedTo:
    Word "SUPPOSED TO", Stop, Take, SaySupposedTo

;; The word "SURE".
Sure:
    Word "SURE", NO_WORD, LetterT, SaySure

;; The word "T".
LetterT:
    Word "T", NO_WORD, NO_WORD, SayLetterT

;; The word "TAKE".
Take:
    Word "TAKE", Sure, Teen, SayTake

;; The word "TEEN".
Teen:
    Word "TEEN", NO_WORD, Tell, SayTeen

;; The word "TELL".
Tell:
    Word "TELL", NO_WORD, NO_WORD, SayTell

;; The word "TEN".
Ten:
    Word "TEN", SupposedTo, The, SayTen

;; The phrase "TEXAS INSTRUMENTS".
TexasInstruments:
    Word "TEXAS INSTRUMENTS", NO_WORD, Than, SayTexasInstruments

;; The word "THAN".
Than:
    Word "THAN", NO_WORD, NO_WORD, SayThan

;; The word "THAT".
That:
    Word "THAT", TexasInstruments, ThatIsIncorrect, SayThat

;; The phrase "THAT IS INCORRECT".
ThatIsIncorrect:
    Word "THAT IS INCORRECT", NO_WORD, ThatIsRight, SayThatIsIncorrect

;; The phrase "THAT IS RIGHT".
ThatIsRight:
    Word "THAT IS RIGHT", NO_WORD, NO_WORD, SayThatIsRight

;; The word "THE".
The:
    Word "THE", That, Then, SayThe

;; The word "THE1".
The1:
    Word "THE1", NO_WORD, Their, SayThe1

;; The word "THEIR".
Their:
    Word "THEIR", NO_WORD, NO_WORD, SayThere

;; The word "THEN".
Then:
    Word "THEN", The1, There, SayThen

;; The word "THERE".
There:
    Word "THERE", NO_WORD, These, SayThere

;; The word "THESE".
These:
    Word "THESE", NO_WORD, NO_WORD, SayThese

;; The word "THEY".
They:
    Word "THEY", Ten, To, SayThey

;; The word "THING".
Thing:
    Word "THING", NO_WORD, Things, SayThing

;; The word "THINGS".
Things:
    Word "THINGS", NO_WORD, NO_WORD, SayThings

;; The word "THINK".
Think:
    Word "THINK", Thing, Third, SayThink

;; The word "THIRD".
Third:
    Word "THIRD", NO_WORD, Thirteen, SayThird

;; The word "THIRTEEN".
Thirteen:
    Word "THIRTEEN", NO_WORD, NO_WORD, SayThirteen

;; The word "THIRTY".
Thirty:
    Word "THIRTY", Think, Threw, SayThirty

;; The word "THIS".
This:
    Word "THIS", NO_WORD, Three, SayThis

;; The word "THREE".
Three:
    Word "THREE", NO_WORD, NO_WORD, SayThree

;; The word "THREW".
Threw:
    Word "THREW", This, Through, SayThrough

;; The word "THROUGH".
Through:
    Word "THROUGH", NO_WORD, Time, SayThrough

;; The word "TIME".
Time:
    Word "TIME", NO_WORD, NO_WORD, SayTime

;; The word "TO".
To:
    Word "TO", Thirty, TryAgain, SayTwo

;; The word "TOGETHER".
Together:
    Word "TOGETHER", NO_WORD, Tone, SayTogether

;; The word "TONE".
Tone:
    Word "TONE", NO_WORD, NO_WORD, SayTone

;; The word "TOO".
Too:
    Word "TOO", Together, Top, SayTwo

;; The word "TOP".
Top:
    Word "TOP", NO_WORD, Try, SayTop

;; The word "TRY".
Try:
    Word "TRY", NO_WORD, NO_WORD, SayTry

;; The phrase "TRY AGAIN".
TryAgain:
    Word "TRY AGAIN", Too, Twenty, SayTryAgain

;; The word "TURN".
Turn:
    Word "TURN", NO_WORD, Twelve, SayTurn

;; The word "TWELVE".
Twelve:
    Word "TWELVE", NO_WORD, NO_WORD, SayTwelve

;; The word "TWENTY".
Twenty:
    Word "TWENTY", Turn, Two, SayTwenty

;; The word "TWO".
Two:
    Word "TWO", NO_WORD, Type, SayTwo

;; The word "TYPE".
Type:
    Word "TYPE", NO_WORD, NO_WORD, SayType

;; The word "U".
LetterU:
    Word "U", They, When, SayYou

;; The word "UHOH".
Uhoh:
    Word "UHOH", NO_WORD, NO_WORD, SayUhoh

;; The word "UNDER".
Under:
    Word "UNDER", Uhoh, Understand, SayUnder

;; The word "UNDERSTAND".
Understand:
    Word "UNDERSTAND", NO_WORD, Until, SayUnderstand

;; The word "UNTIL".
Until:
    Word "UNTIL", NO_WORD, NO_WORD, SayUntil

;; The word "UP".
Up:
    Word "UP", Under, LetterV, SayUp

;; The word "UPPER".
Upper:
    Word "UPPER", NO_WORD, Use, SayUpper

;; The word "USE".
Use:
    Word "USE", NO_WORD, NO_WORD, SayUse

;; The word "V".
LetterV:
    Word "V", Upper, Vary, SayLetterV

;; The word "VARY".
Vary:
    Word "VARY", NO_WORD, Very, SayVary

;; The word "VERY".
Very:
    Word "VERY", NO_WORD, NO_WORD, SayVery

;; The word "W".
LetterW:
    Word "W", Up, Weigh, SayLetterW

;; The word "WAIT".
Wait:
    Word "WAIT", NO_WORD, Want, SayWait

;; The word "WANT".
Want:
    Word "WANT", NO_WORD, NO_WORD, SayWant

;; The word "WANTS".
Wants:
    Word "WANTS", Wait, Way, SayWants

;; The word "WAY".
Way:
    Word "WAY", NO_WORD, We, SayWay

;; The word "WE".
We:
    Word "WE", NO_WORD, NO_WORD, SayWe

;; The word "WEIGH".
Weigh:
    Word "WEIGH", Wants, Were, SayWay

;; The word "WEIGHT".
Weight:
    Word "WEIGHT", NO_WORD, Well, SayWait

;; The word "WELL".
Well:
    Word "WELL", NO_WORD, NO_WORD, SayWell

;; The word "WERE".
Were:
    Word "WERE", Weight, What, SayWere

;; The word "WHAT".
What:
    Word "WHAT", NO_WORD, WhatWasThat, SayWhat

;; The phrase "WHAT WAS THAT".
WhatWasThat:
    Word "WHAT WAS THAT", NO_WORD, NO_WORD, SayWhatWasThat

;; The word "WHEN".
When:
    Word "WHEN", LetterW, Working, SayWhen

;; The word "WHERE".
Where:
    Word "WHERE", NO_WORD, Which, SayWhere

;; The word "WHICH".
Which:
    Word "WHICH", NO_WORD, NO_WORD, SayWhich

;; The word "WHITE".
White:
    Word "WHITE", Where, Who, SayWhite

;; The word "WHO".
Who:
    Word "WHO", NO_WORD, Why, SayWho

;; The word "WHY".
Why:
    Word "WHY", NO_WORD, NO_WORD, SayWhy

;; The word "WILL".
Will:
    Word "WILL", White, Word, SayWill

;; The word "WITH".
With:
    Word "WITH", NO_WORD, Won, SayWith

;; The word "WON".
Won:
    Word "WON", NO_WORD, NO_WORD, SayOne

;; The word "WORD".
Word:
    Word "WORD", With, Words, SayWord

;; The word "WORDS".
Words:
    Word "WORDS", NO_WORD, Work, SayWords

;; The word "WORK".
Work:
    Word "WORK", NO_WORD, NO_WORD, SayWork

;; The word "WORKING".
Working:
    Word "WORKING", Will, Yet, SayWorking

;; The word "WRITE".
Write:
    Word "WRITE", NO_WORD, LetterX, SayRight

;; The word "X".
LetterX:
    Word "X", NO_WORD, NO_WORD, SayLetterX

;; The word "Y".
LetterY:
    Word "Y", Write, Yellow, SayLetterY

;; The word "YELLOW".
Yellow:
    Word "YELLOW", NO_WORD, Yes, SayYellow

;; The word "YES".
Yes:
    Word "YES", NO_WORD, NO_WORD, SayYes

;; The word "YET".
Yet:
    Word "YET", LetterY, Your, SayYet

;; The word "YOU".
You:
    Word "YOU", NO_WORD, YouWin, SayYou

;; The phrase "YOU WIN".
YouWin:
    Word "YOU WIN", NO_WORD, NO_WORD, SayYouWin

;; The word "YOUR".
Your:
    Word "YOUR", You, LetterZ, SayYour

;; The word "Z".
LetterZ:
    Word "Z", NO_WORD, Zero, SayLetterZ

;; The word "ZERO".
Zero:
    Word "ZERO", NO_WORD, NO_WORD, SayZero
.endscope

; The speech, a line for each frame.

;; Says "0" or "ZERO": speech address $13C3.
.proc SayZero
    BeginSpeech
    Voiced 11, 44, 26, 11, 8, 2, 6, 3, 1, 3, 7, 5
    Voiced 14, 40, 22, 12, 9, 6, 6, 2, 4, 5, 7, 6
    Voiced 14, 38, 16, 15, 7, 6, 4, 6, 10, 5, 5, 4
    Voiced 14, 36, 14, 19, 6, 6, 6, 9, 10, 5, 5, 4
    Voiced 13, 36, 13, 20, 4, 9, 7, 9, 8, 4, 7, 3
    Again 13, 38
    Voiced 12, 42, 12, 23, 3, 10, 7, 10, 4, 4, 7, 5
    Voiced 13, 44, 13, 21, 4, 9, 7, 9, 5, 3, 6, 7
    Again 12, 47
    Voiced 7, 48, 9, 19, 11, 10, 4, 11, 6, 4, 5, 3
    Voiced 10, 48, 10, 17, 6, 15, 10, 4, 5, 4, 5, 5
    Again 9, 48
    Again 7, 48
    Again 7, 48
    Again 7, 51
    Again 7, 52
    Again 6, 52
    EndSpeech
    .res 2
.endproc

;; Says "1" or "ONE" or "WON": speech address $1409.
.proc SayOne
    BeginSpeech
    Voiced 6, 45, 5, 13, 9, 15, 7, 2, 2, 3, 3, 6
    Voiced 9, 44, 7, 13, 12, 15, 10, 1, 3, 2, 4, 5
    Voiced 9, 42, 8, 15, 11, 15, 10, 0, 3, 4, 5, 7
    Again 11, 44
    Voiced 12, 44, 12, 15, 10, 14, 5, 1, 10, 4, 4, 3
    Again 12, 44
    Voiced 12, 40, 14, 17, 10, 10, 6, 2, 11, 4, 3, 4
    Again 13, 42
    Voiced 12, 44, 16, 17, 6, 10, 5, 4, 12, 5, 3, 4
    Again 12, 46
    Again 9, 48
    Voiced 7, 48, 14, 15, 2, 9, 3, 6, 9, 3, 5, 5
    Voiced 6, 48, 14, 14, 1, 9, 4, 4, 11, 3, 5, 6
    Voiced 3, 49, 9, 16, 4, 5, 8, 3, 11, 5, 5, 3
    Voiced 6, 49, 9, 12, 4, 7, 11, 7, 11, 3, 2, 3
    Voiced 2, 50, 8, 8, 5, 6, 10, 9, 7, 4, 5, 3
    Voiced 6, 50, 20, 18, 8, 5, 6, 5, 6, 4, 5, 4
    EndSpeech
.endproc

;; Says "2" or "TO" or "TOO" or "TWO": speech address $145C.
.proc SayTwo
    BeginSpeech
    Unvoiced 4, 27, 17, 4, 7
    Unvoiced 8, 28, 13, 7, 8
    Unvoiced 6, 18, 16, 10, 3
    Voiced 13, 29, 20, 8, 6, 10, 2, 10, 6, 4, 6, 7
    Again 14, 35
    Again 13, 35
    Again 12, 36
    Voiced 11, 37, 18, 5, 6, 11, 4, 9, 4, 4, 6, 7
    Again 11, 42
    Voiced 11, 43, 14, 8, 8, 9, 5, 7, 4, 4, 6, 7
    Again 9, 45
    Voiced 7, 47, 9, 12, 10, 9, 6, 7, 5, 5, 6, 6
    Voiced 5, 48, 6, 18, 10, 6, 7, 6, 7, 6, 6, 3
    Voiced 5, 48, 9, 8, 12, 10, 3, 9, 7, 4, 5, 5
    Voiced 5, 48, 10, 7, 11, 9, 7, 7, 5, 3, 4, 4
    EndSpeech
.endproc

;; Says "3" or "THREE": speech address $149A.
.proc SayThree
    BeginSpeech
    Unvoiced 3, 16, 10, 6, 4
    Again 4, 0
    Again 5, 0
    Again 6, 0
    Voiced 8, 39, 12, 21, 4, 6, 7, 6, 9, 4, 5, 5
    Again 9, 39
    Voiced 8, 39, 12, 23, 2, 8, 6, 7, 11, 2, 5, 7
    Voiced 10, 39, 15, 24, 2, 8, 2, 10, 5, 3, 7, 5
    Voiced 12, 38, 19, 26, 4, 10, 0, 8, 4, 4, 7, 5
    Voiced 12, 39, 20, 23, 8, 6, 2, 4, 2, 7, 5, 7
    Voiced 13, 40, 22, 19, 8, 3, 1, 5, 6, 7, 5, 5
    Again 12, 42
    Voiced 11, 45, 20, 16, 4, 3, 3, 9, 11, 7, 3, 4
    Again 10, 46
    Voiced 8, 48, 15, 10, 4, 6, 9, 13, 9, 5, 2, 3
    Again 7, 48
    Voiced 7, 48, 15, 11, 2, 7, 10, 12, 11, 4, 1, 4
    Voiced 6, 49, 15, 10, 3, 9, 10, 11, 9, 2, 1, 4
    EndSpeech
.endproc

;; Says "4" or "FOR" or "FOUR": speech address $14E7.
.proc SayFour
    BeginSpeech
    Silence
    Unvoiced 3, 12, 9, 6, 8
    Again 4, 0
    Again 5, 0
    Again 6, 0
    Again 6, 0
    Voiced 9, 35, 7, 23, 11, 14, 2, 0, 12, 4, 5, 4
    Again 10, 36
    Voiced 9, 36, 5, 23, 12, 14, 5, 0, 11, 5, 5, 6
    Again 9, 36
    Again 8, 36
    Voiced 8, 38, 6, 23, 11, 13, 5, 1, 5, 4, 6, 7
    Voiced 11, 42, 8, 19, 8, 12, 9, 6, 3, 2, 5, 7
    Voiced 11, 45, 10, 20, 6, 10, 7, 11, 2, 2, 6, 7
    Voiced 9, 47, 7, 27, 6, 8, 7, 10, 4, 3, 7, 5
    Voiced 7, 50, 9, 26, 4, 8, 13, 5, 1, 3, 7, 4
    Voiced 7, 51, 10, 27, 5, 3, 10, 10, 6, 3, 6, 7
    Voiced 7, 51, 13, 24, 6, 3, 7, 12, 4, 2, 5, 4
    Again 6, 54
    EndSpeech
    .res 2
.endproc

;; Says "5" or "FIVE": speech address $1531.
.proc SayFive
    BeginSpeech
    Silence
    Unvoiced 3, 17, 15, 6, 6
    Voiced 12, 39, 14, 14, 7, 13, 10, 3, 1, 4, 6, 4
    Voiced 14, 39, 14, 15, 10, 12, 10, 2, 6, 5, 4, 5
    Voiced 14, 38, 15, 15, 11, 11, 9, 2, 7, 5, 3, 5
    Voiced 14, 37, 15, 15, 11, 11, 8, 2, 8, 5, 0, 4
    Voiced 14, 38, 15, 16, 11, 10, 7, 3, 10, 4, 0, 5
    Voiced 14, 40, 16, 16, 11, 10, 10, 3, 10, 4, 2, 4
    Voiced 14, 42, 16, 17, 10, 9, 8, 3, 9, 4, 0, 4
    Voiced 14, 43, 17, 18, 10, 10, 8, 2, 8, 5, 3, 5
    Voiced 14, 45, 17, 21, 7, 10, 3, 0, 10, 4, 4, 4
    Voiced 13, 46, 17, 22, 7, 10, 5, 5, 9, 5, 2, 5
    Voiced 12, 47, 18, 22, 6, 10, 5, 10, 10, 6, 2, 5
    Voiced 12, 47, 17, 21, 6, 8, 5, 7, 10, 6, 2, 5
    Voiced 11, 48, 17, 20, 5, 8, 5, 8, 10, 7, 2, 5
    Voiced 11, 48, 16, 20, 5, 8, 5, 8, 10, 6, 0, 5
    Voiced 10, 47, 14, 19, 4, 10, 5, 6, 11, 4, 4, 3
    Voiced 6, 48, 12, 20, 5, 6, 3, 5, 10, 4, 4, 1
    Voiced 3, 48, 9, 10, 7, 7, 10, 6, 7, 3, 5, 3
    Silence
    Unvoiced 1, 14, 14, 4, 2
    Unvoiced 1, 10, 15, 5, 7
    EndSpeech
.endproc

;; Says "6" or "SIX": speech address $15A8.
.proc SaySix
    BeginSpeech
    Unvoiced 6, 25, 13, 10, 4
    Unvoiced 7, 30, 17, 9, 9
    Again 8, 0
    Unvoiced 9, 25, 13, 10, 4
    Unvoiced 6, 8, 16, 7, 10
    Voiced 11, 36, 18, 16, 6, 8, 5, 4, 10, 6, 4, 3
    Again 14, 36
    Voiced 13, 36, 17, 20, 4, 7, 4, 7, 12, 6, 4, 4
    Again 13, 36
    Voiced 12, 42, 18, 22, 4, 7, 4, 8, 10, 6, 4, 3
    Voiced 7, 47, 16, 18, 1, 11, 12, 8, 10, 4, 3, 0
    Silence
    Silence
    Silence
    Unvoiced 1, 12, 17, 7, 4
    Unvoiced 4, 28, 13, 10, 10
    Unvoiced 5, 31, 19, 7, 9
    Again 5, 0
    Unvoiced 4, 31, 17, 6, 7
    EndSpeech
    .res 2
.endproc

;; Says "7" or "SEVEN": speech address $15E8.
.proc SaySeven
    BeginSpeech
    Unvoiced 3, 31, 15, 6, 6
    Again 4, 0
    Again 5, 0
    Again 5, 0
    Again 6, 0
    Again 6, 0
    Voiced 13, 35, 14, 17, 6, 9, 8, 5, 10, 4, 4, 3
    Again 14, 36
    Again 14, 36
    Again 13, 37
    Voiced 10, 38, 12, 15, 8, 7, 6, 3, 7, 4, 2, 4
    Voiced 7, 42, 15, 7, 5, 6, 8, 6, 9, 3, 4, 3
    Voiced 7, 42, 15, 15, 7, 9, 7, 8, 0, 6, 3, 6
    Again 11, 46
    Voiced 10, 50, 13, 18, 8, 8, 4, 6, 8, 6, 2, 4
    Voiced 7, 51, 12, 19, 5, 9, 8, 4, 10, 4, 3, 2
    Voiced 7, 51, 12, 16, 3, 8, 6, 3, 9, 3, 5, 6
    Voiced 4, 52, 11, 15, 4, 6, 12, 4, 10, 3, 5, 7
    Voiced 4, 52, 12, 15, 5, 4, 6, 4, 9, 4, 5, 4
    Voiced 4, 54, 14, 15, 3, 5, 8, 4, 12, 3, 5, 6
    EndSpeech
.endproc

;; Says "8" or "EIGHT": speech address $1637.
.proc SayEight
    BeginSpeech
    Voiced 11, 39, 20, 20, 6, 5, 5, 8, 11, 4, 3, 2
    Voiced 11, 39, 20, 21, 5, 5, 5, 9, 11, 6, 0, 4
    Voiced 12, 38, 21, 21, 4, 2, 3, 10, 11, 5, 3, 4
    Again 13, 38
    Again 12, 38
    Again 12, 40
    Voiced 11, 42, 21, 20, 4, 1, 3, 10, 10, 6, 3, 5
    Again 8, 47
    Again 4, 48
    Silence
    Silence
    Silence
    Silence
    Unvoiced 2, 17, 11, 6, 5
    Again 3, 0
    Unvoiced 1, 12, 8, 4, 6
    Again 1, 0
    EndSpeech
.endproc

;; Says "9" or "NINE": speech address $1664.
.proc SayNine
    BeginSpeech
    Silence
    Voiced 1, 37, 5, 10, 9, 9, 10, 8, 11, 3, 3, 3
    Voiced 6, 42, 13, 13, 4, 12, 11, 5, 9, 4, 2, 2
    Voiced 7, 44, 13, 15, 5, 12, 7, 6, 11, 3, 1, 1
    Voiced 13, 43, 17, 14, 9, 8, 4, 5, 2, 5, 2, 4
    Voiced 14, 42, 16, 15, 11, 9, 4, 8, 1, 5, 5, 4
    Voiced 14, 42, 13, 17, 12, 9, 6, 5, 9, 5, 2, 4
    Voiced 13, 39, 14, 16, 12, 9, 6, 6, 9, 5, 3, 4
    Voiced 12, 39, 15, 15, 12, 9, 2, 5, 12, 5, 0, 4
    Voiced 12, 40, 14, 17, 12, 7, 6, 6, 8, 4, 2, 5
    Voiced 14, 42, 17, 16, 10, 8, 7, 4, 9, 5, 3, 6
    Voiced 14, 45, 18, 19, 9, 9, 8, 3, 5, 5, 4, 5
    Voiced 12, 46, 17, 23, 5, 8, 5, 5, 8, 5, 3, 4
    Voiced 11, 47, 16, 23, 8, 4, 5, 11, 5, 4, 3, 3
    Voiced 10, 48, 18, 19, 4, 8, 5, 9, 9, 4, 2, 3
    Voiced 10, 48, 17, 24, 5, 4, 5, 8, 8, 5, 2, 5
    Voiced 7, 49, 16, 24, 6, 2, 5, 9, 8, 6, 1, 4
    Voiced 3, 49, 9, 17, 4, 8, 9, 5, 9, 5, 3, 1
    Voiced 5, 48, 11, 14, 3, 8, 9, 4, 10, 4, 2, 1
    Voiced 6, 49, 8, 13, 5, 7, 8, 8, 9, 5, 4, 1
    Voiced 8, 49, 14, 10, 7, 6, 2, 9, 9, 4, 3, 5
    Silence
    Silence
    Silence
    Silence
    EndSpeech
.endproc

;; Says "A": speech address $16E4.
.proc SayLetterA
    BeginSpeech
    Voiced 14, 42, 17, 14, 7, 4, 9, 12, 10, 5, 2, 2
    Again 14, 40
    Again 13, 39
    Again 13, 39
    Again 14, 39
    Again 14, 42
    Voiced 13, 42, 22, 19, 8, 1, 4, 8, 10, 7, 6, 4
    Again 12, 44
    Again 10, 46
    Again 7, 48
    Again 7, 48
    EndSpeech
    .res 2
.endproc

;; Says "A1": speech address $1700.
.proc SayA1
    BeginSpeech
    Voiced 11, 43, 12, 20, 8, 12, 4, 7, 12, 3, 2, 2
    Again 12, 44
    Again 12, 44
    Again 12, 45
    Again 11, 45
    Again 11, 46
    Again 9, 46
    Again 7, 46
    Again 8, 47
    EndSpeech
    .res 2
.endproc

;; Says "ABOUT": speech address $1714.
.proc SayAbout
    BeginSpeech
    Voiced 8, 40, 16, 14, 9, 14, 6, 10, 5, 5, 5, 7
    Again 11, 40
    Voiced 12, 42, 18, 13, 8, 14, 7, 6, 4, 6, 5, 5
    Voiced 11, 42, 17, 12, 7, 13, 8, 7, 3, 5, 6, 5
    Voiced 5, 43, 9, 16, 9, 8, 1, 5, 7, 4, 5, 3
    Silence
    Voiced 12, 42, 16, 10, 9, 11, 7, 6, 4, 6, 7, 3
    Voiced 13, 42, 15, 13, 10, 11, 7, 5, 6, 7, 5, 3
    Again 13, 42
    Again 13, 42
    Voiced 14, 42, 15, 15, 12, 11, 6, 5, 8, 5, 3, 5
    Again 12, 42
    Again 11, 42
    Voiced 10, 43, 12, 16, 13, 12, 4, 4, 8, 5, 3, 5
    Voiced 7, 43, 13, 12, 12, 15, 3, 5, 6, 6, 3, 4
    Voiced 4, 43, 8, 23, 11, 7, 4, 11, 8, 3, 2, 3
    Silence
    Silence
    Silence
    Silence
    Unvoiced 2, 19, 11, 7, 8
    Unvoiced 1, 28, 11, 7, 6
    Unvoiced 1, 15, 12, 8, 6
    Silence
    Silence
    EndSpeech
.endproc

;; Says "AFTER": speech address $1769.
.proc SayAfter
    BeginSpeech
    Voiced 10, 38, 17, 24, 9, 8, 7, 0, 11, 4, 1, 4
    Voiced 14, 38, 17, 23, 10, 6, 7, 3, 10, 5, 2, 5
    Again 14, 38
    Again 14, 39
    Again 14, 40
    Again 14, 42
    Again 10, 44
    Unvoiced 6, 13, 8, 6, 3
    Again 5, 0
    Again 5, 0
    Silence
    Silence
    Unvoiced 6, 20, 10, 6, 7
    Voiced 9, 40, 15, 26, 3, 7, 6, 9, 5, 4, 6, 7
    Again 11, 43
    Again 10, 46
    Again 9, 48
    Voiced 7, 48, 13, 24, 2, 8, 8, 9, 8, 4, 5, 6
    Voiced 4, 49, 13, 24, 0, 10, 10, 6, 8, 4, 4, 3
    Voiced 3, 50, 13, 23, 3, 5, 9, 9, 8, 3, 4, 4
    EndSpeech
.endproc

;; Says "AGAIN": speech address $17A5.
.proc SayAgain
    BeginSpeech
    Unvoiced 1, 11, 17, 7, 7
    Voiced 11, 42, 14, 23, 9, 7, 3, 8, 10, 5, 3, 2
    Voiced 14, 42, 17, 17, 8, 8, 7, 4, 5, 6, 4, 5
    Voiced 14, 43, 18, 16, 8, 5, 6, 4, 5, 5, 6, 5
    Voiced 11, 43, 15, 13, 4, 4, 8, 4, 9, 3, 6, 6
    Again 10, 44
    Again 12, 45
    Voiced 12, 44, 20, 13, 4, 4, 7, 5, 14, 4, 4, 4
    Again 11, 39
    Voiced 12, 38, 20, 18, 3, 7, 5, 8, 12, 4, 4, 4
    Again 13, 38
    Again 13, 37
    Voiced 12, 37, 20, 21, 6, 8, 4, 5, 12, 2, 4, 3
    Again 12, 38
    Voiced 12, 39, 18, 22, 8, 8, 4, 2, 12, 3, 4, 3
    Again 13, 43
    Again 13, 44
    Voiced 12, 45, 17, 23, 9, 9, 3, 5, 9, 4, 4, 3
    Again 12, 47
    Voiced 12, 47, 16, 24, 8, 8, 2, 7, 9, 4, 3, 5
    Voiced 8, 48, 9, 15, 4, 10, 6, 6, 12, 2, 3, 3
    Again 7, 48
    Again 6, 48
    Again 4, 48
    Voiced 1, 48, 5, 16, 8, 9, 9, 5, 11, 2, 2, 2
    EndSpeech
    .res 2
.endproc

;; Says "ALL": speech address $1807.
.proc SayAll
    BeginSpeech
    Voiced 9, 36, 13, 12, 15, 13, 5, 3, 10, 6, 3, 4
    Again 10, 37
    Again 11, 37
    Voiced 12, 37, 12, 14, 14, 13, 6, 3, 7, 5, 4, 5
    Again 12, 37
    Again 12, 38
    Again 12, 42
    Again 12, 42
    Again 12, 43
    Voiced 10, 44, 9, 21, 12, 12, 5, 1, 11, 3, 4, 4
    Again 10, 46
    Voiced 8, 46, 8, 26, 13, 11, 5, 0, 10, 2, 4, 6
    Again 7, 47
    Again 5, 47
    Again 4, 47
    EndSpeech
.endproc

;; Says "AM": speech address $1830.
.proc SayAm
    BeginSpeech
    Voiced 12, 40, 20, 22, 5, 7, 6, 4, 13, 2, 4, 2
    Voiced 14, 40, 20, 22, 6, 8, 5, 5, 10, 4, 4, 2
    Voiced 14, 42, 19, 25, 6, 8, 4, 4, 10, 4, 5, 2
    Again 14, 42
    Again 14, 42
    Voiced 14, 42, 18, 23, 5, 11, 3, 5, 9, 4, 3, 4
    Again 14, 43
    Voiced 14, 43, 17, 21, 8, 10, 5, 6, 7, 5, 2, 4
    Again 13, 45
    Voiced 12, 45, 13, 20, 10, 11, 5, 4, 9, 4, 3, 3
    Voiced 11, 45, 12, 14, 3, 10, 5, 4, 6, 2, 5, 3
    Again 7, 46
    Again 7, 46
    Voiced 6, 46, 11, 14, 2, 10, 5, 8, 7, 3, 5, 4
    Voiced 6, 46, 9, 15, 4, 9, 5, 3, 11, 3, 4, 5
    Again 7, 46
    Again 5, 47
    EndSpeech
    .res 2
.endproc

;; Says "AN": speech address $1876.
.proc SayAn
    BeginSpeech
    Voiced 12, 42, 19, 25, 6, 6, 4, 7, 10, 4, 2, 3
    Again 14, 40
    Voiced 13, 40, 20, 26, 6, 7, 3, 5, 12, 4, 3, 4
    Again 13, 40
    Again 14, 40
    Voiced 14, 42, 20, 24, 7, 9, 3, 3, 11, 4, 4, 3
    Again 14, 42
    Again 13, 42
    Again 13, 43
    Voiced 12, 45, 17, 22, 5, 8, 5, 3, 9, 4, 4, 2
    Voiced 9, 45, 13, 15, 2, 11, 4, 5, 11, 3, 5, 4
    Again 6, 46
    Again 6, 47
    Voiced 5, 47, 9, 16, 3, 8, 5, 4, 12, 4, 4, 3
    Again 5, 47
    Again 5, 47
    EndSpeech
    .res 2
.endproc

;; Says "AND": speech address $18AC.
.proc SayAnd
    BeginSpeech
    Voiced 8, 40, 19, 25, 6, 6, 4, 7, 10, 4, 2, 3
    Again 12, 40
    Voiced 12, 39, 20, 26, 6, 7, 3, 5, 12, 4, 3, 4
    Again 14, 38
    Again 12, 38
    Voiced 11, 38, 20, 24, 7, 9, 3, 3, 11, 4, 4, 3
    Voiced 11, 39, 20, 17, 10, 5, 4, 6, 6, 6, 3, 3
    Voiced 11, 42, 19, 18, 10, 3, 5, 6, 6, 6, 2, 4
    Voiced 11, 43, 18, 20, 9, 6, 4, 5, 5, 6, 3, 4
    Voiced 11, 44, 17, 19, 10, 6, 2, 6, 6, 6, 3, 2
    Voiced 9, 46, 18, 15, 10, 10, 1, 7, 4, 6, 3, 3
    Voiced 8, 47, 11, 16, 5, 6, 5, 6, 7, 5, 3, 3
    Voiced 7, 47, 10, 16, 3, 10, 4, 6, 12, 3, 4, 0
    Voiced 7, 47, 9, 16, 3, 10, 4, 7, 11, 4, 3, 2
    Voiced 6, 47, 9, 14, 2, 11, 6, 5, 12, 4, 3, 2
    Voiced 5, 48, 11, 13, 1, 13, 6, 6, 12, 4, 2, 2
    Again 4, 49
    Again 3, 50
    Voiced 8, 50, 20, 10, 7, 4, 4, 7, 8, 6, 6, 0
    Again 5, 49
    Voiced 4, 48, 18, 17, 9, 5, 7, 5, 9, 5, 3, 2
    EndSpeech
.endproc

;; Says "ANSWER": speech address $1913.
.proc SayAnswer
    BeginSpeech
    Voiced 10, 40, 17, 19, 5, 10, 8, 7, 10, 5, 2, 1
    Again 14, 42
    Voiced 14, 40, 18, 24, 7, 9, 4, 5, 10, 4, 3, 4
    Again 14, 39
    Again 13, 39
    Voiced 12, 38, 15, 18, 9, 2, 8, 3, 9, 5, 3, 6
    Voiced 7, 37, 13, 15, 3, 7, 7, 1, 14, 5, 5, 5
    Again 5, 38
    Voiced 9, 42, 23, 19, 10, 9, 6, 5, 6, 2, 4, 3
    Unvoiced 6, 29, 16, 5, 6
    Again 7, 0
    Again 9, 0
    Unvoiced 7, 28, 19, 7, 7
    Voiced 11, 44, 17, 17, 9, 6, 5, 5, 8, 3, 5, 5
    Voiced 10, 45, 14, 23, 4, 6, 5, 11, 5, 5, 4, 6
    Voiced 8, 47, 11, 23, 2, 9, 9, 10, 7, 4, 7, 2
    Voiced 6, 48, 11, 23, 1, 12, 11, 7, 8, 5, 5, 2
    Voiced 5, 48, 9, 23, 3, 9, 13, 9, 8, 2, 3, 1
    EndSpeech
.endproc

;; Says "ANY": speech address $1962.
.proc SayAny
    BeginSpeech
    Voiced 14, 42, 21, 22, 9, 9, 4, 5, 5, 6, 5, 5
    Again 14, 42
    Again 14, 40
    Again 14, 40
    Voiced 10, 40, 16, 17, 4, 9, 3, 5, 12, 2, 5, 2
    Voiced 10, 40, 20, 26, 7, 8, 4, 1, 9, 6, 4, 5
    Again 14, 42
    Voiced 13, 45, 21, 26, 4, 6, 4, 1, 9, 6, 3, 4
    Voiced 11, 46, 22, 21, 5, 3, 5, 6, 11, 6, 2, 3
    Voiced 8, 48, 18, 16, 2, 6, 7, 10, 13, 4, 0, 0
    Voiced 6, 48, 15, 9, 5, 5, 10, 11, 7, 3, 0, 3
    Voiced 5, 49, 15, 14, 2, 3, 13, 10, 6, 3, 2, 4
    Voiced 5, 49, 16, 7, 7, 3, 3, 7, 10, 3, 5, 3
    Voiced 4, 50, 15, 10, 5, 3, 7, 7, 9, 4, 5, 4
    EndSpeech
.endproc

;; Says "AS": speech address $19A7.
.proc SayAs
    BeginSpeech
    Voiced 14, 39, 20, 23, 9, 9, 5, 5, 6, 6, 4, 5
    Voiced 14, 40, 20, 23, 9, 9, 5, 5, 7, 6, 3, 6
    Again 14, 40
    Voiced 14, 40, 16, 23, 9, 9, 4, 6, 9, 5, 4, 5
    Again 14, 42
    Again 14, 42
    Voiced 13, 43, 15, 20, 7, 9, 4, 6, 9, 6, 1, 5
    Again 13, 44
    Again 11, 45
    Again 11, 45
    Again 9, 45
    Voiced 8, 45, 10, 20, 7, 9, 6, 8, 10, 4, 1, 5
    Voiced 7, 45, 10, 18, 7, 8, 7, 8, 12, 4, 2, 2
    Voiced 6, 45, 13, 7, 10, 6, 8, 5, 12, 4, 5, 0
    Again 9, 45
    Unvoiced 5, 26, 4, 4, 5
    Again 4, 0
    Again 3, 0
    Again 2, 0
    Again 2, 0
    EndSpeech
.endproc

;; Says "ASSUME": speech address $19E8.
.proc SayAssume
    BeginSpeech
    Voiced 11, 44, 12, 18, 9, 8, 5, 8, 9, 6, 2, 3
    Again 12, 44
    Again 11, 44
    Voiced 10, 44, 13, 15, 8, 9, 5, 7, 8, 7, 2, 2
    Again 9, 48
    Unvoiced 7, 19, 0, 8, 6
    Again 7, 0
    Again 7, 0
    Unvoiced 7, 30, 14, 8, 7
    Again 9, 0
    Again 7, 0
    Voiced 11, 33, 13, 11, 9, 8, 5, 8, 9, 5, 7, 2
    Again 12, 36
    Again 11, 36
    Again 11, 37
    Again 10, 38
    Again 11, 40
    Again 10, 42
    Voiced 10, 43, 12, 14, 3, 10, 5, 4, 6, 2, 5, 3
    Again 9, 45
    Again 8, 46
    Again 7, 47
    Again 7, 48
    Again 6, 49
    Again 6, 49
    Again 6, 50
    EndSpeech
.endproc

;; Says "AT": speech address $1A25.
.proc SayAt
    BeginSpeech
    Voiced 13, 38, 17, 18, 6, 11, 9, 7, 9, 6, 2, 4
    Again 14, 40
    Again 14, 40
    Again 14, 40
    Again 13, 42
    Again 11, 44
    Again 8, 44
    Silence
    Silence
    Silence
    Unvoiced 5, 19, 10, 7, 4
    Unvoiced 6, 26, 8, 7, 6
    Unvoiced 2, 14, 10, 8, 3
    Silence
    Silence
    EndSpeech
.endproc

;; Says "B" or "BE": speech address $1A42.
.proc SayBe
    BeginSpeech
    Voiced 13, 45, 23, 17, 6, 5, 1, 7, 5, 5, 6, 6
    Voiced 13, 45, 22, 17, 7, 5, 0, 7, 11, 6, 6, 5
    Voiced 12, 44, 25, 20, 5, 3, 1, 8, 8, 6, 5, 4
    Again 13, 44
    Again 13, 44
    Again 13, 44
    Again 12, 44
    Again 11, 45
    Again 10, 45
    Again 8, 47
    Again 6, 47
    Again 3, 47
    EndSpeech
    .res 2
.endproc

;; Says "BACK": speech address $1A64.
.proc SayBack
    BeginSpeech
    Voiced 14, 45, 18, 19, 5, 10, 7, 3, 8, 6, 5, 6
    Voiced 14, 48, 16, 21, 5, 11, 6, 4, 11, 4, 6, 6
    Voiced 14, 48, 18, 21, 6, 11, 6, 6, 11, 4, 5, 5
    Again 14, 47
    Again 14, 46
    Again 14, 45
    Again 14, 45
    Again 14, 42
    Again 9, 40
    Silence
    Silence
    Unvoiced 1, 11, 8, 6, 4
    Unvoiced 5, 16, 19, 4, 5
    Unvoiced 4, 18, 15, 7, 2
    Unvoiced 1, 14, 17, 4, 3
    EndSpeech
.endproc

;; Says "BASE": speech address $1A8F.
.proc SayBase
    BeginSpeech
    Voiced 6, 43, 7, 7, 9, 8, 9, 7, 8, 4, 4, 0
    Voiced 14, 42, 18, 19, 8, 8, 3, 6, 3, 5, 6, 6
    Voiced 14, 42, 19, 19, 6, 4, 5, 8, 9, 7, 4, 5
    Again 14, 43
    Voiced 14, 43, 19, 18, 6, 3, 5, 9, 9, 6, 4, 5
    Voiced 13, 43, 19, 15, 6, 3, 4, 10, 9, 6, 3, 3
    Again 14, 43
    Voiced 11, 44, 19, 10, 5, 4, 7, 13, 8, 6, 2, 3
    Voiced 11, 45, 19, 19, 5, 4, 4, 5, 10, 6, 4, 4
    Voiced 9, 46, 25, 11, 6, 6, 3, 2, 8, 5, 5, 4
    Unvoiced 5, 29, 7, 4, 4
    Unvoiced 5, 30, 13, 5, 4
    Unvoiced 6, 31, 17, 6, 5
    Unvoiced 6, 31, 22, 7, 3
    Unvoiced 6, 30, 19, 5, 2
    Unvoiced 5, 26, 9, 11, 6
    Unvoiced 1, 13, 18, 10, 0
    EndSpeech
.endproc

;; Says "BETWEEN": speech address $1ADE.
.proc SayBetween
    BeginSpeech
    Voiced 8, 43, 1, 12, 11, 9, 9, 8, 8, 3, 4, 2
    Voiced 14, 40, 21, 13, 6, 8, 3, 9, 5, 5, 7, 6
    Voiced 14, 42, 21, 13, 6, 7, 3, 7, 4, 6, 7, 5
    Voiced 6, 46, 9, 5, 8, 9, 6, 10, 8, 4, 5, 2
    Silence
    Unvoiced 3, 24, 21, 5, 9
    Unvoiced 3, 19, 16, 10, 10
    Unvoiced 2, 15, 25, 6, 6
    Unvoiced 1, 6, 23, 4, 3
    Voiced 11, 38, 15, 8, 9, 9, 8, 7, 0, 5, 6, 3
    Voiced 13, 39, 18, 11, 10, 5, 5, 6, 3, 5, 6, 3
    Voiced 13, 40, 21, 18, 7, 1, 4, 10, 8, 5, 6, 3
    Again 12, 42
    Voiced 13, 42, 24, 21, 8, 3, 0, 7, 8, 5, 5, 3
    Again 13, 43
    Again 13, 44
    Again 13, 45
    Again 13, 46
    Again 12, 46
    Voiced 8, 46, 14, 15, 2, 6, 9, 8, 5, 6, 3, 3
    Voiced 7, 45, 13, 13, 0, 13, 8, 6, 10, 3, 3, 3
    Voiced 6, 44, 9, 13, 3, 14, 7, 6, 11, 3, 2, 2
    Voiced 5, 44, 7, 12, 5, 12, 10, 5, 9, 4, 3, 0
    Voiced 4, 44, 9, 10, 4, 8, 11, 5, 9, 4, 4, 3
    EndSpeech
.endproc

;; Says "BLACK": speech address $1B47.
.proc SayBlack
    BeginSpeech
    Voiced 2, 42, 8, 7, 10, 9, 8, 8, 8, 3, 4, 4
    Voiced 10, 43, 12, 15, 6, 14, 2, 5, 9, 3, 6, 3
    Voiced 13, 42, 16, 13, 4, 13, 10, 1, 7, 4, 5, 6
    Voiced 14, 42, 13, 14, 8, 13, 9, 0, 9, 4, 4, 5
    Voiced 14, 42, 15, 18, 6, 14, 4, 4, 12, 3, 5, 5
    Again 14, 43
    Voiced 14, 43, 16, 22, 7, 12, 4, 8, 11, 3, 5, 4
    Again 14, 45
    Again 13, 46
    Voiced 10, 47, 16, 23, 3, 9, 6, 9, 10, 3, 0, 2
    Again 10, 48
    Again 6, 48
    Silence
    Silence
    Unvoiced 4, 17, 24, 7, 2
    Unvoiced 4, 17, 20, 5, 0
    Unvoiced 3, 18, 15, 9, 0
    Unvoiced 1, 14, 16, 5, 2
    EndSpeech
.endproc

;; Says "BLUE": speech address $1B8A.
.proc SayBlue
    BeginSpeech
    Voiced 11, 38, 16, 16, 3, 12, 6, 5, 3, 2, 5, 7
    Voiced 12, 42, 19, 18, 1, 12, 7, 2, 4, 3, 5, 7
    Again 12, 42
    Voiced 13, 42, 13, 14, 9, 8, 5, 4, 4, 4, 7, 5
    Again 13, 42
    Again 13, 42
    Again 12, 43
    Again 12, 45
    Again 11, 46
    Voiced 8, 47, 8, 13, 11, 10, 5, 8, 1, 4, 6, 7
    Again 7, 47
    Voiced 3, 48, 6, 16, 13, 9, 4, 11, 9, 4, 4, 4
    EndSpeech
    .res 2
.endproc

;; Says "BOTH": speech address $1BB6.
.proc SayBoth
    BeginSpeech
    Voiced 4, 45, 2, 18, 9, 6, 6, 6, 10, 4, 5, 5
    Voiced 13, 43, 11, 15, 9, 14, 5, 2, 8, 4, 7, 4
    Again 14, 42
    Again 14, 42
    Voiced 13, 42, 10, 14, 10, 14, 8, 1, 7, 5, 6, 5
    Again 13, 43
    Again 11, 43
    Voiced 9, 45, 8, 20, 11, 10, 4, 2, 7, 7, 4, 7
    Again 9, 46
    Again 6, 46
    Again 4, 48
    Silence
    Unvoiced 2, 17, 9, 7, 4
    Unvoiced 5, 18, 16, 8, 10
    Again 5, 0
    Unvoiced 6, 19, 14, 11, 6
    Unvoiced 2, 14, 22, 8, 3
    Silence
    EndSpeech
.endproc

;; Says "BOTTOM": speech address $1BEA.
.proc SayBottom
    BeginSpeech
    Voiced 4, 46, 4, 8, 10, 7, 8, 6, 8, 3, 4, 7
    Voiced 13, 42, 15, 14, 9, 15, 4, 8, 5, 6, 3, 4
    Again 14, 42
    Again 13, 42
    Voiced 13, 43, 13, 18, 10, 14, 3, 6, 7, 5, 3, 5
    Again 13, 44
    Again 11, 44
    Unvoiced 5, 9, 10, 9, 5
    Again 4, 0
    Voiced 10, 43, 13, 22, 7, 13, 2, 7, 8, 3, 5, 4
    Again 11, 43
    Again 10, 44
    Again 8, 45
    Voiced 7, 46, 11, 15, 5, 12, 3, 7, 10, 2, 5, 4
    Again 7, 46
    Again 6, 46
    Again 4, 48
    Again 3, 48
    EndSpeech
    .res 2
.endproc

;; Says "BUT": speech address $1C20.
.proc SayBut
    BeginSpeech
    Voiced 5, 45, 3, 12, 10, 6, 7, 6, 8, 4, 5, 5
    Voiced 13, 42, 16, 12, 7, 15, 6, 10, 4, 6, 5, 3
    Again 13, 42
    Again 14, 42
    Again 14, 42
    Again 14, 43
    Again 12, 43
    Voiced 9, 44, 13, 21, 6, 7, 4, 9, 12, 4, 1, 3
    Again 4, 44
    Silence
    Silence
    Silence
    Silence
    Unvoiced 7, 19, 6, 7, 6
    Unvoiced 1, 11, 15, 7, 3
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "BUY" or "BY" or "BYE": speech address $1C48.
.proc SayBuy
    BeginSpeech
    Voiced 7, 42, 3, 12, 10, 6, 7, 6, 8, 4, 5, 5
    Voiced 14, 40, 15, 18, 8, 15, 4, 4, 8, 4, 6, 2
    Again 14, 42
    Voiced 14, 42, 14, 18, 12, 12, 5, 0, 12, 3, 4, 3
    Again 14, 42
    Again 14, 42
    Again 14, 42
    Voiced 14, 43, 14, 20, 11, 11, 6, 4, 12, 3, 3, 7
    Again 14, 43
    Again 14, 44
    Voiced 13, 46, 16, 25, 6, 9, 4, 9, 11, 2, 2, 3
    Again 11, 46
    Voiced 11, 46, 16, 20, 7, 8, 6, 9, 8, 5, 1, 3
    Voiced 11, 47, 16, 20, 6, 5, 7, 11, 8, 4, 2, 3
    Again 11, 47
    Again 9, 46
    Again 8, 47
    Again 4, 47
    EndSpeech
    .res 2
.endproc

;; Says "C" or "SEE": speech address $1C86.
.proc SaySee
    BeginSpeech
    Unvoiced 1, 11, 5, 10, 8
    Unvoiced 4, 26, 4, 4, 5
    Unvoiced 7, 31, 10, 5, 5
    Unvoiced 8, 31, 17, 8, 6
    Again 7, 0
    Again 8, 0
    Again 7, 0
    Unvoiced 6, 30, 11, 5, 4
    Voiced 14, 28, 20, 15, 8, 3, 4, 6, 5, 7, 5, 4
    Voiced 14, 35, 21, 17, 9, 2, 3, 7, 6, 7, 6, 5
    Again 14, 35
    Again 14, 36
    Again 14, 38
    Voiced 12, 40, 23, 21, 9, 4, 0, 5, 8, 7, 5, 5
    Again 13, 42
    Again 13, 43
    Again 12, 44
    Voiced 10, 45, 20, 22, 2, 2, 4, 10, 12, 5, 3, 4
    Again 9, 46
    Voiced 8, 46, 18, 14, 3, 2, 9, 14, 9, 4, 1, 3
    Voiced 6, 46, 15, 10, 4, 3, 13, 14, 4, 3, 0, 5
    Voiced 6, 46, 17, 15, 0, 5, 12, 11, 9, 2, 0, 6
    Voiced 5, 46, 16, 13, 0, 5, 8, 6, 7, 3, 4, 6
    EndSpeech
.endproc

;; Says "CAN": speech address $1CD9.
.proc SayCan
    BeginSpeech
    Unvoiced 3, 22, 8, 4, 6
    Unvoiced 6, 25, 17, 5, 3
    Unvoiced 7, 18, 11, 5, 5
    Voiced 10, 37, 19, 25, 7, 6, 5, 5, 9, 5, 3, 5
    Again 14, 42
    Again 14, 42
    Voiced 14, 42, 18, 23, 6, 7, 4, 7, 10, 4, 2, 5
    Again 14, 43
    Again 14, 44
    Again 14, 44
    Again 13, 44
    Again 13, 45
    Again 12, 44
    Again 11, 44
    Voiced 9, 43, 13, 15, 2, 11, 4, 5, 11, 3, 5, 4
    Again 9, 43
    Again 9, 43
    Voiced 7, 42, 9, 16, 3, 8, 5, 4, 12, 4, 4, 3
    Again 7, 43
    Again 3, 44
    EndSpeech
.endproc

;; Says "CASSETTE": speech address $1D10.
.proc SayCassette
    BeginSpeech
    Unvoiced 7, 15, 20, 8, 2
    Again 5, 0
    Again 5, 0
    Voiced 11, 39, 12, 18, 11, 3, 8, 7, 11, 4, 3, 2
    Again 10, 42
    Unvoiced 6, 26, 13, 7, 6
    Again 6, 0
    Again 6, 0
    Unvoiced 7, 31, 13, 9, 8
    Again 6, 0
    Again 4, 0
    Voiced 11, 42, 14, 24, 6, 7, 7, 8, 11, 5, 3, 5
    Again 13, 43
    Again 13, 43
    Again 12, 44
    Voiced 12, 43, 14, 22, 6, 8, 6, 7, 11, 4, 3, 4
    Again 10, 42
    Again 4, 42
    Silence
    Again 5, 0
    Again 7, 0
    Unvoiced 2, 9, 10, 9, 5
    Again 1, 0
    EndSpeech
.endproc

;; Says "CENTER": speech address $1D47.
.proc SayCenter
    BeginSpeech
    Unvoiced 4, 31, 9, 3, 5
    Unvoiced 4, 29, 29, 6, 1
    Unvoiced 5, 31, 20, 5, 1
    Unvoiced 6, 31, 22, 8, 5
    Unvoiced 7, 31, 18, 5, 6
    Unvoiced 3, 12, 22, 5, 5
    Voiced 14, 39, 16, 23, 10, 3, 7, 5, 7, 5, 6, 5
    Again 14, 42
    Again 14, 42
    Voiced 12, 42, 15, 15, 5, 6, 9, 0, 8, 5, 3, 4
    Again 8, 44
    Unvoiced 9, 21, 14, 7, 8
    Voiced 11, 43, 14, 22, 4, 5, 8, 9, 6, 5, 6, 3
    Again 14, 44
    Again 12, 44
    Again 11, 44
    Again 10, 44
    Again 8, 43
    Again 5, 43
    Again 4, 44
    EndSpeech
.endproc

;; Says "CHECK": speech address $1D82.
.proc SayCheck
    BeginSpeech
    Unvoiced 7, 25, 23, 10, 9
    Again 9, 0
    Again 8, 0
    Unvoiced 3, 6, 14, 7, 8
    Voiced 12, 35, 16, 19, 7, 6, 7, 9, 9, 6, 1, 4
    Again 13, 37
    Again 13, 37
    Again 13, 39
    Again 12, 42
    Again 11, 44
    Again 7, 44
    Silence
    Silence
    Silence
    Again 6, 0
    Again 3, 0
    Again 1, 0
    Again 1, 0
    EndSpeech
.endproc

;; Says "CHOICE": speech address $1DA2.
.proc SayChoice
    BeginSpeech
    Unvoiced 6, 25, 18, 10, 10
    Again 9, 0
    Again 6, 0
    Unvoiced 1, 6, 25, 11, 9
    Voiced 13, 35, 13, 12, 9, 11, 8, 9, 3, 4, 7, 5
    Again 13, 36
    Again 13, 37
    Voiced 13, 38, 17, 11, 9, 12, 7, 8, 3, 4, 6, 6
    Again 13, 42
    Voiced 13, 43, 17, 17, 12, 5, 7, 8, 2, 5, 6, 3
    Again 12, 46
    Voiced 11, 48, 18, 12, 9, 7, 5, 10, 7, 5, 4, 3
    Voiced 10, 48, 15, 20, 7, 2, 9, 7, 11, 4, 2, 4
    Voiced 8, 49, 17, 16, 7, 4, 4, 4, 8, 6, 3, 0
    Unvoiced 2, 31, 15, 4, 2
    Again 5, 0
    Again 5, 0
    Again 6, 0
    Again 5, 0
    Again 4, 0
    Again 2, 0
    EndSpeech
    .res 2
.endproc

;; Says "CLEAR": speech address $1DE6.
.proc SayClear
    BeginSpeech
    Unvoiced 4, 16, 17, 10, 2
    Unvoiced 8, 15, 15, 8, 9
    Unvoiced 8, 21, 14, 6, 10
    Unvoiced 4, 14, 15, 10, 9
    Voiced 13, 35, 12, 10, 11, 9, 4, 8, 4, 5, 5, 5
    Again 13, 36
    Voiced 14, 37, 18, 18, 6, 3, 5, 10, 8, 5, 5, 4
    Again 14, 38
    Again 14, 38
    Again 13, 39
    Voiced 14, 42, 18, 21, 6, 3, 5, 9, 7, 5, 6, 5
    Again 14, 42
    Voiced 11, 43, 15, 26, 1, 9, 11, 6, 6, 6, 4, 3
    Again 10, 45
    Again 9, 45
    Again 7, 46
    Again 6, 46
    Again 5, 47
    Again 4, 48
    EndSpeech
    .res 2
.endproc

;; Says "COLOR": speech address $1E20.
.proc SayColor
    BeginSpeech
    Unvoiced 7, 17, 28, 7, 5
    Unvoiced 8, 17, 18, 10, 3
    Again 7, 0
    Again 5, 0
    Voiced 14, 35, 15, 14, 10, 11, 7, 6, 4, 4, 6, 6
    Again 14, 35
    Voiced 12, 35, 11, 14, 15, 10, 3, 5, 3, 6, 5, 3
    Again 11, 36
    Again 9, 38
    Again 11, 40
    Voiced 13, 42, 14, 17, 9, 8, 3, 10, 3, 5, 5, 5
    Again 13, 44
    Again 12, 46
    Voiced 9, 47, 13, 22, 5, 6, 9, 11, 2, 6, 6, 4
    Again 8, 48
    Again 5, 48
    Again 5, 49
    Again 4, 48
    EndSpeech
    .res 2
.endproc

;; Says "COME": speech address $1E54.
.proc SayCome
    BeginSpeech
    Unvoiced 7, 17, 22, 6, 5
    Unvoiced 7, 14, 14, 7, 4
    Unvoiced 7, 17, 14, 9, 5
    Unvoiced 5, 17, 19, 8, 5
    Voiced 8, 36, 18, 12, 10, 11, 6, 8, 3, 4, 5, 5
    Again 14, 38
    Again 14, 38
    Voiced 14, 38, 14, 16, 11, 11, 5, 6, 3, 5, 4, 4
    Again 14, 39
    Again 13, 42
    Voiced 11, 43, 13, 19, 4, 10, 5, 4, 2, 4, 5, 4
    Again 8, 45
    Again 8, 45
    Again 8, 45
    Again 8, 46
    Again 7, 46
    Again 6, 47
    Again 4, 47
    Again 2, 47
    EndSpeech
.endproc

;; Says "COMES": speech address $1E87.
.proc SayComes
    BeginSpeech
    Unvoiced 6, 16, 23, 5, 4
    Unvoiced 7, 15, 17, 6, 1
    Unvoiced 6, 18, 16, 11, 4
    Unvoiced 3, 10, 21, 6, 6
    Voiced 14, 36, 16, 19, 10, 7, 6, 7, 5, 5, 6, 3
    Voiced 14, 36, 16, 16, 11, 9, 7, 7, 4, 5, 4, 4
    Again 14, 37
    Voiced 14, 37, 13, 18, 12, 9, 4, 6, 6, 5, 0, 4
    Again 13, 38
    Voiced 12, 42, 13, 19, 12, 8, 2, 8, 5, 4, 4, 4
    Voiced 9, 44, 15, 14, 1, 10, 5, 4, 8, 3, 6, 7
    Again 8, 44
    Again 8, 45
    Again 8, 45
    Voiced 8, 45, 12, 13, 3, 10, 4, 4, 10, 3, 5, 5
    Voiced 8, 45, 13, 11, 7, 8, 6, 7, 0, 5, 4, 3
    Voiced 9, 46, 30, 12, 1, 7, 8, 3, 4, 4, 5, 5
    Unvoiced 6, 26, 2, 0, 2
    Unvoiced 6, 29, 8, 3, 6
    Unvoiced 5, 31, 17, 3, 5
    Unvoiced 6, 30, 8, 3, 6
    EndSpeech
.endproc

;; Says "COMMA": speech address $1EDE.
.proc SayComma
    BeginSpeech
    Unvoiced 8, 16, 25, 6, 3
    Unvoiced 8, 17, 12, 8, 5
    Unvoiced 7, 18, 18, 13, 7
    Unvoiced 2, 10, 28, 6, 6
    Voiced 13, 34, 13, 23, 10, 8, 7, 7, 7, 5, 3, 4
    Again 14, 36
    Again 14, 36
    Voiced 13, 36, 11, 22, 14, 7, 4, 9, 7, 4, 3, 4
    Voiced 11, 40, 13, 19, 4, 10, 5, 4, 2, 4, 5, 4
    Again 11, 42
    Again 10, 42
    Voiced 12, 44, 11, 24, 11, 4, 6, 8, 6, 4, 4, 0
    Again 11, 45
    Voiced 11, 47, 13, 17, 11, 7, 8, 4, 1, 5, 4, 2
    Again 10, 48
    Again 7, 48
    Again 5, 47
    EndSpeech
    .res 2
.endproc

;; Says "COMMAND": speech address $1F1A.
.proc SayCommand
    BeginSpeech
    Unvoiced 6, 16, 27, 6, 3
    Unvoiced 5, 15, 14, 9, 3
    Unvoiced 6, 12, 19, 5, 3
    Voiced 14, 42, 18, 12, 10, 11, 6, 8, 3, 4, 5, 5
    Again 14, 42
    Again 14, 42
    Voiced 12, 42, 16, 16, 2, 10, 7, 0, 6, 4, 4, 7
    Again 12, 42
    Again 12, 42
    Voiced 13, 42, 17, 21, 9, 5, 11, 2, 9, 5, 2, 5
    Again 14, 42
    Again 14, 42
    Again 13, 43
    Again 13, 44
    Voiced 13, 45, 15, 23, 7, 9, 6, 6, 9, 4, 2, 5
    Again 12, 46
    Voiced 11, 46, 13, 20, 6, 8, 2, 5, 10, 3, 2, 3
    Again 10, 47
    Voiced 6, 47, 10, 13, 3, 11, 9, 3, 11, 4, 4, 3
    Again 6, 47
    Again 5, 47
    Again 5, 47
    Voiced 6, 47, 6, 10, 8, 8, 9, 6, 8, 4, 3, 5
    Voiced 6, 47, 4, 14, 9, 8, 7, 9, 10, 3, 3, 1
    Voiced 8, 47, 13, 12, 6, 8, 5, 7, 12, 5, 4, 0
    Again 6, 47
    EndSpeech
.endproc

;; Says "COMPLETE": speech address $1F71.
.proc SayComplete
    BeginSpeech
    Unvoiced 6, 16, 19, 11, 4
    Voiced 12, 39, 13, 20, 10, 8, 7, 4, 7, 4, 4, 4
    Again 13, 42
    Again 13, 42
    Voiced 10, 43, 14, 16, 3, 11, 4, 3, 6, 2, 5, 4
    Again 9, 45
    Voiced 8, 45, 15, 15, 1, 11, 5, 2, 9, 2, 6, 5
    Voiced 7, 46, 8, 15, 7, 7, 9, 0, 10, 3, 3, 4
    Voiced 6, 47, 12, 10, 6, 7, 8, 5, 6, 3, 4, 4
    Silence
    Silence
    Unvoiced 6, 15, 13, 6, 7
    Again 6, 0
    Voiced 10, 36, 15, 9, 10, 7, 8, 5, 6, 6, 4, 3
    Again 13, 36
    Voiced 13, 38, 14, 11, 8, 5, 10, 8, 8, 6, 3, 2
    Voiced 12, 40, 16, 13, 4, 3, 11, 9, 9, 5, 3, 4
    Voiced 11, 42, 16, 12, 3, 5, 10, 13, 9, 4, 4, 1
    Again 11, 44
    Voiced 7, 47, 13, 12, 1, 11, 11, 8, 10, 3, 2, 4
    Again 4, 47
    Again 1, 51
    Silence
    Silence
    Silence
    Unvoiced 3, 22, 6, 9, 6
    Again 5, 0
    Again 3, 0
    Again 2, 0
    Silence
    EndSpeech
.endproc

;; Says "COMPLETED": speech address $1FCD.
.proc SayCompleted
    BeginSpeech
    Unvoiced 4, 11, 20, 7, 3
    Again 3, 0
    Voiced 11, 42, 11, 21, 8, 9, 5, 9, 6, 4, 4, 3
    Again 13, 43
    Voiced 10, 44, 18, 20, 1, 13, 3, 4, 4, 2, 6, 4
    Voiced 8, 44, 13, 17, 1, 15, 3, 8, 8, 3, 6, 5
    Again 7, 44
    Again 4, 47
    Silence
    Unvoiced 4, 21, 21, 4, 7
    Again 7, 0
    Unvoiced 7, 20, 11, 5, 9
    Voiced 14, 36, 15, 12, 7, 8, 8, 4, 8, 4, 6, 3
    Voiced 14, 37, 14, 15, 6, 6, 7, 8, 10, 5, 5, 2
    Voiced 13, 37, 18, 17, 2, 5, 7, 7, 11, 6, 4, 3
    Again 12, 37
    Voiced 8, 39, 17, 22, 3, 3, 4, 9, 8, 6, 6, 2
    Unvoiced 1, 0, 15, 10, 8
    Unvoiced 4, 14, 7, 7, 6
    Voiced 9, 43, 20, 17, 6, 7, 1, 7, 5, 6, 6, 6
    Again 13, 43
    Again 14, 45
    Again 13, 46
    Voiced 10, 47, 18, 16, 7, 6, 3, 6, 0, 7, 6, 4
    Voiced 4, 48, 6, 11, 8, 9, 8, 8, 9, 4, 6, 1
    Again 3, 48
    Voiced 4, 49, 10, 9, 7, 6, 9, 7, 9, 3, 4, 1
    Again 6, 48
    EndSpeech
.endproc

;; Says "COMPUTER": speech address $2034.
.proc SayComputer
    BeginSpeech
    Unvoiced 5, 16, 19, 12, 4
    Again 6, 0
    Voiced 14, 42, 17, 14, 7, 9, 7, 8, 0, 5, 5, 5
    Again 13, 42
    Again 11, 43
    Voiced 10, 43, 13, 19, 4, 10, 5, 4, 2, 4, 5, 4
    Again 6, 45
    Again 1, 49
    Unvoiced 4, 6, 16, 8, 9
    Unvoiced 8, 18, 19, 5, 1
    Again 6, 0
    Voiced 14, 36, 20, 18, 8, 5, 0, 7, 6, 5, 7, 4
    Again 13, 36
    Voiced 13, 37, 16, 14, 6, 9, 4, 6, 8, 4, 7, 4
    Again 12, 38
    Unvoiced 7, 23, 11, 8, 8
    Voiced 9, 42, 15, 22, 5, 9, 2, 11, 6, 5, 5, 5
    Again 12, 42
    Again 12, 45
    Again 12, 47
    Voiced 11, 47, 14, 22, 5, 5, 5, 13, 8, 4, 5, 7
    Voiced 8, 48, 13, 23, 3, 7, 12, 10, 2, 4, 5, 3
    Voiced 7, 48, 13, 21, 2, 7, 9, 7, 6, 3, 5, 3
    Voiced 6, 48, 16, 17, 6, 9, 2, 5, 7, 4, 5, 2
    EndSpeech
.endproc

;; Says "CONNECTED": speech address $208B.
.proc SayConnected
    BeginSpeech
    Unvoiced 7, 17, 28, 7, 5
    Unvoiced 8, 17, 18, 10, 3
    Again 7, 0
    Voiced 8, 36, 17, 20, 7, 9, 6, 8, 6, 6, 4, 4
    Again 14, 39
    Voiced 14, 39, 15, 19, 8, 7, 6, 5, 7, 6, 3, 4
    Voiced 9, 39, 15, 15, 7, 5, 7, 1, 6, 4, 5, 5
    Again 11, 40
    Voiced 14, 38, 18, 19, 8, 8, 7, 0, 10, 5, 3, 4
    Voiced 14, 37, 19, 22, 8, 9, 6, 1, 11, 5, 5, 4
    Voiced 12, 37, 18, 26, 6, 8, 2, 7, 12, 3, 5, 3
    Voiced 9, 38, 17, 11, 7, 5, 5, 4, 6, 2, 4, 4
    Again 3, 43
    Silence
    Silence
    Silence
    Unvoiced 5, 9, 16, 5, 8
    Voiced 11, 38, 20, 17, 6, 7, 1, 7, 5, 6, 6, 6
    Again 12, 40
    Again 13, 42
    Again 10, 45
    Voiced 4, 47, 8, 12, 8, 6, 9, 8, 7, 4, 6, 1
    Again 8, 47
    Again 6, 47
    Voiced 5, 47, 10, 9, 7, 6, 9, 7, 9, 3, 4, 1
    Voiced 7, 44, 20, 17, 5, 4, 3, 4, 4, 4, 6, 3
    Voiced 5, 47, 17, 17, 4, 4, 5, 2, 8, 5, 3, 1
    Silence
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "CONSOLE": speech address $20F3.
.proc SayConsole
    BeginSpeech
    Unvoiced 4, 15, 17, 8, 0
    Again 6, 0
    Again 5, 0
    Again 3, 0
    Voiced 13, 35, 14, 17, 12, 8, 7, 5, 9, 3, 3, 4
    Again 14, 36
    Again 14, 36
    Again 13, 36
    Voiced 9, 37, 11, 15, 6, 7, 5, 0, 12, 2, 6, 4
    Again 7, 38
    Again 6, 40
    Again 5, 43
    Unvoiced 7, 27, 10, 7, 7
    Again 9, 0
    Again 8, 0
    Again 6, 0
    Voiced 11, 42, 11, 14, 11, 9, 5, 9, 7, 5, 3, 5
    Voiced 10, 43, 8, 26, 10, 10, 5, 4, 9, 5, 6, 6
    Again 9, 45
    Again 8, 47
    Again 8, 48
    Again 7, 48
    Voiced 6, 48, 6, 21, 15, 5, 6, 5, 10, 3, 5, 4
    Again 5, 48
    Again 5, 48
    Voiced 4, 49, 5, 22, 14, 8, 4, 4, 6, 3, 4, 4
    Again 3, 49
    Again 2, 49
    EndSpeech
.endproc

;; Says "CORRECT": speech address $213C.
.proc SayCorrect
    BeginSpeech
    Unvoiced 7, 14, 28, 7, 2
    Unvoiced 4, 15, 17, 8, 6
    Voiced 9, 35, 10, 24, 9, 10, 6, 5, 5, 4, 6, 6
    Again 14, 40
    Voiced 11, 40, 12, 28, 4, 10, 9, 4, 5, 4, 6, 3
    Again 10, 42
    Again 9, 44
    Again 10, 44
    Voiced 13, 42, 15, 18, 5, 11, 4, 7, 13, 4, 3, 3
    Again 13, 42
    Again 12, 43
    Again 11, 44
    Voiced 9, 45, 15, 23, 3, 10, 7, 10, 12, 4, 0, 4
    Again 9, 46
    Voiced 7, 48, 16, 24, 0, 10, 7, 8, 12, 2, 3, 1
    Again 4, 49
    Silence
    Silence
    Silence
    Silence
    Unvoiced 4, 24, 11, 7, 5
    Unvoiced 5, 26, 14, 8, 11
    Unvoiced 4, 22, 11, 11, 7
    Unvoiced 1, 15, 14, 9, 2
    EndSpeech
    .res 2
.endproc

;; Says "COURSE": speech address $2182.
.proc SayCourse
    BeginSpeech
    Unvoiced 5, 14, 28, 7, 2
    Again 5, 0
    Again 5, 0
    Voiced 9, 33, 9, 23, 10, 13, 2, 5, 7, 5, 6, 4
    Again 10, 33
    Again 10, 34
    Again 10, 34
    Voiced 12, 36, 10, 24, 9, 10, 6, 5, 5, 4, 6, 6
    Voiced 11, 39, 12, 28, 4, 10, 9, 4, 5, 4, 6, 3
    Again 11, 42
    Again 10, 44
    Again 9, 46
    Unvoiced 3, 28, 20, 7, 6
    Again 5, 0
    Unvoiced 6, 31, 18, 7, 7
    Again 6, 0
    Again 5, 0
    Unvoiced 4, 31, 20, 6, 2
    Unvoiced 1, 31, 27, 7, 1
    Unvoiced 1, 31, 26, 5, 3
    Unvoiced 1, 29, 13, 2, 6
    EndSpeech
    .res 2
.endproc

;; Says "CYAN": speech address $21C0.
.proc SayCyan
    BeginSpeech
    Unvoiced 6, 31, 13, 5, 6
    Again 5, 0
    Again 5, 0
    Again 6, 0
    Again 4, 0
    Voiced 9, 33, 12, 18, 9, 9, 7, 4, 12, 3, 3, 5
    Again 13, 35
    Again 13, 35
    Again 13, 35
    Voiced 13, 35, 16, 24, 8, 8, 7, 2, 12, 4, 3, 4
    Again 13, 35
    Again 13, 35
    Voiced 13, 37, 18, 23, 7, 5, 7, 2, 9, 5, 2, 7
    Again 14, 39
    Again 13, 42
    Again 13, 42
    Again 13, 44
    Voiced 12, 45, 14, 20, 8, 6, 5, 10, 7, 4, 2, 2
    Again 12, 46
    Again 10, 46
    Voiced 8, 48, 10, 17, 4, 7, 6, 3, 11, 4, 4, 3
    Again 6, 48
    Again 5, 48
    Voiced 4, 48, 10, 17, 5, 5, 7, 5, 9, 4, 5, 3
    Again 6, 48
    EndSpeech
.endproc

;; Says "D": speech address $2203.
.proc SayLetterD
    BeginSpeech
    Unvoiced 3, 8, 9, 6, 8
    Voiced 12, 38, 19, 15, 5, 3, 4, 9, 9, 7, 1, 3
    Voiced 12, 38, 19, 17, 4, 3, 4, 12, 10, 6, 0, 2
    Voiced 13, 38, 19, 12, 4, 4, 5, 13, 10, 6, 2, 2
    Voiced 12, 38, 20, 16, 4, 3, 4, 13, 10, 6, 2, 3
    Again 12, 39
    Voiced 12, 42, 23, 18, 5, 3, 0, 10, 11, 6, 1, 4
    Again 11, 42
    Again 11, 43
    Again 11, 45
    Again 10, 46
    Again 7, 48
    Voiced 7, 50, 22, 18, 5, 2, 1, 11, 11, 6, 0, 4
    Voiced 7, 47, 24, 17, 4, 1, 4, 12, 10, 5, 2, 4
    EndSpeech
.endproc

;; Says "DATA": speech address $223C.
.proc SayData
    BeginSpeech
    Voiced 3, 45, 1, 14, 12, 8, 8, 10, 8, 2, 2, 3
    Voiced 3, 45, 4, 10, 9, 9, 9, 9, 7, 3, 4, 0
    Voiced 12, 44, 25, 18, 10, 7, 3, 3, 7, 4, 4, 4
    Voiced 14, 39, 17, 18, 5, 6, 4, 8, 13, 6, 3, 5
    Again 14, 42
    Voiced 13, 39, 19, 24, 3, 4, 6, 7, 12, 5, 5, 4
    Again 13, 39
    Again 13, 39
    Unvoiced 6, 6, 12, 5, 9
    Unvoiced 7, 20, 15, 9, 3
    Voiced 11, 43, 17, 15, 7, 3, 6, 1, 9, 6, 3, 0
    Voiced 12, 44, 14, 19, 6, 9, 4, 8, 12, 4, 4, 4
    Again 12, 45
    Voiced 12, 47, 14, 15, 9, 10, 7, 7, 8, 7, 3, 5
    Voiced 10, 49, 14, 23, 8, 6, 5, 8, 11, 5, 2, 4
    Again 8, 50
    Again 7, 51
    Voiced 6, 49, 17, 14, 6, 8, 6, 0, 10, 3, 2, 3
    Voiced 3, 46, 16, 29, 10, 3, 5, 2, 7, 3, 4, 4
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "DECIDE": speech address $2294.
.proc SayDecide
    BeginSpeech
    Voiced 11, 42, 24, 6, 8, 5, 4, 4, 8, 4, 6, 3
    Voiced 13, 42, 20, 13, 8, 7, 4, 5, 4, 6, 6, 5
    Voiced 5, 42, 17, 17, 7, 8, 4, 4, 10, 6, 3, 5
    Unvoiced 6, 31, 17, 4, 5
    Again 8, 0
    Again 8, 0
    Unvoiced 8, 31, 18, 6, 5
    Again 8, 0
    Again 8, 0
    Again 5, 0
    Voiced 12, 33, 16, 14, 8, 11, 7, 2, 11, 4, 3, 3
    Voiced 12, 37, 14, 18, 11, 9, 6, 4, 9, 4, 3, 4
    Again 12, 38
    Again 12, 39
    Again 11, 40
    Voiced 11, 42, 14, 22, 9, 9, 4, 7, 11, 3, 2, 4
    Again 11, 42
    Voiced 10, 43, 15, 27, 8, 9, 2, 9, 10, 2, 3, 3
    Voiced 11, 45, 15, 27, 6, 9, 3, 8, 11, 2, 3, 4
    Voiced 11, 47, 15, 19, 7, 4, 8, 11, 8, 4, 0, 5
    Again 11, 47
    Again 10, 47
    Voiced 9, 47, 13, 19, 3, 7, 10, 9, 10, 4, 1, 4
    Voiced 9, 47, 14, 14, 7, 3, 6, 10, 7, 5, 2, 2
    Voiced 4, 47, 3, 16, 9, 7, 10, 10, 6, 2, 3, 3
    Voiced 4, 47, 3, 13, 10, 7, 10, 8, 9, 3, 3, 2
    EndSpeech
.endproc

;; Says "DEVICE": speech address $22FD.
.proc SayDevice
    BeginSpeech
    Silence
    Unvoiced 3, 4, 13, 7, 6
    Voiced 14, 42, 24, 15, 7, 9, 2, 6, 4, 5, 7, 6
    Voiced 14, 42, 20, 12, 7, 9, 2, 8, 5, 5, 6, 6
    Voiced 11, 44, 21, 12, 6, 10, 2, 8, 2, 3, 5, 6
    Again 9, 45
    Voiced 7, 45, 14, 11, 7, 8, 5, 3, 2, 4, 7, 4
    Voiced 14, 42, 16, 12, 12, 11, 4, 3, 7, 5, 5, 3
    Again 14, 38
    Again 14, 38
    Again 14, 37
    Voiced 14, 37, 19, 11, 12, 10, 10, 4, 2, 5, 4, 3
    Again 14, 38
    Voiced 14, 40, 18, 15, 12, 7, 7, 4, 6, 5, 3, 3
    Again 14, 45
    Voiced 12, 49, 17, 17, 6, 5, 9, 6, 12, 5, 1, 4
    Voiced 10, 48, 15, 18, 4, 10, 9, 9, 14, 4, 1, 2
    Voiced 8, 48, 14, 16, 6, 2, 11, 9, 11, 5, 1, 2
    Unvoiced 4, 11, 0, 11, 5
    Unvoiced 4, 31, 25, 3, 5
    Unvoiced 7, 31, 20, 7, 6
    Unvoiced 7, 31, 13, 4, 6
    Unvoiced 5, 31, 17, 4, 4
    Unvoiced 5, 31, 18, 3, 2
    Unvoiced 3, 31, 12, 3, 4
    Unvoiced 2, 30, 13, 3, 5
    EndSpeech
.endproc

;; Says "DID": speech address $2366.
.proc SayDid
    BeginSpeech
    Voiced 4, 46, 8, 6, 6, 10, 7, 9, 7, 3, 3, 2
    Voiced 9, 46, 24, 9, 6, 3, 5, 5, 3, 3, 4, 4
    Voiced 12, 39, 24, 16, 11, 6, 0, 9, 4, 6, 6, 5
    Voiced 13, 39, 21, 17, 10, 4, 0, 6, 6, 6, 5, 4
    Voiced 13, 37, 18, 19, 7, 1, 4, 10, 9, 7, 5, 3
    Voiced 13, 36, 18, 17, 7, 1, 5, 11, 9, 7, 3, 2
    Voiced 13, 37, 17, 17, 7, 3, 6, 10, 10, 7, 3, 3
    Voiced 12, 38, 17, 15, 7, 3, 5, 10, 9, 7, 4, 4
    Voiced 12, 42, 21, 12, 8, 6, 3, 10, 10, 6, 6, 5
    Voiced 11, 46, 22, 13, 8, 7, 2, 8, 6, 7, 5, 5
    Voiced 11, 47, 20, 14, 8, 6, 2, 8, 6, 7, 4, 5
    Again 10, 48
    Again 7, 47
    Silence
    Voiced 6, 47, 19, 6, 5, 4, 4, 6, 9, 3, 5, 4
    Voiced 7, 46, 20, 10, 7, 4, 4, 7, 8, 6, 6, 0
    Voiced 4, 49, 19, 21, 8, 6, 4, 1, 6, 6, 2, 5
    EndSpeech
    .res 2
.endproc

;; Says "DIFFERENT": speech address $23C4.
.proc SayDifferent
    BeginSpeech
    Voiced 3, 42, 22, 15, 8, 6, 3, 6, 4, 6, 7, 5
    Again 7, 42
    Again 14, 43
    Again 14, 40
    Voiced 13, 39, 18, 18, 7, 6, 4, 6, 9, 7, 5, 4
    Voiced 13, 37, 14, 21, 5, 6, 6, 9, 11, 5, 1, 4
    Voiced 8, 43, 24, 19, 10, 8, 5, 3, 1, 3, 4, 4
    Unvoiced 3, 16, 9, 5, 5
    Unvoiced 4, 10, 17, 6, 9
    Unvoiced 7, 19, 14, 10, 6
    Voiced 5, 35, 13, 25, 1, 10, 7, 9, 1, 4, 7, 4
    Again 11, 42
    Voiced 12, 43, 14, 25, 2, 8, 6, 12, 2, 3, 7, 6
    Voiced 12, 44, 15, 27, 3, 9, 5, 11, 1, 5, 6, 5
    Voiced 14, 45, 15, 21, 6, 9, 6, 7, 5, 5, 4, 7
    Voiced 14, 47, 16, 17, 11, 8, 2, 8, 6, 5, 5, 4
    Again 11, 47
    Voiced 8, 48, 10, 9, 5, 8, 9, 5, 10, 4, 1, 2
    Again 6, 48
    Voiced 5, 47, 13, 13, 4, 5, 9, 2, 7, 4, 5, 3
    Silence
    Unvoiced 5, 23, 12, 6, 6
    Unvoiced 6, 28, 5, 6, 6
    Unvoiced 4, 15, 8, 11, 1
    Unvoiced 2, 8, 17, 7, 6
    Silence
    Silence
    Silence
    EndSpeech
.endproc

;; Says "DISKETTE": speech address $242D.
.proc SayDiskette
    BeginSpeech
    Voiced 11, 47, 26, 13, 7, 5, 3, 3, 0, 3, 3, 5
    Voiced 14, 42, 18, 19, 8, 5, 3, 5, 10, 6, 4, 5
    Voiced 14, 42, 17, 17, 7, 3, 6, 10, 10, 7, 3, 3
    Voiced 11, 43, 21, 12, 8, 6, 3, 10, 10, 6, 6, 5
    Unvoiced 8, 31, 19, 7, 6
    Again 9, 0
    Unvoiced 9, 31, 17, 6, 6
    Unvoiced 6, 21, 3, 13, 5
    Silence
    Unvoiced 6, 21, 20, 6, 6
    Unvoiced 6, 22, 17, 5, 2
    Voiced 14, 35, 18, 18, 7, 2, 11, 6, 10, 6, 3, 4
    Again 14, 36
    Voiced 14, 37, 19, 18, 6, 10, 6, 5, 9, 6, 3, 5
    Again 14, 39
    Again 14, 42
    Voiced 13, 43, 17, 17, 6, 10, 7, 3, 13, 4, 3, 1
    Again 8, 45
    Silence
    Silence
    Silence
    Unvoiced 5, 17, 9, 7, 5
    Unvoiced 5, 28, 9, 6, 8
    Unvoiced 5, 24, 7, 6, 7
    Silence
    EndSpeech
.endproc

;; Says "DO": speech address $2480.
.proc SayDo
    BeginSpeech
    Voiced 7, 35, 18, 0, 3, 9, 10, 9, 9, 3, 3, 2
    Voiced 12, 40, 16, 17, 6, 5, 6, 9, 6, 7, 6, 3
    Voiced 14, 38, 20, 8, 6, 10, 2, 10, 6, 4, 6, 7
    Again 13, 36
    Again 13, 36
    Again 12, 37
    Again 12, 38
    Voiced 11, 40, 18, 5, 6, 11, 4, 9, 4, 4, 6, 7
    Again 11, 42
    Voiced 11, 44, 14, 8, 8, 9, 5, 7, 4, 4, 6, 7
    Again 10, 45
    Voiced 8, 47, 9, 12, 10, 9, 6, 7, 5, 5, 6, 6
    Again 7, 47
    Again 6, 47
    Again 5, 48
    EndSpeech
.endproc

;; Says "DOES": speech address $24B3.
.proc SayDoes
    BeginSpeech
    Voiced 11, 43, 18, 15, 7, 6, 5, 6, 4, 7, 5, 4
    Again 14, 39
    Voiced 13, 36, 12, 19, 7, 10, 7, 6, 12, 5, 2, 4
    Again 13, 37
    Again 12, 37
    Again 12, 37
    Voiced 13, 40, 15, 16, 9, 9, 7, 9, 6, 6, 4, 3
    Again 12, 42
    Again 12, 44
    Again 12, 44
    Again 11, 46
    Voiced 10, 46, 13, 15, 7, 8, 7, 7, 7, 7, 2, 4
    Again 9, 46
    Again 9, 46
    Voiced 7, 47, 11, 15, 7, 9, 7, 7, 8, 6, 1, 3
    Again 7, 47
    Unvoiced 3, 21, 0, 3, 7
    Again 5, 0
    Again 3, 0
    Again 2, 0
    EndSpeech
.endproc

;; Says "DOING": speech address $24EA.
.proc SayDoing
    BeginSpeech
    Voiced 11, 44, 18, 16, 6, 5, 5, 7, 3, 6, 7, 5
    Again 13, 36
    Voiced 12, 38, 15, 16, 6, 9, 6, 6, 5, 6, 7, 2
    Voiced 9, 36, 8, 23, 6, 7, 7, 7, 10, 6, 1, 0
    Again 8, 36
    Again 10, 37
    Voiced 8, 38, 8, 23, 6, 7, 5, 9, 9, 6, 2, 1
    Voiced 10, 40, 12, 20, 6, 7, 6, 7, 8, 7, 1, 3
    Voiced 11, 42, 22, 22, 10, 6, 1, 7, 3, 6, 6, 5
    Again 12, 44
    Again 13, 45
    Again 12, 46
    Voiced 11, 46, 21, 26, 9, 3, 1, 8, 7, 5, 5, 3
    Again 9, 47
    Again 6, 47
    Again 5, 47
    Voiced 4, 47, 13, 14, 1, 11, 8, 2, 10, 4, 3, 4
    Voiced 4, 46, 13, 14, 2, 11, 8, 2, 10, 4, 3, 3
    Voiced 3, 47, 9, 13, 5, 8, 10, 2, 9, 5, 4, 1
    Voiced 2, 47, 11, 10, 6, 5, 7, 4, 7, 3, 5, 4
    EndSpeech
    .res 2
.endproc

;; Says "DONE": speech address $253E.
.proc SayDone
    BeginSpeech
    Silence
    Voiced 3, 38, 6, 10, 8, 8, 9, 7, 8, 3, 3, 3
    Voiced 3, 42, 4, 10, 10, 10, 9, 6, 8, 4, 3, 3
    Voiced 9, 43, 17, 16, 6, 9, 6, 6, 8, 7, 4, 5
    Again 14, 42
    Again 14, 42
    Voiced 14, 42, 17, 15, 8, 10, 9, 5, 8, 4, 5, 3
    Again 14, 42
    Voiced 14, 42, 17, 14, 8, 11, 9, 4, 8, 4, 5, 3
    Voiced 14, 42, 16, 15, 8, 10, 7, 7, 8, 4, 4, 3
    Voiced 14, 43, 16, 16, 8, 10, 7, 7, 7, 4, 2, 5
    Voiced 13, 44, 15, 16, 8, 10, 7, 7, 7, 4, 3, 5
    Voiced 11, 45, 15, 16, 7, 8, 8, 6, 7, 4, 6, 4
    Voiced 8, 46, 16, 15, 0, 11, 6, 9, 8, 2, 5, 4
    Voiced 8, 46, 16, 15, 0, 11, 6, 9, 8, 2, 5, 3
    Voiced 5, 46, 14, 16, 0, 12, 6, 8, 9, 2, 5, 3
    Voiced 6, 49, 11, 13, 2, 12, 12, 5, 11, 2, 4, 0
    Again 5, 50
    Again 3, 50
    Again 2, 50
    EndSpeech
.endproc

;; Says "DOUBLE": speech address $2599.
.proc SayDouble
    BeginSpeech
    Voiced 13, 43, 20, 8, 7, 6, 9, 10, 6, 4, 5, 2
    Voiced 13, 43, 18, 15, 6, 9, 7, 6, 12, 6, 5, 5
    Voiced 14, 42, 12, 15, 7, 14, 12, 4, 4, 4, 5, 7
    Again 14, 42
    Again 14, 42
    Again 13, 42
    Voiced 4, 45, 4, 15, 11, 7, 5, 4, 8, 5, 5, 5
    Voiced 7, 44, 9, 15, 10, 14, 8, 4, 3, 4, 5, 3
    Again 11, 43
    Voiced 11, 44, 7, 22, 11, 14, 5, 3, 3, 5, 5, 3
    Again 10, 45
    Voiced 9, 46, 6, 26, 11, 12, 3, 2, 7, 4, 5, 3
    Again 8, 48
    Again 5, 48
    Again 1, 48
    EndSpeech
    .res 2
.endproc

;; Says "DOWN": speech address $25D3.
.proc SayDown
    BeginSpeech
    Voiced 7, 44, 18, 9, 8, 6, 7, 5, 9, 2, 4, 4
    Voiced 12, 45, 18, 15, 7, 6, 5, 6, 4, 7, 5, 4
    Voiced 13, 40, 15, 15, 12, 11, 6, 5, 8, 5, 3, 5
    Again 13, 40
    Again 13, 42
    Again 13, 42
    Again 13, 44
    Again 12, 45
    Voiced 11, 45, 12, 16, 11, 13, 5, 4, 6, 4, 5, 6
    Again 11, 46
    Again 11, 46
    Again 10, 47
    Voiced 8, 47, 16, 15, 0, 11, 6, 9, 8, 2, 5, 4
    Voiced 8, 48, 16, 15, 0, 11, 6, 9, 8, 2, 5, 3
    Again 8, 48
    Voiced 7, 49, 11, 13, 2, 12, 12, 5, 11, 2, 4, 0
    Again 6, 49
    Again 5, 49
    Again 3, 49
    Again 2, 50
    EndSpeech
.endproc

;; Says "DRAW": speech address $2612.
.proc SayDraw
    BeginSpeech
    Voiced 7, 40, 14, 23, 10, 5, 4, 9, 6, 2, 3, 5
    Voiced 11, 43, 24, 17, 9, 6, 7, 0, 2, 2, 2, 5
    Voiced 12, 42, 16, 15, 9, 5, 3, 7, 7, 3, 4, 5
    Voiced 12, 42, 12, 20, 5, 7, 7, 9, 0, 4, 4, 7
    Voiced 13, 42, 12, 15, 7, 14, 5, 7, 3, 5, 5, 5
    Again 14, 42
    Voiced 13, 42, 12, 15, 9, 15, 9, 2, 6, 4, 5, 7
    Again 13, 42
    Again 13, 42
    Again 13, 42
    Again 12, 43
    Again 12, 44
    Voiced 11, 45, 10, 20, 11, 13, 5, 3, 7, 3, 6, 5
    Voiced 9, 46, 9, 24, 10, 12, 3, 6, 6, 3, 6, 0
    Voiced 8, 46, 8, 27, 10, 9, 7, 0, 9, 3, 4, 5
    Voiced 8, 45, 9, 27, 9, 7, 6, 3, 9, 4, 1, 6
    Voiced 7, 46, 10, 15, 7, 10, 4, 6, 6, 2, 2, 3
    Voiced 5, 46, 15, 14, 6, 9, 6, 0, 8, 2, 3, 4
    EndSpeech
    .res 2
.endproc

;; Says "DRAWING": speech address $2668.
.proc SayDrawing
    BeginSpeech
    Voiced 6, 46, 16, 15, 9, 5, 3, 7, 7, 3, 4, 5
    Voiced 7, 46, 12, 20, 5, 7, 7, 9, 0, 4, 4, 7
    Voiced 11, 43, 12, 15, 7, 14, 5, 7, 3, 5, 5, 5
    Again 12, 43
    Voiced 11, 42, 14, 9, 13, 13, 7, 6, 1, 4, 6, 7
    Again 12, 40
    Again 12, 39
    Again 12, 38
    Again 12, 38
    Again 11, 39
    Again 11, 40
    Voiced 12, 42, 13, 14, 12, 10, 6, 4, 4, 5, 5, 5
    Voiced 13, 44, 16, 16, 11, 10, 6, 5, 3, 4, 5, 5
    Voiced 14, 46, 20, 16, 11, 9, 4, 7, 3, 4, 6, 5
    Voiced 14, 46, 22, 18, 12, 9, 2, 6, 2, 4, 6, 5
    Again 14, 47
    Again 13, 48
    Voiced 10, 48, 25, 16, 5, 5, 0, 11, 10, 5, 5, 3
    Voiced 5, 48, 11, 14, 2, 12, 10, 5, 11, 3, 2, 1
    Again 5, 48
    Again 5, 48
    Voiced 4, 48, 11, 14, 2, 13, 9, 5, 8, 3, 2, 0
    Voiced 5, 48, 11, 14, 6, 3, 11, 8, 7, 3, 4, 3
    Voiced 5, 48, 13, 10, 7, 2, 10, 11, 2, 4, 2, 1
    Again 4, 49
    EndSpeech
.endproc

;; Says "E": speech address $26CB.
.proc SayLetterE
    BeginSpeech
    Voiced 8, 34, 20, 16, 3, 2, 5, 13, 11, 5, 2, 3
    Again 10, 37
    Again 11, 37
    Again 12, 38
    Again 13, 38
    Again 13, 39
    Again 13, 39
    Again 13, 39
    Voiced 12, 40, 21, 20, 4, 2, 1, 11, 10, 6, 4, 4
    Again 12, 42
    Again 11, 42
    Again 10, 42
    Unvoiced 3, 6, 13, 4, 15
    Voiced 6, 43, 14, 8, 6, 6, 7, 14, 7, 5, 3, 1
    EndSpeech
.endproc

;; Says "EACH": speech address $26F0.
.proc SayEach
    BeginSpeech
    Voiced 13, 40, 23, 17, 7, 3, 0, 9, 11, 7, 4, 4
    Voiced 12, 40, 24, 18, 6, 3, 0, 10, 12, 6, 3, 4
    Again 13, 40
    Again 13, 40
    Again 12, 42
    Voiced 11, 44, 24, 22, 6, 4, 0, 8, 10, 7, 3, 4
    Again 7, 46
    Again 1, 46
    Silence
    Silence
    Unvoiced 2, 25, 17, 3, 5
    Unvoiced 5, 27, 27, 9, 8
    Again 6, 0
    Unvoiced 5, 28, 28, 11, 9
    Unvoiced 4, 26, 25, 6, 9
    Unvoiced 5, 23, 13, 6, 6
    Silence
    Unvoiced 1, 15, 24, 2, 6
    EndSpeech
.endproc

;; Says "EIGHTY": speech address $2723.
.proc SayEighty
    BeginSpeech
    Silence
    Unvoiced 4, 13, 9, 6, 8
    Voiced 14, 40, 22, 18, 9, 3, 3, 10, 8, 6, 5, 4
    Voiced 14, 38, 21, 18, 6, 3, 5, 11, 11, 6, 5, 4
    Voiced 13, 36, 22, 19, 4, 2, 4, 12, 11, 5, 5, 2
    Again 14, 35
    Again 12, 36
    Again 4, 43
    Unvoiced 5, 8, 2, 8, 10
    Voiced 8, 40, 23, 20, 7, 2, 0, 9, 10, 6, 4, 5
    Again 12, 42
    Again 13, 43
    Voiced 12, 46, 23, 22, 6, 3, 0, 9, 11, 6, 4, 5
    Again 9, 48
    Again 7, 50
    Again 5, 50
    Again 3, 52
    EndSpeech
    .res 2
.endproc

;; Says "ELEVEN": speech address $2759.
.proc SayEleven
    BeginSpeech
    Voiced 14, 43, 24, 16, 6, 7, 1, 8, 6, 6, 5, 5
    Again 14, 43
    Voiced 14, 43, 18, 22, 9, 6, 1, 6, 8, 5, 5, 4
    Voiced 13, 44, 17, 16, 8, 6, 3, 2, 9, 4, 5, 6
    Again 13, 43
    Voiced 13, 43, 15, 11, 10, 9, 3, 7, 13, 4, 3, 5
    Voiced 14, 42, 16, 23, 9, 5, 7, 6, 10, 4, 3, 5
    Again 14, 40
    Again 14, 39
    Again 14, 39
    Voiced 13, 39, 15, 18, 10, 4, 7, 7, 7, 5, 3, 6
    Voiced 7, 45, 13, 17, 11, 4, 7, 8, 3, 5, 4, 3
    Again 9, 45
    Again 13, 45
    Again 12, 47
    Voiced 10, 48, 14, 20, 9, 4, 10, 4, 5, 5, 4, 2
    Voiced 7, 49, 13, 17, 5, 7, 5, 2, 4, 5, 4, 5
    Voiced 7, 50, 12, 16, 3, 6, 7, 3, 9, 4, 4, 4
    Voiced 5, 51, 12, 16, 4, 6, 8, 1, 10, 4, 4, 2
    Voiced 4, 50, 13, 17, 4, 6, 6, 4, 9, 4, 4, 3
    Voiced 4, 50, 10, 16, 6, 5, 8, 4, 8, 4, 5, 3
    EndSpeech
.endproc

;; Says "ELSE": speech address $27B6.
.proc SayElse
    BeginSpeech
    Voiced 8, 38, 18, 20, 6, 7, 6, 5, 9, 6, 2, 3
    Voiced 10, 38, 15, 19, 7, 7, 8, 5, 11, 6, 4, 5
    Again 14, 40
    Again 14, 42
    Again 14, 42
    Voiced 12, 42, 11, 18, 13, 8, 8, 5, 7, 6, 3, 6
    Voiced 11, 42, 10, 15, 15, 12, 5, 7, 3, 4, 5, 4
    Again 10, 44
    Again 10, 45
    Voiced 7, 46, 8, 16, 11, 8, 13, 0, 2, 5, 3, 4
    Voiced 5, 47, 21, 12, 8, 2, 7, 4, 4, 3, 3, 3
    Unvoiced 5, 29, 9, 10, 3
    Again 6, 0
    Unvoiced 7, 23, 0, 6, 4
    Again 5, 0
    Unvoiced 3, 28, 3, 5, 6
    Unvoiced 3, 31, 9, 6, 9
    EndSpeech
.endproc

;; Says "END": speech address $27F5.
.proc SayEnd
    BeginSpeech
    Voiced 12, 40, 19, 22, 5, 6, 4, 7, 9, 4, 3, 3
    Voiced 14, 40, 20, 22, 9, 6, 4, 5, 7, 6, 5, 5
    Again 14, 39
    Voiced 14, 38, 19, 22, 9, 6, 5, 5, 9, 6, 3, 5
    Voiced 14, 38, 20, 20, 10, 5, 4, 10, 10, 6, 3, 5
    Voiced 14, 38, 20, 19, 10, 5, 5, 10, 12, 6, 3, 4
    Voiced 14, 39, 20, 17, 10, 5, 4, 6, 6, 6, 3, 3
    Voiced 14, 42, 19, 18, 10, 3, 5, 6, 6, 6, 2, 4
    Voiced 14, 43, 18, 20, 9, 6, 4, 5, 5, 6, 3, 4
    Voiced 13, 44, 17, 19, 10, 6, 2, 6, 6, 6, 3, 2
    Voiced 12, 46, 18, 15, 10, 10, 1, 7, 4, 6, 3, 3
    Voiced 8, 47, 11, 16, 5, 6, 5, 6, 7, 5, 3, 3
    Voiced 7, 47, 10, 16, 3, 10, 4, 6, 12, 3, 4, 0
    Voiced 7, 47, 9, 16, 3, 10, 4, 7, 11, 4, 3, 2
    Voiced 6, 47, 9, 14, 2, 11, 6, 5, 12, 4, 3, 2
    Voiced 5, 48, 11, 13, 1, 13, 6, 6, 12, 4, 2, 2
    Again 4, 49
    Again 3, 50
    Voiced 8, 50, 20, 10, 7, 4, 4, 7, 8, 6, 6, 0
    Again 5, 49
    Voiced 4, 48, 18, 17, 9, 5, 7, 5, 9, 5, 3, 2
    EndSpeech
.endproc

;; Says "ENDS": speech address $2866.
.proc SayEnds
    BeginSpeech
    Voiced 14, 42, 19, 19, 9, 4, 6, 6, 7, 5, 3, 3
    Voiced 14, 42, 19, 21, 8, 6, 6, 4, 8, 5, 3, 4
    Voiced 14, 42, 19, 21, 9, 7, 5, 4, 9, 5, 3, 5
    Again 14, 42
    Again 14, 42
    Voiced 14, 42, 17, 23, 7, 7, 4, 6, 10, 4, 2, 5
    Again 14, 42
    Again 14, 44
    Again 13, 46
    Voiced 11, 46, 13, 19, 6, 5, 6, 4, 9, 5, 2, 3
    Voiced 8, 47, 14, 11, 0, 12, 10, 11, 5, 1, 3, 5
    Again 8, 47
    Again 8, 48
    Again 7, 49
    Again 6, 50
    Voiced 7, 46, 7, 12, 4, 15, 10, 5, 7, 1, 4, 4
    Again 7, 46
    Unvoiced 2, 3, 9, 10, 8
    Unvoiced 4, 25, 9, 8, 8
    Again 4, 0
    Again 4, 0
    Again 3, 0
    Again 2, 0
    EndSpeech
.endproc

;; Says "ENTER": speech address $28AD.
.proc SayEnter
    BeginSpeech
    Voiced 14, 40, 20, 19, 8, 6, 5, 8, 5, 7, 3, 4
    Voiced 14, 40, 20, 20, 9, 6, 4, 6, 5, 7, 4, 4
    Voiced 14, 39, 20, 22, 5, 7, 6, 3, 7, 5, 4, 4
    Again 14, 38
    Voiced 9, 39, 6, 15, 7, 11, 8, 5, 14, 3, 1, 2
    Again 9, 40
    Unvoiced 7, 20, 16, 7, 7
    Unvoiced 7, 22, 7, 4, 7
    Voiced 12, 40, 15, 25, 4, 5, 7, 7, 3, 6, 5, 5
    Again 12, 45
    Again 11, 47
    Voiced 8, 49, 12, 23, 0, 10, 10, 8, 6, 6, 4, 2
    Voiced 6, 50, 12, 23, 3, 5, 11, 7, 8, 4, 3, 3
    Voiced 5, 50, 11, 18, 3, 6, 12, 7, 7, 2, 4, 3
    EndSpeech
    .res 2
.endproc

;; Says "ERROR": speech address $28EF.
.proc SayError
    BeginSpeech
    Voiced 13, 39, 21, 18, 6, 7, 2, 7, 7, 6, 4, 5
    Voiced 14, 39, 22, 19, 9, 6, 2, 7, 7, 6, 5, 6
    Voiced 14, 39, 17, 21, 6, 5, 5, 9, 8, 5, 6, 5
    Again 14, 38
    Voiced 11, 37, 13, 24, 3, 7, 11, 9, 2, 6, 5, 2
    Again 11, 38
    Again 11, 39
    Voiced 11, 42, 14, 27, 6, 4, 7, 11, 1, 6, 6, 5
    Again 11, 42
    Again 11, 43
    Again 11, 46
    Again 11, 47
    Again 10, 48
    Again 11, 48
    Voiced 11, 49, 13, 22, 7, 4, 5, 15, 2, 6, 6, 5
    Voiced 7, 50, 14, 25, 5, 5, 8, 12, 2, 6, 6, 4
    Voiced 6, 51, 14, 26, 1, 9, 11, 5, 6, 4, 5, 2
    Voiced 7, 52, 14, 21, 6, 6, 6, 3, 12, 2, 4, 4
    EndSpeech
    .res 2
.endproc

;; Says "EXACTLY": speech address $2937.
.proc SayExactly
    BeginSpeech
    Voiced 14, 42, 20, 21, 9, 5, 3, 8, 7, 6, 5, 5
    Again 14, 43
    Again 13, 44
    Voiced 12, 44, 19, 22, 6, 2, 5, 10, 7, 6, 5, 4
    Again 9, 43
    Again 8, 44
    Voiced 11, 44, 17, 17, 4, 0, 7, 11, 6, 5, 4, 2
    Unvoiced 8, 23, 0, 1, 5
    Unvoiced 7, 23, 0, 1, 5
    Voiced 12, 40, 25, 7, 8, 7, 5, 4, 8, 3, 6, 4
    Voiced 14, 39, 17, 27, 8, 8, 6, 2, 12, 3, 4, 4
    Again 14, 39
    Again 14, 39
    Again 14, 39
    Again 14, 38
    Voiced 13, 39, 19, 27, 4, 8, 4, 8, 11, 3, 3, 2
    Unvoiced 1, 3, 17, 6, 6
    Silence
    Silence
    Unvoiced 2, 15, 9, 5, 3
    Unvoiced 8, 18, 17, 5, 7
    Again 6, 0
    Voiced 10, 40, 9, 20, 9, 7, 6, 6, 6, 6, 4, 4
    Again 11, 42
    Voiced 12, 47, 16, 22, 6, 6, 4, 5, 10, 7, 2, 5
    Again 10, 48
    Voiced 8, 48, 16, 18, 0, 11, 9, 10, 14, 4, 2, 7
    Voiced 8, 49, 11, 13, 7, 8, 13, 12, 6, 3, 1, 2
    Voiced 6, 49, 12, 14, 4, 10, 14, 9, 6, 2, 1, 2
    Silence
    EndSpeech
.endproc

;; Says "F": speech address $299F.
.proc SayLetterF
    BeginSpeech
    Voiced 13, 38, 17, 20, 8, 10, 4, 6, 11, 4, 4, 3
    Again 13, 38
    Again 14, 39
    Again 14, 40
    Again 14, 42
    Again 14, 42
    Again 14, 43
    Voiced 13, 45, 15, 17, 8, 8, 3, 7, 8, 6, 2, 2
    Again 13, 46
    Again 11, 49
    Unvoiced 7, 17, 13, 6, 4
    Again 7, 0
    Again 6, 0
    Again 5, 0
    Again 5, 0
    Again 2, 0
    EndSpeech
.endproc

;; Says "FIFTEEN": speech address $29C2.
.proc SayFifteen
    BeginSpeech
    Unvoiced 5, 23, 12, 8, 5
    Again 6, 0
    Voiced 14, 33, 20, 18, 8, 4, 3, 6, 6, 7, 5, 4
    Again 14, 36
    Again 14, 37
    Again 10, 38
    Again 8, 39
    Unvoiced 6, 20, 10, 8, 1
    Unvoiced 5, 20, 9, 7, 8
    Again 6, 0
    Unvoiced 1, 2, 13, 10, 8
    Silence
    Silence
    Unvoiced 5, 8, 12, 6, 7
    Voiced 12, 35, 23, 17, 7, 3, 0, 9, 11, 7, 4, 4
    Voiced 13, 36, 24, 18, 6, 3, 0, 10, 12, 6, 3, 4
    Again 12, 37
    Again 12, 38
    Again 11, 39
    Voiced 11, 42, 24, 22, 6, 4, 0, 8, 10, 7, 3, 4
    Again 11, 43
    Again 11, 45
    Voiced 8, 46, 19, 11, 3, 4, 10, 12, 9, 4, 0, 1
    Again 7, 47
    Voiced 6, 47, 5, 14, 8, 10, 9, 8, 8, 3, 3, 2
    Again 6, 48
    Again 6, 48
    Again 5, 48
    Voiced 4, 48, 7, 11, 6, 8, 11, 4, 9, 3, 3, 2
    Voiced 3, 48, 8, 10, 5, 10, 13, 4, 8, 3, 4, 2
    EndSpeech
.endproc

;; Says "FIFTY": speech address $2A1D.
.proc SayFifty
    BeginSpeech
    Unvoiced 3, 21, 16, 12, 5
    Again 4, 0
    Again 5, 0
    Again 7, 0
    Voiced 13, 35, 19, 20, 8, 6, 3, 4, 6, 7, 4, 6
    Again 14, 36
    Voiced 13, 36, 18, 20, 6, 6, 3, 5, 9, 6, 1, 4
    Voiced 12, 37, 13, 14, 6, 6, 10, 8, 13, 4, 2, 0
    Again 9, 39
    Unvoiced 5, 25, 19, 7, 5
    Again 5, 0
    Again 4, 0
    Again 3, 0
    Silence
    Silence
    Unvoiced 5, 23, 5, 9, 6
    Unvoiced 5, 23, 18, 9, 4
    Voiced 9, 33, 22, 16, 6, 4, 2, 8, 12, 7, 5, 4
    Again 12, 40
    Again 11, 43
    Voiced 8, 46, 21, 15, 4, 3, 4, 9, 8, 7, 6, 4
    Again 7, 47
    Again 6, 48
    Again 6, 51
    Again 5, 49
    EndSpeech
.endproc

;; Says "FIGURE": speech address $2A60.
.proc SayFigure
    BeginSpeech
    Unvoiced 3, 13, 7, 8, 7
    Unvoiced 3, 19, 11, 7, 6
    Unvoiced 5, 21, 13, 6, 6
    Again 6, 0
    Voiced 14, 33, 16, 16, 7, 5, 5, 9, 9, 5, 3, 6
    Voiced 14, 35, 21, 17, 9, 6, 3, 4, 5, 6, 5, 4
    Voiced 14, 34, 22, 19, 6, 4, 3, 11, 7, 7, 5, 5
    Voiced 11, 35, 21, 21, 7, 0, 3, 11, 7, 6, 4, 5
    Voiced 5, 36, 11, 9, 6, 8, 1, 10, 4, 3, 4, 4
    Voiced 3, 38, 4, 14, 10, 9, 9, 6, 7, 3, 3, 4
    Voiced 4, 40, 7, 7, 10, 9, 7, 9, 6, 3, 3, 3
    Voiced 10, 42, 26, 22, 6, 2, 7, 2, 6, 2, 4, 4
    Voiced 11, 42, 24, 15, 4, 5, 1, 6, 10, 5, 7, 4
    Voiced 13, 43, 21, 16, 7, 3, 0, 8, 7, 6, 7, 5
    Voiced 13, 44, 19, 18, 9, 4, 0, 7, 10, 5, 6, 6
    Voiced 13, 45, 17, 19, 9, 6, 1, 8, 7, 4, 5, 7
    Voiced 14, 47, 17, 23, 9, 6, 3, 8, 3, 3, 6, 7
    Voiced 11, 47, 14, 17, 9, 2, 3, 11, 9, 4, 4, 7
    Voiced 7, 49, 13, 23, 4, 4, 9, 10, 5, 4, 6, 7
    Voiced 6, 48, 14, 20, 2, 6, 9, 7, 6, 4, 4, 4
    Voiced 6, 49, 16, 22, 8, 4, 2, 5, 5, 3, 5, 2
    EndSpeech
.endproc

;; Says "FIND": speech address $2AD7.
.proc SayFind
    BeginSpeech
    Unvoiced 3, 12, 13, 4, 7
    Unvoiced 5, 17, 12, 5, 5
    Again 6, 0
    Again 6, 0
    Voiced 14, 36, 13, 16, 8, 13, 7, 3, 9, 4, 4, 4
    Voiced 14, 39, 13, 22, 11, 8, 6, 4, 10, 4, 5, 4
    Again 13, 40
    Again 13, 42
    Again 13, 42
    Again 13, 42
    Voiced 13, 43, 17, 24, 7, 10, 4, 6, 8, 4, 4, 4
    Again 13, 44
    Again 12, 45
    Voiced 10, 45, 19, 22, 5, 4, 7, 7, 9, 6, 2, 4
    Again 10, 45
    Again 10, 46
    Voiced 8, 46, 6, 14, 6, 9, 8, 4, 11, 4, 3, 0
    Again 7, 47
    Again 7, 48
    Again 6, 48
    Voiced 11, 50, 14, 14, 6, 5, 6, 7, 9, 6, 2, 3
    Again 10, 48
    Voiced 9, 46, 17, 19, 7, 6, 4, 0, 6, 5, 2, 3
    EndSpeech
.endproc

;; Says "FINE": speech address $2B1E.
.proc SayFine
    BeginSpeech
    Unvoiced 3, 12, 13, 4, 7
    Unvoiced 6, 17, 12, 5, 5
    Again 8, 0
    Again 8, 0
    Voiced 13, 33, 13, 16, 8, 13, 7, 3, 9, 4, 4, 4
    Voiced 14, 38, 13, 22, 11, 8, 6, 4, 10, 4, 5, 4
    Again 14, 38
    Again 14, 38
    Again 14, 39
    Again 14, 40
    Voiced 14, 42, 17, 24, 7, 10, 4, 6, 8, 4, 4, 4
    Again 14, 44
    Again 14, 45
    Voiced 14, 46, 19, 22, 5, 4, 7, 7, 9, 6, 2, 4
    Again 13, 46
    Again 13, 47
    Voiced 8, 47, 6, 14, 6, 9, 8, 4, 11, 4, 3, 0
    Again 8, 47
    Again 7, 47
    Again 7, 47
    Again 6, 48
    Again 5, 48
    Again 3, 48
    EndSpeech
.endproc

;; Says "FINISH": speech address $2B5B.
.proc SayFinish
    BeginSpeech
    Unvoiced 4, 18, 10, 7, 5
    Again 5, 0
    Again 6, 0
    Again 7, 0
    Voiced 14, 37, 17, 18, 6, 6, 3, 10, 8, 6, 4, 4
    Voiced 14, 38, 19, 19, 8, 7, 2, 8, 6, 5, 5, 5
    Again 14, 38
    Again 14, 40
    Voiced 9, 42, 17, 14, 0, 8, 8, 1, 9, 5, 4, 4
    Again 11, 42
    Again 12, 44
    Voiced 12, 45, 20, 13, 7, 2, 4, 6, 8, 5, 5, 0
    Again 12, 46
    Voiced 11, 46, 18, 11, 3, 6, 10, 9, 10, 5, 2, 1
    Unvoiced 7, 27, 23, 12, 8
    Again 7, 0
    Again 7, 0
    Again 6, 0
    Again 4, 0
    Again 2, 0
    EndSpeech
.endproc

;; Says "FINISHED": speech address $2B94.
.proc SayFinished
    BeginSpeech
    Unvoiced 4, 20, 10, 7, 2
    Again 5, 0
    Again 6, 0
    Again 6, 0
    Voiced 14, 35, 19, 18, 8, 4, 6, 7, 8, 5, 5, 5
    Again 14, 36
    Again 14, 37
    Voiced 11, 38, 20, 21, 7, 4, 2, 3, 7, 5, 3, 6
    Voiced 13, 40, 20, 20, 7, 3, 7, 5, 4, 7, 2, 3
    Voiced 14, 43, 21, 16, 5, 2, 5, 6, 10, 6, 3, 1
    Again 13, 44
    Again 12, 45
    Voiced 10, 46, 18, 6, 6, 4, 10, 11, 9, 4, 1, 1
    Unvoiced 6, 30, 28, 10, 7
    Again 8, 0
    Again 8, 0
    Again 8, 0
    Again 4, 0
    Silence
    Silence
    Silence
    Unvoiced 5, 24, 13, 7, 6
    Unvoiced 6, 11, 15, 6, 8
    Unvoiced 2, 15, 10, 7, 5
    EndSpeech
.endproc

;; Says "FIRST": speech address $2BD7.
.proc SayFirst
    BeginSpeech
    Unvoiced 1, 16, 11, 6, 4
    Again 1, 0
    Again 1, 0
    Again 3, 0
    Again 7, 0
    Voiced 8, 34, 12, 24, 6, 5, 10, 10, 2, 4, 6, 6
    Again 13, 39
    Again 13, 39
    Again 13, 39
    Again 12, 40
    Voiced 12, 43, 14, 23, 9, 2, 5, 11, 6, 3, 5, 7
    Voiced 11, 45, 15, 24, 6, 4, 4, 10, 6, 3, 5, 7
    Again 10, 47
    Again 10, 48
    Unvoiced 6, 30, 20, 6, 3
    Unvoiced 6, 30, 15, 4, 3
    Again 5, 0
    Unvoiced 2, 31, 27, 7, 1
    Unvoiced 1, 11, 6, 10, 9
    Silence
    Silence
    Unvoiced 5, 22, 16, 6, 7
    Unvoiced 6, 27, 13, 4, 7
    EndSpeech
.endproc

;; Says "FIT": speech address $2C14.
.proc SayFit
    BeginSpeech
    Unvoiced 2, 17, 14, 8, 6
    Again 4, 0
    Again 5, 0
    Again 5, 0
    Again 7, 0
    Voiced 12, 35, 18, 16, 7, 5, 5, 10, 9, 6, 5, 4
    Again 14, 36
    Again 14, 37
    Voiced 14, 39, 17, 16, 8, 9, 5, 5, 8, 6, 7, 4
    Again 13, 42
    Again 11, 44
    Again 7, 45
    Again 5, 47
    Silence
    Silence
    Silence
    Unvoiced 5, 21, 10, 7, 4
    Unvoiced 4, 22, 13, 11, 4
    EndSpeech
    .res 2
.endproc

;; Says "FORTY": speech address $2C3E.
.proc SayForty
    BeginSpeech
    Unvoiced 1, 18, 6, 5, 6
    Again 2, 0
    Unvoiced 5, 20, 15, 7, 7
    Voiced 4, 33, 8, 16, 12, 14, 9, 0, 2, 5, 5, 7
    Again 10, 36
    Voiced 11, 37, 7, 20, 12, 12, 6, 1, 5, 5, 5, 6
    Again 11, 37
    Voiced 12, 38, 10, 20, 7, 8, 6, 10, 3, 5, 7, 3
    Again 11, 39
    Unvoiced 2, 11, 18, 3, 4
    Unvoiced 7, 19, 17, 9, 5
    Voiced 9, 36, 20, 17, 8, 4, 2, 7, 12, 7, 5, 5
    Again 11, 40
    Voiced 12, 44, 22, 17, 7, 3, 1, 8, 8, 7, 5, 4
    Again 9, 45
    Again 7, 46
    Voiced 7, 46, 22, 13, 7, 4, 3, 8, 8, 5, 5, 3
    Again 6, 48
    Again 4, 49
    EndSpeech
.endproc

;; Says "FOURTEEN": speech address $2C7F.
.proc SayFourteen
    BeginSpeech
    Silence
    Silence
    Unvoiced 2, 15, 9, 6, 5
    Unvoiced 5, 18, 10, 7, 6
    Voiced 8, 37, 6, 19, 10, 11, 7, 8, 6, 2, 3, 7
    Voiced 11, 37, 8, 17, 10, 15, 3, 3, 3, 4, 6, 3
    Voiced 9, 38, 6, 24, 10, 14, 2, 8, 5, 5, 6, 3
    Voiced 10, 38, 7, 26, 8, 9, 5, 7, 5, 5, 7, 5
    Voiced 12, 39, 12, 18, 7, 6, 6, 12, 5, 3, 5, 7
    Unvoiced 5, 5, 16, 4, 11
    Silence
    Unvoiced 2, 21, 5, 2, 7
    Silence
    Silence
    Silence
    Unvoiced 7, 20, 15, 6, 3
    Again 6, 0
    Unvoiced 4, 20, 14, 2, 5
    Voiced 10, 32, 20, 11, 4, 4, 7, 11, 9, 5, 1, 2
    Voiced 12, 36, 22, 11, 4, 2, 4, 9, 10, 5, 2, 3
    Voiced 12, 38, 24, 11, 4, 2, 3, 9, 9, 5, 2, 3
    Voiced 11, 39, 24, 11, 4, 3, 3, 10, 10, 5, 2, 3
    Voiced 10, 40, 23, 7, 2, 3, 5, 12, 9, 4, 2, 3
    Voiced 10, 43, 20, 7, 2, 2, 8, 12, 8, 3, 1, 4
    Voiced 9, 44, 21, 7, 2, 4, 7, 14, 8, 3, 1, 3
    Voiced 9, 45, 22, 11, 3, 4, 7, 13, 8, 3, 1, 4
    Voiced 9, 46, 19, 11, 3, 4, 10, 12, 9, 4, 0, 1
    Voiced 8, 46, 17, 11, 5, 3, 7, 14, 7, 4, 1, 3
    Voiced 4, 47, 6, 11, 5, 11, 11, 5, 8, 3, 1, 3
    Voiced 4, 47, 4, 11, 5, 10, 9, 4, 11, 2, 3, 3
    Voiced 4, 47, 6, 11, 5, 12, 10, 4, 10, 3, 1, 2
    Voiced 4, 46, 7, 11, 5, 12, 12, 4, 8, 4, 2, 2
    Voiced 4, 46, 9, 11, 5, 11, 13, 5, 8, 3, 4, 3
    EndSpeech
    .res 2
.endproc

;; Says "FOURTH": speech address $2D19.
.proc SayFourth
    BeginSpeech
    Unvoiced 1, 11, 8, 8, 4
    Unvoiced 2, 17, 9, 6, 3
    Unvoiced 4, 22, 11, 6, 2
    Unvoiced 6, 21, 16, 10, 7
    Unvoiced 2, 3, 29, 10, 7
    Voiced 10, 37, 9, 14, 10, 12, 8, 0, 0, 4, 4, 6
    Again 11, 37
    Voiced 8, 37, 5, 27, 13, 9, 3, 0, 8, 5, 2, 5
    Voiced 8, 38, 5, 27, 11, 13, 3, 0, 6, 5, 5, 7
    Voiced 9, 39, 6, 26, 10, 12, 5, 1, 6, 4, 6, 6
    Voiced 11, 42, 7, 24, 9, 11, 7, 4, 5, 4, 6, 7
    Voiced 11, 43, 11, 22, 6, 10, 12, 5, 3, 5, 6, 7
    Voiced 10, 45, 12, 21, 3, 12, 8, 9, 4, 5, 5, 5
    Voiced 9, 46, 11, 18, 5, 10, 6, 9, 9, 4, 3, 3
    Unvoiced 2, 9, 7, 6, 2
    Again 1, 0
    Unvoiced 1, 15, 7, 7, 5
    Unvoiced 1, 15, 6, 7, 6
    Unvoiced 4, 19, 9, 6, 2
    Unvoiced 3, 10, 16, 5, 5
    Again 1, 0
    EndSpeech
.endproc

;; Says "FROM": speech address $2D74.
.proc SayFrom
    BeginSpeech
    Silence
    Unvoiced 1, 17, 9, 5, 4
    Unvoiced 2, 21, 15, 7, 1
    Unvoiced 7, 18, 16, 9, 7
    Voiced 10, 37, 10, 26, 3, 9, 9, 8, 2, 4, 6, 5
    Voiced 12, 38, 11, 24, 5, 10, 7, 8, 1, 5, 6, 2
    Voiced 13, 38, 12, 16, 12, 12, 3, 5, 9, 4, 2, 4
    Again 13, 39
    Again 13, 39
    Voiced 12, 40, 14, 14, 11, 14, 3, 4, 9, 5, 1, 3
    Again 12, 42
    Again 12, 44
    Again 12, 45
    Voiced 10, 46, 15, 12, 5, 8, 6, 1, 5, 3, 5, 7
    Again 8, 46
    Voiced 7, 47, 13, 11, 4, 10, 6, 1, 6, 4, 4, 7
    Again 7, 47
    Again 7, 47
    Voiced 6, 47, 13, 11, 3, 11, 5, 0, 7, 3, 5, 6
    Again 7, 47
    Again 7, 47
    EndSpeech
    .res 2
.endproc

;; Says "FRONT": speech address $2DBC.
.proc SayFront
    BeginSpeech
    Unvoiced 6, 21, 16, 9, 4
    Again 7, 0
    Again 8, 0
    Again 8, 0
    Voiced 10, 37, 11, 26, 4, 9, 7, 10, 1, 3, 6, 5
    Again 10, 38
    Again 11, 39
    Voiced 14, 42, 15, 15, 10, 11, 8, 2, 7, 4, 5, 7
    Again 13, 43
    Again 13, 44
    Voiced 11, 47, 15, 18, 0, 11, 7, 4, 11, 2, 5, 4
    Again 8, 48
    Again 6, 47
    Voiced 7, 47, 18, 13, 9, 6, 6, 5, 4, 2, 3, 0
    Silence
    Unvoiced 3, 22, 10, 11, 3
    Again 6, 0
    EndSpeech
.endproc

;; Says "G": speech address $2DEB.
.proc SayLetterG
    BeginSpeech
    Voiced 5, 43, 29, 26, 10, 1, 3, 0, 6, 2, 5, 6
    Unvoiced 8, 27, 17, 3, 0
    Voiced 12, 42, 27, 20, 7, 4, 3, 3, 6, 4, 6, 7
    Voiced 13, 42, 23, 18, 8, 4, 2, 0, 5, 6, 6, 5
    Voiced 13, 40, 22, 20, 8, 2, 2, 6, 7, 6, 5, 4
    Again 13, 40
    Again 13, 40
    Again 13, 42
    Again 13, 42
    Again 13, 44
    Voiced 11, 45, 20, 19, 4, 1, 4, 10, 9, 7, 3, 3
    Again 10, 45
    Voiced 9, 46, 19, 11, 5, 3, 5, 14, 8, 5, 3, 2
    Voiced 7, 46, 17, 11, 3, 3, 9, 14, 8, 4, 1, 1
    Again 7, 46
    Again 5, 46
    Again 4, 47
    EndSpeech
.endproc

;; Says "GAMES": speech address $2E28.
.proc SayGames
    BeginSpeech
    Voiced 5, 45, 8, 4, 8, 10, 8, 13, 6, 2, 3, 5
    Voiced 11, 45, 22, 15, 6, 4, 4, 6, 9, 6, 4, 4
    Again 13, 39
    Voiced 14, 39, 20, 18, 5, 6, 6, 7, 12, 5, 3, 5
    Again 13, 39
    Voiced 12, 39, 20, 21, 6, 3, 6, 6, 12, 4, 3, 3
    Again 12, 39
    Again 11, 39
    Voiced 11, 40, 21, 18, 5, 1, 6, 8, 11, 5, 2, 2
    Again 12, 42
    Again 12, 43
    Again 11, 43
    Again 11, 45
    Voiced 12, 45, 21, 15, 7, 1, 5, 8, 7, 5, 3, 2
    Voiced 9, 46, 11, 13, 1, 10, 11, 2, 11, 3, 3, 4
    Again 6, 46
    Again 6, 46
    Voiced 6, 46, 7, 13, 4, 10, 12, 4, 8, 2, 4, 3
    Again 6, 46
    Again 5, 46
    Voiced 4, 46, 4, 12, 9, 8, 8, 7, 8, 4, 3, 3
    Voiced 9, 47, 31, 18, 2, 3, 6, 4, 4, 2, 5, 7
    Unvoiced 6, 28, 7, 0, 2
    Unvoiced 6, 31, 14, 5, 2
    Unvoiced 7, 31, 15, 3, 5
    Unvoiced 6, 31, 11, 3, 5
    Unvoiced 3, 19, 7, 8, 2
    EndSpeech
    .res 2
.endproc

;; Says "GET": speech address $2E8C.
.proc SayGet
    BeginSpeech
    Voiced 12, 43, 21, 10, 5, 5, 6, 0, 6, 2, 6, 4
    Voiced 13, 37, 21, 18, 7, 4, 4, 7, 8, 6, 4, 4
    Voiced 13, 39, 17, 19, 6, 9, 4, 8, 9, 6, 1, 3
    Again 13, 40
    Again 13, 40
    Again 13, 42
    Again 13, 42
    Again 12, 43
    Voiced 10, 44, 14, 21, 5, 8, 6, 9, 11, 5, 1, 3
    Again 7, 45
    Silence
    Silence
    Silence
    Silence
    Unvoiced 5, 21, 10, 8, 6
    Unvoiced 2, 9, 15, 6, 6
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "GETTING": speech address $2EBA.
.proc SayGetting
    BeginSpeech
    Voiced 12, 43, 25, 19, 10, 9, 5, 3, 2, 3, 4, 3
    Voiced 13, 36, 26, 16, 7, 3, 5, 5, 9, 3, 5, 4
    Voiced 14, 36, 22, 14, 8, 4, 3, 10, 9, 6, 4, 3
    Voiced 14, 39, 17, 20, 7, 5, 2, 9, 10, 6, 3, 4
    Voiced 14, 39, 18, 21, 6, 8, 5, 5, 13, 4, 4, 3
    Voiced 13, 39, 17, 22, 6, 9, 1, 8, 12, 4, 6, 6
    Silence
    Unvoiced 8, 20, 19, 6, 6
    Voiced 9, 33, 22, 15, 9, 3, 1, 5, 7, 5, 5, 2
    Voiced 14, 42, 20, 22, 7, 4, 5, 8, 8, 6, 4, 4
    Voiced 14, 44, 21, 18, 7, 3, 4, 8, 9, 6, 4, 3
    Voiced 14, 46, 23, 19, 6, 3, 1, 7, 8, 5, 4, 2
    Voiced 11, 46, 22, 15, 5, 2, 3, 11, 9, 4, 2, 2
    Voiced 9, 47, 18, 14, 1, 4, 11, 9, 8, 2, 2, 3
    Voiced 6, 47, 9, 14, 4, 13, 8, 8, 9, 2, 2, 3
    Voiced 6, 48, 13, 13, 1, 12, 8, 4, 10, 2, 3, 0
    Voiced 5, 48, 12, 12, 1, 13, 10, 0, 10, 2, 3, 0
    Voiced 6, 48, 14, 12, 0, 11, 11, 1, 8, 3, 4, 4
    Voiced 4, 48, 6, 13, 6, 11, 10, 3, 8, 4, 5, 2
    Voiced 6, 50, 19, 21, 6, 3, 4, 4, 2, 3, 4, 6
    Voiced 5, 50, 19, 16, 5, 2, 7, 8, 10, 4, 1, 4
    EndSpeech
    .res 2
.endproc

;; Says "GIVE": speech address $2F38.
.proc SayGive
    BeginSpeech
    Voiced 5, 48, 6, 8, 8, 11, 9, 9, 6, 2, 3, 3
    Voiced 9, 46, 25, 20, 7, 6, 0, 2, 10, 6, 5, 5
    Again 10, 46
    Voiced 12, 46, 24, 22, 10, 9, 0, 3, 2, 6, 6, 7
    Again 13, 47
    Voiced 12, 47, 21, 22, 8, 3, 4, 7, 2, 7, 6, 7
    Again 11, 47
    Voiced 12, 46, 16, 18, 7, 6, 5, 8, 3, 7, 6, 6
    Voiced 12, 45, 18, 17, 4, 8, 8, 8, 4, 6, 6, 7
    Voiced 13, 44, 15, 16, 5, 10, 7, 6, 6, 7, 5, 4
    Voiced 12, 43, 11, 17, 7, 12, 7, 5, 10, 5, 5, 2
    Voiced 10, 42, 10, 16, 6, 13, 7, 4, 9, 5, 4, 0
    Voiced 7, 42, 9, 17, 6, 11, 4, 3, 10, 5, 5, 2
    Voiced 7, 38, 12, 8, 6, 6, 10, 3, 7, 3, 5, 5
    Unvoiced 1, 12, 9, 4, 4
    Unvoiced 3, 18, 16, 5, 4
    Unvoiced 1, 11, 16, 9, 5
    Silence
    EndSpeech
.endproc

;; Says "GIVES": speech address $2F8D.
.proc SayGives
    BeginSpeech
    Voiced 5, 45, 8, 5, 8, 12, 8, 12, 5, 2, 3, 5
    Voiced 11, 44, 25, 17, 3, 3, 3, 5, 7, 4, 4, 5
    Voiced 12, 40, 24, 12, 3, 4, 4, 9, 10, 6, 5, 2
    Voiced 13, 39, 22, 11, 6, 4, 3, 10, 12, 6, 4, 2
    Voiced 13, 38, 19, 8, 7, 5, 6, 13, 10, 5, 3, 1
    Voiced 12, 37, 16, 13, 6, 6, 8, 13, 10, 6, 2, 2
    Voiced 12, 38, 12, 15, 6, 7, 9, 13, 10, 5, 2, 2
    Voiced 12, 39, 14, 17, 5, 6, 7, 9, 12, 5, 3, 1
    Voiced 12, 40, 13, 14, 8, 6, 6, 11, 10, 6, 3, 1
    Voiced 12, 42, 14, 13, 9, 7, 6, 9, 8, 7, 4, 2
    Again 12, 44
    Again 11, 45
    Voiced 11, 46, 17, 9, 7, 7, 5, 7, 2, 4, 5, 3
    Again 10, 46
    Again 9, 46
    Voiced 6, 47, 10, 12, 8, 5, 6, 4, 6, 5, 3, 3
    Voiced 7, 48, 17, 8, 8, 5, 4, 5, 5, 4, 5, 3
    Again 6, 49
    Unvoiced 4, 31, 14, 6, 7
    Unvoiced 5, 31, 16, 5, 7
    Unvoiced 5, 31, 16, 5, 4
    Unvoiced 3, 31, 14, 3, 5
    Unvoiced 2, 31, 11, 3, 2
    Unvoiced 1, 30, 14, 2, 5
    EndSpeech
.endproc

;; Says "GO": speech address $2FFC.
.proc SayGo
    BeginSpeech
    Voiced 10, 43, 18, 14, 10, 3, 4, 7, 11, 5, 3, 2
    Voiced 14, 40, 23, 12, 5, 7, 2, 10, 8, 4, 6, 6
    Voiced 14, 42, 19, 16, 5, 8, 6, 9, 3, 4, 6, 4
    Voiced 14, 42, 16, 11, 7, 12, 6, 9, 5, 4, 7, 4
    Voiced 14, 42, 15, 11, 9, 13, 8, 7, 2, 5, 6, 6
    Again 14, 42
    Again 14, 43
    Again 13, 44
    Again 12, 47
    Voiced 9, 50, 12, 10, 10, 14, 8, 7, 1, 4, 5, 5
    Again 8, 50
    Voiced 7, 50, 11, 10, 11, 15, 4, 6, 4, 4, 5, 5
    Again 5, 51
    EndSpeech
.endproc

;; Says "GOES": speech address $3031.
.proc SayGoes
    BeginSpeech
    Voiced 12, 42, 23, 12, 5, 7, 2, 10, 8, 4, 6, 6
    Voiced 14, 39, 19, 16, 5, 8, 6, 9, 3, 4, 6, 4
    Voiced 14, 40, 16, 11, 7, 12, 6, 9, 5, 4, 7, 4
    Voiced 14, 40, 15, 11, 9, 13, 8, 7, 2, 5, 6, 6
    Again 13, 42
    Again 14, 43
    Voiced 12, 45, 12, 10, 10, 14, 8, 7, 1, 4, 5, 5
    Again 11, 46
    Again 9, 48
    Again 8, 49
    Voiced 7, 49, 11, 10, 11, 15, 4, 6, 4, 4, 5, 5
    Again 7, 50
    Voiced 6, 50, 15, 4, 7, 9, 9, 4, 0, 3, 7, 6
    Again 6, 51
    Unvoiced 4, 28, 8, 2, 3
    Unvoiced 2, 31, 24, 7, 1
    Unvoiced 4, 31, 27, 8, 1
    Unvoiced 2, 30, 21, 2, 1
    Unvoiced 3, 23, 8, 4, 8
    EndSpeech
.endproc

;; Says "GOING": speech address $3079.
.proc SayGoing
    BeginSpeech
    Voiced 2, 42, 2, 14, 11, 11, 9, 8, 11, 2, 4, 2
    Voiced 8, 43, 15, 12, 5, 3, 5, 5, 11, 3, 4, 4
    Voiced 11, 39, 17, 18, 8, 3, 4, 7, 9, 4, 6, 3
    Voiced 14, 39, 18, 5, 5, 9, 8, 10, 5, 3, 7, 3
    Voiced 13, 39, 13, 14, 11, 15, 7, 4, 0, 5, 6, 3
    Again 13, 38
    Voiced 11, 39, 10, 17, 11, 14, 5, 2, 0, 6, 6, 3
    Again 9, 40
    Voiced 11, 42, 10, 17, 13, 11, 3, 0, 4, 6, 5, 3
    Voiced 13, 42, 16, 11, 9, 9, 6, 6, 3, 6, 6, 4
    Voiced 13, 45, 22, 25, 10, 4, 3, 4, 1, 6, 5, 5
    Again 13, 46
    Voiced 11, 47, 22, 15, 6, 3, 4, 10, 9, 5, 2, 1
    Voiced 8, 49, 20, 16, 3, 1, 6, 13, 8, 3, 1, 1
    Again 6, 50
    Again 5, 50
    Voiced 4, 49, 11, 6, 2, 12, 11, 0, 8, 4, 3, 3
    Again 4, 49
    Again 3, 50
    Again 6, 50
    Voiced 5, 50, 16, 19, 6, 8, 5, 5, 9, 5, 2, 1
    EndSpeech
.endproc

;; Says "GOOD": speech address $30D6.
.proc SayGood
    BeginSpeech
    Voiced 12, 45, 17, 18, 8, 3, 4, 7, 9, 4, 6, 3
    Again 14, 38
    Voiced 14, 40, 19, 8, 5, 11, 5, 9, 4, 4, 6, 7
    Again 14, 42
    Again 14, 42
    Again 14, 42
    Voiced 14, 42, 13, 12, 7, 10, 9, 7, 8, 5, 6, 0
    Again 13, 43
    Again 11, 43
    Voiced 5, 43, 4, 7, 10, 9, 7, 8, 9, 3, 4, 0
    EndSpeech
    .res 2
.endproc

;; Says "GOOD WORK": speech address $30FA.
.proc SayGoodWork
    BeginSpeech
    Voiced 8, 44, 17, 12, 7, 5, 3, 8, 6, 4, 7, 6
    Again 12, 42
    Voiced 14, 40, 14, 11, 9, 5, 9, 7, 4, 5, 5, 7
    Again 14, 40
    Again 13, 40
    Again 14, 40
    Unvoiced 5, 0, 29, 5, 9
    Voiced 8, 45, 13, 12, 6, 8, 5, 7, 12, 5, 4, 0
    Silence
    Voiced 4, 40, 8, 16, 7, 11, 7, 0, 4, 4, 5, 3
    Again 7, 39
    Voiced 8, 36, 4, 29, 9, 10, 4, 4, 8, 4, 6, 1
    Voiced 9, 34, 4, 29, 7, 7, 7, 5, 9, 3, 6, 1
    Voiced 10, 33, 8, 24, 9, 4, 11, 8, 2, 4, 6, 2
    Again 10, 34
    Voiced 12, 36, 12, 22, 9, 2, 8, 14, 1, 4, 7, 5
    Again 11, 43
    Again 11, 48
    Again 9, 49
    Again 5, 50
    Silence
    Silence
    Unvoiced 4, 17, 20, 7, 4
    Again 4, 0
    Unvoiced 2, 20, 19, 7, 4
    EndSpeech
.endproc

;; Says "GOODBYE": speech address $3148.
.proc SayGoodbye
    BeginSpeech
    Voiced 9, 44, 18, 16, 14, 5, 5, 1, 3, 3, 2, 3
    Voiced 13, 40, 19, 16, 5, 5, 4, 10, 4, 5, 5, 5
    Voiced 14, 39, 17, 16, 3, 8, 9, 8, 7, 4, 6, 4
    Again 14, 36
    Voiced 9, 33, 6, 20, 9, 6, 10, 9, 10, 3, 1, 2
    Voiced 5, 33, 2, 22, 8, 6, 9, 6, 7, 2, 2, 4
    Again 4, 34
    Voiced 3, 38, 2, 18, 10, 7, 9, 7, 8, 3, 4, 3
    Voiced 8, 42, 17, 14, 6, 15, 8, 5, 3, 5, 5, 4
    Again 14, 43
    Again 14, 44
    Again 13, 46
    Again 13, 46
    Voiced 12, 47, 15, 17, 6, 14, 5, 5, 8, 4, 2, 4
    Again 12, 47
    Voiced 12, 46, 15, 17, 8, 12, 5, 6, 7, 5, 2, 0
    Voiced 12, 45, 16, 18, 6, 10, 6, 6, 8, 5, 2, 3
    Voiced 11, 44, 16, 18, 8, 3, 6, 9, 8, 5, 1, 3
    Voiced 10, 43, 13, 18, 5, 6, 10, 10, 10, 3, 0, 3
    EndSpeech
    .res 2
.endproc

;; Says "GOT": speech address $31A0.
.proc SayGot
    BeginSpeech
    Voiced 4, 40, 4, 11, 10, 10, 9, 7, 7, 4, 4, 3
    Voiced 12, 42, 19, 16, 6, 4, 5, 10, 5, 6, 5, 5
    Again 14, 39
    Voiced 14, 39, 15, 19, 6, 8, 7, 8, 8, 6, 3, 5
    Voiced 14, 40, 15, 19, 9, 11, 7, 5, 8, 5, 3, 7
    Again 14, 40
    Again 14, 42
    Again 12, 43
    Voiced 10, 46, 15, 14, 11, 4, 10, 4, 8, 3, 2, 2
    Again 9, 47
    Again 5, 47
    Silence
    Silence
    Unvoiced 4, 12, 4, 8, 7
    Unvoiced 3, 24, 8, 8, 8
    Silence
    EndSpeech
.endproc

;; Says "GRAY": speech address $31D1.
.proc SayGray
    BeginSpeech
    Unvoiced 2, 11, 29, 6, 8
    Voiced 9, 37, 11, 20, 7, 10, 6, 0, 12, 2, 5, 6
    Voiced 9, 40, 9, 20, 4, 14, 4, 7, 5, 4, 6, 7
    Voiced 10, 40, 10, 21, 3, 15, 5, 9, 4, 3, 7, 7
    Voiced 11, 38, 11, 22, 3, 15, 4, 12, 4, 5, 6, 1
    Voiced 13, 38, 15, 19, 4, 11, 4, 13, 10, 4, 4, 2
    Again 13, 38
    Again 13, 39
    Voiced 14, 40, 20, 22, 6, 4, 5, 8, 8, 6, 3, 5
    Again 14, 42
    Again 14, 43
    Voiced 13, 45, 18, 19, 2, 7, 7, 9, 13, 4, 2, 4
    Again 11, 47
    Voiced 9, 47, 17, 17, 1, 6, 9, 10, 11, 4, 0, 4
    Voiced 9, 47, 17, 15, 2, 5, 11, 11, 11, 4, 0, 4
    Voiced 7, 47, 16, 12, 4, 3, 11, 14, 3, 4, 0, 0
    EndSpeech
    .res 2
.endproc

;; Says "GREEN": speech address $321D.
.proc SayGreen
    BeginSpeech
    Voiced 8, 42, 16, 20, 4, 12, 4, 0, 6, 1, 2, 5
    Voiced 9, 42, 13, 19, 0, 14, 5, 6, 10, 3, 5, 6
    Voiced 12, 40, 15, 20, 1, 12, 3, 8, 7, 3, 7, 3
    Voiced 13, 39, 17, 23, 1, 10, 3, 8, 7, 4, 6, 4
    Voiced 14, 38, 18, 21, 5, 4, 4, 7, 8, 6, 4, 6
    Voiced 14, 38, 23, 23, 6, 2, 2, 6, 9, 6, 4, 3
    Again 13, 39
    Again 14, 40
    Again 13, 42
    Again 13, 43
    Voiced 13, 43, 23, 24, 7, 3, 1, 5, 12, 6, 3, 3
    Again 13, 44
    Voiced 12, 45, 21, 26, 6, 3, 3, 4, 11, 6, 4, 3
    Voiced 8, 46, 14, 13, 0, 13, 8, 6, 8, 3, 3, 5
    Again 7, 45
    Voiced 6, 45, 13, 12, 0, 15, 7, 7, 8, 2, 4, 6
    Voiced 4, 45, 6, 18, 6, 12, 9, 0, 10, 3, 0, 2
    Voiced 4, 45, 11, 10, 1, 11, 13, 4, 9, 3, 4, 3
    Voiced 7, 45, 16, 17, 7, 2, 3, 8, 9, 4, 4, 2
    Voiced 4, 47, 15, 17, 4, 4, 6, 5, 11, 3, 3, 3
    Silence
    EndSpeech
.endproc

;; Says "GUESS": speech address $327E.
.proc SayGuess
    BeginSpeech
    Voiced 8, 39, 24, 15, 6, 5, 1, 6, 8, 7, 5, 4
    Again 13, 39
    Voiced 13, 39, 19, 18, 6, 10, 6, 5, 9, 6, 3, 5
    Again 13, 39
    Again 13, 40
    Again 13, 42
    Voiced 13, 43, 17, 17, 6, 10, 7, 3, 13, 4, 3, 1
    Again 12, 44
    Again 9, 45
    Unvoiced 4, 25, 7, 8, 5
    Unvoiced 5, 31, 16, 5, 6
    Again 5, 0
    Again 5, 0
    Unvoiced 5, 31, 15, 8, 5
    Unvoiced 6, 31, 13, 8, 8
    Unvoiced 6, 29, 8, 8, 6
    Unvoiced 5, 19, 14, 10, 3
    Unvoiced 1, 11, 18, 5, 4
    Silence
    Silence
    Silence
    Voiced 2, 43, 16, 12, 8, 7, 6, 10, 7, 3, 4, 4
    EndSpeech
    .res 2
.endproc

;; Says "H": speech address $32C0.
.proc SayLetterH
    BeginSpeech
    Voiced 14, 39, 20, 16, 7, 5, 5, 10, 10, 6, 2, 3
    Voiced 14, 40, 19, 17, 5, 5, 6, 10, 11, 6, 2, 5
    Voiced 14, 40, 20, 18, 6, 2, 5, 13, 11, 6, 2, 3
    Again 14, 42
    Voiced 13, 42, 23, 16, 6, 2, 2, 11, 10, 7, 4, 3
    Again 10, 43
    Again 4, 43
    Silence
    Silence
    Unvoiced 7, 25, 17, 3, 5
    Unvoiced 7, 27, 27, 9, 8
    Again 6, 0
    Unvoiced 3, 28, 28, 11, 9
    Unvoiced 4, 26, 25, 6, 9
    EndSpeech
.endproc

;; Says "HAD": speech address $32EF.
.proc SayHad
    BeginSpeech
    Unvoiced 1, 12, 13, 6, 10
    Unvoiced 4, 15, 16, 5, 10
    Voiced 8, 36, 18, 18, 5, 7, 7, 8, 11, 4, 2, 4
    Again 14, 35
    Voiced 14, 37, 20, 20, 7, 6, 5, 9, 10, 5, 3, 4
    Again 14, 37
    Again 14, 38
    Voiced 14, 39, 19, 21, 9, 7, 4, 5, 9, 5, 2, 5
    Again 14, 42
    Voiced 14, 43, 19, 21, 9, 11, 4, 6, 8, 6, 2, 5
    Again 14, 44
    Again 14, 44
    Again 13, 45
    Again 11, 45
    Voiced 6, 47, 7, 11, 9, 4, 4, 15, 8, 5, 2, 3
    Voiced 6, 47, 8, 13, 7, 2, 5, 14, 9, 4, 2, 3
    Voiced 7, 47, 20, 10, 7, 4, 4, 7, 8, 6, 6, 0
    Again 9, 46
    Again 7, 49
    Voiced 5, 46, 18, 20, 7, 6, 2, 8, 13, 2, 3, 3
    EndSpeech
    .res 2
.endproc

;; Says "HAND": speech address $3339.
.proc SayHand
    BeginSpeech
    Unvoiced 1, 8, 13, 7, 9
    Unvoiced 1, 12, 12, 2, 10
    Again 4, 0
    Again 5, 0
    Voiced 10, 35, 18, 22, 7, 9, 5, 8, 12, 3, 4, 3
    Again 14, 37
    Again 14, 37
    Voiced 14, 37, 18, 22, 7, 12, 2, 9, 9, 4, 4, 5
    Again 14, 38
    Again 14, 39
    Again 14, 40
    Again 14, 42
    Again 13, 44
    Voiced 13, 44, 15, 21, 7, 8, 6, 7, 10, 4, 3, 4
    Again 11, 44
    Again 11, 44
    Voiced 6, 44, 6, 17, 6, 10, 10, 4, 12, 4, 2, 2
    Again 6, 44
    Again 5, 44
    Again 5, 44
    Voiced 3, 45, 6, 12, 6, 10, 11, 5, 8, 3, 4, 1
    Voiced 8, 46, 18, 17, 4, 4, 5, 0, 7, 5, 2, 4
    Again 6, 45
    Again 5, 44
    EndSpeech
    .res 2
.endproc

;; Says "HANDHELD UNIT": speech address $337F.
.proc SayHandheldUnit
    BeginSpeech
    Unvoiced 1, 14, 15, 4, 6
    Again 3, 0
    Again 5, 0
    Voiced 12, 36, 18, 24, 7, 7, 6, 3, 14, 3, 4, 7
    Voiced 14, 36, 19, 24, 9, 8, 7, 1, 10, 4, 4, 5
    Again 14, 37
    Again 14, 38
    Again 12, 38
    Voiced 8, 39, 10, 14, 4, 11, 6, 4, 15, 2, 5, 2
    Voiced 6, 39, 4, 13, 8, 10, 13, 0, 8, 3, 2, 0
    Again 6, 40
    Again 6, 40
    Again 4, 42
    Silence
    Again 1, 0
    Unvoiced 3, 8, 12, 4, 10
    Again 3, 0
    Voiced 12, 44, 16, 22, 8, 8, 4, 7, 10, 5, 3, 4
    Again 13, 44
    Again 13, 44
    Again 12, 44
    Voiced 11, 44, 11, 22, 10, 11, 5, 5, 8, 6, 3, 3
    Again 10, 44
    Voiced 9, 44, 9, 24, 10, 11, 4, 5, 9, 5, 4, 3
    Again 7, 44
    Voiced 6, 45, 5, 14, 8, 5, 7, 9, 11, 3, 3, 2
    Voiced 8, 47, 16, 11, 6, 3, 5, 13, 12, 3, 3, 1
    Again 7, 44
    Voiced 9, 44, 20, 24, 9, 5, 1, 10, 3, 5, 7, 5
    Voiced 9, 43, 15, 16, 0, 10, 7, 5, 9, 3, 5, 6
    Again 8, 43
    Again 8, 44
    Again 7, 46
    Voiced 7, 47, 16, 21, 6, 8, 2, 8, 8, 6, 2, 5
    Again 9, 49
    Voiced 7, 49, 14, 14, 6, 8, 8, 9, 8, 4, 3, 0
    Again 7, 49
    Again 5, 49
    Silence
    Silence
    Silence
    Silence
    Unvoiced 4, 23, 15, 7, 6
    Again 5, 0
    Unvoiced 2, 18, 9, 6, 7
    Again 1, 0
    EndSpeech
    .res 2
.endproc

;; Says "HAS": speech address $3405.
.proc SayHas
    BeginSpeech
    Unvoiced 1, 13, 13, 4, 5
    Unvoiced 3, 18, 17, 7, 3
    Unvoiced 5, 18, 22, 8, 6
    Unvoiced 5, 15, 16, 3, 6
    Voiced 14, 38, 18, 22, 7, 9, 5, 8, 12, 3, 4, 3
    Again 14, 37
    Again 14, 37
    Voiced 13, 39, 18, 22, 7, 12, 2, 9, 9, 4, 4, 5
    Again 13, 40
    Again 14, 42
    Again 14, 46
    Again 13, 46
    Again 13, 47
    Voiced 12, 48, 15, 21, 7, 8, 6, 7, 10, 4, 3, 4
    Again 11, 48
    Again 9, 49
    Voiced 7, 49, 12, 15, 5, 10, 6, 5, 13, 4, 3, 3
    Unvoiced 5, 23, 0, 2, 9
    Again 4, 0
    Unvoiced 3, 31, 16, 5, 4
    Unvoiced 1, 31, 19, 5, 3
    Unvoiced 1, 30, 14, 5, 5
    Silence
    EndSpeech
.endproc

;; Says "HAVE": speech address $344A.
.proc SayHave
    BeginSpeech
    Unvoiced 3, 16, 17, 6, 4
    Again 4, 0
    Again 2, 0
    Unvoiced 4, 17, 16, 7, 2
    Voiced 8, 37, 15, 19, 7, 6, 9, 9, 9, 3, 2, 4
    Again 12, 37
    Again 13, 37
    Again 14, 37
    Voiced 14, 38, 18, 24, 7, 8, 4, 6, 11, 4, 3, 5
    Again 14, 39
    Again 14, 42
    Again 14, 43
    Voiced 13, 43, 16, 21, 8, 8, 6, 7, 8, 6, 6, 5
    Again 13, 44
    Voiced 13, 44, 15, 17, 8, 8, 5, 10, 4, 6, 5, 4
    Again 13, 45
    Again 11, 45
    Voiced 9, 46, 14, 17, 5, 6, 3, 4, 3, 5, 5, 3
    Again 7, 46
    Again 5, 46
    Again 4, 47
    Again 6, 47
    Again 6, 47
    Again 5, 47
    Silence
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "HEAD": speech address $348C.
.proc SayHead
    BeginSpeech
    Silence
    Unvoiced 1, 16, 13, 3, 4
    Unvoiced 2, 17, 15, 3, 11
    Unvoiced 4, 17, 17, 3, 5
    Voiced 12, 32, 19, 17, 8, 6, 6, 3, 7, 7, 5, 4
    Again 14, 35
    Again 14, 35
    Again 14, 36
    Voiced 14, 38, 19, 20, 8, 6, 6, 3, 9, 6, 6, 4
    Again 14, 42
    Voiced 14, 44, 18, 18, 7, 7, 7, 5, 8, 6, 5, 4
    Again 14, 46
    Voiced 13, 47, 17, 17, 6, 7, 6, 6, 8, 6, 4, 4
    Voiced 4, 47, 5, 14, 8, 5, 7, 9, 11, 3, 3, 2
    Again 4, 48
    Voiced 4, 48, 5, 14, 9, 5, 7, 9, 11, 2, 3, 2
    Voiced 4, 48, 6, 10, 9, 7, 9, 8, 8, 3, 4, 3
    Voiced 4, 48, 24, 9, 6, 5, 5, 7, 7, 3, 5, 3
    Voiced 8, 46, 22, 15, 12, 4, 10, 3, 10, 3, 4, 1
    Voiced 6, 45, 17, 15, 5, 6, 4, 5, 11, 5, 4, 1
    Voiced 8, 47, 19, 15, 9, 6, 7, 3, 5, 3, 4, 4
    EndSpeech
.endproc

;; Says "HEAR" or "HERE": speech address $34E5.
.proc SayHere
    BeginSpeech
    Unvoiced 1, 16, 9, 6, 2
    Unvoiced 2, 17, 10, 5, 3
    Unvoiced 2, 19, 13, 2, 4
    Voiced 9, 37, 22, 15, 5, 4, 2, 10, 8, 6, 5, 4
    Again 13, 36
    Again 12, 35
    Again 13, 35
    Voiced 13, 36, 21, 19, 8, 4, 0, 9, 7, 5, 6, 7
    Again 12, 38
    Again 13, 42
    Voiced 12, 43, 17, 21, 10, 6, 1, 9, 1, 3, 6, 7
    Again 12, 45
    Again 11, 46
    Again 11, 48
    Voiced 9, 49, 15, 25, 6, 4, 4, 12, 4, 4, 7, 7
    Again 8, 49
    Again 5, 50
    Again 3, 50
    Again 2, 50
    EndSpeech
.endproc

;; Says "HELLO": speech address $351A.
.proc SayHello
    BeginSpeech
    Silence
    Silence
    Silence
    Unvoiced 3, 16, 13, 3, 4
    Unvoiced 2, 17, 15, 3, 11
    Unvoiced 4, 17, 17, 3, 5
    Voiced 14, 42, 18, 18, 7, 9, 6, 6, 5, 5, 5, 5
    Again 14, 42
    Again 14, 42
    Voiced 14, 42, 19, 14, 5, 11, 11, 7, 4, 4, 6, 5
    Again 13, 42
    Voiced 12, 40, 17, 2, 11, 10, 10, 8, 0, 4, 6, 4
    Again 11, 38
    Again 11, 38
    Voiced 12, 38, 14, 12, 7, 14, 8, 6, 1, 4, 7, 6
    Again 13, 40
    Again 13, 43
    Voiced 11, 46, 8, 20, 10, 12, 4, 6, 3, 6, 5, 3
    Again 10, 48
    Voiced 8, 48, 8, 19, 12, 11, 2, 7, 4, 5, 6, 2
    Voiced 7, 48, 7, 24, 10, 9, 6, 1, 9, 5, 6, 2
    Voiced 5, 49, 7, 23, 12, 7, 4, 6, 6, 3, 5, 3
    Voiced 5, 49, 7, 20, 12, 9, 5, 5, 4, 3, 5, 4
    Voiced 4, 49, 9, 11, 10, 9, 9, 11, 5, 0, 3, 0
    EndSpeech
.endproc

;; Says "HELP": speech address $3571.
.proc SayHelp
    BeginSpeech
    Unvoiced 1, 13, 14, 4, 5
    Unvoiced 2, 16, 16, 5, 6
    Unvoiced 4, 17, 19, 4, 7
    Voiced 11, 38, 17, 22, 6, 6, 3, 2, 10, 3, 2, 3
    Voiced 12, 35, 14, 21, 6, 8, 2, 6, 13, 4, 2, 6
    Voiced 14, 35, 17, 9, 8, 10, 9, 7, 2, 5, 6, 3
    Again 14, 37
    Again 14, 40
    Voiced 12, 43, 13, 12, 10, 13, 10, 4, 4, 2, 7, 5
    Again 12, 45
    Voiced 9, 47, 9, 17, 11, 13, 7, 4, 3, 4, 7, 4
    Voiced 5, 48, 6, 18, 13, 11, 5, 5, 3, 4, 5, 3
    Silence
    Silence
    Silence
    Silence
    Unvoiced 3, 13, 17, 7, 8
    Again 1, 0
    Silence
    EndSpeech
.endproc

;; Says "HIGHER": speech address $35AE.
.proc SayHigher
    BeginSpeech
    Silence
    Again 1, 0
    Unvoiced 1, 15, 15, 8, 10
    Again 2, 0
    Again 3, 0
    Voiced 10, 32, 15, 24, 11, 8, 7, 6, 9, 4, 2, 5
    Again 13, 33
    Again 13, 34
    Again 13, 34
    Again 14, 34
    Voiced 13, 34, 17, 26, 9, 10, 5, 5, 10, 4, 3, 6
    Again 12, 34
    Voiced 12, 35, 20, 20, 5, 6, 6, 7, 11, 5, 1, 3
    Again 12, 36
    Voiced 11, 39, 22, 20, 5, 4, 4, 9, 9, 6, 5, 3
    Again 11, 42
    Voiced 12, 42, 20, 21, 8, 3, 2, 9, 7, 5, 6, 5
    Voiced 12, 43, 18, 22, 9, 3, 3, 8, 5, 4, 6, 7
    Voiced 12, 44, 17, 22, 9, 4, 5, 8, 4, 4, 6, 7
    Voiced 11, 45, 15, 24, 8, 4, 2, 11, 2, 5, 6, 6
    Again 10, 45
    Voiced 9, 46, 14, 26, 4, 4, 9, 8, 2, 6, 5, 3
    Again 7, 47
    Again 5, 47
    Again 4, 48
    Again 3, 47
    Again 2, 48
    Voiced 4, 47, 15, 21, 5, 2, 5, 7, 4, 3, 6, 1
    EndSpeech
    .res 2
.endproc

;; Says "HIT": speech address $360A.
.proc SayHit
    BeginSpeech
    Unvoiced 1, 13, 14, 8, 6
    Unvoiced 4, 15, 15, 8, 10
    Unvoiced 5, 17, 10, 4, 5
    Again 5, 0
    Again 5, 0
    Voiced 10, 33, 19, 12, 3, 3, 8, 13, 9, 4, 0, 1
    Voiced 14, 35, 20, 19, 7, 3, 4, 9, 8, 6, 4, 4
    Again 14, 36
    Again 14, 38
    Again 14, 39
    Voiced 11, 44, 18, 15, 7, 5, 2, 9, 7, 7, 4, 4
    Silence
    Silence
    Silence
    Unvoiced 2, 17, 9, 6, 5
    Unvoiced 4, 26, 9, 7, 8
    Unvoiced 4, 24, 8, 7, 6
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "HOME": speech address $363E.
.proc SayHome
    BeginSpeech
    Unvoiced 1, 10, 17, 13, 9
    Unvoiced 2, 13, 16, 10, 11
    Again 2, 0
    Unvoiced 2, 10, 17, 13, 9
    Voiced 2, 34, 9, 15, 15, 13, 2, 5, 5, 4, 5, 6
    Again 11, 34
    Again 11, 35
    Again 11, 35
    Voiced 11, 36, 11, 9, 13, 15, 6, 6, 0, 2, 5, 7
    Again 12, 37
    Again 11, 38
    Again 11, 42
    Voiced 11, 43, 15, 8, 8, 11, 10, 15, 0, 0, 3, 5
    Again 11, 44
    Again 11, 44
    Voiced 11, 45, 16, 16, 3, 8, 9, 8, 1, 3, 1, 5
    Again 11, 46
    Again 10, 46
    Again 10, 46
    Again 9, 46
    Again 9, 46
    Voiced 7, 46, 11, 13, 1, 13, 7, 4, 8, 3, 4, 5
    Voiced 6, 45, 10, 18, 11, 6, 8, 5, 4, 5, 4, 2
    Voiced 4, 46, 11, 20, 11, 6, 4, 7, 10, 4, 1, 4
    EndSpeech
.endproc

;; Says "HOW": speech address $3689.
.proc SayHow
    BeginSpeech
    Silence
    Unvoiced 1, 16, 17, 6, 4
    Again 2, 0
    Again 5, 0
    Unvoiced 6, 17, 16, 7, 2
    Unvoiced 6, 20, 15, 11, 9
    Unvoiced 5, 16, 17, 5, 6
    Voiced 13, 35, 15, 22, 8, 12, 4, 8, 8, 4, 2, 5
    Voiced 12, 36, 13, 24, 8, 11, 4, 8, 9, 4, 2, 5
    Again 12, 36
    Voiced 12, 36, 13, 23, 9, 12, 4, 7, 9, 4, 2, 5
    Voiced 12, 37, 13, 20, 10, 12, 4, 5, 8, 4, 3, 4
    Voiced 11, 38, 14, 17, 11, 13, 5, 4, 6, 5, 4, 4
    Voiced 11, 42, 13, 17, 11, 14, 4, 4, 6, 6, 5, 4
    Voiced 10, 43, 12, 20, 11, 13, 3, 5, 6, 6, 4, 4
    Again 10, 45
    Voiced 10, 46, 11, 18, 12, 13, 4, 6, 3, 5, 5, 3
    Again 9, 46
    Voiced 8, 47, 9, 20, 13, 13, 3, 7, 3, 6, 5, 3
    Voiced 6, 47, 8, 24, 13, 11, 2, 8, 4, 5, 5, 2
    Voiced 5, 47, 7, 29, 11, 2, 5, 7, 8, 2, 5, 3
    Voiced 2, 47, 6, 29, 11, 2, 6, 2, 8, 3, 4, 2
    Again 1, 47
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "HUNDRED": speech address $36EF.
.proc SayHundred
    BeginSpeech
    Unvoiced 2, 9, 26, 7, 6
    Again 4, 0
    Again 5, 0
    Voiced 11, 36, 13, 19, 10, 10, 4, 4, 11, 2, 6, 3
    Again 13, 37
    Again 13, 37
    Voiced 12, 37, 18, 16, 7, 10, 4, 3, 8, 4, 5, 3
    Again 12, 37
    Voiced 7, 37, 6, 15, 5, 9, 12, 6, 11, 3, 2, 3
    Again 6, 37
    Again 4, 39
    Voiced 9, 42, 17, 19, 4, 8, 5, 0, 7, 4, 6, 4
    Voiced 9, 43, 15, 19, 3, 8, 5, 6, 8, 5, 5, 7
    Again 11, 42
    Again 12, 42
    Again 12, 43
    Voiced 13, 44, 15, 14, 7, 6, 6, 10, 8, 7, 4, 3
    Again 12, 45
    Again 9, 47
    Voiced 4, 46, 4, 13, 9, 7, 8, 9, 10, 3, 3, 2
    Voiced 3, 45, 4, 12, 10, 8, 8, 8, 8, 4, 3, 3
    Voiced 3, 45, 7, 10, 5, 6, 8, 6, 9, 2, 5, 3
    Voiced 9, 48, 17, 11, 7, 5, 4, 7, 3, 7, 5, 1
    Voiced 4, 48, 17, 18, 9, 4, 5, 1, 10, 5, 5, 2
    Voiced 4, 48, 19, 16, 8, 5, 6, 3, 7, 3, 4, 1
    Voiced 2, 48, 17, 10, 9, 6, 8, 6, 9, 3, 5, 5
    EndSpeech
    .res 2
.endproc

;; Says "HURRY": speech address $3757.
.proc SayHurry
    BeginSpeech
    Silence
    Silence
    Silence
    Silence
    Again 2, 0
    Again 3, 0
    Voiced 11, 36, 13, 27, 4, 4, 12, 5, 4, 4, 3, 3
    Again 13, 36
    Voiced 12, 36, 11, 19, 11, 1, 8, 15, 3, 3, 5, 5
    Voiced 11, 36, 11, 21, 9, 2, 8, 14, 1, 5, 6, 4
    Again 12, 36
    Again 10, 37
    Voiced 11, 39, 11, 22, 5, 6, 10, 10, 4, 4, 7, 5
    Again 11, 40
    Voiced 13, 43, 22, 17, 7, 3, 1, 8, 8, 7, 5, 4
    Again 13, 43
    Again 13, 44
    Again 12, 45
    Voiced 11, 45, 21, 20, 6, 1, 3, 8, 9, 7, 3, 4
    Again 10, 45
    Again 7, 46
    Again 5, 45
    Silence
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "EYE" or "I": speech address $3793.
.proc SayLetterI
    BeginSpeech
    Voiced 12, 36, 16, 15, 7, 12, 8, 8, 3, 5, 6, 6
    Again 13, 38
    Again 14, 40
    Again 14, 43
    Again 14, 43
    Again 14, 44
    Voiced 14, 44, 16, 19, 7, 10, 7, 6, 8, 5, 5, 5
    Again 13, 46
    Voiced 13, 46, 16, 19, 7, 8, 7, 7, 8, 6, 3, 4
    Voiced 11, 47, 17, 20, 3, 11, 6, 7, 11, 5, 1, 4
    Voiced 10, 47, 16, 19, 5, 5, 9, 12, 6, 4, 1, 2
    Again 9, 48
    Voiced 7, 48, 15, 14, 4, 9, 13, 9, 5, 3, 0, 3
    Voiced 6, 47, 16, 15, 3, 2, 12, 9, 7, 3, 0, 3
    Again 4, 43
    Again 3, 43
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "I WIN": speech address $37CF.
.proc SayIWin
    BeginSpeech
    Voiced 9, 36, 16, 15, 7, 12, 8, 8, 3, 5, 6, 6
    Again 11, 36
    Again 12, 36
    Again 12, 37
    Again 12, 37
    Voiced 12, 37, 16, 19, 7, 10, 7, 6, 8, 5, 5, 5
    Again 10, 38
    Voiced 10, 38, 13, 14, 8, 9, 7, 5, 4, 6, 4, 4
    Voiced 8, 38, 8, 15, 11, 10, 6, 5, 2, 5, 5, 2
    Voiced 6, 39, 8, 11, 12, 11, 7, 5, 2, 3, 5, 1
    Voiced 6, 42, 10, 8, 12, 13, 6, 6, 1, 3, 6, 3
    Voiced 9, 42, 16, 5, 8, 13, 5, 7, 1, 4, 7, 5
    Voiced 11, 44, 22, 16, 6, 6, 3, 10, 2, 5, 7, 6
    Again 12, 45
    Voiced 13, 45, 23, 17, 9, 6, 2, 9, 4, 6, 7, 5
    Voiced 13, 46, 23, 17, 9, 7, 3, 8, 4, 5, 7, 5
    Voiced 12, 46, 21, 16, 9, 7, 3, 8, 4, 6, 6, 7
    Voiced 11, 47, 22, 14, 10, 9, 3, 7, 2, 5, 6, 4
    Again 10, 47
    Voiced 9, 48, 17, 14, 6, 6, 6, 4, 1, 5, 4, 4
    Voiced 7, 48, 17, 15, 2, 8, 4, 5, 7, 4, 5, 7
    Voiced 6, 48, 13, 13, 5, 9, 2, 5, 10, 5, 4, 6
    Voiced 5, 49, 9, 13, 7, 6, 5, 6, 10, 5, 5, 4
    Voiced 4, 49, 8, 12, 5, 11, 5, 8, 11, 3, 5, 3
    Voiced 3, 50, 12, 9, 3, 10, 9, 8, 10, 2, 4, 4
    Voiced 3, 50, 13, 16, 6, 5, 5, 3, 8, 3, 5, 5
    EndSpeech
.endproc

;; Says "IF": speech address $3850.
.proc SayIf
    BeginSpeech
    Voiced 13, 40, 20, 21, 7, 4, 3, 6, 8, 7, 4, 4
    Again 14, 40
    Again 14, 40
    Again 14, 42
    Voiced 14, 43, 13, 16, 6, 10, 7, 8, 8, 7, 2, 3
    Again 11, 44
    Again 5, 47
    Unvoiced 3, 16, 17, 7, 5
    Again 4, 0
    Again 4, 0
    Again 2, 0
    Unvoiced 3, 17, 14, 6, 6
    Again 3, 0
    Again 2, 0
    EndSpeech
.endproc

;; Says "IN": speech address $3872.
.proc SayIn
    BeginSpeech
    Voiced 13, 42, 20, 17, 6, 4, 6, 8, 11, 7, 2, 2
    Voiced 14, 40, 22, 15, 7, 4, 5, 8, 8, 7, 4, 1
    Voiced 14, 40, 20, 18, 6, 4, 6, 6, 11, 7, 3, 1
    Voiced 14, 40, 20, 19, 6, 6, 5, 6, 10, 6, 3, 5
    Again 14, 42
    Again 13, 42
    Voiced 14, 42, 17, 16, 6, 8, 6, 7, 8, 6, 2, 4
    Voiced 12, 43, 17, 15, 5, 8, 8, 7, 4, 6, 3, 3
    Voiced 8, 43, 18, 16, 0, 12, 4, 9, 7, 2, 6, 1
    Again 8, 43
    Again 8, 43
    Voiced 7, 43, 15, 13, 0, 13, 6, 9, 6, 3, 4, 2
    Again 7, 44
    Again 5, 44
    Voiced 4, 44, 10, 10, 4, 9, 10, 6, 9, 3, 4, 3
    Again 2, 45
    EndSpeech
.endproc

;; Says "INCH": speech address $38B5.
.proc SayInch
    BeginSpeech
    Voiced 13, 44, 22, 19, 4, 3, 5, 9, 8, 6, 3, 2
    Voiced 14, 42, 21, 17, 10, 3, 3, 9, 8, 6, 3, 2
    Voiced 14, 42, 22, 18, 11, 4, 4, 5, 6, 7, 4, 3
    Again 14, 42
    Again 14, 42
    Voiced 13, 44, 19, 17, 11, 2, 6, 6, 11, 6, 0, 3
    Again 12, 50
    Voiced 8, 51, 14, 13, 6, 3, 10, 8, 7, 5, 0, 3
    Again 5, 52
    Voiced 4, 53, 12, 7, 7, 5, 10, 7, 5, 3, 4, 5
    Silence
    Unvoiced 3, 22, 5, 3, 6
    Unvoiced 2, 29, 27, 11, 7
    Again 4, 0
    Again 5, 0
    Again 5, 0
    Unvoiced 4, 28, 18, 8, 11
    Again 4, 0
    Again 2, 0
    Unvoiced 2, 21, 17, 10, 8
    Unvoiced 1, 11, 16, 6, 3
    EndSpeech
.endproc

;; Says "INCHES": speech address $38FA.
.proc SayInches
    BeginSpeech
    Voiced 12, 34, 16, 16, 5, 6, 7, 8, 10, 6, 2, 3
    Again 14, 39
    Voiced 14, 39, 19, 20, 6, 6, 2, 3, 13, 4, 4, 3
    Again 13, 38
    Voiced 13, 38, 18, 17, 6, 5, 7, 2, 13, 4, 3, 3
    Voiced 7, 39, 9, 13, 5, 11, 10, 2, 13, 1, 2, 4
    Voiced 4, 42, 4, 16, 9, 9, 11, 6, 6, 3, 2, 3
    Unvoiced 6, 31, 25, 8, 5
    Again 9, 0
    Unvoiced 8, 29, 18, 9, 4
    Voiced 11, 42, 16, 16, 5, 8, 3, 8, 9, 7, 4, 3
    Again 12, 44
    Again 11, 46
    Voiced 9, 46, 13, 16, 5, 8, 4, 7, 11, 6, 5, 2
    Again 9, 46
    Voiced 9, 46, 12, 17, 5, 8, 4, 8, 12, 4, 5, 1
    Unvoiced 5, 7, 8, 13, 7
    Unvoiced 6, 26, 3, 4, 4
    Again 6, 0
    Unvoiced 5, 31, 15, 2, 4
    Again 5, 0
    Silence
    EndSpeech
.endproc

;; Says "INSTRUCTION": speech address $394B.
.proc SayInstruction
    BeginSpeech
    Voiced 11, 42, 22, 15, 7, 5, 3, 10, 8, 6, 3, 2
    Again 12, 42
    Again 13, 42
    Voiced 8, 43, 17, 14, 0, 9, 3, 6, 4, 6, 4, 5
    Again 8, 43
    Again 7, 43
    Again 7, 44
    Again 7, 45
    Unvoiced 6, 31, 15, 5, 6
    Unvoiced 5, 31, 19, 6, 8
    Again 5, 0
    Again 4, 0
    Silence
    Unvoiced 5, 20, 16, 11, 9
    Unvoiced 5, 18, 17, 8, 4
    Voiced 10, 37, 12, 21, 6, 5, 7, 9, 4, 4, 6, 6
    Voiced 12, 37, 14, 19, 8, 6, 7, 9, 2, 4, 6, 5
    Voiced 12, 37, 16, 18, 10, 7, 7, 9, 2, 4, 6, 5
    Again 11, 37
    Again 6, 42
    Silence
    Unvoiced 1, 8, 15, 5, 4
    Unvoiced 5, 22, 17, 13, 13
    Again 7, 0
    Again 6, 0
    Unvoiced 5, 24, 17, 11, 14
    Voiced 10, 39, 23, 12, 10, 8, 4, 5, 1, 4, 6, 5
    Again 13, 44
    Voiced 12, 46, 21, 11, 11, 10, 3, 5, 4, 3, 5, 5
    Voiced 9, 48, 13, 17, 8, 4, 2, 6, 5, 4, 4, 2
    Voiced 4, 48, 9, 12, 7, 2, 9, 0, 6, 5, 1, 7
    Again 3, 48
    Again 3, 48
    Again 2, 52
    Voiced 1, 50, 12, 3, 11, 11, 6, 8, 8, 3, 5, 5
    EndSpeech
    .res 2
.endproc

;; Says "INSTRUCTIONS": speech address $39BD.
.proc SayInstructions
    BeginSpeech
    Voiced 11, 42, 22, 15, 7, 5, 3, 10, 8, 6, 3, 2
    Again 12, 42
    Again 11, 42
    Voiced 8, 43, 17, 14, 0, 9, 3, 6, 4, 6, 4, 5
    Again 8, 43
    Again 7, 43
    Again 6, 44
    Unvoiced 4, 30, 15, 5, 6
    Again 4, 0
    Again 6, 0
    Again 6, 0
    Again 4, 0
    Silence
    Unvoiced 5, 20, 16, 11, 9
    Unvoiced 5, 18, 17, 8, 4
    Voiced 10, 37, 12, 21, 6, 5, 7, 9, 4, 4, 6, 6
    Voiced 12, 37, 14, 19, 8, 6, 7, 9, 2, 4, 6, 5
    Voiced 13, 37, 16, 18, 10, 7, 7, 9, 2, 4, 6, 5
    Again 11, 37
    Again 6, 42
    Silence
    Unvoiced 2, 8, 15, 5, 4
    Unvoiced 5, 22, 17, 13, 13
    Again 4, 0
    Again 7, 0
    Unvoiced 6, 24, 17, 11, 14
    Voiced 10, 44, 23, 12, 10, 8, 4, 5, 1, 4, 6, 5
    Again 13, 44
    Voiced 12, 46, 21, 11, 11, 10, 3, 5, 4, 3, 5, 5
    Voiced 8, 48, 13, 17, 8, 4, 2, 6, 5, 4, 4, 2
    Voiced 4, 48, 9, 12, 7, 2, 9, 0, 6, 5, 1, 7
    Again 3, 48
    Again 3, 48
    Again 4, 49
    Again 4, 49
    Unvoiced 3, 30, 18, 6, 9
    Again 5, 0
    Again 2, 0
    Again 1, 0
    Again 1, 0
    Unvoiced 1, 25, 18, 6, 9
    EndSpeech
.endproc

;; Says "IS": speech address $3A32.
.proc SayIs
    BeginSpeech
    Voiced 12, 38, 22, 14, 7, 3, 3, 11, 8, 6, 4, 3
    Voiced 13, 38, 21, 13, 8, 3, 3, 12, 9, 7, 7, 0
    Voiced 13, 39, 19, 15, 7, 3, 5, 10, 9, 7, 3, 0
    Voiced 14, 38, 16, 16, 5, 7, 6, 7, 11, 5, 4, 2
    Again 14, 39
    Again 14, 40
    Again 13, 42
    Voiced 13, 44, 15, 15, 8, 8, 4, 8, 7, 7, 3, 3
    Again 11, 46
    Again 11, 47
    Again 10, 47
    Again 10, 47
    Voiced 11, 47, 31, 9, 5, 7, 6, 2, 6, 3, 5, 6
    Unvoiced 7, 26, 0, 2, 7
    Unvoiced 7, 31, 8, 3, 3
    Unvoiced 7, 31, 15, 3, 5
    Unvoiced 7, 31, 11, 2, 4
    Unvoiced 6, 31, 12, 3, 6
    Unvoiced 1, 9, 15, 7, 4
    EndSpeech
    .res 2
.endproc

;; Says "IT": speech address $3A7A.
.proc SayIt
    BeginSpeech
    Voiced 13, 36, 24, 16, 7, 3, 3, 7, 8, 7, 5, 4
    Again 13, 40
    Voiced 14, 40, 22, 17, 7, 4, 4, 6, 9, 7, 5, 5
    Voiced 13, 42, 21, 19, 9, 6, 3, 4, 7, 7, 4, 5
    Voiced 13, 43, 18, 19, 6, 6, 4, 8, 11, 7, 2, 4
    Voiced 9, 45, 13, 20, 3, 8, 8, 13, 11, 3, 1, 3
    Voiced 6, 48, 17, 12, 6, 5, 7, 10, 5, 2, 6, 3
    Silence
    Silence
    Silence
    Unvoiced 5, 26, 12, 7, 8
    Again 7, 0
    Unvoiced 4, 18, 14, 9, 2
    EndSpeech
    .res 2
.endproc

;; Says "J": speech address $3AAE.
.proc SayLetterJ
    BeginSpeech
    Voiced 8, 45, 29, 26, 10, 1, 3, 0, 6, 2, 5, 6
    Unvoiced 6, 27, 17, 3, 0
    Voiced 11, 42, 27, 20, 7, 4, 3, 3, 6, 4, 6, 7
    Voiced 13, 42, 16, 19, 6, 5, 4, 5, 10, 5, 4, 4
    Again 14, 42
    Again 13, 42
    Again 13, 42
    Voiced 13, 42, 18, 16, 6, 4, 7, 8, 10, 5, 5, 0
    Again 12, 42
    Again 12, 44
    Voiced 12, 45, 21, 18, 7, 3, 6, 8, 8, 5, 4, 3
    Again 11, 48
    Voiced 9, 48, 17, 17, 2, 3, 10, 10, 11, 4, 2, 2
    Voiced 8, 49, 12, 12, 6, 6, 11, 12, 7, 3, 2, 2
    Voiced 8, 49, 16, 11, 4, 4, 10, 11, 8, 3, 1, 3
    EndSpeech
.endproc

;; Says "JOYSTICK": speech address $3AED.
.proc SayJoystick
    BeginSpeech
    Unvoiced 8, 28, 18, 5, 3
    Voiced 13, 40, 20, 14, 9, 6, 2, 7, 6, 5, 6, 6
    Voiced 14, 40, 14, 12, 10, 10, 9, 7, 3, 4, 6, 6
    Again 14, 39
    Again 14, 38
    Voiced 14, 38, 15, 14, 10, 9, 8, 6, 3, 4, 7, 5
    Voiced 13, 38, 15, 18, 8, 6, 8, 5, 6, 6, 5, 3
    Voiced 13, 40, 17, 16, 9, 4, 5, 9, 7, 6, 5, 4
    Voiced 12, 44, 16, 14, 8, 4, 7, 8, 9, 5, 2, 4
    Unvoiced 5, 31, 19, 5, 3
    Again 6, 0
    Again 5, 0
    Again 5, 0
    Again 1, 0
    Silence
    Unvoiced 6, 27, 11, 6, 4
    Voiced 12, 39, 20, 17, 8, 5, 5, 5, 6, 6, 5, 5
    Again 14, 44
    Voiced 11, 47, 17, 20, 3, 8, 6, 8, 12, 6, 4, 3
    Voiced 7, 48, 16, 22, 1, 9, 8, 9, 12, 6, 2, 3
    Voiced 3, 50, 16, 14, 5, 4, 11, 9, 8, 3, 4, 2
    Silence
    Silence
    Unvoiced 3, 13, 13, 7, 2
    Unvoiced 3, 14, 18, 4, 5
    Again 1, 0
    Silence
    EndSpeech
.endproc

;; Says "JUST": speech address $3B4C.
.proc SayJust
    BeginSpeech
    Unvoiced 9, 29, 14, 2, 0
    Voiced 13, 37, 24, 13, 6, 6, 4, 4, 7, 5, 7, 4
    Voiced 14, 39, 19, 13, 9, 5, 4, 6, 9, 7, 5, 5
    Voiced 14, 39, 16, 17, 11, 7, 7, 4, 7, 5, 5, 5
    Again 14, 40
    Again 14, 42
    Again 14, 42
    Voiced 11, 42, 15, 9, 12, 6, 7, 8, 8, 4, 1, 2
    Unvoiced 5, 31, 13, 4, 8
    Again 7, 0
    Unvoiced 7, 31, 18, 6, 5
    Unvoiced 5, 31, 24, 8, 3
    Again 3, 0
    Again 1, 0
    Silence
    Unvoiced 5, 21, 11, 7, 7
    Unvoiced 5, 29, 16, 4, 4
    Unvoiced 4, 18, 11, 9, 4
    EndSpeech
    .res 2
.endproc

;; Says "K": speech address $3B8A.
.proc SayLetterK
    BeginSpeech
    Unvoiced 9, 23, 17, 5, 4
    Again 8, 0
    Unvoiced 7, 19, 17, 6, 3
    Voiced 12, 34, 19, 22, 6, 6, 4, 7, 10, 5, 4, 4
    Again 13, 36
    Again 14, 37
    Voiced 14, 38, 20, 21, 5, 5, 5, 6, 9, 5, 3, 4
    Again 14, 39
    Again 14, 40
    Again 14, 43
    Voiced 13, 46, 15, 13, 4, 7, 11, 11, 10, 4, 1, 3
    Again 11, 48
    Again 9, 48
    Voiced 8, 49, 18, 15, 4, 4, 8, 13, 9, 5, 2, 2
    Again 8, 50
    Again 6, 50
    EndSpeech
.endproc

;; Says "KEY": speech address $3BB9.
.proc SayKey
    BeginSpeech
    Unvoiced 8, 24, 15, 3, 6
    Again 8, 0
    Again 7, 0
    Voiced 11, 31, 24, 16, 6, 3, 0, 8, 10, 7, 4, 3
    Again 12, 35
    Again 13, 36
    Again 13, 37
    Again 13, 42
    Again 13, 43
    Again 13, 45
    Again 13, 46
    Voiced 12, 47, 24, 20, 6, 4, 0, 6, 10, 7, 4, 4
    Voiced 10, 48, 19, 15, 3, 3, 4, 12, 13, 5, 1, 3
    Voiced 8, 48, 19, 9, 4, 2, 8, 15, 9, 3, 0, 3
    Again 6, 49
    Again 5, 49
    Again 6, 50
    EndSpeech
    .res 2
.endproc

;; Says "KEYBOARD": speech address $3BE9.
.proc SayKeyboard
    BeginSpeech
    Unvoiced 6, 24, 24, 8, 5
    Unvoiced 7, 23, 13, 4, 3
    Again 7, 0
    Voiced 12, 31, 26, 17, 5, 4, 0, 8, 9, 7, 6, 4
    Again 12, 33
    Again 12, 33
    Voiced 13, 33, 24, 17, 7, 3, 0, 9, 9, 7, 6, 5
    Again 11, 34
    Voiced 5, 36, 5, 13, 7, 10, 11, 6, 5, 4, 4, 3
    Again 5, 39
    Voiced 5, 42, 10, 10, 9, 15, 9, 5, 1, 2, 6, 7
    Again 9, 40
    Again 10, 40
    Again 10, 42
    Voiced 10, 43, 9, 12, 9, 15, 10, 5, 1, 2, 6, 7
    Voiced 11, 43, 12, 12, 7, 13, 10, 6, 2, 2, 5, 7
    Voiced 12, 44, 12, 14, 7, 12, 8, 7, 3, 2, 5, 7
    Voiced 12, 45, 12, 20, 10, 10, 4, 6, 4, 2, 5, 7
    Voiced 12, 47, 13, 21, 7, 7, 5, 8, 4, 3, 6, 7
    Voiced 11, 47, 13, 20, 8, 5, 5, 10, 5, 4, 6, 7
    Voiced 11, 47, 15, 22, 6, 5, 3, 10, 7, 4, 5, 7
    Voiced 9, 47, 10, 16, 5, 2, 7, 10, 10, 3, 4, 3
    Again 6, 47
    Again 5, 47
    Again 5, 47
    Again 5, 47
    EndSpeech
    .res 2
.endproc

;; Says "KNOW" or "NO": speech address $3C4F.
.proc SayNo
    BeginSpeech
    Voiced 8, 42, 15, 14, 0, 15, 9, 9, 7, 1, 2, 4
    Voiced 10, 43, 16, 15, 0, 14, 8, 10, 8, 1, 3, 4
    Voiced 9, 43, 15, 14, 0, 15, 8, 10, 7, 1, 4, 3
    Voiced 13, 42, 17, 15, 3, 10, 6, 6, 7, 4, 4, 4
    Voiced 14, 40, 13, 15, 7, 11, 6, 7, 7, 5, 5, 4
    Again 14, 39
    Again 14, 39
    Again 14, 39
    Voiced 13, 42, 10, 15, 9, 13, 8, 6, 2, 5, 6, 4
    Again 13, 42
    Again 13, 43
    Voiced 11, 45, 7, 17, 12, 13, 5, 6, 2, 5, 6, 4
    Again 10, 46
    Again 10, 47
    Voiced 8, 47, 5, 27, 13, 8, 5, 5, 4, 4, 4, 2
    Again 7, 47
    EndSpeech
    .res 2
.endproc

;; Says "L": speech address $3C8F.
.proc SayLetterL
    BeginSpeech
    Voiced 14, 39, 17, 20, 8, 7, 6, 4, 11, 5, 5, 3
    Voiced 14, 39, 18, 19, 8, 8, 7, 2, 10, 5, 5, 4
    Voiced 14, 39, 16, 17, 10, 7, 8, 3, 10, 5, 3, 4
    Again 14, 39
    Voiced 14, 42, 14, 9, 14, 12, 6, 5, 4, 5, 6, 2
    Again 14, 42
    Voiced 10, 42, 7, 27, 14, 4, 4, 7, 9, 5, 2, 2
    Again 10, 43
    Again 9, 43
    Again 9, 43
    Voiced 8, 44, 7, 28, 12, 8, 4, 3, 9, 5, 3, 2
    Voiced 7, 44, 6, 27, 14, 6, 2, 7, 8, 4, 3, 3
    Voiced 7, 44, 7, 20, 15, 9, 2, 5, 5, 5, 4, 3
    Voiced 5, 45, 6, 17, 13, 7, 5, 4, 5, 3, 3, 3
    Again 3, 45
    EndSpeech
.endproc

;; Says "LARGE": speech address $3CD0.
.proc SayLarge
    BeginSpeech
    Voiced 10, 44, 13, 12, 6, 11, 5, 3, 10, 5, 5, 2
    Voiced 11, 43, 13, 11, 5, 12, 8, 0, 12, 4, 5, 3
    Voiced 13, 42, 15, 11, 10, 11, 11, 3, 3, 6, 3, 4
    Again 14, 42
    Voiced 13, 40, 16, 12, 10, 10, 10, 4, 3, 6, 4, 4
    Voiced 13, 40, 14, 17, 10, 9, 9, 4, 4, 5, 4, 4
    Voiced 12, 42, 14, 23, 10, 4, 9, 8, 2, 5, 4, 4
    Again 13, 42
    Again 13, 42
    Voiced 13, 43, 15, 26, 7, 5, 7, 8, 2, 4, 6, 5
    Again 12, 43
    Voiced 13, 43, 16, 21, 10, 5, 3, 10, 4, 4, 5, 7
    Again 11, 44
    Voiced 8, 45, 17, 23, 8, 4, 1, 7, 8, 5, 3, 7
    Silence
    Silence
    Again 5, 0
    Again 5, 0
    Again 4, 0
    Again 4, 0
    Again 3, 0
    Again 2, 0
    EndSpeech
.endproc

;; Says "LARGER": speech address $3D19.
.proc SayLarger
    BeginSpeech
    Voiced 9, 45, 13, 11, 3, 14, 10, 4, 8, 3, 6, 1
    Voiced 11, 43, 15, 11, 3, 15, 9, 4, 8, 3, 6, 2
    Voiced 14, 42, 12, 15, 11, 12, 8, 4, 4, 6, 4, 4
    Voiced 14, 40, 14, 12, 12, 12, 6, 8, 3, 5, 6, 3
    Voiced 14, 38, 13, 19, 9, 5, 9, 8, 3, 3, 6, 4
    Again 13, 38
    Voiced 13, 38, 16, 17, 11, 4, 7, 11, 2, 3, 6, 4
    Voiced 13, 39, 17, 19, 10, 4, 5, 10, 4, 3, 6, 5
    Again 13, 40
    Again 13, 43
    Again 12, 44
    Again 9, 47
    Unvoiced 5, 22, 4, 3, 5
    Again 5, 0
    Voiced 10, 46, 15, 25, 2, 6, 8, 9, 5, 5, 6, 5
    Again 10, 47
    Voiced 8, 48, 15, 26, 2, 6, 8, 9, 4, 7, 5, 3
    Again 8, 48
    Again 7, 48
    Again 5, 48
    Again 3, 48
    EndSpeech
    .res 2
.endproc

;; Says "LARGEST": speech address $3D67.
.proc SayLargest
    BeginSpeech
    Voiced 10, 40, 11, 10, 7, 9, 11, 3, 8, 6, 3, 1
    Voiced 12, 42, 15, 8, 7, 7, 13, 4, 5, 5, 6, 2
    Voiced 13, 42, 16, 8, 6, 7, 15, 2, 7, 3, 5, 4
    Voiced 14, 40, 17, 12, 7, 12, 10, 6, 4, 5, 5, 4
    Voiced 14, 40, 15, 15, 8, 12, 11, 6, 3, 4, 5, 4
    Voiced 14, 40, 13, 19, 9, 9, 12, 4, 4, 4, 5, 3
    Again 14, 39
    Voiced 14, 39, 15, 25, 6, 6, 10, 5, 4, 5, 5, 2
    Voiced 14, 39, 17, 25, 7, 5, 6, 7, 5, 4, 5, 5
    Voiced 13, 42, 18, 26, 6, 5, 2, 6, 8, 3, 5, 4
    Voiced 8, 42, 30, 22, 9, 9, 4, 0, 2, 1, 3, 5
    Unvoiced 9, 22, 4, 3, 5
    Voiced 12, 43, 29, 19, 8, 6, 2, 1, 5, 2, 6, 6
    Voiced 11, 43, 16, 15, 6, 5, 4, 6, 12, 6, 3, 4
    Voiced 12, 45, 16, 13, 6, 8, 5, 6, 9, 7, 3, 3
    Voiced 10, 47, 12, 16, 7, 7, 5, 8, 13, 5, 2, 2
    Voiced 10, 47, 16, 10, 8, 5, 8, 4, 10, 4, 5, 3
    Unvoiced 7, 31, 9, 6, 4
    Again 7, 0
    Again 7, 0
    Again 2, 0
    Silence
    Unvoiced 1, 2, 19, 11, 8
    Unvoiced 6, 28, 11, 7, 6
    Unvoiced 4, 18, 11, 7, 3
    EndSpeech
.endproc

;; Says "LAST": speech address $3DDE.
.proc SayLast
    BeginSpeech
    Voiced 8, 44, 6, 15, 15, 4, 9, 3, 10, 4, 2, 1
    Voiced 10, 44, 8, 15, 13, 6, 10, 0, 15, 3, 2, 4
    Voiced 12, 43, 7, 24, 9, 5, 8, 8, 11, 3, 4, 2
    Voiced 14, 42, 13, 21, 9, 8, 7, 8, 12, 4, 1, 5
    Again 14, 40
    Again 14, 39
    Again 14, 39
    Again 14, 40
    Again 14, 42
    Voiced 14, 44, 16, 23, 8, 9, 4, 6, 11, 3, 2, 4
    Again 13, 44
    Again 11, 45
    Again 9, 46
    Unvoiced 5, 27, 10, 9, 6
    Again 5, 0
    Again 5, 0
    Again 4, 0
    Again 3, 0
    Again 1, 0
    Silence
    Silence
    Unvoiced 6, 18, 6, 9, 8
    Unvoiced 3, 20, 10, 10, 4
    EndSpeech
    .res 2
.endproc

;; Says "LEARN": speech address $3E1E.
.proc SayLearn
    BeginSpeech
    Voiced 10, 46, 13, 11, 6, 11, 9, 4, 3, 6, 6, 4
    Voiced 11, 44, 17, 11, 3, 8, 11, 6, 1, 4, 7, 5
    Voiced 11, 43, 9, 15, 10, 10, 9, 2, 9, 4, 4, 4
    Again 12, 42
    Voiced 13, 40, 12, 11, 11, 12, 7, 7, 5, 4, 6, 2
    Voiced 13, 38, 13, 11, 10, 10, 6, 10, 4, 4, 6, 3
    Voiced 13, 38, 14, 15, 11, 6, 3, 13, 5, 2, 5, 5
    Again 12, 39
    Again 12, 40
    Voiced 12, 42, 16, 17, 12, 5, 2, 10, 7, 2, 6, 6
    Again 12, 43
    Again 13, 45
    Voiced 13, 46, 16, 19, 9, 6, 1, 8, 8, 3, 4, 7
    Again 12, 46
    Again 12, 47
    Voiced 8, 47, 9, 11, 4, 12, 9, 6, 8, 3, 2, 3
    Again 7, 47
    Again 7, 46
    Voiced 7, 46, 10, 12, 3, 10, 7, 5, 11, 4, 3, 2
    Voiced 7, 46, 11, 11, 2, 13, 8, 6, 8, 3, 3, 4
    Voiced 8, 46, 13, 10, 8, 8, 4, 9, 9, 3, 3, 3
    EndSpeech
    .res 2
.endproc

;; Says "LEFT": speech address $3E78.
.proc SayLeft
    BeginSpeech
    Voiced 11, 43, 16, 1, 10, 13, 3, 10, 8, 5, 5, 0
    Voiced 12, 40, 15, 4, 12, 9, 3, 10, 9, 6, 4, 1
    Voiced 14, 39, 15, 17, 8, 9, 4, 6, 15, 5, 3, 3
    Again 14, 39
    Again 14, 40
    Voiced 14, 43, 17, 20, 8, 10, 4, 6, 11, 4, 4, 3
    Again 14, 45
    Voiced 11, 46, 15, 17, 8, 8, 3, 7, 8, 6, 2, 2
    Again 8, 49
    Unvoiced 3, 17, 13, 6, 4
    Again 5, 0
    Unvoiced 5, 24, 15, 7, 8
    Silence
    Silence
    Silence
    Silence
    Unvoiced 7, 23, 8, 6, 7
    Unvoiced 1, 6, 18, 9, 7
    EndSpeech
    .res 2
.endproc

;; Says "LESS": speech address $3EB2.
.proc SayLess
    BeginSpeech
    Voiced 6, 43, 8, 11, 11, 11, 7, 8, 4, 4, 5, 2
    Voiced 8, 45, 12, 8, 10, 10, 3, 7, 5, 5, 5, 4
    Voiced 10, 45, 14, 10, 5, 7, 8, 6, 2, 5, 6, 5
    Voiced 11, 44, 14, 12, 6, 7, 10, 2, 4, 5, 6, 5
    Voiced 14, 43, 17, 18, 7, 11, 4, 6, 10, 6, 6, 6
    Again 14, 43
    Again 14, 43
    Voiced 14, 42, 18, 19, 5, 12, 4, 3, 10, 4, 5, 1
    Again 14, 42
    Voiced 14, 40, 17, 21, 9, 11, 1, 5, 9, 4, 4, 4
    Voiced 10, 40, 14, 19, 8, 7, 3, 8, 12, 4, 1, 3
    Unvoiced 5, 31, 17, 8, 7
    Again 7, 0
    Unvoiced 6, 31, 16, 7, 8
    Again 7, 0
    Unvoiced 8, 31, 16, 7, 8
    Unvoiced 8, 30, 12, 9, 10
    Unvoiced 6, 28, 10, 6, 9
    Unvoiced 2, 14, 17, 10, 3
    Unvoiced 2, 17, 19, 1, 9
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "LET": speech address $3F08.
.proc SayLet
    BeginSpeech
    Voiced 9, 44, 18, 10, 7, 3, 13, 0, 6, 5, 5, 5
    Voiced 10, 44, 17, 13, 6, 3, 11, 0, 7, 5, 7, 3
    Voiced 13, 43, 19, 19, 4, 10, 7, 5, 9, 6, 6, 2
    Again 13, 43
    Again 12, 42
    Again 12, 42
    Again 12, 40
    Again 8, 39
    Silence
    Silence
    Silence
    Silence
    Unvoiced 7, 22, 8, 8, 7
    Unvoiced 4, 25, 9, 8, 6
    Unvoiced 1, 15, 19, 7, 2
    EndSpeech
.endproc

;; Says "LIKE": speech address $3F2F.
.proc SayLike
    BeginSpeech
    Voiced 5, 43, 9, 17, 11, 15, 5, 1, 11, 4, 5, 4
    Again 8, 42
    Again 10, 44
    Again 12, 43
    Again 13, 42
    Voiced 14, 40, 14, 21, 9, 11, 5, 8, 11, 3, 4, 4
    Again 14, 40
    Voiced 14, 42, 17, 21, 8, 12, 5, 6, 11, 3, 4, 4
    Voiced 14, 44, 19, 22, 8, 10, 6, 3, 11, 3, 5, 4
    Voiced 11, 47, 18, 26, 5, 9, 2, 10, 13, 2, 6, 1
    Voiced 9, 49, 20, 23, 4, 6, 3, 7, 13, 4, 2, 1
    Voiced 7, 50, 20, 22, 1, 5, 6, 8, 10, 5, 1, 2
    Silence
    Silence
    Silence
    Unvoiced 6, 19, 19, 8, 1
    Again 5, 0
    Again 4, 0
    EndSpeech
.endproc

;; Says "LIKES": speech address $3F6A.
.proc SayLikes
    BeginSpeech
    Voiced 2, 29, 14, 0, 9, 6, 12, 4, 9, 3, 4, 2
    Voiced 6, 42, 11, 8, 10, 7, 10, 0, 9, 4, 4, 6
    Voiced 8, 45, 12, 5, 13, 6, 9, 0, 12, 6, 3, 5
    Voiced 10, 44, 12, 7, 9, 9, 11, 0, 8, 5, 5, 3
    Voiced 10, 42, 13, 9, 11, 14, 10, 1, 4, 5, 7, 2
    Again 12, 42
    Voiced 13, 40, 12, 16, 13, 11, 6, 3, 10, 6, 4, 4
    Again 13, 39
    Again 12, 38
    Voiced 14, 39, 15, 15, 12, 10, 7, 3, 10, 5, 4, 4
    Voiced 14, 42, 18, 14, 12, 8, 8, 4, 7, 5, 4, 5
    Voiced 14, 45, 19, 18, 10, 8, 7, 4, 7, 5, 4, 5
    Voiced 12, 47, 18, 15, 10, 4, 7, 9, 9, 5, 4, 2
    Voiced 10, 49, 17, 20, 4, 5, 8, 10, 10, 6, 2, 3
    Again 8, 49
    Again 7, 49
    Silence
    Silence
    Silence
    Unvoiced 2, 15, 26, 4, 4
    Unvoiced 4, 14, 26, 7, 3
    Unvoiced 6, 27, 9, 10, 9
    Unvoiced 6, 31, 15, 9, 12
    Unvoiced 8, 31, 19, 7, 7
    Unvoiced 7, 31, 16, 5, 5
    Unvoiced 6, 31, 12, 5, 4
    Unvoiced 6, 31, 9, 5, 4
    EndSpeech
.endproc

;; Says "LINE": speech address $3FD5.
.proc SayLine
    BeginSpeech
    Silence
    Silence
    Voiced 8, 42, 7, 14, 15, 5, 9, 4, 8, 4, 2, 4
    Voiced 9, 40, 8, 12, 11, 11, 12, 0, 8, 4, 3, 4
    Voiced 11, 45, 10, 12, 7, 15, 9, 0, 12, 3, 6, 3
    Voiced 14, 40, 12, 13, 8, 15, 5, 1, 9, 4, 6, 4
    Voiced 14, 40, 12, 17, 10, 15, 4, 4, 10, 4, 5, 4
    Voiced 14, 42, 12, 19, 11, 14, 4, 9, 11, 4, 5, 4
    Voiced 14, 42, 12, 19, 11, 12, 5, 6, 11, 3, 2, 4
    Voiced 14, 42, 12, 18, 11, 11, 6, 10, 10, 3, 2, 4
    Voiced 14, 42, 13, 18, 11, 10, 7, 6, 9, 3, 2, 4
    Voiced 14, 42, 16, 16, 10, 9, 6, 6, 8, 3, 2, 4
    Voiced 14, 44, 18, 19, 5, 9, 5, 5, 9, 4, 3, 2
    Voiced 13, 45, 17, 21, 5, 8, 4, 10, 9, 4, 3, 2
    Voiced 12, 47, 19, 21, 5, 6, 4, 8, 10, 4, 3, 2
    Voiced 10, 49, 18, 20, 2, 7, 4, 10, 11, 4, 3, 2
    Again 9, 49
    Voiced 10, 49, 18, 15, 5, 3, 9, 6, 10, 4, 5, 1
    Voiced 6, 49, 7, 14, 5, 8, 10, 4, 10, 4, 5, 1
    Voiced 6, 49, 5, 13, 9, 6, 10, 7, 10, 3, 4, 2
    Voiced 7, 49, 15, 18, 5, 5, 5, 5, 11, 4, 5, 1
    EndSpeech
    .res 2
.endproc

;; Says "LOAD": speech address $404B.
.proc SayLoad
    BeginSpeech
    Voiced 8, 39, 12, 10, 7, 8, 13, 0, 6, 3, 6, 6
    Voiced 11, 47, 15, 12, 2, 12, 11, 1, 6, 3, 6, 6
    Voiced 11, 45, 18, 14, 0, 11, 12, 2, 9, 4, 7, 6
    Voiced 13, 42, 17, 13, 4, 13, 14, 2, 9, 4, 7, 6
    Voiced 13, 42, 12, 12, 7, 15, 12, 0, 9, 4, 7, 6
    Voiced 12, 40, 10, 16, 11, 13, 10, 0, 4, 4, 6, 6
    Voiced 12, 40, 11, 17, 11, 12, 10, 1, 1, 3, 7, 7
    Voiced 11, 42, 10, 15, 11, 12, 10, 2, 1, 3, 7, 7
    Voiced 11, 42, 10, 12, 11, 12, 10, 2, 1, 5, 6, 5
    Voiced 11, 44, 11, 12, 8, 13, 9, 1, 1, 4, 7, 6
    Voiced 10, 46, 13, 11, 7, 13, 7, 6, 0, 5, 7, 4
    Voiced 9, 47, 13, 9, 8, 14, 3, 7, 0, 5, 7, 3
    Voiced 9, 49, 14, 10, 6, 12, 8, 9, 0, 5, 7, 4
    Voiced 9, 50, 13, 13, 3, 12, 12, 7, 4, 3, 6, 3
    Voiced 8, 50, 15, 12, 2, 10, 10, 9, 1, 4, 5, 2
    Voiced 3, 50, 5, 10, 8, 9, 11, 6, 9, 4, 5, 2
    Voiced 5, 50, 5, 9, 10, 10, 6, 7, 12, 2, 4, 2
    Voiced 3, 50, 5, 9, 8, 9, 9, 7, 5, 3, 4, 4
    Voiced 8, 50, 23, 14, 8, 7, 4, 5, 4, 4, 4, 5
    Again 6, 46
    Voiced 4, 45, 19, 16, 6, 7, 7, 3, 9, 4, 5, 2
    Voiced 1, 47, 19, 13, 7, 6, 6, 0, 2, 2, 4, 4
    EndSpeech
    .res 2
.endproc

;; Says "LONG": speech address $40D3.
.proc SayLong
    BeginSpeech
    Voiced 9, 45, 16, 13, 1, 11, 11, 0, 9, 4, 7, 6
    Voiced 9, 46, 18, 14, 0, 12, 12, 0, 8, 2, 7, 6
    Voiced 12, 45, 13, 11, 6, 11, 11, 1, 9, 1, 5, 5
    Voiced 13, 43, 10, 17, 11, 15, 9, 0, 8, 5, 5, 5
    Voiced 12, 42, 9, 24, 13, 12, 7, 0, 8, 5, 5, 3
    Voiced 12, 40, 11, 13, 15, 14, 7, 2, 6, 4, 6, 3
    Voiced 13, 38, 13, 10, 15, 15, 6, 2, 6, 4, 6, 3
    Voiced 12, 38, 15, 8, 13, 15, 6, 1, 8, 5, 5, 3
    Again 12, 39
    Voiced 11, 40, 11, 17, 15, 12, 3, 5, 11, 4, 6, 0
    Voiced 12, 42, 10, 21, 14, 9, 4, 5, 8, 4, 4, 2
    Voiced 12, 44, 11, 17, 14, 11, 5, 5, 7, 5, 5, 3
    Voiced 14, 45, 12, 19, 13, 10, 5, 5, 5, 5, 5, 3
    Voiced 11, 46, 12, 18, 11, 9, 8, 6, 2, 5, 6, 3
    Voiced 8, 47, 15, 16, 0, 14, 7, 5, 6, 5, 3, 4
    Again 7, 47
    Voiced 7, 47, 13, 15, 0, 15, 8, 5, 5, 4, 3, 3
    Voiced 7, 46, 11, 14, 2, 15, 7, 5, 6, 2, 4, 3
    Again 7, 46
    Again 6, 47
    EndSpeech
.endproc

;; Says "LOOK": speech address $413D.
.proc SayLook
    BeginSpeech
    Voiced 6, 44, 9, 11, 9, 11, 8, 0, 9, 7, 3, 4
    Voiced 9, 44, 14, 7, 7, 10, 10, 0, 5, 5, 6, 6
    Voiced 11, 43, 17, 10, 3, 12, 9, 0, 5, 4, 7, 5
    Voiced 11, 38, 18, 10, 2, 11, 11, 1, 2, 4, 7, 6
    Voiced 12, 38, 16, 7, 8, 13, 8, 4, 4, 5, 4, 5
    Voiced 12, 38, 13, 6, 12, 15, 3, 4, 9, 6, 5, 2
    Voiced 11, 38, 11, 9, 15, 11, 0, 9, 11, 5, 4, 2
    Voiced 12, 40, 13, 8, 13, 13, 5, 5, 5, 6, 6, 4
    Again 11, 43
    Voiced 10, 46, 14, 9, 11, 11, 7, 7, 2, 6, 7, 4
    Voiced 7, 48, 11, 13, 10, 8, 9, 5, 4, 5, 6, 3
    Silence
    Silence
    Silence
    Unvoiced 5, 19, 27, 6, 5
    Unvoiced 5, 17, 17, 6, 2
    Unvoiced 4, 20, 15, 10, 0
    Unvoiced 3, 20, 17, 8, 2
    Unvoiced 1, 13, 15, 4, 3
    EndSpeech
.endproc

;; Says "LOOKS": speech address $4191.
.proc SayLooks
    BeginSpeech
    Voiced 6, 44, 9, 11, 9, 11, 8, 0, 9, 7, 3, 4
    Voiced 9, 44, 14, 7, 7, 10, 10, 0, 5, 5, 6, 6
    Voiced 11, 43, 17, 10, 3, 12, 9, 0, 5, 4, 7, 5
    Voiced 11, 38, 18, 10, 2, 11, 11, 1, 2, 4, 7, 6
    Voiced 12, 38, 16, 7, 8, 13, 8, 4, 4, 5, 4, 5
    Voiced 12, 38, 13, 6, 12, 15, 3, 4, 9, 6, 5, 2
    Voiced 11, 38, 11, 9, 15, 11, 0, 9, 11, 5, 4, 2
    Voiced 12, 40, 13, 8, 13, 13, 5, 5, 5, 6, 6, 4
    Again 11, 43
    Voiced 10, 46, 14, 9, 11, 11, 7, 7, 2, 6, 7, 4
    Voiced 7, 48, 11, 13, 10, 8, 9, 5, 4, 5, 6, 3
    Silence
    Silence
    Silence
    Unvoiced 2, 14, 29, 10, 3
    Unvoiced 3, 27, 10, 6, 9
    Unvoiced 3, 31, 19, 7, 9
    Again 3, 0
    Again 3, 0
    Again 3, 0
    Again 3, 0
    Again 2, 0
    EndSpeech
    .res 2
.endproc

;; Says "LOWER": speech address $41E7.
.proc SayLower
    BeginSpeech
    Voiced 9, 47, 20, 16, 0, 13, 9, 7, 2, 0, 7, 7
    Again 11, 46
    Again 12, 44
    Voiced 12, 42, 9, 16, 9, 15, 10, 0, 5, 5, 5, 6
    Again 12, 42
    Again 12, 37
    Again 11, 37
    Again 10, 37
    Voiced 8, 39, 7, 20, 10, 15, 4, 0, 7, 5, 7, 5
    Voiced 9, 42, 8, 19, 6, 15, 4, 5, 3, 4, 7, 4
    Voiced 10, 45, 8, 23, 7, 9, 12, 9, 5, 4, 7, 4
    Again 9, 48
    Voiced 8, 50, 7, 25, 7, 11, 13, 8, 7, 2, 3, 5
    Voiced 7, 52, 9, 22, 5, 6, 15, 8, 3, 4, 5, 4
    Voiced 6, 52, 11, 22, 3, 7, 15, 10, 5, 2, 5, 4
    Voiced 6, 52, 12, 20, 5, 5, 9, 14, 6, 1, 3, 3
    Voiced 7, 56, 15, 22, 6, 3, 6, 5, 11, 3, 3, 2
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "M": speech address $4233.
.proc SayLetterM
    BeginSpeech
    Voiced 11, 34, 19, 15, 4, 5, 8, 10, 10, 5, 1, 2
    Voiced 13, 37, 19, 18, 5, 4, 7, 9, 10, 6, 1, 2
    Again 14, 37
    Voiced 13, 38, 19, 18, 4, 9, 6, 7, 9, 5, 3, 2
    Voiced 14, 40, 17, 14, 9, 9, 7, 5, 5, 4, 5, 4
    Again 13, 42
    Voiced 12, 44, 12, 18, 12, 7, 7, 4, 6, 4, 5, 2
    Voiced 9, 45, 11, 13, 2, 10, 7, 3, 11, 4, 6, 6
    Again 9, 46
    Again 9, 47
    Again 8, 47
    Again 6, 47
    Again 6, 48
    Again 5, 49
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "MADE": speech address $4267.
.proc SayMade
    BeginSpeech
    Voiced 5, 49, 11, 13, 2, 10, 7, 3, 11, 4, 6, 6
    Voiced 7, 46, 13, 14, 1, 11, 4, 5, 8, 5, 5, 5
    Voiced 10, 44, 15, 16, 1, 11, 3, 4, 7, 4, 5, 5
    Voiced 14, 42, 20, 26, 7, 8, 2, 5, 10, 4, 5, 4
    Again 14, 40
    Again 14, 39
    Voiced 14, 39, 21, 24, 4, 5, 3, 9, 12, 5, 3, 4
    Again 13, 40
    Again 12, 42
    Again 12, 44
    Again 12, 45
    Voiced 9, 47, 20, 20, 2, 4, 4, 11, 12, 6, 2, 3
    Again 9, 47
    Again 8, 48
    Silence
    Silence
    Voiced 3, 49, 5, 10, 9, 8, 10, 8, 8, 3, 4, 4
    Again 6, 49
    Voiced 7, 49, 16, 11, 6, 7, 6, 10, 7, 6, 3, 1
    Voiced 4, 49, 17, 19, 4, 6, 3, 4, 10, 4, 4, 3
    Silence
    EndSpeech
.endproc

;; Says "MAGENTA": speech address $42AE.
.proc SayMagenta
    BeginSpeech
    Voiced 4, 40, 5, 12, 8, 9, 15, 6, 7, 3, 4, 4
    Voiced 11, 46, 10, 17, 8, 11, 7, 3, 10, 4, 4, 2
    Voiced 13, 46, 16, 17, 5, 11, 8, 3, 7, 5, 7, 3
    Voiced 14, 46, 19, 17, 6, 9, 5, 6, 4, 5, 6, 2
    Voiced 10, 46, 17, 15, 3, 6, 6, 3, 6, 4, 7, 1
    Voiced 4, 47, 3, 13, 8, 13, 12, 7, 6, 3, 3, 1
    Voiced 3, 48, 5, 9, 10, 9, 9, 8, 10, 3, 3, 2
    Unvoiced 5, 22, 4, 1, 3
    Again 6, 0
    Voiced 13, 42, 21, 17, 6, 6, 4, 4, 7, 7, 5, 4
    Voiced 13, 37, 16, 14, 5, 9, 7, 8, 10, 5, 2, 2
    Voiced 13, 37, 15, 16, 5, 12, 7, 6, 12, 2, 3, 1
    Voiced 13, 37, 15, 17, 6, 9, 5, 7, 10, 3, 3, 3
    Again 11, 37
    Voiced 6, 39, 7, 12, 6, 14, 11, 2, 9, 3, 2, 3
    Unvoiced 6, 20, 13, 5, 4
    Unvoiced 6, 15, 3, 7, 6
    Voiced 13, 43, 16, 18, 4, 11, 5, 5, 12, 4, 5, 3
    Again 14, 46
    Voiced 13, 50, 15, 18, 5, 12, 8, 4, 9, 6, 4, 4
    Voiced 9, 51, 14, 16, 7, 8, 10, 5, 5, 4, 2, 3
    Voiced 9, 53, 16, 19, 6, 7, 10, 2, 8, 5, 2, 2
    Voiced 9, 53, 17, 20, 3, 9, 8, 6, 8, 2, 4, 5
    Voiced 6, 51, 13, 18, 5, 6, 8, 3, 10, 3, 2, 4
    EndSpeech
.endproc

;; Says "MAKE": speech address $432E.
.proc SayMake
    BeginSpeech
    Voiced 4, 44, 7, 13, 4, 12, 12, 3, 11, 4, 4, 3
    Voiced 8, 46, 13, 14, 1, 10, 7, 6, 9, 3, 6, 4
    Voiced 9, 44, 14, 15, 1, 10, 4, 6, 9, 3, 7, 4
    Voiced 14, 42, 20, 20, 7, 8, 7, 5, 2, 6, 6, 5
    Voiced 14, 40, 20, 20, 7, 7, 6, 5, 7, 6, 4, 5
    Voiced 14, 38, 20, 19, 6, 6, 6, 5, 11, 6, 3, 4
    Again 14, 38
    Voiced 14, 38, 21, 21, 6, 4, 5, 5, 13, 6, 3, 3
    Voiced 14, 42, 22, 24, 8, 4, 4, 3, 10, 7, 5, 4
    Voiced 12, 45, 20, 18, 4, 2, 6, 10, 11, 6, 2, 2
    Again 10, 47
    Voiced 7, 50, 20, 21, 2, 0, 8, 9, 13, 4, 4, 3
    Silence
    Silence
    Silence
    Silence
    Unvoiced 6, 18, 21, 5, 3
    Unvoiced 5, 17, 22, 5, 1
    Unvoiced 4, 19, 19, 9, 0
    EndSpeech
.endproc

;; Says "ME": speech address $437D.
.proc SayMe
    BeginSpeech
    Voiced 3, 46, 10, 13, 2, 9, 11, 9, 5, 4, 6, 3
    Voiced 6, 45, 19, 24, 0, 6, 5, 6, 3, 5, 3, 7
    Again 11, 45
    Again 12, 43
    Voiced 13, 42, 23, 23, 10, 5, 0, 3, 4, 7, 5, 5
    Again 13, 42
    Again 12, 42
    Again 11, 42
    Again 11, 45
    Again 11, 45
    Again 10, 45
    Voiced 10, 45, 22, 22, 8, 3, 0, 6, 7, 7, 4, 4
    Voiced 10, 45, 21, 20, 4, 2, 4, 9, 10, 6, 2, 3
    Voiced 8, 47, 17, 15, 0, 7, 9, 11, 11, 3, 0, 3
    Voiced 6, 47, 16, 13, 0, 7, 9, 10, 9, 2, 2, 3
    Voiced 3, 47, 18, 18, 1, 3, 3, 5, 11, 2, 3, 4
    EndSpeech
    .res 2
.endproc

;; Says "MEAN": speech address $43BD.
.proc SayMean
    BeginSpeech
    Voiced 7, 45, 12, 14, 0, 10, 10, 6, 8, 4, 4, 3
    Voiced 9, 45, 14, 16, 0, 10, 5, 7, 6, 4, 5, 3
    Voiced 12, 45, 18, 18, 5, 5, 5, 6, 5, 5, 5, 4
    Voiced 14, 42, 22, 20, 9, 4, 1, 5, 6, 7, 5, 3
    Again 14, 42
    Again 14, 42
    Again 13, 42
    Voiced 12, 42, 21, 13, 4, 3, 4, 13, 12, 4, 0, 3
    Again 13, 42
    Again 11, 43
    Again 12, 44
    Again 12, 45
    Again 12, 46
    Voiced 8, 46, 13, 14, 0, 10, 10, 5, 11, 2, 3, 3
    Again 8, 47
    Voiced 8, 47, 13, 14, 1, 11, 6, 8, 10, 2, 4, 3
    Voiced 5, 47, 9, 13, 4, 12, 9, 5, 11, 3, 2, 2
    Voiced 6, 47, 19, 11, 10, 0, 5, 2, 8, 5, 4, 3
    EndSpeech
    .res 2
.endproc

;; Says "MEMORY": speech address $4405.
.proc SayMemory
    BeginSpeech
    Voiced 2, 43, 10, 13, 3, 6, 9, 2, 9, 4, 7, 5
    Voiced 3, 40, 12, 15, 1, 7, 8, 4, 9, 4, 5, 5
    Voiced 8, 42, 18, 19, 6, 8, 5, 5, 6, 5, 5, 4
    Again 14, 42
    Again 14, 42
    Again 14, 40
    Voiced 13, 39, 20, 21, 6, 11, 6, 1, 8, 4, 4, 6
    Voiced 7, 42, 14, 18, 2, 10, 2, 3, 8, 4, 4, 6
    Voiced 6, 42, 15, 19, 1, 9, 4, 4, 4, 5, 4, 3
    Again 9, 43
    Voiced 9, 44, 13, 27, 2, 10, 6, 8, 3, 3, 5, 4
    Again 9, 45
    Again 8, 46
    Voiced 8, 46, 13, 26, 2, 10, 6, 9, 4, 3, 6, 4
    Voiced 8, 47, 15, 25, 2, 9, 3, 12, 4, 5, 6, 2
    Voiced 9, 47, 16, 23, 4, 7, 5, 8, 7, 6, 4, 6
    Voiced 8, 48, 18, 20, 3, 8, 4, 9, 11, 6, 3, 3
    Voiced 7, 48, 17, 18, 2, 6, 7, 10, 12, 4, 2, 3
    Voiced 5, 48, 17, 13, 3, 5, 9, 11, 10, 4, 0, 3
    Voiced 5, 48, 19, 16, 0, 6, 8, 8, 12, 2, 1, 5
    Voiced 6, 49, 20, 18, 0, 6, 8, 8, 12, 2, 2, 5
    EndSpeech
.endproc

;; Says "MESSAGE": speech address $446C.
.proc SayMessage
    BeginSpeech
    Voiced 6, 46, 11, 14, 0, 10, 10, 4, 9, 4, 3, 3
    Voiced 8, 46, 14, 16, 0, 11, 5, 5, 11, 3, 4, 4
    Voiced 11, 45, 16, 18, 1, 8, 5, 3, 4, 4, 6, 4
    Voiced 14, 43, 20, 21, 7, 11, 5, 4, 7, 5, 5, 4
    Again 14, 42
    Voiced 14, 42, 19, 20, 7, 10, 5, 2, 12, 4, 5, 3
    Voiced 12, 42, 15, 14, 8, 6, 9, 3, 14, 2, 2, 3
    Again 8, 42
    Unvoiced 6, 30, 10, 7, 5
    Unvoiced 6, 30, 17, 6, 2
    Unvoiced 6, 30, 11, 7, 5
    Unvoiced 4, 21, 4, 7, 3
    Voiced 12, 44, 19, 20, 5, 7, 5, 4, 7, 7, 4, 5
    Again 13, 46
    Again 12, 48
    Again 9, 49
    Voiced 8, 50, 16, 11, 6, 3, 7, 7, 7, 6, 4, 0
    Voiced 7, 50, 9, 9, 7, 4, 6, 10, 10, 4, 4, 0
    Voiced 3, 50, 7, 9, 9, 7, 10, 7, 8, 3, 3, 3
    Voiced 10, 50, 27, 19, 5, 0, 4, 4, 9, 3, 4, 4
    Unvoiced 5, 27, 23, 5, 1
    Unvoiced 5, 28, 24, 8, 2
    Unvoiced 5, 26, 19, 4, 3
    Unvoiced 2, 18, 10, 5, 4
    Silence
    Silence
    EndSpeech
.endproc

;; Says "MESSAGES": speech address $44D7.
.proc SayMessages
    BeginSpeech
    Voiced 7, 47, 6, 15, 7, 5, 8, 6, 10, 4, 4, 1
    Voiced 9, 47, 13, 17, 1, 8, 5, 4, 8, 4, 5, 3
    Voiced 9, 45, 15, 18, 4, 7, 4, 5, 1, 5, 5, 5
    Voiced 12, 44, 20, 18, 9, 8, 5, 6, 3, 4, 4, 5
    Again 14, 42
    Voiced 12, 40, 19, 22, 8, 10, 6, 1, 9, 4, 5, 5
    Voiced 12, 37, 15, 21, 6, 7, 4, 8, 12, 2, 4, 3
    Voiced 10, 37, 18, 14, 11, 2, 5, 0, 11, 4, 2, 4
    Unvoiced 7, 26, 1, 5, 4
    Again 6, 0
    Again 6, 0
    Voiced 8, 33, 21, 14, 8, 5, 5, 5, 3, 5, 6, 5
    Again 14, 42
    Voiced 13, 43, 23, 16, 8, 5, 4, 6, 0, 4, 7, 6
    Voiced 8, 46, 20, 9, 5, 5, 3, 7, 4, 5, 6, 5
    Voiced 4, 47, 13, 3, 6, 9, 9, 8, 8, 2, 4, 1
    Unvoiced 6, 23, 4, 0, 6
    Voiced 12, 45, 22, 18, 7, 6, 6, 6, 1, 5, 6, 7
    Again 14, 46
    Again 13, 46
    Again 12, 47
    Voiced 10, 47, 15, 14, 4, 10, 6, 5, 9, 6, 4, 5
    Voiced 8, 48, 16, 5, 9, 8, 7, 7, 8, 4, 7, 1
    Voiced 9, 48, 30, 5, 3, 8, 8, 7, 8, 4, 5, 4
    Unvoiced 5, 28, 0, 3, 4
    Unvoiced 3, 31, 12, 3, 5
    Unvoiced 2, 31, 10, 4, 5
    EndSpeech
.endproc

;; Says "MIDDLE": speech address $4551.
.proc SayMiddle
    BeginSpeech
    Voiced 9, 45, 19, 22, 0, 8, 3, 5, 4, 4, 4, 6
    Voiced 11, 43, 17, 19, 0, 6, 8, 4, 5, 5, 2, 7
    Voiced 14, 40, 17, 18, 5, 8, 5, 7, 14, 4, 3, 2
    Again 14, 39
    Again 14, 38
    Voiced 11, 39, 13, 17, 6, 10, 6, 2, 13, 4, 2, 5
    Voiced 11, 43, 15, 6, 10, 8, 10, 6, 2, 5, 5, 5
    Again 12, 42
    Voiced 11, 42, 9, 13, 15, 11, 6, 3, 4, 5, 5, 4
    Again 11, 44
    Again 10, 46
    Voiced 9, 47, 9, 12, 15, 13, 4, 4, 7, 4, 6, 4
    Voiced 8, 49, 11, 9, 13, 15, 7, 3, 2, 5, 7, 4
    Voiced 8, 50, 11, 8, 15, 12, 5, 4, 3, 6, 4, 2
    EndSpeech
    .res 2
.endproc

;; Says "MIGHT": speech address $4593.
.proc SayMight
    BeginSpeech
    Voiced 7, 46, 13, 14, 5, 11, 2, 5, 3, 4, 5, 3
    Voiced 8, 46, 14, 13, 4, 11, 3, 5, 3, 3, 3, 5
    Again 9, 45
    Again 9, 43
    Voiced 14, 42, 16, 18, 11, 9, 8, 4, 10, 4, 3, 4
    Again 14, 42
    Voiced 14, 42, 16, 21, 10, 9, 7, 4, 10, 4, 3, 4
    Voiced 14, 42, 18, 23, 9, 9, 6, 4, 9, 5, 2, 4
    Voiced 13, 43, 19, 24, 6, 7, 5, 4, 11, 4, 3, 4
    Voiced 12, 43, 19, 20, 5, 4, 6, 7, 10, 5, 2, 3
    Voiced 9, 43, 17, 15, 4, 4, 9, 11, 9, 5, 0, 3
    Voiced 6, 42, 17, 9, 6, 5, 7, 4, 7, 2, 4, 3
    Silence
    Silence
    Silence
    Unvoiced 3, 18, 11, 8, 2
    Unvoiced 3, 23, 12, 5, 6
    Unvoiced 2, 17, 16, 5, 3
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "MODULE": speech address $45DF.
.proc SayModule
    BeginSpeech
    Voiced 7, 44, 10, 14, 4, 11, 4, 5, 7, 2, 5, 4
    Voiced 8, 45, 13, 14, 4, 11, 4, 5, 3, 2, 3, 5
    Voiced 9, 45, 12, 14, 5, 11, 4, 4, 6, 2, 4, 5
    Again 12, 44
    Voiced 14, 43, 18, 16, 8, 11, 8, 2, 10, 3, 3, 5
    Again 14, 42
    Again 14, 42
    Voiced 14, 40, 17, 16, 9, 10, 8, 2, 10, 4, 3, 4
    Voiced 14, 40, 18, 14, 12, 4, 7, 1, 10, 4, 4, 5
    Voiced 7, 42, 10, 17, 5, 2, 8, 8, 12, 3, 3, 3
    Voiced 3, 42, 2, 15, 12, 7, 9, 7, 9, 2, 2, 3
    Unvoiced 6, 18, 4, 3, 5
    Voiced 13, 44, 18, 16, 6, 5, 4, 8, 5, 4, 5, 6
    Again 13, 44
    Voiced 12, 44, 16, 11, 6, 8, 7, 11, 1, 4, 5, 6
    Again 12, 45
    Voiced 10, 46, 13, 11, 8, 11, 7, 9, 0, 5, 6, 5
    Voiced 9, 47, 8, 18, 12, 12, 3, 7, 6, 4, 7, 3
    Voiced 9, 51, 8, 17, 10, 13, 9, 6, 2, 3, 7, 6
    Voiced 6, 51, 8, 18, 8, 15, 11, 3, 2, 3, 6, 4
    EndSpeech
.endproc

;; Says "MORE": speech address $4642.
.proc SayMore
    BeginSpeech
    Voiced 8, 45, 18, 15, 0, 12, 6, 5, 3, 2, 3, 6
    Voiced 8, 45, 16, 13, 0, 11, 7, 5, 4, 2, 3, 6
    Again 11, 43
    Voiced 9, 42, 6, 29, 11, 6, 3, 2, 12, 5, 3, 4
    Again 9, 42
    Voiced 8, 42, 6, 29, 9, 10, 0, 3, 15, 4, 4, 4
    Again 8, 42
    Voiced 9, 42, 7, 24, 10, 14, 3, 1, 7, 5, 5, 5
    Voiced 11, 43, 8, 19, 9, 12, 9, 4, 3, 3, 5, 7
    Voiced 12, 44, 11, 19, 7, 10, 10, 7, 3, 2, 4, 7
    Voiced 10, 46, 10, 25, 4, 9, 13, 4, 5, 4, 6, 5
    Again 9, 48
    Voiced 9, 48, 12, 26, 4, 7, 13, 6, 4, 4, 7, 4
    Voiced 7, 49, 11, 24, 4, 6, 15, 3, 9, 2, 6, 2
    Voiced 8, 48, 13, 23, 4, 4, 13, 6, 7, 2, 5, 3
    Voiced 6, 47, 16, 26, 2, 3, 8, 5, 8, 2, 6, 3
    EndSpeech
.endproc

;; Says "MOST": speech address $4693.
.proc SayMost
    BeginSpeech
    Voiced 11, 44, 18, 15, 1, 9, 4, 6, 3, 3, 3, 5
    Voiced 10, 43, 13, 14, 9, 14, 6, 3, 5, 6, 5, 4
    Again 13, 42
    Voiced 10, 40, 8, 27, 11, 6, 3, 10, 11, 4, 2, 1
    Again 10, 39
    Again 10, 39
    Voiced 10, 42, 14, 9, 8, 13, 6, 7, 0, 5, 7, 5
    Again 10, 43
    Again 9, 45
    Voiced 6, 47, 8, 16, 10, 9, 4, 7, 6, 5, 5, 2
    Unvoiced 4, 26, 10, 8, 5
    Again 6, 0
    Unvoiced 7, 31, 17, 8, 6
    Again 6, 0
    Again 7, 0
    Again 6, 0
    Again 4, 0
    Again 2, 0
    Unvoiced 2, 13, 8, 4, 6
    Unvoiced 6, 26, 12, 2, 7
    Unvoiced 4, 21, 10, 8, 7
    Silence
    Silence
    Silence
    Silence
    Voiced 2, 47, 19, 13, 7, 6, 7, 5, 6, 2, 4, 3
    EndSpeech
    .res 2
.endproc

;; Says "MOVE": speech address $46DF.
.proc SayMove
    BeginSpeech
    Voiced 10, 42, 18, 14, 1, 7, 5, 9, 0, 2, 7, 5
    Voiced 10, 43, 19, 15, 0, 6, 6, 12, 0, 4, 4, 6
    Voiced 11, 42, 9, 15, 13, 8, 4, 5, 10, 5, 4, 6
    Again 13, 38
    Again 12, 37
    Voiced 11, 36, 8, 17, 12, 7, 5, 5, 9, 5, 3, 3
    Voiced 10, 36, 7, 21, 11, 3, 6, 9, 9, 5, 2, 3
    Voiced 10, 38, 8, 22, 10, 4, 3, 7, 11, 5, 5, 2
    Voiced 10, 42, 9, 12, 11, 12, 1, 7, 6, 6, 6, 2
    Voiced 11, 43, 17, 6, 5, 15, 3, 6, 4, 5, 6, 7
    Voiced 11, 46, 16, 9, 5, 12, 6, 9, 0, 4, 6, 7
    Again 10, 48
    Again 10, 48
    Again 9, 48
    Voiced 8, 50, 13, 10, 8, 11, 5, 7, 0, 5, 6, 5
    Voiced 7, 51, 12, 12, 7, 7, 8, 6, 8, 2, 3, 4
    Unvoiced 1, 5, 8, 9, 4
    Unvoiced 2, 16, 13, 8, 5
    Unvoiced 4, 16, 14, 7, 5
    Unvoiced 2, 15, 19, 8, 4
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "MUST": speech address $473D.
.proc SayMust
    BeginSpeech
    Voiced 5, 49, 8, 10, 4, 9, 10, 5, 7, 3, 5, 5
    Voiced 7, 44, 16, 13, 1, 10, 5, 7, 4, 3, 4, 4
    Voiced 8, 43, 17, 13, 1, 11, 5, 6, 1, 3, 3, 5
    Voiced 12, 43, 15, 13, 8, 15, 6, 4, 3, 6, 6, 3
    Again 13, 42
    Voiced 13, 40, 14, 14, 10, 14, 6, 5, 6, 5, 4, 3
    Again 13, 40
    Again 13, 42
    Again 13, 43
    Voiced 12, 45, 14, 16, 7, 10, 5, 6, 11, 2, 2, 4
    Voiced 8, 47, 19, 13, 9, 6, 4, 1, 9, 2, 4, 4
    Unvoiced 3, 28, 9, 9, 5
    Again 4, 0
    Again 5, 0
    Again 5, 0
    Unvoiced 2, 1, 16, 8, 15
    Unvoiced 1, 1, 14, 9, 7
    Silence
    Silence
    Unvoiced 1, 9, 11, 9, 6
    Unvoiced 5, 28, 9, 5, 7
    EndSpeech
.endproc

;; Says "N": speech address $4786.
.proc SayLetterN
    BeginSpeech
    Voiced 13, 40, 18, 11, 9, 5, 5, 15, 8, 4, 3, 2
    Voiced 14, 39, 18, 20, 7, 5, 6, 6, 10, 6, 2, 5
    Voiced 14, 39, 18, 22, 6, 8, 3, 7, 12, 4, 3, 3
    Again 14, 39
    Again 13, 40
    Again 13, 42
    Voiced 14, 44, 18, 19, 7, 8, 4, 5, 7, 6, 3, 3
    Again 13, 45
    Voiced 11, 47, 12, 16, 5, 7, 5, 5, 9, 5, 3, 3
    Again 7, 48
    Again 6, 48
    Again 6, 49
    Voiced 6, 49, 15, 15, 2, 7, 5, 3, 9, 3, 4, 5
    Again 5, 50
    Voiced 3, 50, 9, 11, 3, 10, 11, 4, 9, 3, 2, 3
    EndSpeech
    .res 2
.endproc

;; Says "NAME": speech address $47C0.
.proc SayName
    BeginSpeech
    Voiced 7, 45, 16, 11, 2, 6, 7, 15, 3, 4, 3, 4
    Voiced 9, 46, 16, 13, 0, 6, 8, 11, 6, 5, 4, 4
    Voiced 10, 46, 18, 16, 0, 4, 7, 11, 6, 5, 2, 6
    Again 10, 46
    Again 10, 45
    Again 9, 45
    Voiced 10, 44, 21, 15, 9, 6, 4, 6, 6, 7, 4, 2
    Again 12, 42
    Voiced 13, 42, 22, 16, 10, 6, 4, 5, 6, 6, 4, 3
    Again 13, 40
    Again 13, 40
    Voiced 12, 40, 24, 16, 9, 4, 3, 7, 8, 6, 4, 3
    Again 12, 42
    Again 13, 42
    Voiced 12, 44, 27, 18, 8, 6, 0, 6, 7, 6, 4, 2
    Again 12, 46
    Voiced 11, 47, 25, 19, 9, 5, 0, 7, 7, 6, 5, 3
    Voiced 11, 48, 21, 25, 7, 2, 3, 7, 7, 6, 3, 2
    Voiced 7, 48, 12, 14, 0, 12, 7, 3, 11, 4, 4, 4
    Again 6, 48
    Voiced 6, 49, 13, 15, 1, 12, 4, 4, 11, 4, 5, 4
    Voiced 6, 49, 9, 16, 4, 8, 6, 4, 9, 5, 5, 3
    Voiced 5, 49, 7, 13, 4, 11, 9, 5, 9, 3, 5, 3
    Voiced 6, 46, 9, 13, 7, 6, 8, 8, 7, 4, 4, 2
    Voiced 5, 45, 14, 18, 6, 2, 3, 5, 8, 4, 2, 6
    Voiced 4, 45, 16, 26, 8, 2, 5, 6, 8, 3, 2, 3
    Silence
    EndSpeech
.endproc

;; Says "NEAR": speech address $4833.
.proc SayNear
    BeginSpeech
    Voiced 4, 43, 6, 13, 4, 14, 12, 4, 6, 3, 1, 2
    Voiced 6, 42, 7, 13, 3, 11, 9, 6, 8, 5, 1, 3
    Voiced 6, 42, 9, 13, 3, 8, 10, 7, 6, 6, 1, 3
    Voiced 8, 42, 12, 12, 3, 6, 10, 8, 6, 5, 2, 2
    Voiced 12, 39, 22, 20, 9, 3, 3, 5, 7, 6, 5, 3
    Again 14, 38
    Again 14, 38
    Voiced 14, 38, 20, 23, 9, 4, 2, 6, 7, 5, 7, 5
    Again 14, 39
    Again 14, 40
    Voiced 14, 42, 18, 24, 9, 4, 4, 8, 4, 4, 6, 7
    Again 14, 45
    Again 14, 46
    Again 13, 47
    Voiced 11, 47, 14, 20, 6, 5, 5, 15, 6, 3, 5, 4
    Again 10, 48
    Again 9, 48
    Again 7, 47
    Voiced 5, 47, 13, 15, 5, 3, 4, 10, 7, 3, 5, 1
    Voiced 5, 46, 16, 21, 7, 2, 2, 3, 4, 3, 4, 2
    EndSpeech
.endproc

;; Says "NEED": speech address $4880.
.proc SayNeed
    BeginSpeech
    Voiced 8, 46, 16, 14, 0, 7, 9, 11, 6, 4, 2, 4
    Again 9, 44
    Voiced 10, 42, 15, 13, 0, 8, 10, 10, 6, 4, 2, 3
    Voiced 13, 42, 21, 10, 5, 4, 2, 11, 8, 5, 4, 3
    Voiced 14, 40, 22, 8, 3, 5, 5, 15, 11, 4, 1, 2
    Again 11, 38
    Again 12, 38
    Again 12, 38
    Again 12, 40
    Voiced 12, 42, 22, 16, 5, 2, 2, 13, 10, 6, 2, 3
    Voiced 13, 43, 26, 20, 8, 5, 0, 6, 8, 7, 4, 5
    Voiced 13, 44, 25, 22, 7, 5, 0, 5, 8, 7, 4, 5
    Again 12, 46
    Again 12, 47
    Voiced 10, 47, 23, 20, 5, 4, 0, 8, 9, 7, 3, 4
    Voiced 11, 47, 22, 20, 4, 4, 2, 8, 8, 6, 4, 3
    Voiced 4, 48, 17, 15, 4, 2, 4, 8, 8, 6, 4, 2
    Voiced 3, 48, 5, 10, 7, 10, 8, 9, 7, 3, 4, 4
    Again 3, 48
    Voiced 7, 48, 18, 18, 6, 5, 4, 4, 7, 6, 4, 2
    Again 7, 48
    Again 7, 49
    EndSpeech
    .res 2
.endproc

;; Says "-" or "NEGATIVE": speech address $48DC.
.proc SayNegative
    BeginSpeech
    Voiced 4, 48, 7, 11, 5, 12, 13, 7, 7, 4, 4, 2
    Voiced 4, 46, 6, 12, 5, 15, 8, 5, 12, 2, 2, 1
    Voiced 9, 45, 18, 15, 0, 13, 9, 9, 8, 2, 4, 4
    Voiced 12, 44, 20, 18, 9, 8, 7, 3, 7, 6, 5, 4
    Again 14, 42
    Again 14, 42
    Voiced 14, 39, 19, 19, 9, 7, 5, 3, 9, 6, 4, 4
    Voiced 14, 38, 20, 22, 7, 5, 5, 5, 6, 6, 4, 5
    Again 8, 42
    Voiced 6, 42, 19, 16, 7, 1, 4, 11, 5, 5, 6, 3
    Again 12, 40
    Again 13, 42
    Voiced 12, 43, 16, 15, 8, 4, 6, 7, 5, 6, 6, 3
    Voiced 5, 48, 7, 12, 10, 5, 8, 7, 9, 4, 4, 2
    Voiced 2, 46, 17, 12, 8, 6, 7, 4, 7, 3, 4, 4
    Unvoiced 4, 17, 11, 10, 2
    Again 6, 0
    Voiced 13, 42, 17, 21, 7, 7, 5, 4, 6, 6, 4, 5
    Voiced 14, 45, 18, 19, 9, 6, 4, 6, 3, 6, 5, 5
    Voiced 13, 45, 16, 18, 9, 6, 4, 7, 4, 6, 5, 4
    Voiced 11, 47, 14, 18, 6, 7, 6, 6, 6, 6, 3, 5
    Voiced 7, 47, 11, 20, 5, 6, 6, 6, 11, 4, 3, 3
    Voiced 5, 47, 12, 12, 9, 4, 6, 5, 8, 4, 6, 2
    Voiced 5, 47, 18, 16, 11, 6, 3, 2, 5, 3, 4, 4
    Again 7, 47
    Unvoiced 1, 11, 15, 8, 4
    Again 1, 0
    EndSpeech
.endproc

;; Says "NEXT": speech address $4959.
.proc SayNext
    BeginSpeech
    Voiced 7, 43, 15, 13, 0, 15, 9, 9, 9, 2, 2, 2
    Voiced 8, 43, 15, 13, 0, 15, 7, 8, 9, 3, 1, 3
    Voiced 10, 43, 16, 14, 0, 12, 6, 9, 11, 2, 3, 3
    Voiced 14, 43, 19, 19, 5, 8, 5, 5, 11, 5, 3, 4
    Voiced 14, 43, 19, 21, 5, 9, 4, 6, 12, 5, 3, 5
    Voiced 14, 43, 19, 23, 5, 9, 3, 8, 12, 4, 4, 4
    Voiced 14, 44, 19, 23, 5, 8, 4, 7, 13, 4, 4, 4
    Again 12, 44
    Voiced 9, 44, 20, 29, 2, 5, 5, 3, 12, 4, 2, 1
    Silence
    Silence
    Unvoiced 6, 28, 9, 8, 10
    Unvoiced 6, 30, 18, 8, 8
    Again 5, 0
    Again 4, 0
    Again 4, 0
    Silence
    Unvoiced 4, 24, 16, 5, 5
    Unvoiced 2, 28, 16, 7, 4
    Again 1, 0
    EndSpeech
    .res 2
.endproc

;; Says "NICE TRY": speech address $49A5.
.proc SayNiceTry
    BeginSpeech
    Voiced 6, 49, 10, 12, 2, 12, 13, 7, 8, 2, 2, 3
    Voiced 6, 48, 9, 12, 2, 14, 14, 5, 6, 2, 3, 3
    Voiced 8, 48, 15, 14, 0, 15, 10, 8, 7, 1, 2, 4
    Voiced 14, 46, 19, 11, 9, 7, 6, 9, 5, 4, 5, 5
    Voiced 14, 45, 19, 13, 9, 10, 7, 7, 5, 4, 4, 7
    Voiced 14, 44, 17, 15, 8, 10, 8, 5, 7, 4, 4, 6
    Voiced 14, 42, 15, 17, 9, 8, 8, 5, 8, 4, 4, 6
    Voiced 14, 40, 15, 19, 9, 3, 10, 8, 8, 5, 2, 4
    Voiced 13, 39, 15, 17, 7, 6, 10, 7, 12, 3, 1, 4
    Voiced 13, 39, 17, 15, 6, 5, 9, 7, 14, 3, 1, 3
    Voiced 13, 39, 20, 5, 7, 5, 9, 10, 8, 3, 2, 0
    Unvoiced 9, 29, 8, 3, 3
    Unvoiced 8, 31, 25, 6, 2
    Unvoiced 8, 30, 29, 9, 2
    Silence
    Unvoiced 2, 17, 9, 3, 8
    Unvoiced 9, 24, 21, 10, 5
    Unvoiced 10, 22, 20, 10, 7
    Unvoiced 7, 19, 20, 9, 7
    Voiced 10, 34, 7, 25, 8, 8, 8, 6, 7, 3, 3, 4
    Voiced 12, 37, 10, 24, 8, 5, 10, 12, 0, 5, 5, 5
    Voiced 11, 36, 10, 23, 10, 6, 8, 11, 1, 6, 4, 4
    Voiced 11, 35, 12, 20, 9, 7, 10, 9, 0, 7, 3, 2
    Voiced 11, 35, 13, 14, 13, 8, 5, 11, 2, 5, 4, 2
    Again 11, 36
    Voiced 12, 42, 13, 19, 8, 10, 9, 7, 5, 5, 4, 4
    Voiced 10, 46, 13, 20, 8, 7, 7, 6, 7, 5, 1, 3
    Voiced 10, 47, 13, 18, 9, 5, 11, 10, 6, 4, 3, 0
    Voiced 9, 48, 14, 14, 7, 9, 9, 12, 8, 3, 0, 2
    Voiced 9, 48, 16, 10, 7, 8, 12, 11, 7, 4, 1, 1
    Voiced 7, 48, 18, 17, 5, 4, 6, 6, 11, 4, 1, 2
    Unvoiced 3, 11, 13, 4, 10
    EndSpeech
.endproc

;; Says "NINETY": speech address $4A4E.
.proc SayNinety
    BeginSpeech
    Voiced 8, 46, 14, 11, 0, 11, 8, 10, 6, 5, 3, 2
    Again 9, 45
    Again 9, 45
    Voiced 13, 43, 16, 19, 10, 10, 6, 5, 10, 3, 3, 4
    Again 14, 42
    Again 14, 42
    Voiced 14, 42, 19, 23, 10, 10, 4, 4, 8, 3, 4, 4
    Voiced 14, 40, 21, 24, 7, 9, 1, 6, 7, 4, 4, 3
    Again 13, 40
    Voiced 13, 40, 22, 20, 3, 3, 4, 9, 11, 3, 2, 3
    Voiced 13, 42, 18, 14, 1, 5, 9, 9, 10, 4, 0, 4
    Again 7, 42
    Again 5, 45
    Unvoiced 6, 20, 10, 5, 4
    Again 8, 0
    Voiced 10, 40, 23, 21, 5, 1, 6, 3, 5, 5, 5, 5
    Again 12, 44
    Voiced 10, 47, 15, 7, 3, 9, 11, 13, 8, 3, 3, 3
    Again 9, 47
    Again 7, 48
    Voiced 7, 49, 21, 11, 0, 7, 6, 13, 10, 3, 4, 4
    Voiced 6, 50, 24, 19, 4, 3, 1, 7, 7, 2, 4, 6
    Voiced 6, 51, 24, 23, 6, 4, 2, 7, 6, 1, 3, 4
    Silence
    Unvoiced 1, 9, 13, 5, 8
    EndSpeech
.endproc

;; Says "NOT": speech address $4AAB.
.proc SayNot
    BeginSpeech
    Voiced 7, 44, 13, 11, 0, 15, 9, 8, 7, 2, 4, 2
    Voiced 10, 44, 16, 13, 0, 12, 6, 7, 8, 3, 5, 3
    Voiced 11, 43, 14, 21, 11, 9, 6, 5, 10, 2, 3, 4
    Again 14, 42
    Again 14, 42
    Again 14, 42
    Again 14, 42
    Again 14, 43
    Voiced 12, 44, 13, 24, 9, 5, 7, 7, 8, 1, 4, 4
    Again 9, 46
    Silence
    Silence
    Silence
    Silence
    Unvoiced 3, 12, 4, 8, 7
    Unvoiced 7, 24, 8, 8, 8
    Unvoiced 2, 14, 20, 5, 1
    EndSpeech
.endproc

;; Says "NOW": speech address $4ADA.
.proc SayNow
    BeginSpeech
    Voiced 9, 45, 18, 11, 3, 6, 6, 7, 3, 5, 5, 5
    Again 10, 45
    Voiced 14, 43, 18, 15, 11, 9, 5, 6, 7, 5, 2, 4
    Again 14, 43
    Again 14, 43
    Again 14, 43
    Again 14, 44
    Again 14, 45
    Voiced 12, 47, 14, 15, 13, 11, 3, 6, 7, 5, 3, 3
    Again 11, 48
    Voiced 9, 48, 9, 25, 10, 8, 4, 7, 6, 4, 4, 3
    Again 8, 48
    Voiced 9, 48, 10, 20, 13, 8, 2, 7, 7, 4, 4, 4
    Voiced 7, 49, 9, 16, 13, 12, 1, 8, 6, 3, 4, 3
    Voiced 7, 49, 9, 14, 11, 13, 6, 6, 3, 2, 3, 2
    Voiced 6, 49, 11, 12, 9, 9, 5, 4, 3, 3, 5, 4
    Voiced 5, 48, 15, 15, 8, 9, 7, 4, 2, 2, 3, 2
    EndSpeech
    .res 2
.endproc

;; Says "NUMBER": speech address $4B20.
.proc SayNumber
    BeginSpeech
    Voiced 9, 45, 16, 14, 0, 10, 9, 7, 6, 4, 4, 3
    Voiced 9, 45, 15, 13, 0, 11, 8, 7, 7, 4, 3, 5
    Voiced 13, 44, 19, 11, 6, 9, 6, 6, 4, 5, 5, 3
    Voiced 14, 42, 17, 10, 10, 10, 9, 5, 3, 6, 4, 3
    Again 14, 40
    Voiced 14, 38, 15, 10, 12, 11, 6, 5, 4, 5, 5, 2
    Voiced 10, 38, 10, 15, 10, 8, 7, 4, 2, 4, 6, 3
    Again 8, 38
    Voiced 7, 39, 5, 18, 9, 3, 8, 7, 6, 4, 5, 5
    Again 7, 42
    Voiced 6, 43, 3, 17, 9, 5, 7, 8, 6, 3, 5, 5
    Voiced 7, 46, 12, 23, 3, 7, 9, 7, 3, 5, 5, 6
    Again 11, 46
    Again 11, 46
    Again 11, 47
    Again 10, 47
    Voiced 9, 48, 13, 27, 2, 5, 9, 9, 4, 5, 5, 3
    Again 7, 49
    Voiced 7, 50, 12, 22, 4, 4, 9, 9, 5, 3, 6, 5
    Voiced 7, 50, 14, 23, 6, 2, 6, 11, 3, 4, 6, 5
    Voiced 6, 50, 17, 26, 8, 4, 6, 4, 5, 3, 3, 5
    EndSpeech
.endproc

;; Says "O" or "OH": speech address $4B7D.
.proc SayLetterO
    BeginSpeech
    Voiced 14, 42, 14, 11, 9, 15, 7, 5, 3, 4, 7, 5
    Again 14, 42
    Again 13, 42
    Voiced 12, 42, 13, 7, 9, 15, 8, 5, 1, 3, 7, 7
    Again 12, 42
    Again 11, 43
    Again 11, 44
    Voiced 9, 46, 10, 11, 12, 15, 2, 4, 2, 5, 6, 6
    Again 8, 47
    Again 7, 47
    Voiced 5, 47, 6, 17, 14, 12, 4, 5, 1, 5, 4, 3
    Voiced 6, 48, 7, 15, 10, 13, 10, 4, 1, 4, 1, 3
    Voiced 5, 48, 8, 14, 9, 13, 11, 1, 4, 2, 2, 3
    Voiced 4, 47, 9, 12, 7, 10, 10, 3, 8, 2, 3, 3
    Voiced 5, 46, 19, 18, 3, 3, 5, 4, 7, 3, 4, 4
    EndSpeech
.endproc

;; Says "OF": speech address $4BBA.
.proc SayOf
    BeginSpeech
    Voiced 14, 42, 17, 13, 8, 15, 9, 2, 7, 4, 6, 5
    Voiced 14, 42, 17, 13, 8, 15, 8, 3, 7, 4, 6, 4
    Voiced 14, 42, 17, 14, 8, 15, 9, 3, 6, 4, 6, 4
    Voiced 14, 43, 17, 15, 8, 15, 6, 4, 5, 5, 6, 4
    Voiced 14, 43, 17, 14, 8, 15, 6, 4, 4, 5, 5, 4
    Voiced 14, 44, 17, 13, 8, 15, 6, 5, 4, 5, 5, 4
    Voiced 11, 44, 15, 15, 10, 13, 3, 6, 6, 6, 5, 4
    Again 11, 44
    Voiced 12, 44, 14, 15, 10, 12, 2, 6, 5, 6, 5, 4
    Voiced 9, 44, 14, 15, 9, 11, 3, 5, 3, 6, 4, 3
    Voiced 5, 45, 10, 19, 8, 5, 4, 4, 7, 4, 5, 2
    Voiced 6, 45, 16, 12, 6, 5, 4, 4, 6, 2, 4, 4
    Voiced 6, 45, 25, 13, 8, 7, 6, 1, 6, 2, 3, 2
    Unvoiced 3, 19, 6, 6, 7
    Unvoiced 2, 15, 8, 8, 4
    Unvoiced 1, 11, 14, 8, 5
    Silence
    EndSpeech
.endproc

;; Says "OFF": speech address $4C13.
.proc SayOff
    BeginSpeech
    Voiced 13, 37, 11, 21, 14, 8, 6, 5, 7, 5, 3, 5
    Voiced 14, 42, 14, 12, 14, 11, 6, 5, 5, 6, 4, 5
    Voiced 14, 42, 12, 20, 12, 12, 5, 3, 9, 4, 5, 4
    Again 14, 42
    Again 14, 42
    Again 14, 42
    Again 14, 44
    Voiced 11, 46, 11, 15, 9, 12, 5, 3, 6, 4, 4, 1
    Unvoiced 6, 21, 13, 9, 8
    Again 7, 0
    Again 6, 0
    Again 7, 0
    Unvoiced 7, 19, 13, 9, 8
    Unvoiced 6, 19, 17, 9, 6
    EndSpeech
.endproc

;; Says "ON": speech address $4C41.
.proc SayOn
    BeginSpeech
    Voiced 14, 43, 12, 15, 12, 12, 7, 3, 7, 6, 4, 5
    Voiced 14, 40, 12, 18, 13, 10, 5, 2, 11, 4, 4, 5
    Again 14, 42
    Again 14, 42
    Again 13, 42
    Again 13, 42
    Again 13, 43
    Again 12, 44
    Voiced 12, 45, 11, 23, 9, 7, 6, 7, 10, 3, 3, 5
    Again 11, 46
    Voiced 10, 46, 11, 22, 8, 9, 6, 7, 10, 3, 4, 3
    Voiced 6, 47, 9, 14, 4, 10, 3, 6, 12, 3, 5, 4
    Again 6, 46
    Voiced 6, 46, 9, 14, 4, 11, 4, 6, 12, 3, 4, 3
    Voiced 5, 46, 7, 16, 5, 10, 8, 5, 12, 3, 3, 3
    Voiced 8, 46, 16, 7, 7, 5, 6, 7, 5, 5, 4, 3
    Voiced 7, 46, 16, 18, 8, 6, 1, 1, 9, 3, 5, 1
    Unvoiced 1, 11, 21, 2, 3
    EndSpeech
    .res 2
.endproc

;; Says "ONLY": speech address $4C8B.
.proc SayOnly
    BeginSpeech
    Voiced 13, 37, 11, 14, 12, 14, 8, 0, 7, 4, 5, 5
    Voiced 12, 40, 9, 18, 12, 15, 2, 3, 12, 4, 5, 4
    Voiced 12, 40, 10, 13, 12, 15, 2, 5, 5, 4, 4, 6
    Again 11, 39
    Again 10, 39
    Again 9, 39
    Voiced 10, 40, 17, 14, 0, 9, 8, 7, 4, 4, 3, 6
    Again 8, 42
    Again 9, 42
    Voiced 11, 43, 19, 10, 6, 8, 6, 10, 2, 3, 5, 4
    Again 13, 44
    Voiced 13, 45, 17, 13, 8, 10, 5, 7, 3, 5, 5, 5
    Again 13, 45
    Voiced 12, 46, 16, 18, 8, 6, 4, 10, 7, 7, 3, 4
    Voiced 10, 47, 17, 22, 2, 8, 5, 9, 11, 6, 2, 5
    Voiced 9, 47, 17, 17, 0, 9, 8, 11, 9, 3, 1, 4
    Again 8, 47
    Voiced 7, 47, 14, 13, 3, 8, 11, 9, 6, 3, 1, 4
    Voiced 6, 47, 14, 13, 2, 8, 11, 10, 6, 3, 0, 4
    EndSpeech
.endproc

;; Says "OR": speech address $4CDC.
.proc SayOr
    BeginSpeech
    Voiced 11, 42, 8, 19, 11, 15, 0, 6, 8, 6, 3, 3
    Voiced 11, 42, 7, 25, 12, 13, 0, 7, 11, 5, 4, 3
    Voiced 12, 42, 8, 19, 11, 15, 1, 5, 8, 5, 5, 2
    Voiced 12, 42, 9, 23, 10, 13, 2, 5, 7, 5, 6, 4
    Voiced 13, 43, 10, 24, 9, 10, 6, 5, 5, 4, 6, 6
    Voiced 14, 44, 11, 25, 7, 9, 9, 4, 4, 5, 5, 5
    Voiced 13, 46, 12, 28, 4, 10, 9, 4, 5, 4, 6, 3
    Voiced 12, 46, 12, 28, 4, 9, 11, 4, 5, 4, 6, 4
    Voiced 11, 46, 13, 27, 2, 10, 9, 7, 3, 5, 5, 0
    Voiced 11, 45, 14, 25, 7, 4, 5, 12, 1, 3, 7, 1
    Voiced 10, 45, 14, 24, 4, 5, 7, 9, 5, 3, 6, 2
    Voiced 9, 44, 15, 16, 7, 4, 3, 8, 7, 2, 5, 4
    Voiced 8, 45, 19, 18, 10, 11, 1, 2, 5, 2, 2, 5
    Unvoiced 1, 10, 12, 5, 6
    EndSpeech
    .res 2
.endproc

;; Says "ORDER": speech address $4D34.
.proc SayOrder
    BeginSpeech
    Voiced 9, 37, 8, 17, 15, 11, 4, 3, 2, 6, 5, 3
    Again 10, 38
    Voiced 12, 39, 9, 21, 12, 7, 7, 4, 2, 6, 6, 4
    Voiced 12, 40, 9, 24, 5, 11, 9, 3, 5, 5, 4, 5
    Voiced 10, 42, 10, 26, 1, 13, 6, 6, 6, 5, 6, 2
    Voiced 8, 44, 9, 22, 3, 3, 7, 8, 8, 4, 5, 5
    Voiced 12, 42, 14, 19, 7, 4, 7, 7, 7, 3, 4, 7
    Voiced 12, 43, 14, 25, 1, 10, 6, 6, 6, 6, 5, 4
    Voiced 11, 43, 14, 24, 0, 14, 5, 7, 10, 5, 5, 2
    Voiced 10, 45, 14, 26, 0, 14, 5, 6, 10, 5, 5, 1
    Voiced 10, 46, 14, 26, 0, 8, 10, 7, 4, 5, 7, 3
    Voiced 11, 46, 13, 22, 5, 4, 6, 14, 5, 3, 5, 7
    Voiced 8, 47, 13, 24, 0, 13, 10, 5, 7, 4, 4, 1
    Voiced 7, 48, 7, 20, 7, 7, 10, 5, 8, 2, 3, 4
    EndSpeech
    .res 2
.endproc

;; Says "OTHER": speech address $4D8A.
.proc SayOther
    BeginSpeech
    Voiced 13, 38, 17, 15, 7, 13, 8, 3, 8, 4, 6, 4
    Again 14, 42
    Again 14, 40
    Again 14, 39
    Voiced 14, 39, 17, 12, 6, 13, 5, 4, 3, 5, 5, 2
    Again 11, 43
    Voiced 9, 45, 14, 15, 6, 12, 3, 6, 9, 5, 4, 2
    Again 12, 43
    Voiced 14, 45, 16, 15, 5, 12, 4, 5, 9, 5, 5, 2
    Voiced 11, 46, 12, 20, 4, 9, 5, 11, 6, 5, 4, 4
    Voiced 10, 47, 11, 22, 2, 11, 10, 8, 5, 5, 5, 5
    Again 9, 48
    Voiced 8, 48, 13, 25, 0, 11, 9, 6, 8, 5, 5, 4
    Voiced 7, 47, 15, 27, 1, 10, 5, 5, 7, 4, 6, 0
    Voiced 8, 46, 15, 20, 4, 5, 7, 7, 5, 4, 4, 3
    Voiced 6, 47, 16, 22, 7, 6, 0, 1, 4, 2, 4, 5
    EndSpeech
    .res 2
.endproc

;; Says "OUT": speech address $4DD4.
.proc SayOut
    BeginSpeech
    Voiced 14, 42, 19, 14, 11, 11, 6, 6, 4, 6, 4, 4
    Voiced 14, 42, 15, 15, 12, 11, 6, 5, 8, 5, 3, 5
    Again 14, 42
    Again 14, 42
    Voiced 13, 43, 12, 16, 13, 12, 4, 4, 8, 5, 3, 5
    Voiced 11, 43, 13, 12, 12, 15, 3, 5, 6, 6, 3, 4
    Voiced 7, 45, 8, 23, 11, 7, 4, 11, 8, 3, 2, 3
    Silence
    Silence
    Silence
    Silence
    Unvoiced 5, 19, 11, 7, 8
    Unvoiced 4, 28, 11, 7, 6
    Unvoiced 3, 15, 12, 8, 6
    Unvoiced 1, 12, 14, 8, 4
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "OVER": speech address $4E0A.
.proc SayOver
    BeginSpeech
    Voiced 14, 40, 11, 14, 11, 14, 8, 1, 4, 5, 6, 6
    Voiced 14, 39, 11, 13, 10, 15, 9, 2, 3, 4, 6, 5
    Voiced 12, 39, 9, 16, 11, 15, 5, 1, 4, 4, 6, 3
    Voiced 11, 39, 8, 19, 10, 15, 3, 1, 6, 5, 6, 4
    Voiced 11, 40, 8, 17, 10, 14, 5, 0, 7, 3, 6, 3
    Voiced 11, 43, 17, 12, 7, 5, 5, 4, 8, 3, 4, 2
    Voiced 11, 44, 19, 12, 6, 5, 4, 3, 6, 3, 5, 4
    Again 11, 42
    Voiced 11, 42, 11, 15, 9, 6, 7, 6, 7, 3, 5, 6
    Voiced 12, 44, 12, 22, 6, 6, 9, 7, 3, 5, 6, 6
    Voiced 11, 45, 12, 20, 8, 4, 6, 12, 5, 2, 6, 6
    Voiced 9, 46, 11, 23, 4, 6, 10, 12, 4, 3, 7, 4
    Voiced 8, 47, 11, 23, 4, 4, 12, 10, 4, 3, 6, 3
    Voiced 7, 47, 12, 25, 3, 4, 9, 10, 3, 3, 7, 2
    Voiced 7, 47, 9, 20, 6, 4, 9, 9, 9, 2, 2, 3
    EndSpeech
    .res 2
.endproc

;; Says "P": speech address $4E66.
.proc SayLetterP
    BeginSpeech
    Silence
    Unvoiced 6, 13, 14, 6, 5
    Unvoiced 4, 14, 13, 4, 1
    Voiced 14, 36, 19, 17, 4, 4, 5, 9, 9, 6, 3, 5
    Voiced 14, 37, 25, 20, 5, 3, 2, 7, 9, 7, 4, 5
    Again 13, 38
    Again 13, 40
    Again 12, 43
    Voiced 11, 44, 23, 17, 3, 3, 3, 10, 10, 7, 3, 4
    Voiced 9, 46, 20, 12, 1, 5, 7, 12, 9, 5, 2, 4
    Voiced 7, 47, 14, 8, 2, 11, 11, 9, 8, 3, 3, 4
    Voiced 6, 47, 17, 10, 0, 8, 11, 11, 8, 2, 1, 4
    Voiced 6, 48, 15, 10, 2, 6, 11, 8, 6, 3, 3, 3
    EndSpeech
.endproc

;; Says "PART": speech address $4E9F.
.proc SayPart
    BeginSpeech
    Silence
    Again 4, 0
    Again 4, 0
    Again 4, 0
    Voiced 11, 36, 11, 21, 10, 11, 7, 2, 7, 4, 3, 5
    Voiced 14, 39, 12, 20, 11, 9, 8, 4, 4, 6, 4, 5
    Voiced 14, 40, 13, 23, 10, 8, 9, 6, 3, 5, 4, 5
    Voiced 14, 42, 14, 25, 8, 7, 10, 7, 2, 5, 4, 3
    Voiced 12, 44, 14, 28, 5, 8, 10, 4, 4, 6, 3, 3
    Voiced 11, 46, 15, 28, 2, 13, 6, 4, 11, 4, 2, 3
    Voiced 10, 47, 15, 26, 1, 11, 9, 4, 9, 4, 4, 0
    Voiced 9, 47, 15, 22, 3, 5, 7, 5, 11, 2, 5, 1
    Silence
    Silence
    Silence
    Unvoiced 7, 21, 11, 7, 7
    Unvoiced 4, 17, 13, 7, 5
    Silence
    EndSpeech
.endproc

;; Says "PARTNER": speech address $4EE0.
.proc SayPartner
    BeginSpeech
    Unvoiced 5, 8, 19, 8, 9
    Again 3, 0
    Again 6, 0
    Voiced 11, 35, 12, 18, 13, 7, 8, 10, 1, 5, 6, 4
    Voiced 12, 37, 14, 17, 13, 7, 6, 12, 1, 4, 6, 6
    Voiced 13, 38, 14, 20, 11, 5, 6, 13, 2, 3, 7, 6
    Voiced 13, 38, 16, 19, 11, 6, 2, 14, 4, 3, 6, 7
    Voiced 11, 39, 15, 26, 4, 5, 8, 6, 6, 3, 7, 4
    Silence
    Silence
    Silence
    Silence
    Voiced 6, 40, 13, 14, 1, 11, 8, 3, 14, 2, 4, 1
    Voiced 10, 46, 16, 25, 8, 4, 5, 9, 1, 4, 4, 7
    Again 12, 47
    Again 12, 48
    Voiced 10, 49, 14, 24, 6, 5, 6, 11, 2, 5, 5, 5
    Voiced 8, 49, 15, 28, 2, 8, 8, 7, 3, 6, 4, 1
    Voiced 9, 50, 16, 25, 2, 5, 9, 8, 5, 3, 6, 2
    Voiced 7, 51, 16, 28, 3, 3, 7, 6, 6, 4, 4, 3
    EndSpeech
.endproc

;; Says "PARTS": speech address $4F31.
.proc SayParts
    BeginSpeech
    Unvoiced 5, 14, 12, 7, 6
    Again 2, 0
    Again 3, 0
    Voiced 11, 36, 11, 20, 11, 11, 8, 2, 5, 5, 3, 3
    Voiced 13, 38, 12, 18, 12, 9, 8, 6, 3, 6, 5, 4
    Voiced 12, 39, 12, 21, 13, 7, 7, 9, 2, 6, 5, 4
    Voiced 11, 40, 13, 22, 11, 5, 8, 12, 0, 6, 6, 4
    Again 12, 43
    Voiced 10, 44, 13, 24, 8, 3, 7, 15, 3, 3, 6, 7
    Voiced 7, 45, 14, 26, 2, 5, 11, 9, 4, 4, 6, 2
    Voiced 3, 46, 9, 17, 5, 3, 6, 8, 10, 2, 3, 4
    Voiced 1, 31, 16, 11, 8, 3, 7, 5, 8, 3, 4, 3
    Silence
    Unvoiced 3, 30, 19, 5, 7
    Again 5, 0
    Again 6, 0
    Unvoiced 6, 31, 21, 8, 7
    Again 6, 0
    Unvoiced 4, 31, 21, 6, 7
    Unvoiced 3, 28, 10, 5, 7
    EndSpeech
    .res 2
.endproc

;; Says "PERIOD": speech address $4F81.
.proc SayPeriod
    BeginSpeech
    Unvoiced 6, 16, 15, 6, 4
    Again 5, 0
    Voiced 12, 35, 19, 14, 6, 5, 3, 8, 9, 5, 5, 3
    Voiced 12, 37, 16, 16, 8, 4, 4, 13, 7, 4, 6, 5
    Again 13, 37
    Voiced 12, 37, 14, 18, 8, 4, 5, 13, 3, 3, 7, 7
    Again 12, 39
    Voiced 11, 40, 14, 20, 7, 4, 5, 11, 3, 3, 7, 6
    Voiced 12, 42, 16, 23, 7, 4, 5, 8, 4, 3, 7, 7
    Voiced 12, 42, 17, 19, 8, 5, 2, 7, 8, 5, 6, 5
    Voiced 12, 44, 20, 17, 8, 4, 3, 6, 6, 7, 6, 3
    Again 12, 45
    Voiced 13, 45, 19, 19, 9, 5, 3, 6, 5, 7, 5, 4
    Again 13, 46
    Again 12, 47
    Voiced 11, 47, 16, 15, 7, 6, 5, 8, 7, 6, 6, 3
    Voiced 6, 48, 12, 14, 6, 5, 5, 8, 6, 5, 5, 2
    Voiced 3, 47, 3, 13, 11, 8, 8, 8, 8, 2, 4, 3
    Voiced 3, 47, 4, 11, 10, 8, 9, 6, 9, 2, 4, 3
    Voiced 6, 47, 19, 8, 6, 4, 5, 6, 6, 3, 4, 5
    Unvoiced 2, 12, 9, 10, 6
    EndSpeech
    .res 2
.endproc

;; Says "PLAY": speech address $4FE5.
.proc SayPlay
    BeginSpeech
    Unvoiced 6, 19, 21, 4, 5
    Unvoiced 5, 18, 10, 5, 8
    Voiced 10, 36, 12, 18, 9, 12, 6, 3, 10, 4, 3, 4
    Again 11, 36
    Again 12, 35
    Voiced 13, 36, 16, 19, 8, 11, 4, 3, 13, 4, 4, 3
    Voiced 13, 36, 17, 20, 8, 9, 5, 3, 12, 4, 4, 3
    Voiced 13, 37, 18, 21, 7, 8, 4, 4, 12, 5, 4, 4
    Again 12, 40
    Voiced 11, 43, 20, 20, 4, 8, 4, 7, 12, 5, 3, 3
    Voiced 10, 46, 17, 17, 2, 8, 9, 11, 12, 4, 1, 5
    Again 10, 47
    Voiced 9, 47, 17, 14, 3, 7, 9, 10, 9, 5, 1, 4
    Voiced 8, 47, 16, 11, 3, 8, 11, 11, 9, 4, 0, 4
    Voiced 7, 47, 12, 10, 4, 12, 14, 8, 7, 2, 0, 5
    EndSpeech
    .res 2
.endproc

;; Says "PLAYS": speech address $502D.
.proc SayPlays
    BeginSpeech
    Unvoiced 5, 22, 17, 5, 6
    Unvoiced 4, 18, 9, 7, 11
    Voiced 10, 34, 10, 13, 12, 11, 5, 4, 7, 3, 6, 2
    Voiced 13, 36, 16, 16, 8, 10, 7, 3, 10, 5, 4, 3
    Again 13, 36
    Voiced 13, 36, 16, 20, 8, 9, 4, 3, 12, 5, 3, 4
    Again 13, 36
    Voiced 12, 37, 18, 20, 5, 6, 5, 5, 12, 5, 3, 5
    Voiced 12, 40, 19, 20, 4, 6, 5, 6, 11, 5, 4, 4
    Voiced 12, 43, 21, 20, 8, 2, 3, 6, 7, 7, 4, 5
    Again 12, 45
    Again 10, 46
    Voiced 9, 47, 18, 18, 1, 7, 6, 9, 12, 5, 3, 3
    Again 10, 47
    Again 10, 47
    Voiced 9, 47, 16, 18, 3, 7, 5, 7, 12, 6, 3, 5
    Voiced 9, 47, 14, 19, 4, 6, 4, 8, 10, 5, 3, 4
    Voiced 10, 47, 18, 10, 8, 4, 6, 5, 8, 5, 6, 2
    Voiced 9, 49, 31, 18, 9, 6, 4, 2, 4, 2, 4, 5
    Unvoiced 6, 26, 8, 6, 6
    Unvoiced 3, 29, 6, 5, 4
    Unvoiced 7, 29, 12, 6, 4
    Unvoiced 4, 22, 8, 6, 5
    EndSpeech
    .res 2
.endproc

;; Says "PLEASE": speech address $5093.
.proc SayPlease
    BeginSpeech
    Unvoiced 7, 19, 16, 2, 5
    Unvoiced 7, 19, 11, 6, 7
    Voiced 12, 33, 20, 9, 4, 11, 7, 5, 6, 3, 5, 5
    Voiced 12, 37, 18, 9, 6, 9, 7, 8, 4, 4, 5, 4
    Voiced 13, 37, 15, 14, 6, 7, 8, 8, 7, 7, 4, 3
    Again 13, 38
    Voiced 11, 39, 21, 18, 6, 1, 3, 9, 7, 7, 4, 4
    Again 12, 42
    Voiced 12, 42, 21, 19, 5, 2, 3, 7, 8, 7, 6, 4
    Again 12, 44
    Again 11, 45
    Voiced 10, 47, 19, 23, 3, 4, 3, 4, 10, 7, 5, 5
    Again 9, 47
    Voiced 9, 47, 18, 18, 3, 4, 6, 6, 8, 7, 4, 3
    Voiced 10, 47, 16, 12, 8, 0, 8, 6, 10, 5, 6, 1
    Voiced 10, 48, 31, 11, 3, 8, 6, 2, 9, 6, 5, 5
    Unvoiced 7, 25, 0, 3, 5
    Unvoiced 6, 31, 12, 5, 6
    Unvoiced 6, 31, 17, 6, 2
    Unvoiced 6, 31, 15, 6, 8
    Unvoiced 4, 31, 14, 5, 6
    EndSpeech
.endproc

;; Says "." or "POINT": speech address $50EC.
.proc SayPoint
    BeginSpeech
    Unvoiced 5, 13, 11, 5, 10
    Unvoiced 2, 11, 11, 8, 11
    Unvoiced 1, 10, 12, 12, 10
    Voiced 4, 37, 15, 9, 7, 12, 11, 4, 8, 1, 4, 2
    Voiced 10, 36, 9, 15, 11, 15, 5, 0, 5, 5, 5, 4
    Voiced 12, 37, 12, 11, 11, 15, 6, 1, 4, 4, 5, 4
    Voiced 13, 39, 16, 9, 10, 15, 5, 4, 6, 4, 6, 6
    Voiced 14, 42, 18, 11, 11, 13, 4, 6, 3, 4, 6, 4
    Voiced 14, 44, 19, 15, 11, 8, 5, 6, 2, 5, 5, 3
    Voiced 14, 47, 19, 19, 10, 6, 5, 5, 3, 6, 5, 3
    Voiced 11, 48, 18, 18, 6, 5, 6, 8, 8, 6, 3, 1
    Voiced 10, 49, 19, 16, 8, 3, 4, 5, 6, 5, 4, 4
    Voiced 7, 50, 19, 6, 4, 6, 4, 8, 6, 3, 4, 6
    Unvoiced 1, 13, 2, 3, 8
    Unvoiced 1, 19, 3, 2, 11
    Unvoiced 8, 18, 9, 9, 6
    Again 7, 0
    Unvoiced 4, 8, 16, 8, 6
    EndSpeech
    .res 2
.endproc

;; Says "POSITION": speech address $5148.
.proc SayPosition
    BeginSpeech
    Unvoiced 6, 14, 14, 8, 3
    Again 5, 0
    Voiced 7, 42, 17, 16, 10, 8, 5, 2, 4, 3, 6, 2
    Voiced 13, 40, 14, 17, 8, 9, 3, 5, 8, 6, 4, 4
    Voiced 14, 42, 16, 13, 8, 9, 5, 5, 4, 6, 5, 4
    Again 13, 43
    Again 13, 44
    Unvoiced 7, 21, 0, 2, 9
    Again 8, 0
    Voiced 12, 42, 17, 13, 9, 6, 3, 5, 6, 6, 3, 3
    Again 13, 40
    Again 14, 37
    Voiced 13, 36, 17, 19, 7, 7, 3, 3, 11, 6, 3, 3
    Again 11, 36
    Unvoiced 5, 28, 25, 9, 9
    Again 7, 0
    Again 7, 0
    Unvoiced 4, 7, 15, 7, 8
    Voiced 13, 40, 21, 14, 10, 11, 3, 5, 2, 4, 5, 6
    Again 14, 44
    Again 14, 46
    Voiced 11, 48, 18, 18, 2, 9, 4, 1, 5, 4, 5, 7
    Again 9, 49
    Voiced 9, 49, 16, 15, 2, 8, 6, 3, 6, 3, 6, 7
    Voiced 8, 49, 10, 15, 5, 6, 6, 3, 10, 5, 4, 5
    Voiced 7, 49, 12, 12, 4, 7, 8, 3, 10, 4, 4, 7
    Voiced 6, 50, 12, 13, 3, 6, 7, 4, 9, 4, 5, 4
    Voiced 5, 50, 14, 13, 4, 6, 5, 3, 11, 3, 5, 3
    EndSpeech
.endproc

;; Says "+" or "POSITIVE": speech address $51B3.
.proc SayPositive
    BeginSpeech
    Unvoiced 4, 9, 12, 7, 7
    Again 3, 0
    Unvoiced 1, 8, 12, 9, 9
    Voiced 12, 35, 11, 23, 11, 9, 6, 5, 9, 4, 2, 4
    Voiced 13, 38, 13, 19, 12, 12, 5, 4, 9, 5, 3, 3
    Again 13, 38
    Again 13, 38
    Voiced 13, 39, 15, 14, 10, 10, 7, 5, 7, 4, 3, 4
    Voiced 11, 39, 13, 17, 10, 5, 7, 7, 7, 5, 2, 4
    Voiced 9, 42, 31, 8, 3, 5, 8, 6, 9, 3, 4, 3
    Voiced 8, 46, 31, 22, 8, 5, 6, 0, 4, 2, 3, 5
    Voiced 8, 46, 13, 15, 8, 7, 7, 7, 7, 5, 5, 1
    Again 10, 42
    Voiced 9, 43, 15, 12, 8, 6, 5, 7, 6, 5, 7, 1
    Voiced 4, 46, 10, 9, 9, 3, 7, 6, 8, 5, 5, 2
    Voiced 2, 46, 15, 9, 7, 5, 8, 5, 7, 2, 4, 3
    Unvoiced 3, 18, 0, 5, 8
    Voiced 7, 43, 12, 19, 3, 10, 8, 9, 12, 4, 2, 3
    Again 8, 44
    Again 8, 47
    Voiced 6, 48, 9, 14, 9, 9, 8, 12, 4, 5, 3, 0
    Voiced 4, 48, 8, 15, 8, 8, 9, 7, 6, 4, 3, 1
    Voiced 4, 49, 11, 11, 7, 7, 7, 8, 7, 3, 4, 3
    Voiced 4, 49, 16, 12, 7, 5, 6, 4, 5, 2, 5, 3
    Silence
    Unvoiced 1, 15, 11, 7, 3
    Voiced 5, 46, 22, 18, 11, 6, 8, 2, 5, 2, 5, 4
    EndSpeech
    .res 2
.endproc

;; Says "PRESS": speech address $5231.
.proc SayPress
    BeginSpeech
    Unvoiced 2, 3, 13, 8, 6
    Unvoiced 5, 14, 18, 5, 7
    Unvoiced 5, 13, 22, 7, 10
    Voiced 11, 34, 14, 20, 4, 10, 7, 6, 9, 4, 4, 6
    Again 14, 37
    Voiced 14, 38, 15, 23, 6, 8, 6, 8, 9, 4, 3, 4
    Again 13, 39
    Again 13, 42
    Again 12, 45
    Voiced 9, 47, 12, 18, 7, 10, 7, 5, 13, 3, 3, 2
    Again 6, 49
    Unvoiced 5, 31, 15, 4, 4
    Again 5, 0
    Again 6, 0
    Unvoiced 6, 31, 17, 4, 5
    Unvoiced 6, 31, 17, 6, 5
    Unvoiced 5, 31, 10, 2, 6
    Again 4, 0
    Again 3, 0
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "PRINT": speech address $526D.
.proc SayPrint
    BeginSpeech
    Unvoiced 5, 12, 20, 7, 8
    Again 4, 0
    Again 1, 0
    Voiced 11, 34, 15, 26, 4, 10, 4, 10, 0, 5, 5, 5
    Voiced 13, 34, 17, 20, 7, 5, 5, 8, 8, 6, 3, 2
    Again 13, 34
    Again 13, 35
    Again 13, 39
    Voiced 13, 43, 18, 18, 9, 5, 5, 7, 6, 6, 5, 2
    Voiced 11, 46, 16, 22, 6, 9, 4, 4, 9, 5, 4, 2
    Voiced 8, 48, 19, 8, 4, 5, 5, 10, 6, 3, 5, 6
    Voiced 5, 49, 18, 11, 7, 6, 7, 7, 7, 2, 4, 3
    Silence
    Silence
    Unvoiced 5, 20, 11, 6, 8
    Unvoiced 4, 13, 24, 8, 8
    Unvoiced 2, 9, 16, 8, 6
    EndSpeech
.endproc

;; Says "PRINTER": speech address $52AA.
.proc SayPrinter
    BeginSpeech
    Unvoiced 5, 12, 20, 7, 8
    Again 5, 0
    Again 5, 0
    Voiced 10, 35, 15, 26, 4, 10, 4, 10, 0, 5, 5, 5
    Voiced 14, 35, 17, 20, 7, 5, 5, 8, 8, 6, 3, 2
    Again 14, 35
    Again 14, 36
    Again 8, 39
    Voiced 10, 42, 20, 14, 3, 5, 6, 6, 7, 3, 4, 4
    Unvoiced 6, 8, 18, 6, 10
    Voiced 14, 39, 17, 18, 6, 7, 3, 10, 6, 5, 4, 5
    Again 14, 43
    Voiced 13, 45, 16, 25, 6, 5, 4, 10, 4, 5, 5, 7
    Voiced 11, 47, 14, 22, 6, 4, 5, 14, 5, 5, 5, 7
    Voiced 9, 48, 14, 24, 2, 5, 9, 11, 4, 6, 5, 4
    Voiced 7, 49, 12, 21, 4, 5, 6, 12, 7, 2, 3, 2
    Voiced 7, 50, 16, 21, 6, 3, 2, 7, 5, 3, 6, 4
    Voiced 6, 50, 16, 28, 5, 4, 5, 4, 4, 4, 6, 3
    Silence
    EndSpeech
.endproc

;; Says "PROBLEM": speech address $52F9.
.proc SayProblem
    BeginSpeech
    Unvoiced 3, 3, 13, 8, 6
    Unvoiced 5, 14, 18, 5, 7
    Unvoiced 4, 13, 22, 7, 10
    Unvoiced 2, 14, 23, 0, 8
    Voiced 13, 35, 13, 17, 11, 8, 8, 8, 2, 4, 5, 6
    Again 14, 36
    Voiced 14, 37, 15, 15, 12, 10, 8, 3, 8, 3, 5, 4
    Again 14, 37
    Again 14, 38
    Voiced 13, 38, 13, 17, 10, 10, 8, 3, 6, 5, 4, 4
    Voiced 6, 42, 7, 15, 6, 11, 5, 4, 5, 3, 6, 3
    Voiced 4, 43, 3, 17, 9, 10, 6, 3, 11, 3, 3, 4
    Voiced 7, 44, 8, 12, 7, 8, 7, 7, 8, 2, 4, 5
    Voiced 11, 42, 15, 14, 4, 12, 7, 3, 6, 3, 3, 7
    Voiced 12, 43, 17, 12, 9, 12, 9, 4, 2, 4, 5, 7
    Again 14, 44
    Again 14, 45
    Again 13, 46
    Voiced 12, 46, 15, 16, 10, 10, 8, 4, 0, 5, 4, 5
    Voiced 8, 48, 17, 14, 1, 11, 4, 5, 5, 2, 5, 5
    Again 8, 47
    Again 8, 47
    Again 7, 48
    Voiced 7, 48, 15, 14, 2, 12, 4, 4, 5, 2, 6, 4
    Voiced 6, 48, 11, 13, 5, 10, 4, 3, 9, 2, 5, 4
    EndSpeech
.endproc

;; Says "PROBLEMS": speech address $5360.
.proc SayProblems
    BeginSpeech
    Unvoiced 3, 13, 22, 7, 10
    Unvoiced 2, 14, 23, 0, 8
    Voiced 14, 35, 13, 17, 11, 8, 8, 8, 2, 4, 5, 6
    Voiced 14, 37, 15, 14, 12, 11, 7, 6, 4, 5, 5, 5
    Voiced 14, 38, 15, 15, 12, 11, 7, 5, 4, 6, 4, 4
    Voiced 14, 38, 15, 16, 10, 12, 8, 3, 6, 6, 4, 5
    Voiced 14, 38, 13, 17, 11, 11, 8, 2, 7, 6, 4, 4
    Voiced 13, 39, 12, 14, 12, 10, 9, 3, 5, 5, 5, 5
    Voiced 5, 42, 3, 18, 10, 7, 8, 3, 7, 3, 5, 3
    Voiced 4, 43, 2, 17, 11, 7, 8, 3, 8, 3, 4, 4
    Voiced 10, 42, 14, 13, 5, 8, 8, 8, 10, 2, 2, 5
    Voiced 10, 44, 17, 10, 3, 10, 11, 4, 3, 3, 5, 6
    Voiced 13, 45, 16, 11, 7, 11, 9, 5, 4, 2, 4, 5
    Voiced 13, 45, 14, 13, 10, 12, 7, 4, 4, 4, 6, 4
    Voiced 12, 47, 12, 16, 11, 10, 5, 5, 5, 4, 6, 5
    Voiced 9, 47, 14, 13, 9, 10, 6, 5, 0, 5, 5, 5
    Voiced 7, 48, 16, 14, 0, 12, 6, 6, 5, 2, 6, 5
    Voiced 7, 48, 16, 14, 0, 12, 7, 5, 8, 1, 6, 5
    Voiced 7, 48, 15, 13, 0, 11, 11, 4, 8, 1, 4, 6
    Voiced 8, 48, 20, 8, 3, 9, 7, 5, 6, 2, 5, 5
    Unvoiced 2, 15, 0, 4, 10
    Unvoiced 4, 31, 10, 0, 3
    Unvoiced 5, 31, 15, 3, 3
    Unvoiced 4, 29, 7, 0, 6
    Unvoiced 4, 26, 4, 4, 7
    Unvoiced 4, 18, 5, 6, 9
    EndSpeech
.endproc

;; Says "PROGRAM": speech address $53EE.
.proc SayProgram
    BeginSpeech
    Unvoiced 5, 12, 15, 9, 5
    Unvoiced 4, 14, 23, 0, 8
    Voiced 7, 39, 18, 22, 9, 5, 7, 7, 5, 2, 3, 5
    Voiced 14, 37, 14, 12, 8, 12, 7, 8, 2, 5, 5, 4
    Again 14, 37
    Voiced 14, 37, 14, 10, 7, 14, 7, 7, 3, 4, 5, 7
    Again 13, 37
    Voiced 10, 38, 12, 12, 9, 12, 4, 4, 2, 4, 5, 7
    Voiced 6, 38, 7, 18, 10, 9, 2, 4, 6, 3, 6, 5
    Voiced 4, 42, 7, 13, 9, 8, 8, 4, 6, 3, 4, 4
    Voiced 7, 42, 11, 18, 4, 11, 8, 2, 6, 3, 4, 4
    Voiced 9, 42, 12, 21, 1, 13, 5, 7, 8, 4, 5, 6
    Voiced 13, 42, 16, 25, 2, 11, 3, 8, 5, 5, 5, 7
    Voiced 14, 43, 16, 26, 5, 9, 7, 4, 8, 5, 4, 4
    Again 14, 44
    Again 14, 45
    Again 14, 45
    Again 13, 46
    Voiced 14, 46, 16, 19, 8, 9, 8, 5, 5, 6, 3, 5
    Again 13, 47
    Voiced 12, 47, 16, 17, 7, 8, 9, 5, 3, 5, 3, 4
    Voiced 8, 49, 14, 15, 3, 11, 5, 1, 8, 4, 5, 5
    Voiced 7, 48, 12, 14, 3, 9, 5, 4, 5, 4, 6, 5
    Voiced 5, 48, 9, 15, 5, 9, 5, 3, 9, 4, 6, 4
    Voiced 5, 49, 11, 11, 4, 9, 9, 4, 9, 4, 4, 4
    Voiced 5, 49, 14, 11, 5, 6, 7, 2, 10, 3, 4, 4
    Voiced 4, 50, 15, 11, 6, 5, 8, 3, 6, 3, 5, 5
    Silence
    Voiced 2, 42, 17, 15, 8, 7, 7, 3, 7, 3, 5, 3
    EndSpeech
.endproc

;; Says "PUT": speech address $5477.
.proc SayPut
    BeginSpeech
    Unvoiced 5, 12, 15, 9, 5
    Again 4, 0
    Again 3, 0
    Unvoiced 2, 10, 16, 10, 6
    Voiced 14, 34, 15, 11, 8, 9, 10, 4, 6, 6, 4, 6
    Again 14, 37
    Voiced 13, 38, 12, 16, 10, 6, 7, 6, 11, 6, 3, 4
    Voiced 13, 40, 13, 15, 8, 7, 7, 5, 11, 5, 5, 4
    Voiced 10, 42, 13, 15, 7, 8, 5, 7, 10, 6, 6, 1
    Silence
    Silence
    Silence
    Unvoiced 7, 24, 12, 7, 8
    Unvoiced 6, 25, 12, 8, 6
    Unvoiced 3, 16, 14, 9, 3
    Silence
    Silence
    EndSpeech
.endproc

;; Says "PUTTING": speech address $54AA.
.proc SayPutting
    BeginSpeech
    Unvoiced 6, 13, 14, 6, 6
    Again 6, 0
    Again 5, 0
    Voiced 6, 34, 15, 17, 11, 10, 7, 3, 3, 3, 3, 4
    Voiced 13, 36, 11, 17, 10, 8, 6, 3, 9, 5, 6, 3
    Voiced 14, 36, 12, 14, 8, 9, 8, 6, 9, 4, 6, 3
    Voiced 14, 37, 16, 14, 8, 6, 8, 2, 11, 5, 6, 2
    Unvoiced 4, 5, 9, 11, 11
    Unvoiced 5, 4, 16, 6, 7
    Voiced 12, 34, 17, 16, 7, 2, 5, 6, 7, 5, 4, 2
    Voiced 14, 43, 19, 23, 8, 3, 5, 6, 7, 6, 4, 4
    Voiced 13, 44, 21, 22, 10, 3, 3, 7, 5, 6, 5, 3
    Voiced 11, 46, 21, 25, 8, 1, 3, 8, 7, 6, 4, 1
    Voiced 8, 47, 18, 19, 3, 0, 9, 12, 6, 4, 2, 1
    Voiced 6, 47, 14, 12, 4, 1, 14, 9, 2, 4, 2, 4
    Voiced 4, 47, 9, 12, 4, 10, 13, 4, 5, 2, 4, 2
    Voiced 4, 47, 8, 11, 7, 8, 12, 5, 5, 3, 2, 2
    Voiced 4, 47, 12, 9, 3, 5, 11, 6, 7, 3, 4, 3
    Voiced 4, 47, 15, 12, 4, 4, 9, 5, 6, 3, 4, 3
    Voiced 3, 46, 16, 11, 5, 4, 9, 5, 4, 3, 4, 2
    Silence
    Silence
    Voiced 1, 34, 18, 10, 8, 7, 9, 6, 9, 3, 4, 3
    EndSpeech
    .res 2
.endproc

;; Says "Q": speech address $5520.
.proc SayLetterQ
    BeginSpeech
    Unvoiced 7, 13, 17, 6, 3
    Again 8, 0
    Unvoiced 6, 1, 15, 11, 7
    Unvoiced 7, 6, 12, 6, 11
    Again 5, 0
    Voiced 13, 34, 20, 17, 5, 3, 2, 8, 7, 6, 5, 4
    Voiced 14, 34, 20, 15, 7, 3, 0, 11, 7, 5, 6, 4
    Again 14, 34
    Voiced 13, 35, 19, 15, 7, 3, 2, 10, 5, 6, 7, 4
    Voiced 13, 37, 18, 12, 7, 5, 2, 10, 4, 6, 7, 5
    Again 12, 39
    Voiced 12, 42, 16, 7, 7, 9, 3, 10, 5, 5, 6, 5
    Again 11, 43
    Voiced 9, 46, 7, 16, 10, 7, 6, 8, 5, 6, 4, 2
    Again 8, 46
    Voiced 7, 46, 6, 17, 11, 7, 8, 6, 5, 6, 4, 0
    Voiced 6, 46, 8, 13, 11, 7, 6, 6, 2, 6, 3, 1
    Voiced 5, 45, 10, 13, 4, 11, 12, 2, 5, 4, 3, 4
    EndSpeech
    .res 2
.endproc

;; Says "ARE" or "R": speech address $556E.
.proc SayAre
    BeginSpeech
    Voiced 14, 40, 14, 17, 10, 14, 7, 2, 8, 4, 5, 6
    Again 14, 39
    Again 14, 39
    Again 14, 39
    Again 14, 40
    Voiced 14, 42, 15, 16, 9, 11, 9, 5, 4, 5, 4, 7
    Again 14, 42
    Voiced 14, 44, 15, 21, 7, 8, 9, 8, 3, 4, 4, 7
    Again 14, 46
    Voiced 11, 46, 13, 24, 4, 9, 9, 7, 6, 5, 3, 4
    Again 9, 46
    Voiced 7, 47, 15, 21, 5, 3, 5, 11, 3, 4, 4, 2
    Voiced 6, 46, 17, 25, 7, 3, 4, 5, 3, 3, 5, 2
    EndSpeech
    .res 2
.endproc

;; Says "RANDOMLY": speech address $55A0.
.proc SayRandomly
    BeginSpeech
    Voiced 5, 45, 5, 21, 9, 6, 7, 6, 10, 3, 4, 4
    Voiced 8, 45, 8, 24, 3, 11, 9, 10, 6, 2, 6, 3
    Voiced 13, 44, 14, 19, 4, 11, 6, 10, 6, 5, 4, 7
    Voiced 14, 42, 17, 17, 6, 8, 9, 6, 8, 5, 5, 4
    Voiced 14, 42, 18, 20, 6, 9, 7, 4, 13, 4, 4, 4
    Voiced 14, 39, 18, 22, 6, 9, 6, 4, 12, 3, 4, 4
    Voiced 14, 39, 18, 22, 7, 9, 6, 4, 11, 3, 4, 4
    Voiced 14, 39, 17, 20, 7, 8, 6, 4, 11, 3, 4, 4
    Voiced 13, 39, 16, 17, 7, 6, 8, 3, 10, 4, 4, 4
    Voiced 9, 39, 17, 15, 0, 12, 6, 7, 10, 2, 6, 2
    Voiced 8, 40, 13, 12, 2, 13, 7, 5, 11, 2, 5, 3
    Voiced 7, 42, 12, 10, 3, 9, 13, 5, 4, 5, 3, 2
    Voiced 9, 44, 17, 5, 5, 5, 7, 8, 5, 4, 4, 5
    Voiced 12, 40, 15, 12, 7, 8, 10, 5, 6, 5, 5, 4
    Voiced 12, 42, 13, 13, 8, 10, 8, 7, 4, 6, 4, 4
    Voiced 10, 43, 12, 15, 5, 12, 8, 5, 4, 6, 3, 5
    Voiced 8, 44, 12, 14, 1, 14, 6, 5, 6, 3, 4, 7
    Voiced 8, 44, 15, 14, 0, 14, 8, 5, 5, 3, 4, 7
    Voiced 9, 45, 13, 14, 1, 13, 6, 4, 7, 3, 3, 6
    Voiced 10, 46, 14, 11, 6, 10, 8, 8, 1, 5, 4, 7
    Voiced 10, 46, 13, 8, 9, 12, 5, 8, 3, 5, 5, 6
    Voiced 12, 45, 14, 16, 6, 10, 9, 6, 7, 6, 4, 6
    Voiced 13, 46, 16, 17, 5, 8, 8, 8, 8, 6, 4, 4
    Voiced 12, 47, 19, 18, 2, 7, 8, 11, 9, 5, 4, 3
    Voiced 10, 47, 19, 20, 1, 7, 7, 12, 11, 5, 1, 2
    Voiced 8, 47, 17, 18, 0, 9, 9, 12, 11, 4, 0, 2
    Voiced 6, 47, 15, 13, 1, 11, 11, 9, 8, 2, 0, 2
    Voiced 5, 47, 18, 17, 0, 6, 8, 10, 10, 3, 1, 3
    EndSpeech
    .res 2
.endproc

;; Says "READ": speech address $5652.
.proc SayRead
    BeginSpeech
    Voiced 8, 46, 8, 17, 8, 7, 4, 7, 9, 2, 4, 6
    Voiced 10, 46, 9, 21, 6, 6, 5, 7, 6, 2, 3, 7
    Voiced 11, 44, 11, 24, 4, 7, 4, 7, 4, 2, 5, 7
    Voiced 13, 43, 14, 23, 3, 7, 3, 8, 6, 4, 6, 6
    Voiced 14, 42, 16, 15, 3, 9, 5, 9, 7, 6, 4, 4
    Voiced 14, 39, 20, 10, 5, 4, 5, 12, 10, 5, 4, 2
    Voiced 13, 38, 21, 9, 3, 5, 7, 13, 10, 5, 3, 1
    Voiced 13, 39, 22, 12, 4, 3, 4, 12, 11, 6, 4, 1
    Voiced 13, 40, 23, 19, 6, 3, 0, 8, 9, 7, 5, 4
    Again 14, 42
    Again 14, 42
    Again 14, 44
    Voiced 13, 44, 22, 21, 8, 4, 0, 5, 5, 7, 6, 5
    Voiced 8, 46, 10, 8, 5, 7, 9, 5, 10, 4, 3, 3
    Again 7, 46
    Voiced 6, 46, 7, 9, 6, 9, 8, 6, 10, 4, 3, 3
    Voiced 9, 47, 21, 13, 8, 4, 3, 1, 4, 4, 5, 1
    Again 10, 47
    Voiced 7, 47, 18, 19, 6, 5, 4, 2, 7, 4, 3, 3
    Again 9, 50
    EndSpeech
.endproc

;; Says "READY TO START": speech address $56B3.
.proc SayReadyToStart
    BeginSpeech
    Voiced 7, 44, 9, 20, 3, 9, 6, 9, 8, 1, 6, 6
    Voiced 11, 44, 14, 22, 3, 9, 4, 8, 2, 4, 6, 7
    Voiced 14, 43, 15, 23, 3, 10, 6, 6, 5, 5, 6, 7
    Voiced 14, 42, 17, 25, 5, 8, 6, 5, 5, 5, 6, 7
    Again 14, 42
    Voiced 13, 42, 18, 23, 5, 10, 0, 8, 9, 4, 6, 4
    Voiced 11, 42, 17, 19, 6, 3, 6, 1, 12, 4, 6, 2
    Voiced 13, 42, 19, 23, 5, 5, 3, 4, 11, 5, 6, 2
    Voiced 11, 42, 20, 25, 4, 4, 2, 4, 10, 6, 4, 5
    Again 8, 43
    Again 4, 45
    Unvoiced 1, 26, 10, 9, 6
    Again 5, 0
    Unvoiced 6, 26, 12, 6, 8
    Voiced 10, 40, 15, 10, 9, 6, 5, 6, 9, 5, 6, 2
    Voiced 10, 44, 21, 8, 6, 6, 5, 5, 6, 4, 7, 5
    Unvoiced 6, 23, 0, 5, 6
    Unvoiced 5, 31, 25, 5, 3
    Again 6, 0
    Unvoiced 5, 31, 27, 8, 3
    Silence
    Silence
    Unvoiced 8, 22, 10, 9, 7
    Voiced 14, 39, 17, 16, 8, 8, 9, 8, 4, 5, 5, 5
    Again 14, 40
    Again 14, 42
    Voiced 14, 42, 15, 20, 7, 11, 8, 6, 3, 5, 4, 4
    Voiced 13, 40, 15, 25, 6, 7, 10, 5, 5, 6, 4, 3
    Again 13, 38
    Again 12, 37
    Voiced 11, 34, 15, 25, 4, 4, 11, 8, 6, 3, 4, 1
    Voiced 7, 34, 11, 14, 4, 9, 8, 8, 7, 2, 3, 2
    Silence
    Silence
    Unvoiced 6, 19, 9, 8, 5
    Unvoiced 3, 22, 9, 11, 3
    Unvoiced 1, 14, 18, 3, 3
    Silence
    Silence
    Silence
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "RECORDER": speech address $5745.
.proc SayRecorder
    BeginSpeech
    Voiced 2, 42, 14, 11, 8, 4, 5, 4, 6, 2, 3, 4
    Voiced 9, 42, 11, 21, 3, 9, 6, 10, 7, 3, 6, 6
    Voiced 14, 44, 18, 24, 6, 10, 2, 5, 4, 3, 4, 7
    Voiced 14, 43, 20, 20, 8, 9, 3, 7, 1, 5, 6, 7
    Again 14, 43
    Voiced 13, 43, 22, 21, 11, 8, 0, 8, 4, 3, 5, 7
    Voiced 2, 45, 19, 8, 8, 6, 3, 4, 8, 3, 5, 5
    Silence
    Unvoiced 1, 15, 6, 10, 7
    Unvoiced 3, 11, 25, 11, 2
    Silence
    Voiced 5, 37, 8, 18, 13, 10, 7, 2, 3, 5, 6, 7
    Again 10, 37
    Again 10, 37
    Voiced 10, 38, 9, 18, 11, 11, 9, 4, 2, 3, 7, 7
    Voiced 11, 38, 11, 17, 7, 10, 9, 9, 0, 4, 6, 5
    Voiced 10, 38, 13, 22, 3, 10, 9, 7, 1, 5, 4, 4
    Voiced 8, 40, 13, 29, 3, 7, 7, 4, 4, 2, 5, 6
    Voiced 6, 44, 15, 26, 4, 6, 6, 9, 3, 5, 5, 6
    Again 9, 44
    Again 11, 44
    Voiced 11, 46, 15, 27, 5, 5, 7, 9, 3, 5, 5, 6
    Voiced 10, 47, 14, 26, 5, 3, 8, 10, 3, 5, 6, 6
    Voiced 9, 48, 14, 27, 5, 3, 8, 10, 4, 4, 7, 7
    Voiced 6, 50, 15, 29, 1, 5, 9, 5, 3, 5, 5, 2
    Voiced 6, 51, 13, 24, 4, 2, 8, 6, 7, 3, 5, 4
    EndSpeech
    .res 2
.endproc

;; Says "READ1" or "RED": speech address $57C1.
.proc SayRed
    BeginSpeech
    Voiced 6, 45, 7, 22, 5, 7, 7, 9, 8, 2, 3, 7
    Voiced 8, 44, 12, 24, 1, 8, 6, 9, 6, 2, 6, 7
    Voiced 12, 42, 15, 25, 3, 9, 4, 7, 6, 4, 7, 5
    Voiced 14, 42, 18, 23, 7, 7, 4, 5, 11, 5, 5, 4
    Again 14, 39
    Again 14, 39
    Voiced 14, 40, 18, 23, 7, 8, 4, 4, 10, 5, 5, 3
    Again 14, 42
    Again 13, 43
    Again 13, 45
    Again 12, 46
    Voiced 7, 48, 13, 15, 5, 5, 4, 6, 7, 5, 4, 2
    Again 6, 48
    Again 6, 48
    Voiced 2, 32, 4, 10, 9, 9, 9, 6, 9, 3, 3, 2
    Voiced 8, 48, 20, 17, 11, 6, 4, 4, 5, 3, 4, 3
    EndSpeech
    .res 2
.endproc

;; Says "REFER": speech address $5801.
.proc SayRefer
    BeginSpeech
    Voiced 8, 43, 13, 24, 1, 9, 5, 10, 4, 3, 7, 4
    Voiced 14, 42, 17, 21, 5, 10, 3, 8, 3, 4, 7, 6
    Voiced 12, 42, 13, 17, 5, 12, 5, 8, 10, 5, 4, 3
    Voiced 10, 42, 11, 13, 7, 12, 8, 6, 9, 3, 4, 0
    Unvoiced 4, 15, 11, 4, 4
    Unvoiced 3, 21, 13, 8, 5
    Again 2, 0
    Again 5, 0
    Unvoiced 4, 17, 16, 9, 5
    Voiced 10, 34, 13, 22, 5, 6, 10, 11, 1, 5, 6, 3
    Again 12, 37
    Again 11, 37
    Again 11, 38
    Again 11, 39
    Again 11, 42
    Again 11, 43
    Voiced 11, 45, 14, 25, 3, 8, 9, 9, 3, 7, 6, 4
    Again 10, 47
    Again 10, 48
    Voiced 9, 49, 13, 23, 6, 5, 7, 14, 3, 5, 6, 6
    Voiced 7, 49, 13, 23, 2, 11, 9, 8, 6, 4, 5, 2
    Voiced 8, 49, 14, 24, 2, 9, 9, 6, 6, 5, 4, 2
    Voiced 6, 50, 14, 22, 2, 8, 9, 5, 6, 4, 4, 2
    Voiced 3, 49, 9, 16, 5, 4, 8, 5, 8, 4, 5, 4
    EndSpeech
    .res 2
.endproc

;; Says "REMEMBER": speech address $5861.
.proc SayRemember
    BeginSpeech
    Voiced 4, 33, 12, 9, 7, 6, 8, 4, 7, 3, 4, 4
    Voiced 8, 43, 13, 26, 0, 9, 6, 7, 7, 3, 7, 6
    Voiced 13, 42, 18, 20, 5, 10, 2, 7, 4, 5, 6, 6
    Again 14, 42
    Voiced 14, 42, 17, 17, 7, 9, 7, 2, 9, 5, 5, 4
    Voiced 10, 43, 13, 16, 2, 10, 5, 3, 11, 3, 5, 5
    Again 7, 43
    Again 8, 42
    Voiced 9, 42, 17, 18, 8, 9, 8, 1, 10, 5, 4, 4
    Again 14, 39
    Again 14, 38
    Again 13, 37
    Voiced 10, 39, 15, 14, 7, 6, 8, 4, 3, 5, 3, 5
    Again 7, 39
    Again 8, 42
    Voiced 4, 43, 6, 16, 5, 7, 10, 5, 6, 4, 6, 4
    Voiced 6, 47, 13, 21, 5, 6, 6, 10, 3, 4, 6, 4
    Again 10, 42
    Voiced 11, 45, 16, 23, 6, 6, 5, 12, 1, 4, 6, 7
    Voiced 9, 48, 14, 26, 1, 10, 7, 8, 3, 7, 5, 5
    Voiced 9, 49, 12, 23, 2, 8, 11, 10, 5, 4, 6, 4
    Again 8, 50
    Voiced 6, 51, 13, 22, 3, 6, 9, 11, 4, 4, 6, 5
    Voiced 6, 52, 12, 20, 5, 6, 12, 8, 7, 3, 3, 3
    Voiced 5, 50, 15, 25, 3, 6, 6, 6, 7, 3, 5, 5
    Silence
    Silence
    Silence
    Silence
    EndSpeech
.endproc

;; Says "RETURN": speech address $58CF.
.proc SayReturn
    BeginSpeech
    Silence
    Silence
    Silence
    Voiced 6, 36, 10, 17, 2, 7, 12, 8, 7, 1, 4, 3
    Voiced 12, 42, 15, 14, 4, 9, 5, 10, 5, 6, 4, 6
    Voiced 13, 42, 18, 17, 5, 8, 5, 4, 9, 5, 7, 3
    Again 14, 42
    Voiced 12, 42, 15, 16, 6, 6, 6, 5, 11, 5, 5, 2
    Voiced 6, 46, 12, 9, 8, 8, 9, 5, 8, 3, 4, 4
    Silence
    Silence
    Unvoiced 9, 22, 12, 8, 7
    Again 7, 0
    Unvoiced 5, 15, 14, 6, 6
    Unvoiced 1, 7, 21, 6, 9
    Voiced 13, 34, 15, 18, 7, 4, 10, 9, 5, 3, 5, 3
    Again 13, 36
    Voiced 13, 37, 16, 20, 11, 2, 7, 10, 2, 3, 6, 3
    Again 13, 37
    Again 13, 38
    Voiced 12, 39, 16, 27, 6, 3, 9, 5, 4, 4, 6, 3
    Again 12, 42
    Voiced 12, 43, 16, 25, 7, 3, 8, 7, 4, 3, 7, 2
    Voiced 11, 44, 16, 29, 6, 6, 6, 7, 2, 5, 6, 2
    Voiced 10, 45, 17, 28, 3, 7, 5, 8, 4, 4, 5, 4
    Voiced 8, 46, 16, 26, 0, 9, 6, 6, 10, 3, 5, 2
    Voiced 7, 46, 6, 16, 6, 11, 6, 4, 11, 3, 1, 3
    Again 7, 46
    Again 7, 46
    EndSpeech
.endproc

;; Says "REWIND": speech address $593A.
.proc SayRewind
    BeginSpeech
    Voiced 4, 49, 7, 20, 6, 5, 10, 8, 5, 2, 4, 5
    Voiced 8, 45, 16, 29, 3, 8, 0, 11, 3, 4, 6, 5
    Voiced 13, 44, 20, 24, 7, 9, 2, 5, 2, 5, 5, 7
    Again 14, 44
    Voiced 14, 44, 20, 24, 9, 6, 0, 6, 3, 5, 6, 7
    Voiced 13, 44, 20, 19, 7, 4, 1, 9, 4, 4, 6, 7
    Voiced 10, 44, 16, 10, 5, 7, 6, 14, 4, 3, 5, 7
    Voiced 6, 45, 5, 17, 11, 9, 6, 4, 4, 4, 4, 5
    Again 6, 44
    Voiced 8, 44, 7, 15, 10, 13, 6, 4, 3, 3, 5, 4
    Voiced 11, 43, 14, 12, 8, 15, 8, 4, 2, 4, 6, 4
    Again 13, 42
    Voiced 13, 42, 15, 14, 11, 12, 9, 1, 8, 4, 4, 4
    Again 13, 42
    Again 13, 42
    Voiced 13, 42, 17, 17, 9, 9, 8, 2, 10, 3, 3, 4
    Again 14, 42
    Voiced 13, 43, 18, 24, 8, 11, 4, 3, 10, 3, 5, 4
    Again 13, 44
    Voiced 13, 45, 19, 27, 7, 7, 3, 3, 10, 5, 4, 4
    Again 13, 45
    Again 12, 46
    Voiced 11, 46, 19, 28, 6, 7, 3, 4, 10, 5, 4, 4
    Voiced 7, 47, 11, 14, 2, 10, 8, 6, 9, 3, 3, 4
    Again 6, 46
    Again 5, 46
    Voiced 4, 46, 7, 15, 4, 11, 9, 6, 9, 3, 2, 3
    Voiced 3, 47, 5, 12, 9, 9, 9, 8, 8, 3, 3, 1
    Voiced 8, 48, 24, 11, 12, 5, 5, 5, 10, 3, 5, 3
    Unvoiced 1, 15, 9, 11, 4
    Again 1, 0
    EndSpeech
    .res 2
.endproc

;; Says "ROUND": speech address $59C2.
.proc SayRound
    BeginSpeech
    Voiced 5, 42, 5, 20, 11, 6, 5, 7, 10, 2, 3, 2
    Voiced 8, 43, 10, 24, 3, 8, 7, 10, 6, 1, 5, 7
    Voiced 12, 42, 13, 19, 5, 11, 6, 10, 3, 7, 2, 7
    Voiced 14, 42, 16, 16, 7, 10, 7, 5, 6, 4, 7, 3
    Voiced 14, 42, 16, 18, 8, 9, 7, 2, 11, 5, 4, 3
    Voiced 14, 42, 17, 19, 8, 10, 7, 2, 11, 4, 3, 4
    Voiced 14, 42, 16, 19, 8, 10, 7, 2, 13, 4, 3, 3
    Voiced 14, 42, 16, 18, 9, 8, 8, 2, 11, 3, 4, 3
    Voiced 14, 43, 15, 17, 9, 10, 8, 1, 10, 4, 2, 4
    Voiced 13, 43, 14, 17, 10, 10, 8, 1, 9, 4, 3, 4
    Voiced 12, 44, 12, 19, 12, 8, 7, 2, 10, 4, 2, 4
    Voiced 13, 45, 13, 16, 12, 9, 7, 1, 7, 5, 2, 4
    Voiced 12, 45, 12, 16, 12, 8, 6, 2, 8, 5, 3, 3
    Voiced 11, 46, 11, 15, 12, 9, 6, 2, 8, 5, 3, 3
    Voiced 11, 46, 12, 11, 12, 8, 5, 3, 8, 4, 3, 3
    Voiced 9, 47, 9, 12, 9, 6, 6, 6, 7, 3, 3, 3
    Voiced 9, 47, 11, 14, 5, 7, 7, 5, 6, 4, 3, 5
    Voiced 9, 47, 12, 14, 3, 9, 8, 6, 6, 4, 3, 4
    Voiced 9, 47, 10, 13, 3, 10, 9, 3, 8, 4, 4, 3
    Voiced 8, 47, 7, 13, 5, 10, 10, 3, 6, 4, 4, 1
    Voiced 7, 48, 5, 15, 7, 10, 9, 4, 8, 4, 3, 0
    Voiced 10, 49, 11, 7, 7, 7, 9, 8, 7, 3, 3, 3
    Voiced 9, 49, 23, 10, 8, 3, 9, 6, 5, 4, 5, 3
    Unvoiced 3, 7, 16, 4, 5
    Unvoiced 3, 11, 13, 6, 5
    Silence
    EndSpeech
.endproc

;; Says "S": speech address $5A5A.
.proc SayLetterS
    BeginSpeech
    Unvoiced 2, 18, 18, 4, 5
    Voiced 12, 40, 16, 17, 4, 9, 7, 10, 13, 4, 3, 2
    Voiced 14, 42, 18, 20, 5, 9, 4, 8, 13, 5, 4, 4
    Voiced 14, 42, 17, 19, 4, 11, 2, 13, 11, 4, 4, 2
    Voiced 14, 42, 16, 19, 5, 11, 4, 8, 13, 3, 5, 3
    Again 14, 42
    Voiced 14, 43, 17, 18, 8, 8, 7, 1, 15, 3, 5, 4
    Voiced 8, 45, 15, 14, 5, 11, 4, 4, 15, 2, 3, 2
    Unvoiced 4, 28, 11, 8, 6
    Again 6, 0
    Unvoiced 6, 29, 9, 9, 4
    Again 5, 0
    Again 6, 0
    Unvoiced 7, 31, 13, 7, 7
    Unvoiced 7, 31, 14, 6, 6
    Unvoiced 7, 31, 12, 6, 8
    Unvoiced 5, 31, 8, 6, 6
    Again 1, 0
    EndSpeech
.endproc

;; Says "SAID": speech address $5AA1.
.proc SaySaid
    BeginSpeech
    Unvoiced 6, 28, 11, 10, 6
    Again 6, 0
    Again 6, 0
    Again 7, 0
    Again 4, 0
    Voiced 14, 34, 19, 17, 8, 6, 6, 3, 7, 7, 5, 4
    Again 14, 34
    Again 14, 35
    Again 14, 36
    Voiced 14, 39, 19, 20, 8, 6, 6, 3, 9, 6, 6, 4
    Again 14, 42
    Voiced 14, 43, 18, 18, 7, 7, 7, 5, 8, 6, 5, 4
    Again 14, 46
    Voiced 12, 47, 17, 17, 6, 7, 6, 6, 8, 6, 4, 4
    Voiced 7, 47, 5, 14, 8, 5, 7, 9, 11, 3, 3, 2
    Again 3, 48
    Voiced 3, 48, 5, 14, 9, 5, 7, 9, 11, 2, 3, 2
    Voiced 3, 48, 6, 10, 9, 7, 9, 8, 8, 3, 4, 3
    Voiced 7, 46, 24, 9, 6, 5, 5, 7, 7, 3, 5, 3
    Voiced 5, 46, 17, 24, 6, 4, 3, 3, 9, 5, 3, 3
    Silence
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "SAVE": speech address $5AEF.
.proc SaySave
    BeginSpeech
    Unvoiced 5, 30, 12, 4, 5
    Again 6, 0
    Again 6, 0
    Again 4, 0
    Voiced 11, 36, 15, 18, 7, 8, 5, 7, 11, 5, 4, 4
    Again 13, 36
    Voiced 14, 36, 17, 23, 8, 8, 4, 4, 10, 5, 4, 5
    Voiced 14, 36, 17, 20, 7, 7, 4, 6, 12, 5, 4, 4
    Voiced 13, 37, 18, 19, 5, 6, 5, 6, 13, 5, 4, 4
    Again 13, 38
    Voiced 12, 39, 19, 20, 4, 5, 5, 7, 13, 5, 4, 3
    Voiced 13, 42, 19, 21, 4, 5, 5, 7, 12, 6, 4, 4
    Voiced 12, 43, 19, 19, 4, 3, 5, 9, 10, 7, 3, 3
    Voiced 12, 44, 19, 19, 4, 3, 5, 8, 9, 7, 4, 3
    Voiced 11, 44, 19, 19, 4, 2, 5, 9, 9, 6, 3, 3
    Voiced 12, 44, 20, 23, 7, 2, 2, 6, 6, 7, 4, 5
    Voiced 12, 44, 20, 17, 8, 3, 2, 8, 6, 6, 5, 4
    Voiced 10, 45, 17, 16, 5, 5, 6, 7, 4, 5, 4, 4
    Voiced 8, 46, 15, 17, 4, 7, 6, 3, 5, 5, 5, 4
    Voiced 5, 46, 12, 9, 6, 4, 8, 6, 6, 3, 5, 4
    Voiced 6, 48, 23, 17, 9, 7, 6, 3, 5, 1, 3, 3
    Unvoiced 3, 16, 16, 9, 4
    Unvoiced 1, 11, 17, 7, 8
    Unvoiced 1, 11, 14, 7, 5
    EndSpeech
    .res 2
.endproc

;; Says "SAY": speech address $5B65.
.proc SaySay
    BeginSpeech
    Unvoiced 1, 30, 15, 6, 7
    Again 5, 0
    Again 6, 0
    Again 6, 0
    Again 6, 0
    Again 6, 0
    Again 6, 0
    Again 5, 0
    Voiced 13, 35, 18, 19, 8, 7, 4, 5, 10, 6, 3, 5
    Again 14, 36
    Again 14, 36
    Voiced 14, 37, 18, 21, 8, 6, 4, 5, 10, 6, 3, 5
    Again 14, 38
    Voiced 14, 39, 21, 19, 8, 2, 5, 5, 8, 7, 5, 4
    Again 14, 43
    Voiced 13, 46, 20, 21, 3, 5, 5, 7, 13, 5, 3, 3
    Again 11, 48
    Again 10, 48
    Again 9, 48
    Voiced 7, 48, 19, 20, 1, 5, 9, 8, 15, 4, 2, 4
    Voiced 7, 49, 19, 13, 5, 1, 8, 11, 11, 4, 0, 2
    EndSpeech
.endproc

;; Says "SAYS": speech address $5BA2.
.proc SaySays
    BeginSpeech
    Unvoiced 3, 31, 6, 0, 8
    Unvoiced 5, 31, 15, 4, 4
    Unvoiced 5, 31, 10, 5, 6
    Unvoiced 5, 29, 11, 5, 6
    Unvoiced 6, 30, 16, 6, 6
    Again 6, 0
    Unvoiced 5, 31, 15, 6, 5
    Again 3, 0
    Voiced 14, 34, 17, 16, 7, 7, 6, 4, 10, 5, 4, 3
    Again 14, 37
    Voiced 13, 37, 16, 21, 6, 8, 4, 8, 12, 4, 4, 4
    Again 12, 37
    Again 13, 38
    Again 13, 40
    Again 13, 43
    Again 13, 44
    Voiced 13, 45, 14, 17, 7, 9, 5, 6, 10, 6, 4, 3
    Again 13, 45
    Again 12, 45
    Again 11, 44
    Voiced 11, 44, 15, 16, 6, 9, 4, 3, 9, 5, 5, 4
    Voiced 10, 44, 15, 13, 7, 7, 7, 1, 8, 5, 6, 3
    Voiced 9, 45, 26, 7, 5, 6, 7, 8, 5, 2, 7, 5
    Unvoiced 4, 30, 12, 2, 5
    Again 4, 0
    Unvoiced 6, 29, 11, 4, 6
    Again 5, 0
    Unvoiced 4, 22, 6, 8, 5
    EndSpeech
.endproc

;; Says "SCREEN": speech address $5BFB.
.proc SayScreen
    BeginSpeech
    Unvoiced 2, 31, 10, 5, 6
    Unvoiced 4, 29, 11, 5, 6
    Unvoiced 5, 30, 16, 6, 6
    Again 5, 0
    Silence
    Unvoiced 6, 15, 6, 10, 7
    Unvoiced 4, 11, 25, 11, 2
    Again 4, 0
    Voiced 10, 35, 12, 24, 1, 8, 6, 9, 6, 2, 6, 7
    Again 11, 37
    Voiced 12, 36, 15, 25, 3, 9, 4, 7, 6, 4, 7, 5
    Voiced 13, 36, 17, 25, 5, 6, 5, 2, 8, 4, 3, 7
    Voiced 13, 36, 24, 17, 8, 2, 1, 7, 7, 6, 5, 4
    Again 13, 36
    Again 14, 37
    Again 13, 38
    Voiced 12, 40, 24, 19, 8, 3, 0, 5, 9, 6, 4, 3
    Again 13, 42
    Again 13, 44
    Voiced 12, 45, 23, 21, 9, 3, 0, 5, 7, 6, 4, 3
    Voiced 10, 46, 21, 21, 7, 1, 3, 6, 6, 7, 4, 3
    Voiced 7, 46, 14, 14, 0, 10, 6, 6, 10, 3, 3, 3
    Again 7, 46
    Again 7, 47
    Voiced 7, 47, 13, 15, 1, 10, 5, 6, 10, 3, 4, 3
    Again 6, 47
    Again 5, 47
    Again 4, 48
    EndSpeech
    .res 2
.endproc

;; Says "SECOND": speech address $5C5B.
.proc SaySecond
    BeginSpeech
    Unvoiced 3, 17, 4, 6, 8
    Unvoiced 7, 31, 12, 4, 3
    Unvoiced 7, 31, 20, 2, 2
    Unvoiced 7, 31, 20, 4, 3
    Unvoiced 8, 31, 20, 5, 0
    Unvoiced 7, 31, 16, 5, 4
    Voiced 8, 34, 23, 6, 7, 6, 6, 4, 6, 3, 3, 2
    Again 13, 37
    Voiced 12, 38, 14, 19, 8, 8, 7, 6, 9, 5, 3, 4
    Voiced 12, 38, 17, 20, 7, 5, 8, 5, 9, 5, 2, 3
    Silence
    Unvoiced 2, 11, 15, 6, 4
    Again 1, 0
    Unvoiced 1, 8, 20, 5, 8
    Voiced 13, 43, 16, 20, 8, 6, 6, 5, 7, 6, 2, 3
    Again 13, 44
    Voiced 12, 46, 15, 15, 10, 5, 5, 8, 6, 4, 3, 3
    Voiced 8, 47, 16, 15, 0, 10, 5, 9, 4, 4, 4, 4
    Again 8, 47
    Again 8, 47
    Again 8, 47
    Voiced 7, 47, 12, 13, 0, 14, 7, 8, 6, 2, 2, 4
    Again 6, 47
    Voiced 4, 48, 3, 16, 9, 10, 9, 5, 10, 3, 3, 1
    Voiced 9, 48, 17, 19, 7, 8, 4, 3, 8, 4, 3, 1
    Again 7, 44
    EndSpeech
    .res 2
.endproc

;; Says "SEES": speech address $5CBF.
.proc SaySees
    BeginSpeech
    Unvoiced 1, 12, 6, 9, 4
    Unvoiced 5, 31, 19, 8, 7
    Again 7, 0
    Again 7, 0
    Again 8, 0
    Again 8, 0
    Unvoiced 7, 28, 12, 8, 6
    Voiced 12, 36, 18, 13, 6, 5, 6, 6, 8, 5, 6, 2
    Voiced 14, 35, 22, 15, 8, 5, 1, 7, 4, 7, 6, 5
    Voiced 13, 36, 23, 17, 7, 3, 0, 8, 8, 7, 5, 5
    Again 13, 37
    Again 12, 38
    Again 12, 42
    Again 11, 42
    Voiced 12, 45, 23, 22, 10, 5, 0, 3, 4, 6, 6, 6
    Voiced 10, 47, 20, 21, 3, 4, 1, 8, 10, 7, 4, 4
    Voiced 10, 48, 18, 20, 3, 4, 4, 6, 10, 7, 5, 5
    Again 9, 47
    Voiced 9, 48, 17, 18, 3, 4, 4, 8, 9, 7, 4, 3
    Voiced 9, 48, 16, 17, 3, 5, 5, 5, 10, 7, 3, 4
    Voiced 8, 47, 16, 11, 6, 5, 5, 7, 7, 6, 5, 0
    Unvoiced 5, 18, 0, 5, 9
    Again 7, 0
    Again 6, 0
    Again 4, 0
    Again 2, 0
    EndSpeech
    .res 2
.endproc

;; Says "SET": speech address $5D1B.
.proc SaySet
    BeginSpeech
    Unvoiced 6, 31, 14, 5, 2
    Unvoiced 6, 29, 14, 5, 3
    Unvoiced 5, 31, 14, 5, 2
    Again 6, 0
    Again 6, 0
    Unvoiced 5, 27, 9, 5, 4
    Voiced 11, 34, 18, 18, 8, 5, 6, 5, 9, 6, 3, 6
    Again 14, 36
    Again 14, 37
    Again 14, 38
    Voiced 14, 42, 17, 19, 6, 11, 4, 7, 12, 4, 4, 3
    Again 14, 43
    Again 11, 45
    Unvoiced 3, 9, 18, 5, 11
    Silence
    Silence
    Silence
    Unvoiced 5, 15, 9, 9, 6
    Again 7, 0
    Unvoiced 1, 5, 13, 10, 5
    Silence
    Silence
    Silence
    EndSpeech
.endproc

;; Says "SEVENTY": speech address $5D50.
.proc SaySeventy
    BeginSpeech
    Unvoiced 7, 31, 16, 4, 3
    Again 8, 0
    Again 7, 0
    Again 7, 0
    Again 7, 0
    Again 6, 0
    Again 3, 0
    Voiced 14, 35, 14, 19, 7, 10, 5, 8, 12, 4, 3, 6
    Again 14, 35
    Again 14, 35
    Voiced 11, 37, 17, 18, 6, 11, 6, 2, 5, 4, 3, 3
    Voiced 6, 42, 14, 16, 8, 7, 7, 5, 6, 6, 4, 3
    Again 11, 42
    Voiced 11, 42, 15, 15, 9, 6, 6, 5, 5, 6, 3, 3
    Voiced 10, 44, 14, 14, 9, 4, 7, 5, 2, 6, 3, 2
    Voiced 8, 45, 12, 13, 0, 12, 9, 4, 9, 4, 3, 3
    Again 7, 45
    Voiced 5, 46, 8, 14, 2, 14, 9, 3, 10, 3, 2, 2
    Voiced 4, 47, 8, 9, 9, 7, 8, 8, 7, 3, 2, 3
    Silence
    Silence
    Unvoiced 7, 20, 11, 9, 6
    Voiced 9, 43, 15, 14, 4, 3, 10, 13, 7, 4, 1, 2
    Again 10, 47
    Again 9, 48
    Again 8, 49
    Again 6, 48
    Silence
    EndSpeech
.endproc

;; Says "SHAPE": speech address $5DA5.
.proc SayShape
    BeginSpeech
    Silence
    Silence
    Unvoiced 3, 26, 18, 13, 8
    Again 5, 0
    Again 6, 0
    Again 8, 0
    Again 7, 0
    Again 7, 0
    Again 7, 0
    Again 7, 0
    Voiced 14, 36, 19, 19, 7, 5, 5, 5, 11, 5, 4, 5
    Again 14, 37
    Again 14, 39
    Again 14, 42
    Voiced 14, 42, 22, 17, 8, 2, 4, 5, 10, 6, 4, 5
    Again 12, 43
    Voiced 8, 43, 21, 16, 6, 1, 6, 8, 11, 7, 3, 4
    Voiced 7, 44, 17, 17, 1, 4, 10, 9, 11, 6, 1, 3
    Again 1, 44
    Silence
    Silence
    Silence
    Unvoiced 6, 16, 14, 9, 3
    Unvoiced 3, 7, 14, 8, 6
    Silence
    Silence
    EndSpeech
.endproc

;; Says "SHAPES": speech address $5DDE.
.proc SayShapes
    BeginSpeech
    Unvoiced 5, 26, 18, 13, 8
    Again 6, 0
    Again 7, 0
    Again 8, 0
    Again 7, 0
    Again 7, 0
    Again 7, 0
    Voiced 13, 34, 19, 19, 7, 5, 5, 5, 11, 5, 4, 5
    Again 14, 35
    Again 14, 35
    Again 14, 36
    Voiced 14, 37, 22, 17, 8, 2, 4, 5, 10, 6, 4, 5
    Again 14, 39
    Voiced 12, 42, 21, 16, 6, 1, 6, 8, 11, 7, 3, 4
    Voiced 10, 45, 17, 17, 1, 4, 10, 9, 11, 6, 1, 3
    Again 5, 45
    Silence
    Silence
    Silence
    Silence
    Unvoiced 6, 31, 19, 7, 7
    Again 6, 0
    Unvoiced 7, 31, 18, 7, 5
    Unvoiced 7, 31, 20, 8, 5
    Unvoiced 6, 31, 19, 7, 5
    Unvoiced 6, 31, 18, 7, 5
    Unvoiced 3, 31, 16, 3, 4
    Unvoiced 4, 26, 9, 7, 9
    EndSpeech
.endproc

;; Says "SHIFT": speech address $5E27.
.proc SayShift
    BeginSpeech
    Unvoiced 1, 25, 22, 13, 9
    Again 5, 0
    Again 7, 0
    Again 7, 0
    Unvoiced 9, 26, 18, 13, 8
    Again 8, 0
    Again 8, 0
    Again 6, 0
    Voiced 14, 36, 21, 10, 8, 5, 4, 12, 7, 6, 6, 3
    Again 14, 37
    Again 14, 38
    Voiced 14, 40, 20, 9, 8, 6, 5, 12, 6, 6, 6, 2
    Again 12, 42
    Again 7, 45
    Unvoiced 2, 13, 8, 7, 3
    Again 3, 0
    Again 3, 0
    Again 3, 0
    Again 3, 0
    Silence
    Silence
    Silence
    Silence
    Unvoiced 5, 19, 7, 8, 6
    Unvoiced 2, 8, 14, 8, 6
    Silence
    EndSpeech
.endproc

;; Says "SHORT": speech address $5E5C.
.proc SayShort
    BeginSpeech
    Unvoiced 7, 24, 24, 13, 11
    Unvoiced 7, 24, 24, 13, 13
    Unvoiced 7, 24, 23, 12, 12
    Again 6, 0
    Again 2, 0
    Voiced 12, 37, 10, 13, 10, 9, 7, 7, 6, 3, 7, 4
    Again 12, 37
    Voiced 12, 37, 11, 13, 13, 8, 8, 7, 5, 2, 6, 7
    Again 13, 39
    Voiced 13, 42, 12, 16, 12, 6, 6, 9, 4, 2, 7, 7
    Voiced 13, 42, 14, 16, 11, 4, 5, 11, 5, 2, 7, 6
    Voiced 13, 42, 15, 21, 10, 3, 4, 10, 7, 2, 7, 6
    Voiced 9, 42, 14, 23, 4, 3, 7, 8, 10, 4, 3, 5
    Voiced 3, 47, 18, 14, 6, 7, 8, 4, 8, 3, 5, 4
    Silence
    Silence
    Unvoiced 6, 20, 15, 7, 5
    Unvoiced 5, 18, 19, 10, 4
    Unvoiced 1, 11, 16, 6, 8
    EndSpeech
.endproc

;; Says "SHORTER": speech address $5EA5.
.proc SayShorter
    BeginSpeech
    Unvoiced 1, 24, 24, 13, 11
    Again 5, 0
    Again 6, 0
    Unvoiced 6, 24, 24, 13, 13
    Unvoiced 7, 24, 23, 12, 12
    Again 6, 0
    Again 2, 0
    Voiced 12, 37, 14, 12, 8, 7, 7, 9, 5, 2, 5, 5
    Voiced 12, 37, 10, 14, 10, 10, 9, 8, 2, 2, 6, 7
    Voiced 12, 37, 9, 17, 13, 11, 10, 7, 0, 3, 5, 7
    Voiced 12, 37, 9, 18, 13, 10, 9, 7, 1, 3, 5, 7
    Voiced 13, 37, 11, 16, 12, 8, 7, 9, 3, 3, 6, 7
    Voiced 13, 37, 13, 15, 9, 6, 7, 13, 3, 2, 6, 6
    Voiced 12, 37, 15, 25, 5, 5, 8, 6, 7, 2, 7, 4
    Silence
    Unvoiced 6, 16, 17, 5, 3
    Unvoiced 8, 20, 24, 7, 4
    Voiced 10, 39, 14, 18, 4, 7, 9, 6, 8, 4, 4, 4
    Voiced 12, 42, 15, 26, 2, 8, 7, 7, 7, 4, 6, 6
    Voiced 12, 44, 15, 25, 3, 7, 6, 9, 6, 4, 6, 7
    Voiced 11, 46, 15, 26, 3, 7, 6, 9, 5, 4, 6, 7
    Voiced 10, 47, 13, 24, 2, 8, 8, 9, 8, 4, 5, 6
    Voiced 8, 47, 13, 24, 0, 10, 10, 6, 8, 4, 4, 3
    Voiced 7, 48, 13, 23, 3, 5, 9, 9, 8, 3, 4, 4
    Voiced 6, 46, 17, 29, 3, 4, 7, 5, 6, 3, 4, 3
    Silence
    Silence
    Silence
    Silence
    Voiced 1, 37, 18, 12, 9, 4, 7, 8, 7, 2, 5, 4
    EndSpeech
.endproc

;; Says "SHOULD": speech address $5F24.
.proc SayShould
    BeginSpeech
    Silence
    Unvoiced 7, 25, 22, 13, 9
    Again 8, 0
    Again 8, 0
    Unvoiced 9, 26, 18, 13, 8
    Again 9, 0
    Again 8, 0
    Voiced 13, 35, 16, 11, 8, 4, 5, 9, 7, 5, 7, 6
    Voiced 14, 36, 15, 12, 7, 9, 8, 9, 2, 4, 7, 5
    Again 13, 37
    Voiced 13, 37, 14, 11, 8, 9, 7, 8, 4, 4, 7, 5
    Again 14, 40
    Again 14, 42
    Again 14, 46
    Again 14, 46
    Again 13, 47
    Voiced 10, 47, 17, 16, 4, 8, 7, 6, 4, 7, 5, 5
    Again 6, 47
    Again 5, 48
    Voiced 4, 47, 8, 7, 8, 7, 10, 6, 8, 3, 5, 3
    Voiced 9, 48, 21, 12, 6, 4, 7, 9, 6, 3, 5, 3
    Voiced 7, 47, 18, 17, 4, 7, 5, 4, 5, 7, 4, 2
    Unvoiced 1, 7, 11, 7, 8
    EndSpeech
.endproc

;; Says "SIDE": speech address $5F6D.
.proc SaySide
    BeginSpeech
    Unvoiced 2, 31, 20, 6, 4
    Again 6, 0
    Again 6, 0
    Again 6, 0
    Again 6, 0
    Again 2, 0
    Voiced 13, 42, 15, 15, 10, 11, 7, 4, 8, 5, 4, 3
    Again 14, 37
    Again 14, 37
    Again 14, 37
    Voiced 14, 38, 16, 17, 10, 10, 6, 4, 8, 6, 3, 3
    Again 14, 39
    Voiced 14, 42, 16, 19, 9, 10, 6, 4, 7, 6, 3, 4
    Again 14, 43
    Voiced 14, 45, 18, 20, 6, 8, 6, 5, 10, 6, 3, 4
    Again 13, 46
    Voiced 12, 47, 17, 18, 4, 7, 5, 8, 11, 6, 3, 3
    Again 11, 47
    Voiced 10, 47, 18, 17, 3, 6, 7, 6, 10, 7, 3, 4
    Voiced 4, 48, 5, 11, 9, 8, 8, 7, 7, 4, 4, 3
    Again 4, 47
    Voiced 3, 47, 6, 9, 10, 7, 9, 6, 8, 2, 4, 4
    Voiced 9, 47, 26, 14, 9, 6, 6, 5, 6, 3, 4, 3
    Voiced 6, 45, 17, 15, 5, 5, 5, 4, 6, 5, 6, 2
    Voiced 5, 47, 17, 21, 5, 6, 3, 2, 12, 4, 4, 1
    EndSpeech
.endproc

;; Says "SIDES": speech address $5FC8.
.proc SaySides
    BeginSpeech
    Unvoiced 1, 31, 13, 4, 3
    Again 5, 0
    Again 7, 0
    Again 7, 0
    Again 6, 0
    Again 4, 0
    Again 5, 0
    Voiced 14, 37, 16, 19, 10, 10, 6, 4, 9, 5, 3, 4
    Again 14, 39
    Again 14, 39
    Again 14, 40
    Again 14, 40
    Voiced 14, 42, 16, 21, 10, 9, 5, 5, 8, 5, 3, 4
    Voiced 14, 44, 17, 20, 5, 8, 6, 6, 10, 6, 2, 5
    Again 13, 45
    Voiced 12, 46, 18, 19, 4, 6, 7, 7, 10, 6, 2, 4
    Again 12, 47
    Again 11, 47
    Voiced 10, 47, 16, 14, 5, 4, 7, 8, 8, 7, 4, 2
    Voiced 4, 46, 3, 12, 10, 8, 7, 10, 9, 2, 3, 1
    Again 4, 46
    Again 4, 46
    Voiced 5, 47, 30, 13, 4, 1, 7, 4, 6, 3, 3, 5
    Again 7, 47
    Unvoiced 5, 27, 7, 4, 4
    Unvoiced 7, 31, 14, 5, 3
    Again 8, 0
    Again 5, 0
    EndSpeech
    .res 2
.endproc

;; Says "SIXTY": speech address $601A.
.proc SaySixty
    BeginSpeech
    Unvoiced 6, 31, 10, 2, 7
    Again 5, 0
    Unvoiced 7, 31, 14, 6, 4
    Unvoiced 5, 30, 8, 6, 6
    Voiced 14, 36, 17, 14, 7, 6, 7, 6, 8, 7, 4, 4
    Voiced 14, 35, 19, 19, 6, 6, 6, 6, 8, 7, 4, 4
    Voiced 13, 35, 19, 23, 5, 4, 5, 5, 9, 7, 3, 5
    Silence
    Silence
    Unvoiced 3, 12, 20, 8, 2
    Unvoiced 8, 28, 12, 10, 8
    Unvoiced 8, 31, 13, 7, 5
    Unvoiced 5, 29, 8, 3, 3
    Unvoiced 1, 15, 0, 10, 10
    Silence
    Unvoiced 7, 21, 17, 10, 2
    Voiced 12, 38, 17, 11, 8, 2, 9, 6, 10, 5, 4, 3
    Voiced 13, 42, 20, 18, 6, 3, 3, 8, 8, 7, 5, 4
    Voiced 10, 45, 20, 23, 5, 3, 2, 8, 10, 7, 3, 3
    Voiced 8, 47, 18, 16, 4, 1, 6, 14, 11, 4, 3, 3
    Voiced 6, 49, 18, 12, 2, 3, 10, 10, 10, 4, 1, 3
    EndSpeech
.endproc

;; Says "SMALL": speech address $6070.
.proc SaySmall
    BeginSpeech
    Unvoiced 3, 31, 19, 6, 4
    Again 4, 0
    Again 4, 0
    Again 5, 0
    Again 6, 0
    Again 5, 0
    Voiced 8, 37, 9, 13, 5, 8, 10, 4, 6, 3, 3, 6
    Again 8, 38
    Voiced 13, 38, 12, 14, 14, 13, 6, 3, 7, 5, 4, 5
    Again 13, 38
    Again 12, 39
    Again 12, 40
    Again 12, 42
    Again 12, 44
    Voiced 10, 44, 9, 21, 12, 12, 5, 1, 11, 3, 4, 4
    Again 10, 46
    Voiced 8, 46, 8, 26, 13, 11, 5, 0, 10, 2, 4, 6
    Again 8, 47
    Voiced 7, 47, 7, 29, 14, 8, 5, 1, 9, 2, 4, 6
    Voiced 6, 47, 7, 22, 15, 2, 5, 5, 7, 3, 3, 5
    EndSpeech
    .res 2
.endproc

;; Says "SMALLER": speech address $60AE.
.proc SaySmaller
    BeginSpeech
    Unvoiced 2, 31, 21, 6, 2
    Again 4, 0
    Again 5, 0
    Again 5, 0
    Again 5, 0
    Again 3, 0
    Silence
    Voiced 9, 35, 11, 12, 4, 11, 11, 3, 5, 4, 4, 4
    Voiced 10, 37, 15, 8, 11, 12, 9, 3, 3, 4, 4, 5
    Again 12, 37
    Again 12, 36
    Again 13, 36
    Again 13, 37
    Again 13, 37
    Voiced 10, 42, 11, 11, 12, 11, 9, 2, 5, 3, 3, 6
    Voiced 10, 43, 11, 15, 7, 15, 5, 5, 6, 2, 6, 3
    Voiced 9, 45, 11, 23, 3, 12, 11, 4, 6, 4, 4, 3
    Again 8, 47
    Voiced 7, 48, 14, 28, 1, 6, 12, 6, 5, 5, 4, 2
    Again 7, 48
    Voiced 7, 49, 14, 29, 3, 5, 7, 10, 8, 3, 6, 4
    Again 6, 50
    EndSpeech
.endproc

;; Says "SMALLEST": speech address $60F1.
.proc SaySmallest
    BeginSpeech
    Unvoiced 5, 31, 12, 1, 4
    Again 6, 0
    Again 7, 0
    Again 7, 0
    Again 2, 0
    Silence
    Voiced 7, 37, 5, 18, 9, 3, 8, 7, 6, 4, 5, 5
    Voiced 11, 38, 15, 10, 9, 15, 8, 3, 5, 5, 5, 3
    Again 13, 38
    Again 14, 38
    Voiced 13, 38, 13, 12, 10, 15, 7, 2, 7, 5, 4, 3
    Voiced 13, 38, 12, 12, 15, 10, 5, 5, 6, 4, 5, 5
    Again 13, 39
    Again 10, 42
    Voiced 11, 44, 14, 6, 14, 10, 6, 7, 2, 5, 4, 4
    Voiced 12, 45, 13, 13, 12, 8, 6, 5, 7, 6, 4, 2
    Voiced 12, 47, 13, 16, 8, 9, 8, 4, 10, 5, 4, 4
    Voiced 10, 48, 13, 22, 7, 3, 6, 10, 12, 3, 5, 1
    Again 9, 48
    Voiced 8, 48, 16, 16, 10, 6, 3, 0, 8, 4, 6, 2
    Unvoiced 6, 31, 13, 4, 2
    Again 7, 0
    Unvoiced 8, 31, 21, 6, 0
    Unvoiced 7, 31, 24, 5, 0
    Again 1, 0
    Silence
    Silence
    Unvoiced 7, 21, 7, 6, 8
    Unvoiced 6, 28, 14, 4, 6
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "SO": speech address $6153.
.proc SaySo
    BeginSpeech
    Unvoiced 6, 31, 17, 4, 3
    Unvoiced 9, 31, 14, 5, 3
    Unvoiced 8, 31, 17, 5, 3
    Unvoiced 9, 31, 14, 5, 3
    Unvoiced 8, 31, 17, 6, 6
    Again 8, 0
    Voiced 14, 35, 17, 7, 8, 11, 9, 6, 5, 4, 7, 4
    Again 14, 35
    Again 14, 36
    Voiced 13, 37, 13, 10, 11, 10, 10, 7, 3, 3, 7, 5
    Again 13, 38
    Again 13, 42
    Again 12, 45
    Voiced 10, 47, 8, 16, 10, 13, 9, 6, 2, 4, 6, 5
    Voiced 8, 48, 5, 26, 11, 11, 9, 2, 6, 4, 5, 1
    Again 6, 48
    Voiced 5, 49, 4, 28, 12, 8, 6, 4, 7, 4, 5, 3
    Voiced 4, 49, 6, 23, 11, 8, 5, 4, 7, 3, 5, 4
    EndSpeech
    .res 2
.endproc

;; Says "SOME" or "SUM": speech address $6197.
.proc SaySome
    BeginSpeech
    Unvoiced 3, 30, 21, 4, 0
    Again 4, 0
    Again 4, 0
    Again 5, 0
    Again 5, 0
    Again 6, 0
    Voiced 8, 36, 18, 12, 10, 11, 6, 8, 3, 4, 5, 5
    Again 14, 36
    Again 14, 38
    Voiced 14, 38, 14, 16, 11, 11, 5, 6, 3, 5, 4, 4
    Again 14, 38
    Again 13, 39
    Voiced 11, 42, 13, 19, 4, 10, 5, 4, 2, 4, 5, 4
    Again 8, 43
    Again 8, 45
    Again 8, 45
    Again 8, 45
    Again 7, 46
    Again 6, 46
    Again 4, 47
    Again 2, 47
    EndSpeech
.endproc

;; Says "SORRY": speech address $61C6.
.proc SaySorry
    BeginSpeech
    Unvoiced 6, 28, 13, 6, 5
    Again 7, 0
    Unvoiced 8, 31, 15, 5, 5
    Unvoiced 8, 31, 17, 7, 6
    Again 8, 0
    Again 9, 0
    Voiced 13, 31, 14, 13, 6, 11, 7, 5, 9, 3, 3, 3
    Voiced 14, 35, 15, 18, 7, 13, 8, 4, 7, 4, 5, 5
    Again 14, 35
    Voiced 14, 35, 16, 19, 6, 14, 7, 6, 5, 4, 5, 4
    Again 14, 35
    Voiced 14, 36, 14, 20, 6, 14, 6, 7, 5, 5, 5, 5
    Voiced 13, 38, 12, 22, 6, 14, 6, 9, 4, 4, 6, 4
    Voiced 12, 42, 13, 22, 5, 12, 6, 12, 1, 6, 5, 5
    Voiced 12, 44, 15, 21, 4, 11, 4, 12, 4, 5, 5, 6
    Again 12, 47
    Voiced 12, 47, 18, 21, 3, 6, 6, 8, 12, 5, 4, 1
    Again 11, 47
    Voiced 11, 47, 20, 24, 2, 7, 5, 8, 13, 4, 3, 2
    Voiced 10, 46, 19, 22, 0, 6, 6, 8, 14, 2, 2, 2
    Voiced 10, 45, 21, 21, 7, 0, 8, 5, 11, 5, 1, 3
    Voiced 6, 44, 14, 12, 3, 3, 15, 7, 8, 2, 2, 4
    EndSpeech
.endproc

;; Says "SPACE": speech address $6226.
.proc SaySpace
    BeginSpeech
    Unvoiced 3, 30, 12, 4, 5
    Again 5, 0
    Again 7, 0
    Again 8, 0
    Again 1, 0
    Silence
    Silence
    Silence
    Unvoiced 6, 10, 21, 4, 11
    Voiced 14, 39, 16, 22, 6, 7, 4, 6, 10, 4, 5, 3
    Again 14, 39
    Voiced 14, 40, 18, 22, 6, 6, 5, 5, 8, 6, 4, 5
    Voiced 13, 42, 19, 18, 5, 3, 5, 8, 8, 6, 5, 3
    Again 12, 43
    Voiced 11, 45, 17, 16, 4, 4, 6, 7, 10, 6, 4, 3
    Again 10, 46
    Unvoiced 5, 31, 11, 6, 5
    Again 8, 0
    Again 8, 0
    Again 7, 0
    Again 8, 0
    Again 7, 0
    EndSpeech
.endproc

;; Says "SPACES": speech address $625D.
.proc SaySpaces
    BeginSpeech
    Silence
    Unvoiced 3, 25, 0, 6, 10
    Unvoiced 6, 30, 12, 5, 8
    Unvoiced 7, 31, 16, 5, 7
    Unvoiced 7, 31, 17, 6, 8
    Unvoiced 7, 31, 14, 9, 9
    Unvoiced 6, 6, 14, 9, 7
    Silence
    Silence
    Voiced 14, 36, 16, 22, 6, 7, 4, 6, 10, 4, 5, 3
    Again 14, 38
    Voiced 14, 39, 18, 22, 6, 6, 5, 5, 8, 6, 4, 5
    Voiced 14, 39, 19, 18, 5, 3, 5, 8, 8, 6, 5, 3
    Again 13, 38
    Voiced 11, 38, 17, 16, 4, 4, 6, 7, 10, 6, 4, 3
    Again 11, 38
    Unvoiced 6, 31, 13, 2, 5
    Unvoiced 7, 31, 14, 4, 4
    Unvoiced 8, 31, 12, 6, 7
    Unvoiced 6, 22, 6, 6, 7
    Voiced 9, 48, 12, 16, 7, 6, 6, 9, 8, 7, 3, 2
    Again 9, 48
    Again 9, 50
    Again 8, 50
    Voiced 6, 50, 12, 16, 6, 7, 5, 8, 10, 7, 4, 0
    Voiced 8, 50, 29, 11, 7, 8, 5, 4, 3, 2, 7, 7
    Unvoiced 6, 27, 3, 3, 5
    Again 5, 0
    Unvoiced 5, 29, 6, 2, 5
    Unvoiced 5, 31, 6, 1, 5
    Unvoiced 4, 31, 9, 3, 6
    Unvoiced 4, 25, 4, 6, 6
    Silence
    EndSpeech
.endproc

;; Says "SPELL": speech address $62CC.
.proc SaySpell
    BeginSpeech
    Unvoiced 8, 31, 15, 5, 6
    Unvoiced 9, 31, 17, 6, 7
    Unvoiced 9, 31, 18, 6, 8
    Unvoiced 7, 29, 11, 2, 7
    Silence
    Silence
    Silence
    Unvoiced 3, 13, 8, 8, 6
    Voiced 14, 37, 12, 16, 9, 7, 5, 7, 10, 4, 5, 2
    Voiced 14, 38, 13, 17, 9, 8, 7, 7, 11, 4, 5, 3
    Voiced 14, 39, 14, 17, 9, 8, 6, 7, 10, 4, 5, 3
    Voiced 14, 40, 15, 18, 9, 8, 5, 7, 8, 5, 5, 4
    Voiced 14, 42, 15, 16, 9, 9, 6, 5, 8, 4, 6, 3
    Voiced 14, 42, 16, 16, 9, 10, 8, 4, 8, 3, 7, 3
    Voiced 13, 43, 12, 19, 10, 9, 8, 2, 13, 3, 6, 2
    Voiced 12, 45, 10, 19, 12, 10, 7, 2, 12, 3, 6, 3
    Voiced 11, 48, 9, 23, 12, 9, 8, 3, 9, 3, 6, 3
    Voiced 10, 49, 8, 23, 11, 9, 11, 0, 8, 3, 6, 3
    Voiced 9, 50, 7, 23, 11, 8, 11, 0, 7, 3, 3, 3
    Again 7, 50
    Voiced 6, 50, 9, 15, 15, 6, 10, 2, 2, 4, 5, 2
    Voiced 6, 51, 8, 19, 8, 6, 8, 6, 8, 3, 2, 2
    EndSpeech
.endproc

;; Says "SQUARE": speech address $6333.
.proc SaySquare
    BeginSpeech
    Unvoiced 5, 31, 16, 1, 4
    Again 6, 0
    Again 8, 0
    Again 9, 0
    Again 1, 0
    Silence
    Silence
    Unvoiced 1, 8, 25, 12, 6
    Unvoiced 1, 7, 23, 11, 6
    Voiced 10, 36, 9, 17, 11, 10, 9, 6, 2, 4, 6, 5
    Again 12, 37
    Again 13, 37
    Voiced 14, 37, 16, 20, 6, 6, 8, 5, 7, 6, 5, 4
    Again 14, 38
    Again 13, 39
    Again 13, 40
    Voiced 13, 42, 17, 22, 7, 4, 7, 9, 6, 5, 6, 5
    Voiced 11, 46, 15, 28, 3, 7, 8, 6, 7, 5, 6, 4
    Again 10, 48
    Again 9, 49
    Voiced 9, 49, 15, 27, 7, 2, 8, 8, 4, 6, 3, 3
    Voiced 8, 50, 16, 29, 7, 5, 8, 1, 3, 4, 4, 6
    Voiced 7, 50, 16, 28, 3, 6, 9, 2, 7, 4, 4, 2
    Again 6, 50
    EndSpeech
.endproc

;; Says "START": speech address $637C.
.proc SayStart
    BeginSpeech
    Unvoiced 5, 31, 16, 4, 8
    Unvoiced 6, 31, 18, 6, 8
    Again 7, 0
    Again 6, 0
    Silence
    Silence
    Unvoiced 8, 21, 14, 7, 6
    Voiced 14, 33, 16, 14, 9, 8, 6, 6, 8, 4, 5, 3
    Voiced 14, 36, 13, 20, 8, 12, 7, 3, 9, 4, 6, 3
    Again 14, 37
    Voiced 14, 38, 14, 19, 8, 12, 8, 3, 6, 5, 5, 4
    Voiced 13, 39, 15, 22, 8, 7, 10, 7, 1, 6, 4, 5
    Again 14, 43
    Voiced 13, 46, 15, 24, 7, 5, 9, 8, 2, 6, 4, 4
    Again 11, 48
    Voiced 11, 49, 16, 22, 2, 7, 9, 8, 6, 4, 3, 3
    Voiced 8, 48, 16, 23, 0, 5, 8, 7, 8, 4, 4, 3
    Silence
    Silence
    Unvoiced 9, 24, 12, 8, 8
    Unvoiced 7, 11, 11, 7, 4
    Again 1, 0
    EndSpeech
.endproc

;; Says "STEP": speech address $63C5.
.proc SayStep
    BeginSpeech
    Unvoiced 6, 30, 16, 7, 9
    Again 6, 0
    Again 8, 0
    Again 6, 0
    Silence
    Silence
    Unvoiced 9, 21, 10, 9, 4
    Voiced 14, 37, 16, 17, 8, 5, 6, 5, 10, 5, 5, 3
    Voiced 14, 37, 16, 23, 6, 8, 4, 6, 11, 5, 4, 5
    Again 14, 39
    Again 14, 40
    Voiced 12, 45, 13, 22, 6, 10, 7, 6, 11, 4, 3, 2
    Voiced 8, 48, 12, 25, 5, 10, 5, 6, 13, 4, 3, 3
    Silence
    Silence
    Silence
    Unvoiced 3, 9, 16, 8, 3
    Again 1, 0
    EndSpeech
    .res 2
.endproc

;; Says "STOP": speech address $63F7.
.proc SayStop
    BeginSpeech
    Unvoiced 7, 27, 11, 5, 7
    Again 8, 0
    Again 8, 0
    Again 7, 0
    Silence
    Silence
    Unvoiced 8, 23, 15, 8, 7
    Voiced 13, 40, 15, 18, 11, 13, 5, 4, 8, 4, 4, 4
    Again 14, 40
    Again 14, 42
    Again 14, 42
    Again 14, 44
    Again 14, 44
    Voiced 12, 46, 13, 23, 12, 10, 5, 3, 12, 3, 3, 5
    Again 7, 47
    Silence
    Silence
    Silence
    Silence
    Unvoiced 4, 11, 15, 6, 7
    Again 1, 0
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "SUPPOSED": speech address $6423.
.proc SaySupposed
    BeginSpeech
    Unvoiced 6, 27, 10, 7, 4
    Again 7, 0
    Again 8, 0
    Again 8, 0
    Again 7, 0
    Voiced 12, 36, 12, 11, 9, 10, 6, 7, 7, 5, 5, 2
    Again 12, 38
    Again 10, 40
    Again 1, 42
    Silence
    Unvoiced 7, 13, 21, 9, 6
    Voiced 13, 37, 12, 14, 9, 11, 6, 5, 5, 5, 5, 3
    Voiced 14, 38, 14, 12, 9, 12, 6, 5, 5, 4, 6, 4
    Voiced 12, 38, 11, 13, 10, 12, 5, 5, 6, 5, 6, 4
    Again 12, 38
    Again 12, 40
    Voiced 11, 42, 10, 12, 11, 11, 5, 6, 5, 5, 6, 3
    Voiced 12, 43, 11, 12, 10, 10, 4, 6, 6, 5, 6, 4
    Voiced 12, 43, 12, 12, 10, 9, 5, 7, 5, 5, 6, 4
    Voiced 13, 44, 13, 11, 9, 10, 4, 7, 5, 5, 6, 4
    Voiced 12, 44, 15, 10, 9, 9, 4, 6, 5, 5, 6, 5
    Voiced 11, 45, 14, 13, 10, 8, 2, 6, 6, 5, 5, 4
    Unvoiced 5, 21, 0, 2, 7
    Again 7, 0
    Again 8, 0
    Again 8, 0
    Silence
    Silence
    Unvoiced 3, 14, 8, 7, 8
    Unvoiced 6, 22, 8, 8, 6
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "SUPPOSED TO": speech address $6489.
.proc SaySupposedTo
    BeginSpeech
    Unvoiced 2, 30, 22, 4, 2
    Again 6, 0
    Unvoiced 7, 31, 20, 4, 1
    Unvoiced 7, 31, 21, 6, 5
    Again 7, 0
    Voiced 14, 40, 17, 9, 9, 9, 3, 7, 8, 5, 5, 3
    Again 14, 42
    Again 13, 42
    Silence
    Unvoiced 6, 15, 11, 6, 9
    Voiced 11, 36, 11, 14, 12, 10, 5, 5, 7, 5, 5, 3
    Again 13, 37
    Again 14, 38
    Again 13, 38
    Voiced 12, 39, 9, 14, 13, 9, 3, 8, 10, 5, 5, 2
    Again 12, 39
    Again 11, 39
    Again 10, 42
    Unvoiced 7, 29, 20, 3, 3
    Again 7, 0
    Unvoiced 6, 31, 24, 3, 2
    Silence
    Silence
    Unvoiced 9, 26, 14, 5, 7
    Unvoiced 8, 26, 9, 7, 7
    Voiced 12, 42, 20, 14, 7, 6, 3, 9, 3, 4, 6, 6
    Again 14, 44
    Again 14, 46
    Voiced 12, 47, 12, 15, 5, 8, 9, 8, 5, 6, 3, 3
    Again 10, 47
    Voiced 8, 49, 9, 16, 7, 9, 9, 9, 6, 5, 4, 2
    Voiced 7, 49, 8, 18, 7, 6, 9, 9, 7, 5, 3, 3
    Voiced 6, 49, 10, 13, 10, 7, 6, 10, 4, 5, 4, 1
    Voiced 6, 49, 12, 12, 6, 6, 11, 3, 5, 4, 4, 2
    EndSpeech
.endproc

;; Says "SURE": speech address $64F4.
.proc SaySure
    BeginSpeech
    Silence
    Silence
    Silence
    Silence
    Silence
    Silence
    Silence
    Unvoiced 2, 19, 9, 4, 5
    Unvoiced 6, 26, 25, 12, 10
    Again 8, 0
    Again 8, 0
    Voiced 13, 37, 23, 20, 13, 12, 14, 10, 9, 2, 4, 3
    Voiced 14, 32, 20, 17, 10, 8, 1, 1, 5, 2, 6, 5
    Voiced 13, 37, 18, 15, 8, 6, 2, 8, 9, 2, 6, 7
    Voiced 13, 37, 16, 15, 8, 6, 4, 12, 7, 3, 6, 7
    Voiced 13, 39, 14, 15, 8, 5, 6, 13, 7, 3, 5, 7
    Voiced 13, 42, 15, 14, 10, 4, 6, 13, 5, 3, 5, 7
    Voiced 12, 42, 14, 19, 8, 3, 8, 12, 3, 3, 6, 7
    Voiced 11, 43, 12, 21, 7, 4, 9, 12, 5, 4, 5, 7
    Again 9, 45
    Voiced 7, 46, 13, 25, 2, 7, 10, 6, 6, 5, 6, 4
    Voiced 5, 47, 10, 20, 5, 7, 9, 6, 8, 1, 4, 2
    Voiced 5, 47, 14, 20, 4, 5, 7, 5, 8, 2, 6, 1
    Voiced 4, 47, 15, 22, 6, 4, 6, 3, 7, 3, 5, 3
    Silence
    Silence
    Silence
    Silence
    Silence
    EndSpeech
.endproc

;; Says "T": speech address $6551.
.proc SayLetterT
    BeginSpeech
    Unvoiced 9, 26, 6, 6, 7
    Unvoiced 8, 30, 18, 8, 5
    Voiced 10, 33, 25, 17, 8, 5, 2, 3, 4, 5, 4, 4
    Voiced 13, 36, 24, 18, 8, 3, 0, 7, 8, 7, 5, 5
    Again 14, 36
    Voiced 14, 37, 24, 17, 5, 3, 1, 8, 9, 7, 4, 4
    Again 13, 39
    Again 12, 42
    Voiced 11, 43, 24, 13, 3, 3, 3, 11, 9, 6, 3, 3
    Voiced 9, 44, 20, 10, 3, 3, 6, 13, 9, 5, 1, 4
    Voiced 7, 44, 12, 8, 4, 7, 12, 11, 5, 3, 2, 5
    Voiced 5, 44, 14, 6, 4, 7, 12, 12, 4, 3, 1, 5
    EndSpeech
    .res 2
.endproc

;; Says "TAKE": speech address $658B.
.proc SayTake
    BeginSpeech
    Unvoiced 9, 23, 11, 7, 7
    Unvoiced 8, 22, 14, 11, 4
    Unvoiced 6, 18, 20, 5, 6
    Voiced 12, 35, 18, 22, 5, 7, 4, 8, 12, 3, 5, 3
    Again 14, 36
    Voiced 14, 37, 20, 23, 5, 6, 2, 8, 10, 5, 4, 5
    Again 14, 38
    Again 13, 40
    Voiced 12, 43, 17, 14, 0, 6, 13, 10, 9, 3, 1, 3
    Again 8, 47
    Voiced 6, 49, 18, 9, 9, 5, 8, 6, 6, 2, 4, 3
    Silence
    Silence
    Unvoiced 8, 17, 14, 7, 2
    Again 6, 0
    Unvoiced 4, 18, 16, 6, 0
    Silence
    EndSpeech
.endproc

;; Says "TEEN": speech address $65BF.
.proc SayTeen
    BeginSpeech
    Unvoiced 8, 26, 13, 9, 4
    Again 8, 0
    Again 6, 0
    Voiced 14, 31, 22, 16, 6, 4, 2, 7, 8, 6, 3, 5
    Again 14, 36
    Again 14, 37
    Voiced 12, 38, 25, 17, 3, 3, 4, 11, 9, 6, 2, 2
    Again 12, 40
    Again 12, 42
    Again 11, 44
    Again 12, 46
    Voiced 11, 46, 24, 17, 4, 3, 3, 9, 8, 5, 2, 4
    Voiced 8, 47, 11, 13, 2, 13, 9, 6, 10, 2, 2, 4
    Again 6, 48
    Voiced 6, 48, 11, 12, 2, 14, 8, 5, 10, 3, 3, 3
    Voiced 6, 48, 9, 11, 4, 12, 9, 4, 9, 3, 4, 2
    Voiced 5, 48, 8, 12, 4, 13, 9, 5, 10, 3, 3, 3
    Voiced 6, 48, 15, 5, 6, 6, 9, 10, 7, 4, 5, 2
    Silence
    Silence
    Silence
    EndSpeech
.endproc

;; Says "TELL": speech address $6603.
.proc SayTell
    BeginSpeech
    Silence
    Unvoiced 9, 26, 10, 8, 4
    Unvoiced 7, 22, 13, 8, 4
    Voiced 10, 35, 17, 21, 7, 6, 4, 8, 10, 4, 3, 5
    Again 14, 37
    Again 14, 37
    Again 14, 37
    Voiced 14, 38, 16, 22, 8, 8, 4, 7, 10, 5, 3, 4
    Again 14, 39
    Voiced 14, 40, 14, 19, 9, 11, 5, 4, 9, 5, 4, 4
    Again 14, 42
    Voiced 12, 43, 11, 22, 10, 11, 5, 5, 8, 6, 3, 3
    Again 12, 45
    Voiced 11, 45, 9, 24, 10, 11, 4, 5, 9, 5, 4, 3
    Again 10, 46
    Voiced 10, 46, 8, 26, 10, 10, 5, 3, 9, 4, 4, 3
    Voiced 8, 46, 7, 29, 9, 9, 5, 2, 11, 4, 2, 5
    Voiced 6, 47, 6, 29, 8, 7, 5, 4, 11, 2, 3, 4
    Voiced 7, 47, 10, 18, 6, 8, 8, 7, 10, 2, 2, 2
    EndSpeech
.endproc

;; Says "TEN": speech address $664E.
.proc SayTen
    BeginSpeech
    Unvoiced 5, 13, 7, 6, 5
    Unvoiced 7, 24, 5, 8, 4
    Unvoiced 5, 18, 16, 8, 4
    Unvoiced 4, 14, 17, 4, 4
    Voiced 14, 35, 18, 25, 10, 7, 5, 4, 8, 5, 3, 5
    Again 14, 36
    Again 14, 37
    Again 14, 38
    Again 14, 39
    Voiced 14, 40, 17, 26, 7, 7, 3, 7, 8, 4, 3, 4
    Again 14, 43
    Again 13, 45
    Again 12, 46
    Voiced 8, 46, 15, 13, 0, 11, 4, 9, 7, 5, 4, 2
    Again 8, 46
    Voiced 8, 47, 15, 13, 0, 12, 4, 8, 9, 4, 5, 1
    Voiced 7, 47, 14, 12, 1, 11, 4, 7, 10, 4, 5, 1
    Voiced 6, 47, 10, 12, 3, 11, 4, 8, 11, 4, 4, 1
    Voiced 5, 47, 7, 14, 5, 8, 6, 6, 15, 4, 3, 3
    EndSpeech
    .res 2
.endproc

;; Says "TEXAS INSTRUMENTS": speech address $6696.
.proc SayTexasInstruments
    BeginSpeech
    Unvoiced 7, 21, 10, 6, 5
    Unvoiced 7, 19, 8, 9, 5
    Voiced 13, 36, 16, 11, 9, 5, 8, 7, 8, 4, 2, 2
    Voiced 14, 36, 16, 19, 10, 5, 6, 7, 8, 5, 3, 6
    Voiced 14, 36, 17, 20, 10, 4, 6, 7, 8, 6, 4, 5
    Voiced 13, 36, 18, 27, 9, 3, 6, 5, 8, 5, 4, 4
    Voiced 7, 39, 16, 18, 7, 0, 4, 5, 9, 4, 3, 4
    Voiced 6, 36, 26, 17, 13, 10, 6, 1, 3, 2, 3, 2
    Unvoiced 6, 31, 20, 5, 5
    Again 7, 0
    Unvoiced 7, 31, 22, 6, 2
    Voiced 11, 32, 31, 26, 9, 4, 4, 3, 6, 2, 3, 7
    Voiced 13, 39, 17, 12, 10, 6, 6, 4, 6, 7, 5, 3
    Voiced 13, 38, 17, 11, 10, 6, 7, 3, 7, 7, 4, 3
    Voiced 13, 38, 17, 13, 9, 6, 7, 1, 7, 7, 4, 4
    Voiced 11, 39, 26, 7, 4, 9, 6, 4, 6, 4, 6, 5
    Unvoiced 7, 30, 12, 3, 4
    Again 6, 0
    Again 7, 0
    Again 5, 0
    Voiced 13, 38, 18, 14, 10, 5, 8, 2, 3, 6, 3, 3
    Again 13, 39
    Again 13, 39
    Again 12, 40
    Voiced 11, 40, 14, 11, 2, 9, 11, 2, 10, 5, 3, 6
    Again 8, 42
    Unvoiced 8, 30, 23, 8, 0
    Again 7, 0
    Unvoiced 7, 30, 21, 7, 0
    Unvoiced 1, 12, 4, 5, 10
    Unvoiced 4, 20, 14, 0, 6
    Unvoiced 8, 24, 20, 7, 8
    Voiced 13, 44, 17, 14, 7, 7, 4, 5, 8, 3, 4, 6
    Again 13, 44
    Voiced 9, 46, 12, 14, 6, 7, 4, 8, 5, 2, 4, 7
    Voiced 9, 47, 11, 13, 7, 7, 4, 6, 6, 3, 5, 5
    Voiced 10, 47, 14, 15, 10, 10, 0, 7, 8, 3, 4, 3
    Again 11, 49
    Voiced 10, 50, 15, 14, 10, 8, 3, 8, 7, 4, 5, 1
    Voiced 6, 51, 13, 14, 5, 8, 7, 0, 9, 4, 3, 5
    Again 6, 50
    Again 4, 51
    Voiced 4, 53, 18, 14, 6, 6, 8, 1, 7, 4, 4, 3
    Unvoiced 5, 25, 8, 3, 6
    Unvoiced 6, 31, 20, 5, 0
    Again 7, 0
    Unvoiced 4, 30, 15, 1, 2
    Again 4, 0
    Unvoiced 5, 31, 20, 0, 1
    EndSpeech
.endproc

;; Says "THAN": speech address $675B.
.proc SayThan
    BeginSpeech
    Voiced 10, 44, 19, 15, 7, 7, 6, 2, 2, 3, 4, 5
    Again 9, 44
    Voiced 10, 45, 8, 17, 5, 6, 5, 5, 11, 4, 4, 3
    Voiced 9, 44, 7, 14, 8, 3, 5, 6, 11, 3, 5, 4
    Again 9, 43
    Voiced 14, 43, 18, 16, 7, 10, 4, 5, 6, 6, 4, 5
    Voiced 14, 42, 19, 23, 8, 9, 3, 4, 11, 4, 4, 4
    Again 14, 42
    Again 14, 40
    Again 14, 40
    Again 14, 40
    Again 14, 42
    Again 14, 42
    Voiced 14, 45, 19, 23, 7, 10, 3, 5, 8, 4, 3, 4
    Again 14, 46
    Again 14, 46
    Again 13, 47
    Again 11, 48
    Voiced 9, 48, 13, 17, 4, 9, 6, 7, 7, 3, 4, 3
    Voiced 8, 48, 14, 15, 1, 9, 7, 5, 9, 3, 5, 3
    Voiced 7, 48, 13, 14, 1, 9, 6, 5, 10, 3, 5, 5
    Again 7, 48
    Again 6, 47
    Again 5, 46
    Voiced 3, 46, 17, 17, 8, 4, 4, 1, 10, 3, 3, 1
    Silence
    Voiced 1, 39, 20, 12, 8, 5, 8, 5, 7, 2, 3, 4
    EndSpeech
.endproc

;; Says "THAT": speech address $67B6.
.proc SayThat
    BeginSpeech
    Voiced 4, 39, 10, 17, 5, 5, 5, 7, 12, 4, 4, 2
    Voiced 6, 44, 11, 7, 7, 7, 6, 7, 7, 5, 5, 2
    Voiced 6, 46, 15, 8, 3, 9, 5, 9, 3, 5, 4, 2
    Voiced 5, 47, 11, 14, 7, 4, 2, 7, 9, 5, 5, 2
    Voiced 8, 47, 18, 15, 8, 7, 4, 2, 6, 4, 6, 3
    Voiced 10, 43, 18, 17, 6, 9, 5, 6, 6, 7, 4, 5
    Voiced 14, 43, 16, 21, 7, 8, 4, 8, 10, 6, 3, 5
    Voiced 14, 43, 17, 24, 7, 9, 4, 8, 9, 5, 3, 4
    Voiced 14, 42, 18, 25, 9, 10, 4, 6, 8, 4, 3, 4
    Voiced 14, 42, 17, 27, 8, 9, 4, 7, 9, 3, 3, 4
    Voiced 14, 42, 16, 25, 8, 8, 5, 6, 11, 3, 3, 3
    Voiced 14, 42, 15, 20, 7, 8, 6, 6, 10, 2, 2, 2
    Voiced 13, 42, 18, 14, 6, 6, 7, 4, 6, 3, 4, 3
    Voiced 10, 45, 12, 12, 6, 3, 6, 4, 10, 4, 4, 5
    Silence
    Again 6, 0
    Again 6, 0
    Again 3, 0
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "THAT IS INCORRECT": speech address $6816.
.proc SayThatIsIncorrect
    BeginSpeech
    Voiced 10, 46, 20, 17, 5, 4, 8, 2, 6, 3, 7, 3
    Voiced 14, 42, 16, 15, 5, 9, 8, 5, 10, 7, 4, 5
    Voiced 14, 40, 15, 17, 6, 9, 7, 7, 11, 6, 3, 5
    Voiced 14, 40, 13, 16, 9, 7, 9, 8, 11, 6, 2, 4
    Voiced 14, 40, 12, 16, 9, 7, 9, 8, 12, 5, 1, 5
    Unvoiced 4, 8, 14, 8, 10
    Voiced 13, 35, 19, 15, 6, 5, 7, 5, 7, 6, 5, 4
    Voiced 14, 44, 18, 16, 8, 4, 5, 5, 7, 7, 5, 5
    Voiced 14, 45, 20, 18, 7, 4, 6, 4, 7, 7, 5, 5
    Voiced 13, 46, 19, 17, 6, 4, 5, 5, 8, 7, 6, 5
    Voiced 12, 47, 20, 19, 6, 5, 4, 5, 6, 6, 7, 4
    Voiced 11, 48, 19, 17, 6, 5, 3, 4, 6, 6, 6, 3
    Voiced 11, 48, 20, 18, 6, 5, 5, 2, 3, 5, 7, 6
    Voiced 11, 47, 20, 14, 6, 4, 7, 3, 3, 7, 6, 3
    Voiced 10, 47, 20, 9, 8, 4, 7, 3, 4, 5, 7, 3
    Unvoiced 5, 28, 8, 2, 3
    Again 5, 0
    Unvoiced 6, 31, 19, 5, 3
    Unvoiced 8, 24, 6, 3, 6
    Unvoiced 3, 7, 12, 6, 11
    Unvoiced 4, 11, 16, 3, 12
    Voiced 13, 40, 19, 20, 6, 5, 5, 5, 10, 6, 4, 3
    Again 14, 36
    Voiced 14, 35, 19, 17, 6, 5, 8, 3, 11, 5, 4, 4
    Voiced 13, 34, 18, 12, 7, 2, 10, 2, 8, 6, 3, 3
    Voiced 10, 34, 17, 15, 0, 12, 7, 9, 7, 2, 5, 4
    Voiced 10, 34, 13, 9, 4, 7, 7, 12, 8, 3, 3, 3
    Voiced 5, 34, 6, 12, 7, 9, 15, 6, 7, 3, 4, 4
    Silence
    Unvoiced 8, 17, 19, 6, 11
    Voiced 8, 34, 11, 21, 3, 11, 6, 9, 2, 4, 5, 2
    Again 10, 34
    Voiced 9, 34, 9, 26, 3, 9, 7, 9, 2, 5, 6, 4
    Voiced 6, 35, 6, 26, 4, 8, 9, 9, 5, 2, 6, 5
    Voiced 6, 35, 7, 27, 2, 10, 10, 7, 4, 3, 5, 5
    Voiced 10, 34, 11, 25, 2, 12, 8, 5, 7, 4, 7, 3
    Voiced 12, 33, 11, 19, 9, 7, 10, 4, 9, 5, 4, 6
    Voiced 13, 34, 15, 14, 10, 7, 10, 4, 10, 6, 2, 3
    Voiced 13, 35, 15, 17, 7, 10, 8, 5, 15, 4, 3, 2
    Voiced 14, 44, 15, 17, 6, 9, 10, 6, 13, 5, 3, 3
    Again 13, 47
    Again 11, 50
    Again 10, 51
    Silence
    Silence
    Silence
    Silence
    Silence
    Unvoiced 6, 25, 14, 4, 5
    Unvoiced 4, 24, 12, 5, 6
    Unvoiced 3, 20, 11, 5, 3
    EndSpeech
    .res 2
.endproc

;; Says "THAT IS RIGHT": speech address $68FE.
.proc SayThatIsRight
    BeginSpeech
    Voiced 6, 44, 11, 12, 7, 4, 8, 2, 12, 4, 5, 3
    Voiced 10, 46, 15, 13, 2, 8, 8, 3, 8, 5, 6, 2
    Voiced 14, 46, 20, 17, 5, 4, 8, 2, 6, 3, 7, 3
    Voiced 14, 42, 15, 17, 6, 9, 7, 7, 11, 6, 3, 5
    Again 14, 40
    Again 14, 40
    Again 14, 40
    Unvoiced 5, 9, 16, 7, 8
    Again 3, 0
    Voiced 11, 43, 17, 19, 5, 8, 1, 6, 9, 6, 3, 6
    Voiced 13, 44, 16, 17, 6, 5, 3, 6, 7, 7, 3, 4
    Voiced 11, 45, 17, 11, 6, 6, 3, 6, 5, 6, 6, 3
    Unvoiced 8, 16, 5, 5, 3
    Again 7, 0
    Again 6, 0
    Silence
    Voiced 1, 42, 9, 21, 6, 7, 7, 10, 1, 3, 6, 5
    Again 9, 40
    Voiced 11, 39, 10, 24, 6, 9, 9, 8, 0, 5, 6, 4
    Voiced 12, 39, 10, 25, 10, 10, 7, 8, 0, 6, 5, 3
    Voiced 14, 38, 14, 15, 10, 12, 10, 2, 7, 5, 4, 3
    Again 14, 38
    Again 14, 40
    Voiced 14, 43, 20, 21, 6, 6, 6, 3, 9, 5, 3, 3
    Again 11, 49
    Again 11, 50
    Again 10, 51
    Voiced 8, 51, 20, 21, 4, 6, 4, 5, 10, 5, 4, 2
    Silence
    Silence
    Silence
    Unvoiced 6, 19, 13, 8, 8
    Unvoiced 6, 27, 16, 3, 4
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "THE": speech address $6974.
.proc SayThe
    BeginSpeech
    Voiced 8, 45, 13, 12, 3, 9, 6, 3, 7, 5, 4, 2
    Voiced 7, 45, 13, 12, 3, 8, 4, 3, 7, 6, 4, 1
    Voiced 8, 45, 20, 14, 3, 5, 4, 6, 0, 5, 7, 4
    Voiced 13, 40, 21, 20, 6, 5, 4, 5, 3, 6, 6, 4
    Voiced 14, 39, 22, 24, 8, 5, 3, 4, 2, 6, 7, 5
    Voiced 13, 39, 22, 18, 4, 2, 3, 10, 9, 7, 3, 3
    Again 12, 42
    Again 12, 42
    Again 11, 44
    Voiced 9, 46, 23, 14, 4, 2, 2, 14, 10, 7, 3, 1
    Voiced 7, 48, 17, 7, 2, 6, 11, 15, 7, 4, 1, 4
    Again 7, 47
    Voiced 6, 48, 18, 15, 0, 5, 10, 14, 10, 2, 1, 3
    Again 6, 48
    EndSpeech
    .res 2
.endproc

;; Says "THE1": speech address $69B6.
.proc SayThe1
    BeginSpeech
    Voiced 9, 46, 14, 15, 5, 9, 3, 2, 7, 4, 5, 3
    Again 8, 46
    Voiced 12, 45, 18, 13, 5, 11, 7, 6, 5, 6, 6, 5
    Again 14, 42
    Voiced 14, 42, 17, 14, 7, 11, 9, 3, 7, 5, 4, 5
    Again 14, 42
    Voiced 13, 42, 17, 15, 7, 12, 9, 3, 7, 4, 4, 5
    Voiced 11, 43, 12, 19, 11, 9, 6, 2, 13, 3, 2, 4
    Voiced 9, 44, 18, 14, 7, 8, 7, 1, 5, 3, 2, 2
    EndSpeech
.endproc

;; Says "THEN": speech address $69E1.
.proc SayThen
    BeginSpeech
    Voiced 4, 44, 5, 14, 8, 6, 8, 6, 11, 4, 4, 3
    Voiced 4, 44, 6, 11, 8, 7, 8, 5, 12, 4, 5, 3
    Voiced 4, 43, 8, 7, 9, 7, 9, 6, 10, 3, 4, 3
    Voiced 4, 43, 12, 8, 6, 6, 7, 7, 8, 3, 4, 3
    Voiced 8, 42, 21, 7, 6, 5, 4, 6, 5, 4, 5, 3
    Voiced 14, 39, 18, 18, 7, 6, 5, 2, 11, 5, 5, 3
    Voiced 14, 38, 18, 21, 6, 7, 3, 4, 14, 5, 5, 4
    Voiced 14, 38, 19, 21, 7, 6, 5, 3, 12, 5, 5, 3
    Voiced 14, 38, 19, 23, 8, 6, 4, 2, 11, 5, 4, 3
    Voiced 14, 38, 20, 22, 8, 6, 5, 2, 10, 5, 4, 3
    Voiced 14, 40, 19, 22, 8, 7, 4, 2, 12, 5, 4, 3
    Voiced 14, 42, 19, 22, 8, 6, 5, 2, 11, 4, 4, 3
    Voiced 14, 43, 18, 22, 7, 8, 5, 2, 12, 4, 4, 4
    Voiced 14, 44, 18, 21, 7, 9, 5, 3, 11, 4, 4, 4
    Voiced 14, 45, 16, 19, 7, 8, 6, 4, 10, 4, 4, 3
    Voiced 10, 46, 15, 13, 0, 13, 5, 7, 9, 2, 5, 2
    Again 7, 47
    Voiced 7, 47, 14, 13, 0, 13, 7, 5, 10, 3, 5, 3
    Voiced 6, 47, 10, 12, 1, 13, 7, 4, 11, 3, 3, 3
    Voiced 5, 47, 8, 13, 4, 11, 6, 4, 13, 4, 2, 2
    Voiced 8, 47, 11, 13, 8, 4, 8, 5, 12, 3, 3, 1
    Voiced 7, 47, 17, 15, 5, 3, 5, 2, 10, 3, 4, 4
    Unvoiced 1, 11, 17, 4, 4
    Silence
    Silence
    Silence
    Voiced 2, 39, 18, 11, 7, 9, 6, 4, 7, 3, 3, 3
    EndSpeech
.endproc

;; Says "THEIR" or "THERE": speech address $6A72.
.proc SayThere
    BeginSpeech
    Voiced 4, 43, 6, 15, 8, 6, 7, 6, 12, 4, 3, 3
    Voiced 4, 43, 6, 15, 8, 6, 7, 4, 13, 4, 2, 3
    Voiced 4, 44, 5, 13, 9, 5, 9, 4, 10, 4, 4, 4
    Again 3, 44
    Voiced 3, 43, 9, 8, 8, 6, 7, 6, 10, 3, 4, 3
    Voiced 7, 43, 18, 15, 6, 7, 8, 0, 12, 5, 4, 5
    Again 13, 39
    Again 14, 39
    Voiced 14, 39, 19, 21, 6, 7, 4, 5, 12, 5, 5, 4
    Again 14, 39
    Again 14, 39
    Again 14, 40
    Voiced 14, 42, 18, 24, 5, 5, 6, 6, 11, 5, 6, 4
    Voiced 14, 42, 17, 25, 5, 6, 6, 7, 7, 5, 6, 4
    Again 14, 44
    Voiced 13, 45, 16, 29, 2, 9, 8, 5, 8, 5, 4, 4
    Again 12, 46
    Voiced 11, 46, 15, 28, 2, 9, 9, 6, 7, 5, 4, 4
    Voiced 9, 46, 15, 27, 1, 12, 7, 4, 11, 3, 5, 0
    Voiced 8, 46, 15, 24, 1, 10, 8, 3, 11, 3, 3, 1
    Voiced 6, 46, 16, 28, 2, 6, 6, 2, 7, 4, 5, 2
    Voiced 5, 45, 16, 25, 3, 1, 5, 4, 6, 3, 5, 4
    Voiced 4, 45, 17, 18, 7, 5, 4, 3, 7, 4, 4, 2
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "THESE": speech address $6ADE.
.proc SayThese
    BeginSpeech
    Voiced 9, 45, 15, 13, 6, 6, 5, 2, 3, 4, 6, 4
    Again 8, 45
    Again 8, 44
    Voiced 10, 43, 18, 12, 7, 6, 4, 3, 2, 4, 6, 4
    Voiced 12, 42, 19, 9, 8, 6, 4, 8, 6, 6, 6, 2
    Voiced 12, 37, 13, 14, 7, 4, 8, 11, 8, 6, 1, 2
    Voiced 13, 36, 16, 8, 7, 4, 6, 15, 8, 5, 4, 1
    Voiced 12, 36, 23, 16, 8, 1, 0, 10, 9, 6, 6, 3
    Again 12, 37
    Again 11, 38
    Again 10, 40
    Voiced 10, 42, 23, 17, 6, 2, 1, 8, 9, 6, 5, 4
    Again 12, 44
    Voiced 11, 46, 20, 18, 5, 1, 2, 9, 9, 6, 4, 3
    Again 11, 47
    Voiced 11, 47, 21, 15, 6, 2, 3, 9, 7, 6, 6, 4
    Again 11, 47
    Voiced 10, 47, 20, 14, 7, 3, 3, 8, 5, 7, 6, 4
    Voiced 11, 47, 25, 12, 6, 8, 1, 4, 7, 4, 7, 6
    Voiced 11, 47, 31, 21, 6, 4, 8, 0, 5, 3, 6, 6
    Unvoiced 8, 29, 11, 2, 3
    Unvoiced 8, 31, 21, 5, 2
    Unvoiced 7, 31, 26, 9, 4
    Unvoiced 6, 31, 19, 3, 4
    Unvoiced 3, 17, 8, 7, 5
    EndSpeech
.endproc

;; Says "THEY": speech address $6B47.
.proc SayThey
    BeginSpeech
    Voiced 6, 44, 8, 17, 5, 6, 5, 5, 11, 4, 4, 3
    Voiced 5, 45, 7, 14, 8, 3, 5, 6, 11, 3, 5, 4
    Voiced 7, 44, 17, 11, 5, 5, 3, 5, 7, 3, 4, 4
    Voiced 9, 43, 18, 16, 7, 10, 4, 5, 6, 6, 4, 5
    Again 14, 42
    Again 14, 42
    Voiced 14, 42, 19, 21, 9, 8, 4, 4, 7, 6, 4, 5
    Again 14, 42
    Again 14, 42
    Voiced 14, 43, 20, 23, 8, 5, 4, 4, 9, 6, 4, 5
    Again 14, 44
    Voiced 14, 46, 19, 22, 7, 4, 5, 7, 10, 6, 3, 4
    Voiced 10, 47, 18, 19, 1, 8, 6, 12, 13, 4, 2, 3
    Voiced 10, 48, 18, 12, 6, 4, 8, 15, 7, 5, 3, 2
    Voiced 9, 48, 18, 9, 5, 5, 9, 12, 8, 4, 1, 3
    Voiced 8, 48, 19, 16, 2, 3, 10, 11, 9, 4, 0, 2
    Voiced 7, 48, 18, 13, 4, 1, 9, 13, 7, 4, 1, 3
    Voiced 6, 49, 16, 11, 3, 4, 11, 10, 7, 4, 2, 4
    EndSpeech
.endproc

;; Says "THING": speech address $6BA0.
.proc SayThing
    BeginSpeech
    Silence
    Unvoiced 2, 11, 13, 7, 7
    Unvoiced 1, 15, 8, 7, 7
    Unvoiced 2, 14, 9, 6, 3
    Unvoiced 4, 16, 14, 6, 5
    Voiced 14, 36, 17, 17, 7, 5, 7, 6, 10, 6, 4, 1
    Again 14, 36
    Voiced 14, 36, 19, 20, 7, 4, 5, 5, 8, 6, 4, 3
    Voiced 14, 37, 21, 23, 9, 4, 4, 4, 7, 6, 4, 3
    Voiced 14, 38, 21, 25, 10, 4, 4, 3, 5, 6, 5, 3
    Voiced 14, 39, 22, 26, 9, 4, 3, 4, 5, 6, 4, 3
    Voiced 14, 42, 21, 26, 8, 2, 3, 6, 7, 6, 4, 2
    Voiced 12, 43, 21, 25, 6, 0, 5, 7, 8, 6, 3, 2
    Voiced 11, 43, 20, 22, 3, 0, 8, 9, 8, 5, 2, 1
    Voiced 9, 44, 16, 16, 0, 6, 13, 7, 7, 3, 1, 4
    Voiced 8, 44, 14, 14, 0, 15, 8, 6, 7, 1, 3, 4
    Voiced 8, 44, 15, 14, 0, 14, 9, 5, 9, 1, 4, 4
    Voiced 8, 44, 16, 14, 0, 14, 8, 5, 8, 2, 4, 5
    Voiced 8, 44, 13, 13, 0, 14, 8, 5, 9, 2, 3, 4
    Voiced 9, 44, 17, 10, 7, 2, 8, 10, 7, 5, 1, 1
    Voiced 8, 46, 18, 16, 6, 1, 5, 5, 6, 6, 3, 3
    EndSpeech
.endproc

;; Says "THINGS": speech address $6C0F.
.proc SayThings
    BeginSpeech
    Silence
    Silence
    Unvoiced 1, 6, 11, 11, 9
    Unvoiced 3, 11, 14, 6, 7
    Unvoiced 3, 11, 13, 7, 7
    Unvoiced 6, 15, 8, 7, 7
    Unvoiced 5, 14, 9, 6, 3
    Again 6, 0
    Voiced 14, 35, 17, 17, 6, 5, 6, 2, 11, 4, 3, 3
    Voiced 14, 35, 20, 19, 7, 3, 7, 4, 11, 5, 3, 2
    Again 14, 35
    Again 14, 35
    Voiced 13, 38, 20, 27, 8, 3, 5, 3, 9, 5, 4, 2
    Again 14, 43
    Again 14, 45
    Voiced 12, 48, 20, 28, 6, 3, 5, 4, 10, 5, 3, 1
    Voiced 8, 49, 12, 13, 1, 11, 13, 4, 9, 1, 2, 4
    Again 6, 50
    Again 6, 50
    Voiced 6, 50, 17, 15, 0, 12, 10, 7, 10, 1, 4, 3
    Again 6, 50
    Voiced 7, 50, 17, 15, 0, 12, 10, 7, 9, 0, 3, 5
    Voiced 7, 50, 21, 8, 5, 0, 9, 8, 13, 2, 2, 4
    Again 6, 50
    Voiced 6, 50, 11, 8, 9, 6, 7, 5, 4, 4, 5, 4
    Unvoiced 4, 31, 21, 8, 6
    Again 4, 0
    Again 4, 0
    Again 3, 0
    Again 3, 0
    EndSpeech
    .res 2
.endproc

;; Says "THINK": speech address $6C73.
.proc SayThink
    BeginSpeech
    Unvoiced 1, 13, 5, 6, 5
    Unvoiced 1, 19, 3, 7, 4
    Again 2, 0
    Again 3, 0
    Voiced 14, 35, 17, 15, 6, 7, 7, 4, 11, 6, 3, 3
    Voiced 14, 34, 17, 13, 8, 4, 8, 7, 9, 6, 3, 1
    Voiced 13, 36, 21, 25, 11, 4, 6, 2, 6, 5, 6, 3
    Again 14, 38
    Again 14, 42
    Voiced 13, 45, 20, 26, 9, 1, 5, 4, 7, 5, 5, 1
    Voiced 10, 49, 11, 13, 2, 7, 12, 9, 8, 3, 4, 4
    Again 9, 49
    Again 6, 50
    Voiced 2, 45, 16, 10, 8, 5, 6, 6, 10, 3, 4, 3
    Silence
    Unvoiced 6, 19, 27, 6, 5
    Unvoiced 7, 17, 17, 6, 2
    Unvoiced 5, 20, 15, 10, 0
    Unvoiced 5, 20, 17, 8, 2
    Unvoiced 1, 13, 15, 4, 3
    EndSpeech
.endproc

;; Says "THIRD": speech address $6CBC.
.proc SayThird
    BeginSpeech
    Unvoiced 1, 7, 7, 9, 7
    Unvoiced 2, 9, 5, 10, 8
    Unvoiced 3, 9, 4, 7, 8
    Unvoiced 5, 19, 13, 6, 4
    Voiced 14, 31, 18, 14, 4, 9, 10, 4, 9, 4, 6, 3
    Voiced 14, 35, 14, 13, 7, 9, 9, 6, 8, 5, 6, 3
    Voiced 12, 35, 14, 23, 4, 4, 9, 9, 6, 4, 7, 4
    Again 12, 36
    Again 12, 37
    Again 12, 40
    Again 13, 45
    Again 13, 46
    Voiced 12, 47, 16, 25, 6, 4, 4, 10, 4, 4, 7, 7
    Again 12, 47
    Voiced 11, 48, 17, 27, 4, 5, 4, 9, 4, 5, 6, 7
    Again 9, 49
    Voiced 4, 49, 4, 15, 8, 6, 10, 9, 10, 3, 3, 2
    Voiced 3, 50, 6, 12, 8, 6, 9, 7, 12, 4, 4, 3
    Voiced 8, 50, 17, 10, 5, 5, 9, 8, 8, 5, 5, 0
    Voiced 7, 50, 20, 20, 5, 8, 3, 3, 11, 4, 6, 1
    Unvoiced 1, 10, 13, 5, 6
    EndSpeech
.endproc

;; Says "THIRTEEN": speech address $6D11.
.proc SayThirteen
    BeginSpeech
    Silence
    Silence
    Silence
    Unvoiced 6, 22, 10, 8, 4
    Unvoiced 3, 13, 12, 8, 6
    Voiced 13, 34, 12, 13, 9, 8, 10, 6, 5, 5, 4, 2
    Voiced 14, 36, 12, 16, 8, 7, 10, 11, 5, 3, 7, 5
    Voiced 13, 37, 12, 18, 8, 4, 8, 12, 6, 3, 7, 6
    Voiced 12, 38, 12, 21, 6, 3, 8, 12, 6, 3, 7, 5
    Voiced 10, 38, 15, 27, 5, 3, 4, 7, 8, 3, 5, 7
    Voiced 2, 40, 4, 12, 12, 8, 8, 9, 9, 3, 2, 2
    Silence
    Silence
    Unvoiced 2, 9, 8, 7, 9
    Unvoiced 9, 21, 12, 5, 3
    Voiced 8, 31, 22, 21, 12, 5, 5, 0, 4, 4, 4, 3
    Voiced 13, 36, 20, 18, 7, 4, 2, 6, 9, 7, 3, 3
    Voiced 12, 36, 18, 15, 4, 3, 6, 11, 10, 5, 1, 2
    Voiced 12, 38, 22, 12, 5, 3, 5, 10, 9, 5, 1, 2
    Voiced 11, 40, 22, 14, 5, 2, 5, 10, 9, 5, 1, 3
    Voiced 12, 43, 22, 16, 5, 1, 4, 8, 9, 5, 2, 2
    Voiced 11, 46, 22, 14, 5, 2, 4, 9, 9, 5, 2, 3
    Voiced 10, 47, 22, 15, 5, 2, 4, 9, 9, 5, 1, 3
    Voiced 8, 48, 19, 14, 2, 4, 6, 9, 10, 4, 1, 2
    Voiced 7, 49, 16, 12, 2, 6, 7, 11, 10, 2, 2, 4
    Voiced 7, 49, 11, 12, 4, 6, 11, 9, 6, 2, 2, 4
    Voiced 7, 51, 12, 13, 1, 8, 12, 8, 5, 3, 3, 4
    Voiced 8, 51, 18, 19, 0, 8, 10, 5, 9, 2, 3, 4
    Voiced 7, 52, 19, 22, 0, 8, 7, 7, 11, 2, 4, 4
    Again 6, 52
    Silence
    EndSpeech
.endproc

;; Says "THIRTY": speech address $6DA2.
.proc SayThirty
    BeginSpeech
    Silence
    Unvoiced 4, 20, 13, 7, 5
    Again 5, 0
    Again 5, 0
    Again 6, 0
    Voiced 14, 35, 17, 8, 10, 6, 9, 6, 8, 5, 5, 2
    Voiced 14, 36, 14, 14, 7, 7, 9, 10, 6, 4, 7, 4
    Voiced 13, 36, 12, 20, 5, 6, 11, 9, 5, 4, 7, 2
    Again 12, 36
    Voiced 10, 36, 15, 26, 0, 8, 7, 6, 9, 5, 6, 2
    Again 1, 42
    Silence
    Unvoiced 8, 22, 14, 6, 2
    Again 6, 0
    Voiced 13, 40, 20, 24, 5, 3, 3, 6, 10, 5, 5, 4
    Voiced 12, 45, 21, 25, 8, 5, 0, 3, 6, 7, 5, 6
    Again 7, 46
    Again 5, 48
    Again 3, 49
    Again 2, 49
    EndSpeech
.endproc

;; Says "THIS": speech address $6DDE.
.proc SayThis
    BeginSpeech
    Voiced 2, 43, 7, 9, 8, 9, 11, 3, 9, 2, 3, 3
    Voiced 3, 43, 6, 9, 9, 8, 10, 4, 8, 3, 4, 2
    Voiced 4, 44, 10, 12, 8, 5, 7, 2, 10, 4, 6, 1
    Voiced 5, 45, 12, 11, 5, 6, 8, 0, 9, 5, 5, 2
    Voiced 5, 45, 12, 10, 6, 5, 8, 2, 7, 5, 7, 3
    Voiced 7, 44, 20, 16, 6, 4, 5, 5, 5, 5, 4, 4
    Again 11, 42
    Voiced 14, 38, 16, 16, 4, 8, 7, 7, 11, 6, 1, 5
    Again 13, 35
    Voiced 13, 36, 17, 15, 4, 9, 7, 6, 10, 6, 5, 2
    Again 14, 37
    Again 13, 39
    Again 10, 39
    Again 10, 42
    Unvoiced 6, 30, 11, 3, 4
    Again 7, 0
    Again 6, 0
    Again 7, 0
    Again 7, 0
    Again 6, 0
    Again 6, 0
    Again 6, 0
    EndSpeech
.endproc

;; Says "THREW" or "THROUGH": speech address $6E26.
.proc SayThrough
    BeginSpeech
    Unvoiced 1, 13, 7, 6, 3
    Unvoiced 1, 16, 11, 7, 4
    Again 2, 0
    Again 3, 0
    Again 6, 0
    Voiced 9, 32, 11, 22, 3, 9, 5, 9, 4, 4, 6, 4
    Again 9, 38
    Again 10, 37
    Voiced 11, 36, 10, 24, 4, 10, 4, 8, 5, 5, 7, 5
    Voiced 12, 35, 11, 19, 4, 11, 5, 10, 5, 3, 7, 2
    Voiced 13, 36, 13, 16, 4, 10, 8, 6, 8, 3, 6, 5
    Voiced 12, 37, 16, 11, 5, 7, 9, 12, 1, 5, 5, 6
    Again 12, 39
    Again 12, 43
    Voiced 11, 47, 18, 10, 5, 7, 7, 14, 1, 4, 6, 7
    Voiced 8, 48, 12, 9, 7, 11, 9, 13, 0, 5, 5, 4
    Again 6, 50
    Again 5, 51
    Again 5, 52
    Again 4, 52
    EndSpeech
.endproc

;; Says "TIME": speech address $6E69.
.proc SayTime
    BeginSpeech
    Silence
    Silence
    Again 7, 0
    Again 4, 0
    Unvoiced 7, 19, 16, 10, 7
    Unvoiced 4, 13, 25, 8, 6
    Again 7, 0
    Voiced 14, 35, 15, 21, 11, 10, 6, 7, 7, 5, 3, 4
    Again 14, 36
    Again 14, 36
    Again 14, 37
    Again 14, 37
    Voiced 14, 38, 16, 25, 9, 10, 5, 6, 8, 4, 3, 6
    Voiced 14, 42, 18, 26, 9, 8, 5, 4, 9, 4, 3, 5
    Again 14, 42
    Voiced 14, 44, 19, 23, 9, 5, 5, 5, 9, 5, 2, 4
    Again 13, 45
    Again 12, 46
    Voiced 9, 46, 13, 14, 1, 11, 6, 4, 6, 5, 4, 2
    Again 7, 47
    Voiced 6, 46, 11, 14, 1, 12, 6, 3, 10, 3, 5, 5
    Again 6, 46
    Again 5, 46
    Voiced 6, 47, 9, 14, 3, 11, 8, 2, 9, 4, 4, 5
    EndSpeech
.endproc

;; Says "TOGETHER": speech address $6EB0.
.proc SayTogether
    BeginSpeech
    Unvoiced 9, 22, 8, 8, 5
    Unvoiced 6, 15, 9, 9, 5
    Voiced 14, 39, 18, 18, 7, 7, 4, 7, 5, 5, 6, 4
    Voiced 14, 42, 19, 17, 8, 6, 2, 8, 5, 5, 7, 6
    Voiced 11, 44, 19, 21, 7, 3, 1, 9, 4, 4, 6, 6
    Voiced 7, 45, 18, 23, 2, 1, 5, 9, 5, 6, 5, 2
    Voiced 12, 42, 19, 26, 8, 3, 1, 7, 5, 6, 7, 5
    Voiced 14, 42, 20, 23, 10, 7, 3, 5, 3, 5, 7, 6
    Voiced 14, 42, 19, 19, 7, 7, 5, 6, 7, 6, 6, 4
    Voiced 14, 40, 17, 18, 7, 9, 5, 5, 8, 6, 4, 4
    Again 14, 40
    Voiced 12, 40, 14, 14, 6, 11, 8, 3, 9, 6, 4, 3
    Voiced 7, 45, 17, 14, 5, 7, 7, 4, 6, 4, 4, 4
    Again 12, 46
    Voiced 13, 45, 19, 15, 6, 7, 7, 6, 2, 5, 6, 7
    Voiced 10, 48, 15, 18, 5, 10, 3, 6, 7, 6, 4, 6
    Voiced 10, 49, 14, 17, 8, 7, 2, 9, 8, 5, 3, 5
    Voiced 8, 50, 11, 20, 5, 7, 9, 10, 9, 4, 4, 6
    Voiced 6, 53, 12, 21, 3, 7, 11, 7, 8, 3, 4, 4
    Voiced 4, 53, 12, 16, 6, 6, 9, 7, 11, 3, 2, 3
    EndSpeech
.endproc

;; Says "TONE": speech address $6F1F.
.proc SayTone
    BeginSpeech
    Unvoiced 9, 25, 10, 6, 9
    Unvoiced 7, 26, 11, 6, 10
    Unvoiced 4, 16, 17, 10, 6
    Voiced 14, 33, 16, 12, 10, 11, 9, 4, 4, 4, 6, 5
    Again 14, 35
    Voiced 13, 35, 16, 10, 11, 12, 7, 3, 4, 4, 5, 5
    Voiced 12, 36, 16, 9, 12, 13, 6, 2, 5, 5, 4, 5
    Voiced 12, 37, 14, 9, 12, 13, 5, 3, 6, 4, 4, 5
    Voiced 10, 38, 13, 9, 13, 13, 5, 6, 5, 2, 4, 5
    Voiced 10, 42, 12, 9, 13, 11, 6, 8, 2, 3, 5, 4
    Voiced 9, 43, 14, 7, 11, 12, 7, 8, 1, 3, 5, 3
    Voiced 9, 45, 11, 13, 12, 9, 7, 6, 2, 4, 3, 3
    Voiced 8, 46, 9, 18, 11, 8, 7, 5, 3, 4, 3, 5
    Voiced 9, 47, 14, 11, 9, 10, 8, 2, 7, 3, 3, 6
    Voiced 5, 47, 11, 21, 5, 10, 3, 4, 8, 3, 3, 4
    Voiced 5, 47, 13, 16, 3, 9, 5, 3, 10, 3, 5, 5
    Again 5, 47
    Voiced 5, 47, 10, 16, 5, 7, 6, 3, 11, 4, 4, 3
    Voiced 4, 48, 9, 14, 7, 7, 6, 4, 9, 4, 5, 4
    Voiced 3, 48, 7, 11, 9, 7, 8, 6, 9, 3, 5, 3
    EndSpeech
    .res 2
.endproc

;; Says "TOP": speech address $6F8D.
.proc SayTop
    BeginSpeech
    Silence
    Silence
    Silence
    Unvoiced 8, 18, 13, 8, 5
    Unvoiced 8, 23, 6, 9, 5
    Unvoiced 6, 20, 10, 12, 5
    Voiced 12, 34, 16, 12, 11, 11, 8, 3, 6, 5, 4, 4
    Again 14, 35
    Again 14, 36
    Again 14, 37
    Again 14, 38
    Again 14, 42
    Voiced 12, 45, 13, 19, 12, 10, 8, 1, 8, 5, 4, 3
    Unvoiced 1, 4, 16, 9, 7
    Silence
    Silence
    Unvoiced 5, 9, 9, 8, 9
    Again 3, 0
    Silence
    Silence
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "TRY": speech address $6FBB.
.proc SayTry
    BeginSpeech
    Unvoiced 7, 20, 16, 10, 8
    Again 10, 0
    Unvoiced 7, 20, 22, 12, 6
    Again 7, 0
    Voiced 11, 35, 10, 24, 8, 5, 8, 11, 2, 4, 5, 6
    Voiced 12, 36, 11, 18, 12, 7, 6, 11, 0, 6, 6, 4
    Voiced 14, 36, 15, 12, 12, 10, 6, 10, 1, 5, 6, 4
    Voiced 14, 36, 16, 13, 12, 10, 9, 4, 4, 5, 4, 4
    Again 14, 36
    Again 14, 37
    Voiced 14, 39, 18, 13, 11, 10, 8, 5, 5, 5, 4, 3
    Again 14, 42
    Voiced 14, 45, 17, 19, 8, 7, 6, 7, 7, 6, 3, 4
    Again 13, 46
    Again 12, 47
    Again 12, 47
    Voiced 10, 48, 16, 20, 5, 6, 8, 8, 11, 4, 1, 5
    Voiced 10, 48, 17, 16, 7, 4, 7, 11, 8, 4, 1, 4
    Voiced 9, 48, 16, 14, 5, 6, 9, 9, 10, 4, 0, 3
    Voiced 7, 48, 18, 20, 4, 2, 5, 7, 11, 4, 1, 3
    EndSpeech
    .res 2
.endproc

;; Says "TRY AGAIN": speech address $700F.
.proc SayTryAgain
    BeginSpeech
    Unvoiced 7, 20, 16, 10, 8
    Again 10, 0
    Unvoiced 7, 20, 22, 12, 6
    Voiced 12, 35, 13, 23, 5, 6, 9, 7, 4, 3, 5, 5
    Voiced 13, 35, 11, 23, 7, 7, 10, 7, 3, 6, 5, 4
    Voiced 14, 36, 15, 13, 12, 8, 6, 7, 5, 4, 4, 3
    Again 14, 34
    Again 14, 33
    Voiced 13, 32, 17, 20, 7, 6, 7, 5, 12, 4, 2, 4
    Again 13, 32
    Again 13, 33
    Voiced 13, 35, 17, 20, 6, 6, 7, 6, 13, 4, 2, 4
    Voiced 14, 37, 19, 17, 6, 5, 7, 7, 10, 6, 3, 3
    Voiced 12, 38, 21, 17, 9, 1, 3, 12, 8, 5, 6, 2
    Voiced 9, 39, 19, 18, 4, 0, 6, 13, 8, 5, 2, 1
    Voiced 5, 39, 7, 8, 9, 9, 10, 11, 3, 3, 4, 4
    Voiced 10, 40, 20, 11, 3, 3, 7, 6, 8, 3, 5, 4
    Voiced 12, 38, 21, 14, 7, 3, 2, 8, 11, 5, 5, 4
    Voiced 14, 35, 19, 16, 7, 3, 5, 10, 10, 6, 3, 3
    Voiced 14, 35, 21, 14, 8, 6, 6, 8, 8, 6, 3, 3
    Again 14, 34
    Again 14, 34
    Again 14, 36
    Again 14, 39
    Again 14, 42
    Voiced 13, 45, 17, 17, 7, 9, 5, 4, 9, 4, 2, 4
    Again 12, 47
    Again 11, 47
    Voiced 8, 47, 13, 19, 5, 6, 7, 5, 8, 3, 5, 2
    Voiced 7, 48, 15, 5, 9, 4, 6, 6, 7, 5, 5, 2
    Voiced 5, 48, 9, 13, 5, 8, 8, 4, 12, 3, 4, 3
    EndSpeech
.endproc

;; Says "TURN": speech address $7092.
.proc SayTurn
    BeginSpeech
    Unvoiced 5, 23, 11, 9, 5
    Again 8, 0
    Unvoiced 4, 15, 19, 8, 4
    Unvoiced 2, 8, 18, 11, 4
    Voiced 14, 34, 17, 11, 12, 6, 3, 13, 7, 2, 5, 6
    Again 14, 34
    Again 14, 35
    Again 14, 36
    Again 14, 38
    Voiced 13, 40, 17, 15, 13, 4, 1, 12, 8, 1, 6, 7
    Again 12, 42
    Voiced 12, 42, 17, 20, 12, 3, 3, 11, 5, 2, 6, 7
    Again 12, 43
    Again 11, 43
    Voiced 9, 44, 18, 16, 0, 11, 4, 8, 6, 4, 4, 3
    Again 9, 44
    Again 10, 45
    Voiced 9, 45, 17, 14, 0, 11, 5, 10, 6, 4, 3, 2
    Again 9, 45
    EndSpeech
    .res 2
.endproc

;; Says "TWELVE": speech address $70CE.
.proc SayTwelve
    BeginSpeech
    Unvoiced 3, 14, 25, 9, 7
    Unvoiced 5, 14, 20, 9, 8
    Voiced 8, 32, 6, 21, 11, 13, 4, 4, 2, 6, 6, 5
    Again 8, 36
    Voiced 13, 37, 12, 17, 9, 10, 9, 2, 7, 5, 5, 5
    Again 14, 37
    Again 13, 37
    Again 14, 37
    Voiced 13, 39, 11, 18, 12, 9, 7, 1, 10, 4, 4, 4
    Again 13, 40
    Again 13, 42
    Again 13, 43
    Voiced 12, 43, 11, 16, 12, 11, 6, 2, 6, 4, 6, 3
    Again 12, 43
    Again 11, 44
    Voiced 9, 44, 11, 14, 9, 11, 4, 3, 4, 4, 3, 4
    Voiced 6, 44, 9, 12, 9, 8, 4, 5, 6, 2, 5, 5
    Voiced 10, 45, 19, 12, 8, 6, 5, 1, 6, 3, 3, 4
    Unvoiced 5, 14, 13, 9, 5
    Unvoiced 3, 12, 16, 9, 1
    Unvoiced 2, 9, 15, 9, 5
    EndSpeech
.endproc

;; Says "TWENTY": speech address $7119.
.proc SayTwenty
    BeginSpeech
    Unvoiced 5, 12, 16, 8, 7
    Again 7, 0
    Unvoiced 5, 11, 17, 5, 7
    Silence
    Voiced 13, 34, 11, 19, 12, 10, 4, 6, 6, 4, 7, 4
    Voiced 14, 37, 17, 16, 10, 9, 5, 7, 3, 5, 4, 4
    Voiced 14, 37, 19, 18, 8, 7, 6, 6, 6, 6, 3, 5
    Voiced 14, 37, 20, 21, 8, 7, 7, 1, 9, 5, 3, 6
    Voiced 11, 40, 13, 15, 5, 7, 6, 4, 14, 3, 2, 4
    Voiced 6, 40, 10, 8, 7, 5, 12, 7, 6, 3, 3, 2
    Voiced 4, 42, 19, 15, 6, 3, 9, 8, 7, 3, 4, 5
    Unvoiced 8, 20, 12, 8, 3
    Unvoiced 7, 19, 13, 9, 2
    Voiced 10, 35, 19, 24, 7, 2, 4, 2, 8, 5, 4, 3
    Voiced 11, 43, 18, 21, 0, 8, 4, 12, 14, 4, 2, 4
    Voiced 9, 47, 20, 25, 1, 6, 2, 10, 12, 6, 3, 3
    Voiced 8, 48, 17, 17, 1, 3, 10, 12, 10, 4, 0, 3
    Again 6, 49
    EndSpeech
.endproc

;; Says "TYPE": speech address $7170.
.proc SayType
    BeginSpeech
    Unvoiced 4, 19, 10, 6, 7
    Again 7, 0
    Unvoiced 6, 18, 13, 8, 7
    Voiced 10, 35, 19, 12, 9, 6, 9, 5, 4, 4, 3, 2
    Voiced 14, 37, 14, 20, 10, 9, 8, 3, 10, 4, 2, 5
    Voiced 14, 37, 17, 18, 10, 9, 9, 3, 7, 6, 3, 4
    Voiced 14, 38, 17, 21, 8, 9, 8, 3, 10, 5, 4, 4
    Voiced 14, 40, 18, 24, 8, 6, 7, 5, 9, 5, 3, 4
    Voiced 13, 42, 19, 25, 6, 5, 5, 5, 11, 5, 3, 5
    Voiced 12, 44, 20, 23, 4, 5, 6, 6, 10, 5, 2, 5
    Voiced 8, 45, 16, 18, 3, 6, 7, 7, 8, 7, 2, 3
    Silence
    Silence
    Silence
    Unvoiced 1, 4, 19, 10, 8
    Unvoiced 1, 9, 17, 8, 9
    Unvoiced 1, 11, 17, 9, 5
    Unvoiced 1, 10, 18, 8, 5
    EndSpeech
    .res 2
.endproc

;; Says "U" or "YOU": speech address $71BE.
.proc SayYou
    BeginSpeech
    Voiced 10, 42, 27, 22, 0, 3, 3, 8, 9, 7, 3, 0
    Again 11, 42
    Voiced 13, 42, 25, 18, 5, 5, 0, 5, 8, 7, 5, 3
    Voiced 12, 38, 23, 17, 6, 4, 0, 8, 8, 6, 6, 5
    Again 12, 38
    Voiced 12, 38, 13, 8, 8, 10, 4, 9, 5, 6, 5, 3
    Again 11, 39
    Again 11, 42
    Again 11, 44
    Voiced 11, 45, 13, 8, 6, 10, 7, 9, 2, 5, 6, 6
    Again 10, 46
    Again 9, 47
    Again 8, 47
    Again 7, 47
    Again 5, 46
    Voiced 4, 46, 13, 6, 9, 4, 5, 4, 9, 3, 0, 4
    EndSpeech
    .res 2
.endproc

;; Says "UHOH": speech address $71F4.
.proc SayUhoh
    BeginSpeech
    Voiced 13, 37, 13, 17, 8, 12, 4, 7, 9, 3, 3, 2
    Voiced 14, 35, 16, 14, 10, 11, 7, 3, 9, 6, 4, 3
    Voiced 14, 31, 12, 20, 10, 7, 6, 7, 13, 3, 2, 5
    Again 13, 28
    Again 11, 26
    Unvoiced 2, 11, 11, 10, 10
    Silence
    Silence
    Unvoiced 1, 8, 21, 9, 8
    Voiced 8, 32, 15, 14, 9, 12, 6, 5, 6, 5, 3, 4
    Voiced 13, 39, 15, 11, 9, 13, 8, 7, 2, 5, 6, 6
    Again 14, 40
    Again 14, 42
    Again 14, 42
    Again 14, 42
    Voiced 13, 42, 12, 10, 10, 14, 8, 7, 1, 4, 5, 5
    Again 12, 42
    Voiced 12, 42, 11, 10, 11, 15, 4, 6, 4, 4, 5, 5
    Voiced 11, 42, 14, 6, 11, 15, 6, 6, 5, 1, 5, 7
    Voiced 10, 42, 9, 17, 12, 7, 8, 6, 2, 3, 4, 4
    Voiced 4, 42, 7, 22, 7, 11, 6, 3, 6, 2, 3, 4
    EndSpeech
.endproc

;; Says "UNDER": speech address $7245.
.proc SayUnder
    BeginSpeech
    Voiced 14, 40, 19, 11, 9, 10, 10, 5, 4, 5, 4, 5
    Again 14, 40
    Again 14, 40
    Voiced 14, 40, 18, 15, 9, 10, 5, 2, 7, 6, 3, 4
    Voiced 10, 40, 12, 16, 4, 9, 2, 6, 9, 3, 7, 3
    Again 8, 38
    Again 7, 39
    Voiced 7, 42, 9, 15, 4, 10, 7, 5, 12, 4, 3, 3
    Voiced 6, 42, 6, 13, 8, 6, 9, 7, 7, 6, 4, 1
    Voiced 10, 45, 22, 21, 6, 10, 2, 3, 3, 2, 3, 4
    Again 14, 43
    Voiced 14, 45, 17, 18, 8, 7, 2, 6, 6, 5, 5, 7
    Voiced 12, 46, 14, 19, 7, 4, 4, 13, 8, 4, 4, 7
    Again 11, 47
    Again 10, 49
    Voiced 8, 49, 14, 22, 3, 4, 8, 11, 6, 4, 6, 5
    Voiced 7, 49, 12, 24, 1, 7, 10, 11, 8, 3, 4, 3
    Voiced 7, 49, 15, 24, 5, 2, 5, 8, 9, 3, 5, 3
    Voiced 5, 49, 17, 25, 8, 4, 1, 4, 4, 2, 5, 5
    EndSpeech
    .res 2
.endproc

;; Says "UNDERSTAND": speech address $729D.
.proc SayUnderstand
    BeginSpeech
    Voiced 13, 40, 15, 18, 7, 14, 3, 8, 10, 3, 4, 3
    Voiced 14, 42, 15, 18, 10, 10, 5, 5, 8, 5, 3, 4
    Again 14, 42
    Voiced 14, 42, 18, 16, 11, 8, 5, 2, 7, 5, 4, 4
    Voiced 9, 42, 11, 16, 5, 8, 2, 8, 9, 5, 4, 4
    Voiced 8, 42, 8, 16, 5, 11, 6, 7, 11, 3, 4, 1
    Voiced 6, 42, 3, 21, 7, 8, 11, 6, 9, 2, 2, 1
    Voiced 10, 44, 17, 11, 5, 5, 3, 6, 8, 4, 3, 4
    Voiced 11, 43, 15, 21, 6, 4, 3, 11, 7, 4, 5, 7
    Again 12, 43
    Again 12, 44
    Voiced 12, 44, 16, 25, 7, 5, 1, 9, 6, 3, 6, 6
    Unvoiced 9, 23, 7, 0, 5
    Unvoiced 8, 31, 18, 5, 5
    Again 8, 0
    Unvoiced 7, 31, 17, 6, 3
    Unvoiced 4, 31, 12, 3, 1
    Silence
    Unvoiced 4, 7, 20, 7, 10
    Voiced 13, 35, 15, 17, 7, 6, 6, 7, 12, 4, 3, 5
    Voiced 14, 39, 17, 19, 8, 6, 5, 6, 12, 5, 4, 5
    Again 14, 39
    Again 13, 40
    Again 12, 42
    Again 12, 42
    Voiced 12, 44, 15, 20, 6, 7, 6, 7, 11, 3, 2, 3
    Again 11, 47
    Voiced 10, 47, 13, 22, 6, 5, 7, 6, 11, 3, 2, 4
    Again 10, 47
    Voiced 8, 47, 13, 14, 2, 11, 6, 6, 10, 2, 6, 3
    Again 7, 47
    Voiced 6, 47, 6, 15, 6, 12, 10, 4, 10, 2, 2, 3
    Again 9, 47
    Voiced 7, 47, 3, 15, 10, 9, 9, 6, 7, 2, 3, 1
    Voiced 8, 48, 20, 10, 7, 4, 4, 7, 8, 6, 6, 0
    Again 6, 48
    EndSpeech
    .res 2
.endproc

;; Says "UNTIL": speech address $732F.
.proc SayUntil
    BeginSpeech
    Voiced 14, 42, 14, 15, 10, 11, 7, 4, 9, 5, 3, 4
    Voiced 14, 42, 16, 14, 10, 10, 7, 3, 10, 5, 3, 3
    Again 14, 42
    Voiced 11, 42, 12, 14, 5, 7, 6, 5, 6, 5, 4, 6
    Again 9, 42
    Again 9, 42
    Voiced 9, 43, 13, 13, 1, 11, 6, 7, 9, 2, 6, 3
    Again 6, 45
    Voiced 4, 47, 16, 13, 6, 5, 8, 4, 5, 3, 4, 3
    Unvoiced 9, 21, 10, 9, 4
    Unvoiced 9, 26, 9, 9, 4
    Unvoiced 4, 9, 15, 8, 9
    Voiced 13, 36, 18, 14, 7, 4, 6, 7, 7, 7, 4, 4
    Again 14, 36
    Again 14, 37
    Voiced 13, 38, 17, 17, 8, 6, 5, 6, 6, 7, 4, 4
    Voiced 13, 39, 15, 15, 7, 10, 7, 5, 7, 6, 5, 4
    Voiced 13, 42, 13, 14, 8, 12, 7, 5, 8, 5, 6, 2
    Voiced 9, 43, 7, 25, 11, 12, 4, 2, 11, 4, 5, 2
    Again 9, 44
    Again 8, 45
    Voiced 8, 45, 7, 27, 11, 11, 3, 4, 9, 4, 5, 3
    Voiced 7, 45, 6, 28, 11, 8, 6, 1, 10, 3, 4, 3
    Voiced 5, 45, 5, 29, 12, 3, 6, 4, 9, 4, 3, 3
    Voiced 5, 45, 5, 22, 13, 9, 6, 0, 10, 3, 4, 4
    EndSpeech
    .res 2
.endproc

;; Says "UP": speech address $739F.
.proc SayUp
    BeginSpeech
    Voiced 13, 36, 13, 18, 9, 12, 4, 7, 10, 5, 4, 3
    Again 14, 38
    Voiced 13, 38, 12, 20, 10, 12, 4, 5, 12, 5, 4, 3
    Again 13, 40
    Voiced 11, 42, 10, 19, 10, 13, 7, 4, 9, 5, 5, 3
    Again 7, 42
    Silence
    Silence
    Silence
    Unvoiced 3, 17, 18, 7, 5
    Unvoiced 1, 10, 14, 7, 6
    Again 1, 0
    EndSpeech
    .res 2
.endproc

;; Says "UPPER": speech address $73C3.
.proc SayUpper
    BeginSpeech
    Voiced 14, 39, 19, 14, 8, 13, 7, 5, 4, 4, 7, 4
    Voiced 14, 38, 14, 16, 10, 12, 3, 7, 9, 4, 5, 2
    Voiced 11, 38, 10, 21, 9, 12, 2, 10, 10, 3, 3, 3
    Silence
    Silence
    Unvoiced 2, 4, 17, 11, 7
    Unvoiced 7, 17, 18, 7, 6
    Voiced 9, 38, 13, 26, 2, 10, 7, 7, 4, 6, 5, 5
    Again 11, 42
    Voiced 11, 43, 13, 27, 1, 8, 9, 6, 4, 6, 4, 3
    Again 10, 45
    Voiced 9, 46, 13, 26, 2, 5, 10, 9, 3, 6, 4, 3
    Voiced 8, 47, 12, 25, 1, 10, 11, 5, 7, 5, 3, 1
    Voiced 7, 48, 14, 24, 3, 4, 10, 8, 4, 4, 5, 1
    EndSpeech
    .res 2
.endproc

;; Says "USE": speech address $7403.
.proc SayUse
    BeginSpeech
    Voiced 11, 42, 28, 23, 9, 8, 0, 0, 3, 6, 6, 6
    Voiced 13, 40, 23, 22, 12, 9, 0, 3, 3, 4, 7, 7
    Voiced 14, 40, 23, 18, 9, 6, 0, 6, 3, 5, 7, 7
    Again 14, 40
    Voiced 14, 40, 21, 13, 6, 5, 3, 9, 3, 6, 7, 6
    Again 12, 40
    Again 12, 42
    Voiced 11, 42, 21, 6, 4, 11, 5, 9, 4, 5, 7, 6
    Again 11, 42
    Again 12, 42
    Again 12, 43
    Again 11, 44
    Voiced 10, 44, 14, 8, 7, 8, 5, 7, 4, 7, 4, 3
    Again 10, 44
    Unvoiced 2, 2, 11, 15, 8
    Unvoiced 4, 27, 12, 1, 0
    Unvoiced 4, 31, 22, 5, 0
    Unvoiced 3, 31, 15, 3, 4
    Unvoiced 3, 28, 13, 1, 6
    EndSpeech
    .res 2
.endproc

;; Says "V": speech address $7449.
.proc SayLetterV
    BeginSpeech
    Voiced 10, 42, 18, 15, 8, 4, 4, 3, 5, 3, 4, 6
    Voiced 13, 42, 20, 18, 8, 4, 3, 5, 4, 5, 4, 5
    Again 14, 40
    Again 14, 40
    Voiced 14, 40, 22, 20, 8, 2, 1, 5, 8, 7, 4, 5
    Voiced 13, 40, 22, 18, 7, 2, 2, 7, 9, 7, 4, 5
    Voiced 12, 42, 22, 19, 7, 1, 1, 8, 10, 7, 4, 5
    Voiced 12, 42, 22, 17, 7, 1, 1, 9, 9, 7, 3, 4
    Voiced 11, 43, 23, 16, 6, 2, 2, 10, 10, 7, 3, 3
    Voiced 11, 44, 22, 16, 5, 1, 2, 9, 10, 7, 3, 4
    Voiced 8, 44, 21, 17, 4, 1, 4, 10, 10, 6, 2, 4
    EndSpeech
    .res 2
.endproc

;; Says "VARY": speech address $7487.
.proc SayVary
    BeginSpeech
    Voiced 6, 45, 11, 11, 6, 6, 5, 3, 8, 4, 6, 5
    Voiced 9, 46, 16, 14, 8, 8, 5, 4, 6, 6, 6, 3
    Again 14, 42
    Voiced 14, 40, 13, 18, 8, 7, 7, 7, 12, 5, 4, 3
    Again 14, 39
    Again 14, 37
    Again 14, 37
    Voiced 14, 38, 16, 18, 9, 5, 8, 7, 6, 6, 5, 3
    Voiced 13, 42, 14, 23, 7, 5, 8, 7, 6, 6, 5, 4
    Again 14, 44
    Voiced 11, 45, 12, 26, 3, 10, 8, 6, 4, 5, 5, 4
    Again 11, 46
    Voiced 12, 47, 15, 27, 5, 7, 5, 9, 3, 5, 6, 7
    Voiced 11, 48, 18, 23, 2, 9, 4, 8, 8, 5, 5, 5
    Voiced 10, 50, 17, 22, 4, 3, 6, 10, 8, 7, 5, 4
    Voiced 9, 49, 18, 11, 6, 3, 5, 10, 10, 6, 3, 4
    Again 8, 49
    Voiced 7, 50, 18, 15, 6, 0, 5, 11, 11, 5, 2, 3
    Again 5, 50
    Again 5, 50
    Again 5, 49
    EndSpeech
.endproc

;; Says "VERY": speech address $74DA.
.proc SayVery
    BeginSpeech
    Voiced 7, 44, 12, 12, 7, 6, 2, 6, 4, 6, 6, 2
    Voiced 10, 44, 19, 14, 7, 5, 5, 7, 7, 6, 6, 5
    Again 14, 39
    Again 14, 39
    Again 14, 39
    Voiced 14, 38, 18, 15, 7, 5, 5, 7, 9, 5, 6, 5
    Voiced 14, 39, 18, 18, 8, 5, 4, 8, 6, 4, 7, 6
    Voiced 14, 40, 15, 24, 7, 3, 7, 8, 3, 4, 7, 6
    Again 13, 42
    Again 13, 43
    Voiced 13, 45, 15, 25, 8, 4, 5, 8, 3, 4, 6, 7
    Voiced 13, 46, 16, 23, 7, 4, 5, 8, 4, 5, 6, 7
    Again 12, 48
    Voiced 10, 48, 17, 18, 5, 4, 5, 12, 7, 7, 5, 3
    Voiced 10, 49, 18, 15, 5, 3, 6, 8, 9, 6, 5, 2
    Again 9, 50
    Again 9, 50
    EndSpeech
    .res 2
.endproc

;; Says "W": speech address $7520.
.proc SayLetterW
    BeginSpeech
    Voiced 3, 44, 3, 10, 10, 8, 10, 9, 10, 3, 4, 3
    Voiced 12, 28, 24, 12, 8, 8, 3, 5, 7, 4, 5, 6
    Voiced 14, 40, 13, 21, 5, 7, 8, 10, 11, 5, 5, 2
    Voiced 12, 38, 11, 23, 6, 9, 7, 10, 13, 4, 3, 2
    Voiced 12, 37, 10, 22, 9, 9, 6, 6, 11, 6, 3, 1
    Again 8, 37
    Voiced 6, 39, 8, 15, 15, 8, 5, 5, 7, 5, 5, 1
    Again 11, 40
    Voiced 12, 42, 10, 10, 13, 11, 6, 7, 4, 5, 7, 2
    Voiced 12, 42, 13, 11, 9, 9, 6, 8, 1, 7, 7, 4
    Voiced 13, 44, 21, 12, 7, 9, 3, 8, 2, 3, 7, 7
    Voiced 11, 45, 25, 15, 2, 7, 1, 5, 11, 5, 5, 3
    Again 11, 46
    Voiced 9, 47, 20, 15, 5, 5, 0, 11, 7, 7, 5, 3
    Again 11, 47
    Voiced 11, 47, 18, 20, 4, 3, 4, 10, 6, 6, 7, 4
    Voiced 10, 48, 17, 18, 5, 4, 4, 14, 4, 7, 6, 4
    Voiced 10, 48, 13, 13, 7, 7, 5, 13, 4, 7, 6, 3
    Voiced 8, 48, 11, 13, 7, 7, 7, 12, 4, 6, 7, 3
    Voiced 7, 49, 9, 16, 9, 5, 10, 6, 6, 6, 7, 3
    Voiced 6, 49, 10, 11, 11, 6, 11, 8, 5, 3, 7, 5
    Voiced 6, 49, 14, 12, 7, 4, 12, 9, 5, 3, 5, 4
    Voiced 5, 45, 15, 11, 5, 4, 10, 7, 4, 2, 4, 4
    EndSpeech
.endproc

;; Says "WAIT" or "WEIGHT": speech address $759D.
.proc SayWait
    BeginSpeech
    Voiced 6, 44, 6, 13, 10, 15, 4, 5, 1, 3, 5, 4
    Voiced 7, 43, 6, 15, 11, 15, 3, 4, 2, 3, 7, 4
    Voiced 7, 42, 6, 21, 11, 13, 4, 4, 2, 6, 6, 5
    Voiced 11, 40, 10, 15, 8, 13, 8, 6, 3, 6, 6, 4
    Voiced 14, 39, 17, 17, 6, 7, 7, 8, 4, 6, 6, 4
    Voiced 14, 40, 17, 19, 5, 6, 6, 7, 9, 6, 3, 4
    Voiced 14, 42, 19, 16, 5, 3, 5, 10, 9, 6, 3, 3
    Again 12, 43
    Again 11, 45
    Voiced 7, 47, 13, 12, 3, 8, 9, 10, 11, 4, 1, 4
    Again 5, 47
    Silence
    Silence
    Silence
    Silence
    Unvoiced 7, 21, 6, 7, 8
    Unvoiced 5, 22, 10, 10, 4
    EndSpeech
    .res 2
.endproc

;; Says "WANT": speech address $75DF.
.proc SayWant
    BeginSpeech
    Voiced 8, 43, 10, 7, 8, 15, 7, 3, 3, 3, 2, 3
    Voiced 7, 43, 7, 13, 13, 15, 7, 1, 2, 4, 4, 3
    Voiced 11, 43, 8, 16, 15, 15, 6, 0, 4, 5, 5, 5
    Voiced 12, 42, 12, 11, 15, 13, 5, 2, 5, 5, 4, 6
    Again 13, 42
    Voiced 14, 42, 17, 10, 12, 12, 8, 3, 4, 5, 5, 4
    Again 14, 43
    Again 14, 44
    Voiced 13, 45, 14, 17, 12, 9, 6, 3, 7, 5, 3, 4
    Again 11, 46
    Voiced 9, 46, 13, 20, 8, 5, 8, 4, 10, 4, 2, 4
    Voiced 9, 46, 15, 10, 8, 6, 6, 6, 5, 3, 4, 5
    Again 8, 47
    Silence
    Silence
    Unvoiced 7, 15, 10, 7, 2
    Again 4, 0
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "WANTS": speech address $7621.
.proc SayWants
    BeginSpeech
    Voiced 5, 42, 3, 17, 11, 15, 5, 1, 7, 2, 3, 5
    Voiced 9, 43, 7, 15, 10, 15, 7, 0, 4, 4, 5, 6
    Voiced 11, 42, 9, 15, 10, 15, 6, 0, 5, 4, 7, 5
    Voiced 12, 42, 12, 12, 9, 15, 7, 0, 7, 5, 5, 5
    Voiced 11, 40, 12, 15, 11, 15, 4, 1, 10, 5, 4, 2
    Again 12, 39
    Voiced 12, 40, 12, 26, 12, 4, 4, 8, 9, 3, 1, 5
    Again 11, 42
    Again 11, 44
    Voiced 9, 45, 12, 24, 11, 5, 3, 6, 10, 3, 1, 5
    Voiced 8, 45, 13, 29, 5, 6, 5, 7, 9, 2, 4, 3
    Voiced 6, 46, 10, 17, 10, 3, 8, 3, 11, 3, 3, 2
    Voiced 3, 39, 14, 13, 5, 5, 8, 2, 7, 4, 4, 5
    Silence
    Silence
    Unvoiced 2, 16, 8, 7, 5
    Unvoiced 4, 25, 6, 9, 8
    Unvoiced 4, 31, 23, 6, 7
    Unvoiced 3, 31, 24, 6, 4
    Unvoiced 2, 31, 12, 5, 5
    Unvoiced 1, 31, 7, 4, 7
    EndSpeech
    .res 2
.endproc

;; Says "WE": speech address $767D.
.proc SayWe
    BeginSpeech
    Voiced 3, 45, 3, 24, 13, 8, 8, 1, 3, 3, 4, 4
    Again 4, 45
    Voiced 9, 45, 9, 15, 11, 10, 4, 4, 2, 5, 7, 4
    Voiced 13, 43, 18, 16, 3, 3, 9, 11, 10, 6, 3, 1
    Again 13, 43
    Voiced 12, 43, 22, 15, 6, 3, 0, 12, 11, 6, 2, 3
    Again 12, 43
    Again 12, 42
    Again 12, 42
    Again 12, 43
    Voiced 12, 44, 22, 21, 6, 3, 0, 6, 10, 7, 3, 4
    Again 9, 44
    Again 5, 44
    Again 4, 44
    Voiced 6, 45, 18, 14, 0, 6, 11, 10, 10, 3, 1, 4
    EndSpeech
.endproc

;; Says "WAY" or "WEIGH": speech address $76B0.
.proc SayWay
    BeginSpeech
    Voiced 5, 44, 3, 18, 12, 10, 8, 5, 6, 1, 4, 4
    Voiced 7, 43, 6, 14, 11, 15, 5, 5, 3, 2, 4, 4
    Voiced 10, 43, 9, 12, 10, 15, 4, 3, 1, 4, 6, 5
    Voiced 13, 42, 11, 11, 9, 15, 6, 2, 4, 4, 7, 5
    Voiced 14, 42, 13, 14, 9, 12, 4, 5, 5, 6, 6, 4
    Voiced 14, 40, 19, 19, 6, 7, 6, 5, 8, 6, 4, 5
    Again 14, 39
    Voiced 14, 40, 20, 19, 7, 3, 6, 7, 10, 6, 4, 3
    Again 14, 42
    Again 14, 42
    Again 14, 43
    Again 14, 44
    Voiced 14, 46, 22, 17, 7, 2, 4, 8, 9, 6, 4, 3
    Again 13, 46
    Voiced 12, 47, 23, 19, 8, 2, 2, 7, 10, 7, 5, 2
    Voiced 11, 47, 21, 20, 4, 2, 5, 8, 12, 6, 2, 2
    Voiced 9, 47, 20, 17, 3, 1, 8, 9, 12, 5, 0, 3
    Voiced 7, 47, 15, 7, 5, 5, 12, 12, 7, 4, 0, 4
    Voiced 5, 47, 11, 7, 7, 6, 14, 11, 5, 2, 1, 5
    Voiced 5, 47, 12, 10, 3, 8, 14, 6, 7, 3, 2, 5
    Voiced 4, 46, 12, 9, 6, 2, 11, 6, 6, 3, 4, 5
    EndSpeech
.endproc

;; Says "WELL": speech address $7717.
.proc SayWell
    BeginSpeech
    Silence
    Voiced 1, 36, 2, 22, 12, 9, 5, 5, 6, 2, 4, 4
    Again 5, 42
    Voiced 8, 42, 5, 22, 11, 12, 1, 3, 7, 4, 6, 3
    Voiced 11, 39, 8, 18, 10, 15, 5, 4, 5, 5, 7, 4
    Voiced 14, 38, 12, 15, 7, 11, 11, 5, 8, 5, 5, 3
    Again 14, 38
    Again 14, 37
    Again 14, 38
    Again 14, 40
    Voiced 13, 42, 11, 18, 9, 13, 7, 4, 12, 4, 3, 4
    Voiced 11, 44, 9, 25, 12, 9, 7, 5, 8, 5, 2, 4
    Again 11, 45
    Again 11, 46
    Voiced 9, 46, 7, 29, 12, 9, 3, 6, 5, 4, 5, 2
    Again 8, 47
    Voiced 6, 47, 6, 29, 11, 8, 1, 7, 9, 3, 5, 2
    Voiced 6, 47, 6, 29, 11, 4, 5, 4, 10, 3, 4, 3
    EndSpeech
.endproc

;; Says "WERE": speech address $775C.
.proc SayWere
    BeginSpeech
    Voiced 4, 43, 3, 16, 12, 11, 8, 5, 6, 1, 4, 3
    Voiced 7, 43, 6, 15, 11, 15, 5, 3, 1, 3, 4, 5
    Voiced 9, 43, 8, 13, 10, 15, 8, 5, 0, 4, 5, 7
    Voiced 13, 43, 13, 10, 9, 11, 8, 8, 0, 3, 4, 7
    Voiced 13, 43, 13, 14, 7, 8, 10, 12, 3, 3, 4, 7
    Voiced 13, 43, 10, 19, 8, 8, 8, 9, 2, 4, 6, 7
    Voiced 13, 42, 12, 19, 9, 3, 8, 10, 4, 3, 7, 7
    Again 12, 42
    Voiced 12, 42, 14, 19, 11, 2, 4, 13, 7, 2, 6, 7
    Again 12, 42
    Again 11, 42
    Again 11, 42
    Voiced 11, 42, 14, 22, 11, 2, 4, 12, 7, 2, 6, 7
    Voiced 12, 43, 15, 24, 11, 3, 4, 10, 4, 2, 6, 7
    Voiced 10, 44, 15, 24, 8, 2, 5, 11, 3, 3, 6, 3
    Voiced 7, 45, 15, 14, 8, 2, 2, 8, 6, 2, 5, 4
    Voiced 5, 46, 16, 16, 9, 3, 2, 3, 9, 2, 5, 2
    Voiced 4, 45, 17, 11, 8, 6, 5, 6, 8, 3, 4, 3
    EndSpeech
    .res 2
.endproc

;; Says "WHAT": speech address $77BC.
.proc SayWhat
    BeginSpeech
    Voiced 6, 33, 5, 24, 15, 9, 2, 5, 5, 4, 4, 4
    Voiced 9, 36, 10, 13, 15, 14, 4, 4, 5, 4, 5, 5
    Voiced 11, 36, 11, 14, 15, 12, 6, 4, 5, 5, 3, 5
    Voiced 12, 37, 12, 17, 13, 10, 6, 4, 9, 4, 4, 4
    Again 13, 38
    Voiced 12, 40, 15, 20, 12, 7, 7, 4, 8, 5, 4, 4
    Again 14, 42
    Again 10, 45
    Again 5, 47
    Silence
    Unvoiced 5, 15, 6, 10, 8
    Again 6, 0
    Again 2, 0
    EndSpeech
.endproc

;; Says "WHAT WAS THAT": speech address $77E9.
.proc SayWhatWasThat
    BeginSpeech
    Silence
    Silence
    Voiced 9, 42, 6, 22, 11, 15, 0, 3, 8, 5, 6, 3
    Voiced 14, 42, 11, 16, 9, 15, 2, 4, 5, 5, 5, 4
    Voiced 14, 42, 14, 15, 8, 15, 6, 5, 7, 4, 5, 3
    Voiced 14, 40, 13, 23, 9, 9, 3, 7, 10, 4, 4, 3
    Again 14, 39
    Voiced 11, 42, 16, 11, 9, 6, 4, 9, 5, 3, 4, 4
    Unvoiced 8, 19, 10, 8, 7
    Unvoiced 6, 16, 16, 9, 6
    Unvoiced 3, 15, 19, 7, 4
    Unvoiced 1, 11, 14, 6, 6
    Voiced 9, 40, 6, 21, 9, 8, 9, 5, 9, 4, 4, 3
    Voiced 14, 43, 17, 10, 9, 9, 4, 6, 4, 5, 6, 7
    Voiced 12, 44, 20, 8, 8, 10, 3, 5, 3, 4, 7, 7
    Unvoiced 7, 11, 3, 10, 12
    Unvoiced 7, 15, 0, 6, 13
    Unvoiced 6, 20, 0, 2, 6
    Unvoiced 2, 11, 4, 7, 3
    Voiced 7, 40, 22, 17, 12, 8, 6, 6, 4, 2, 3, 5
    Voiced 12, 42, 15, 15, 7, 7, 5, 5, 3, 6, 5, 3
    Voiced 14, 42, 15, 16, 8, 8, 6, 5, 6, 7, 5, 4
    Voiced 14, 42, 14, 22, 7, 8, 5, 8, 12, 6, 2, 4
    Voiced 14, 40, 17, 17, 10, 6, 6, 6, 7, 7, 4, 3
    Voiced 13, 38, 15, 19, 9, 5, 7, 8, 8, 5, 1, 3
    Voiced 13, 38, 16, 19, 10, 5, 7, 7, 8, 5, 2, 3
    Voiced 12, 40, 17, 20, 10, 6, 6, 5, 8, 6, 2, 4
    Silence
    Unvoiced 7, 24, 12, 8, 8
    Again 5, 0
    EndSpeech
    .res 2
.endproc

;; Says "WHEN": speech address $7875.
.proc SayWhen
    BeginSpeech
    Voiced 10, 37, 9, 16, 14, 11, 2, 6, 6, 6, 5, 2
    Voiced 12, 36, 14, 18, 11, 8, 5, 4, 5, 7, 3, 4
    Voiced 13, 36, 17, 22, 7, 7, 5, 5, 11, 5, 2, 5
    Again 13, 36
    Again 13, 37
    Again 14, 39
    Again 14, 42
    Again 14, 44
    Voiced 13, 46, 18, 22, 9, 10, 4, 3, 7, 5, 5, 3
    Voiced 8, 47, 12, 17, 5, 6, 3, 2, 11, 4, 5, 2
    Again 8, 48
    Again 8, 48
    Again 7, 48
    Voiced 6, 48, 14, 13, 1, 11, 4, 6, 11, 3, 5, 3
    Again 6, 49
    Again 6, 49
    EndSpeech
    .res 2
.endproc

;; Says "WHERE": speech address $78AB.
.proc SayWhere
    BeginSpeech
    Silence
    Silence
    Voiced 9, 38, 6, 21, 11, 13, 4, 3, 5, 4, 5, 5
    Voiced 12, 38, 11, 17, 9, 11, 5, 5, 6, 5, 7, 5
    Voiced 13, 38, 17, 19, 7, 5, 5, 7, 5, 6, 7, 4
    Again 14, 39
    Again 13, 40
    Again 13, 42
    Again 14, 43
    Voiced 14, 44, 17, 20, 9, 3, 5, 10, 6, 4, 7, 6
    Again 13, 46
    Voiced 12, 47, 16, 24, 7, 4, 7, 10, 4, 5, 7, 5
    Again 12, 47
    Voiced 11, 48, 15, 23, 5, 4, 8, 11, 5, 5, 6, 4
    Voiced 9, 48, 15, 25, 2, 8, 10, 8, 5, 6, 4, 2
    Voiced 7, 48, 16, 29, 1, 9, 8, 4, 9, 6, 3, 1
    Voiced 7, 48, 16, 27, 5, 4, 5, 5, 8, 3, 4, 3
    Voiced 5, 48, 17, 26, 4, 6, 4, 1, 4, 3, 4, 5
    EndSpeech
.endproc

;; Says "WHICH": speech address $78F4.
.proc SayWhich
    BeginSpeech
    Unvoiced 3, 10, 18, 7, 9
    Unvoiced 5, 12, 19, 7, 7
    Again 5, 0
    Voiced 9, 34, 7, 16, 11, 10, 4, 6, 3, 4, 5, 4
    Again 10, 34
    Voiced 13, 35, 16, 15, 7, 5, 6, 11, 8, 6, 4, 5
    Again 13, 36
    Again 14, 39
    Voiced 12, 42, 17, 18, 7, 2, 7, 9, 8, 6, 3, 3
    Again 4, 42
    Silence
    Silence
    Silence
    Unvoiced 6, 29, 27, 11, 7
    Again 5, 0
    Again 5, 0
    Again 5, 0
    Again 4, 0
    Again 4, 0
    EndSpeech
    .res 2
.endproc

;; Says "WHITE": speech address $7924.
.proc SayWhite
    BeginSpeech
    Unvoiced 1, 12, 21, 7, 6
    Silence
    Voiced 10, 37, 8, 18, 12, 15, 5, 2, 3, 4, 5, 2
    Voiced 12, 37, 11, 15, 9, 15, 7, 3, 3, 5, 5, 4
    Voiced 13, 37, 13, 18, 10, 15, 4, 3, 8, 5, 5, 5
    Voiced 14, 37, 14, 21, 10, 13, 6, 4, 7, 5, 4, 5
    Voiced 14, 37, 16, 23, 9, 11, 7, 4, 8, 5, 4, 4
    Voiced 14, 38, 18, 24, 9, 9, 6, 4, 5, 5, 4, 5
    Voiced 14, 40, 21, 24, 8, 6, 5, 6, 7, 4, 5, 5
    Again 14, 43
    Voiced 9, 45, 18, 16, 3, 4, 8, 8, 10, 5, 1, 5
    Silence
    Silence
    Silence
    Silence
    Unvoiced 2, 6, 21, 11, 4
    Unvoiced 7, 22, 11, 10, 6
    Unvoiced 3, 7, 15, 9, 6
    EndSpeech
.endproc

;; Says "WHO": speech address $7969.
.proc SayWho
    BeginSpeech
    Silence
    Silence
    Unvoiced 1, 10, 17, 9, 5
    Unvoiced 1, 11, 10, 11, 3
    Unvoiced 6, 10, 13, 11, 4
    Voiced 10, 36, 7, 17, 8, 9, 8, 4, 7, 4, 4, 2
    Voiced 13, 34, 14, 9, 8, 9, 7, 7, 5, 4, 7, 4
    Voiced 12, 34, 12, 8, 9, 10, 8, 8, 5, 4, 7, 3
    Voiced 11, 35, 12, 8, 9, 11, 5, 8, 3, 6, 6, 4
    Again 11, 36
    Voiced 10, 38, 15, 4, 7, 12, 6, 10, 2, 4, 6, 7
    Again 10, 42
    Again 10, 44
    Again 10, 45
    Voiced 8, 46, 12, 7, 10, 10, 4, 7, 1, 5, 7, 7
    Voiced 7, 47, 8, 11, 12, 9, 4, 7, 3, 6, 5, 4
    Voiced 5, 48, 4, 20, 12, 7, 5, 6, 7, 5, 4, 3
    Voiced 5, 49, 9, 11, 10, 7, 6, 5, 5, 3, 3, 4
    EndSpeech
.endproc

;; Says "WHY": speech address $79B4.
.proc SayWhy
    BeginSpeech
    Unvoiced 3, 8, 16, 8, 8
    Unvoiced 3, 9, 15, 11, 9
    Voiced 9, 7, 19, 11, 2, 10, 14, 4, 4, 3, 2, 4
    Voiced 14, 39, 12, 14, 9, 15, 7, 1, 4, 5, 5, 4
    Voiced 14, 38, 14, 13, 9, 15, 7, 2, 4, 6, 5, 4
    Voiced 14, 39, 14, 15, 11, 14, 5, 2, 8, 5, 4, 4
    Again 13, 40
    Again 14, 42
    Again 14, 42
    Voiced 14, 43, 15, 17, 11, 10, 6, 6, 6, 4, 4, 5
    Again 14, 46
    Voiced 14, 46, 17, 19, 7, 10, 7, 6, 6, 5, 4, 4
    Again 14, 47
    Voiced 13, 47, 18, 21, 7, 6, 6, 7, 9, 6, 2, 4
    Again 12, 47
    Voiced 12, 48, 18, 20, 6, 5, 5, 10, 9, 5, 2, 4
    Voiced 11, 48, 18, 17, 3, 7, 7, 7, 12, 4, 0, 4
    Voiced 9, 48, 19, 15, 3, 5, 8, 10, 9, 4, 0, 2
    Voiced 7, 48, 20, 22, 2, 2, 6, 6, 10, 5, 1, 5
    Silence
    Silence
    Silence
    Silence
    Voiced 2, 46, 16, 12, 9, 7, 7, 6, 9, 3, 5, 4
    EndSpeech
.endproc

;; Says "WILL": speech address $7A11.
.proc SayWill
    BeginSpeech
    Voiced 3, 37, 3, 16, 11, 10, 9, 7, 8, 2, 3, 2
    Voiced 4, 44, 2, 20, 12, 11, 8, 4, 6, 1, 3, 2
    Voiced 6, 42, 6, 14, 12, 15, 3, 3, 1, 4, 4, 5
    Voiced 10, 43, 8, 12, 10, 15, 6, 4, 1, 5, 6, 5
    Voiced 13, 42, 12, 13, 9, 11, 3, 6, 5, 6, 7, 6
    Voiced 14, 42, 14, 13, 7, 7, 9, 4, 10, 6, 3, 3
    Again 14, 40
    Again 14, 40
    Voiced 13, 42, 13, 12, 11, 9, 7, 4, 8, 7, 3, 3
    Again 13, 42
    Again 13, 43
    Voiced 12, 44, 12, 13, 10, 13, 7, 0, 9, 5, 4, 5
    Again 12, 45
    Again 11, 45
    Voiced 10, 45, 8, 17, 12, 13, 6, 2, 8, 3, 4, 4
    Voiced 7, 45, 6, 29, 11, 10, 3, 1, 10, 3, 3, 6
    Voiced 7, 46, 6, 28, 11, 9, 1, 5, 8, 3, 4, 3
    Voiced 6, 46, 6, 25, 11, 10, 2, 3, 9, 3, 4, 3
    Voiced 5, 46, 7, 13, 12, 10, 7, 4, 7, 1, 3, 3
    EndSpeech
.endproc

;; Says "WITH": speech address $7A6B.
.proc SayWith
    BeginSpeech
    Voiced 6, 45, 6, 14, 11, 14, 6, 5, 0, 3, 3, 3
    Again 6, 45
    Again 8, 44
    Voiced 10, 42, 12, 7, 8, 15, 7, 6, 0, 2, 4, 7
    Voiced 13, 42, 13, 8, 9, 12, 4, 4, 6, 4, 5, 7
    Voiced 13, 39, 12, 12, 7, 9, 8, 10, 6, 5, 6, 4
    Voiced 13, 39, 14, 12, 6, 8, 8, 14, 8, 6, 3, 1
    Again 12, 40
    Again 12, 42
    Again 12, 44
    Again 9, 45
    Unvoiced 1, 7, 11, 7, 4
    Unvoiced 2, 15, 12, 7, 4
    Unvoiced 2, 16, 10, 7, 5
    Unvoiced 2, 17, 10, 7, 6
    Unvoiced 2, 17, 11, 7, 6
    Unvoiced 3, 13, 13, 7, 6
    EndSpeech
    .res 2
.endproc

;; Says "WORD": speech address $7AAB.
.proc SayWord
    BeginSpeech
    Voiced 8, 44, 6, 13, 13, 15, 6, 0, 3, 4, 3, 7
    Voiced 9, 42, 5, 29, 9, 7, 2, 6, 8, 4, 7, 3
    Voiced 10, 42, 7, 29, 4, 6, 7, 6, 9, 5, 7, 1
    Voiced 10, 40, 7, 26, 7, 4, 9, 8, 4, 5, 6, 2
    Voiced 10, 40, 9, 21, 9, 4, 9, 12, 3, 4, 6, 4
    Again 10, 40
    Again 10, 42
    Voiced 11, 42, 13, 20, 8, 1, 8, 13, 3, 4, 7, 4
    Again 11, 44
    Voiced 12, 44, 16, 19, 11, 2, 3, 11, 6, 2, 7, 7
    Again 12, 45
    Voiced 13, 45, 17, 17, 11, 3, 2, 9, 7, 2, 7, 7
    Voiced 13, 45, 18, 16, 11, 4, 1, 7, 10, 3, 5, 7
    Voiced 10, 45, 17, 25, 8, 3, 1, 8, 6, 4, 4, 7
    Voiced 5, 45, 5, 17, 5, 5, 11, 8, 12, 2, 3, 3
    Again 5, 46
    Voiced 4, 46, 4, 16, 7, 5, 8, 11, 11, 3, 3, 2
    Again 5, 47
    Again 5, 47
    Again 3, 47
    Silence
    Silence
    Silence
    Silence
    Voiced 2, 44, 18, 12, 9, 6, 8, 6, 4, 3, 3, 4
    EndSpeech
.endproc

;; Says "WORDS": speech address $7B0A.
.proc SayWords
    BeginSpeech
    Voiced 5, 40, 3, 17, 12, 10, 10, 5, 6, 2, 3, 4
    Voiced 7, 43, 7, 15, 13, 15, 5, 1, 2, 4, 4, 7
    Voiced 10, 42, 6, 19, 11, 11, 6, 6, 3, 3, 5, 7
    Voiced 12, 42, 9, 23, 7, 8, 6, 7, 2, 3, 7, 7
    Voiced 12, 40, 9, 19, 8, 6, 9, 11, 4, 2, 7, 7
    Voiced 11, 40, 10, 20, 10, 3, 7, 11, 4, 2, 7, 7
    Voiced 10, 42, 9, 22, 7, 2, 14, 8, 2, 5, 5, 2
    Again 9, 42
    Voiced 9, 43, 9, 20, 8, 2, 13, 11, 2, 4, 5, 3
    Voiced 10, 44, 13, 23, 7, 1, 7, 13, 4, 3, 7, 5
    Again 10, 44
    Voiced 11, 45, 15, 23, 9, 1, 4, 12, 6, 2, 7, 7
    Voiced 11, 45, 16, 23, 8, 3, 2, 10, 8, 2, 6, 7
    Voiced 6, 46, 2, 18, 7, 6, 9, 9, 10, 3, 3, 2
    Again 4, 45
    Again 4, 45
    Voiced 4, 45, 3, 17, 8, 5, 8, 10, 11, 3, 3, 3
    Voiced 5, 47, 7, 8, 9, 7, 8, 7, 10, 3, 4, 4
    Unvoiced 4, 30, 16, 5, 6
    Again 5, 0
    Again 6, 0
    Again 5, 0
    Again 6, 0
    Unvoiced 5, 29, 9, 4, 5
    EndSpeech
.endproc

;; Says "WORK": speech address $7B75.
.proc SayWork
    BeginSpeech
    Voiced 5, 44, 3, 20, 13, 12, 7, 3, 5, 3, 3, 2
    Voiced 8, 45, 8, 11, 10, 15, 6, 5, 0, 2, 5, 4
    Voiced 10, 45, 10, 12, 10, 15, 7, 5, 0, 2, 4, 7
    Voiced 13, 43, 12, 12, 9, 12, 8, 9, 3, 2, 2, 7
    Voiced 14, 42, 14, 10, 10, 9, 7, 11, 5, 2, 2, 7
    Voiced 14, 42, 12, 14, 10, 9, 4, 10, 6, 1, 6, 7
    Voiced 12, 42, 12, 22, 9, 2, 8, 11, 4, 2, 7, 7
    Again 12, 42
    Voiced 11, 42, 13, 20, 11, 1, 5, 12, 7, 1, 7, 7
    Voiced 10, 42, 14, 24, 9, 1, 5, 12, 5, 2, 7, 5
    Voiced 10, 42, 18, 13, 9, 7, 7, 3, 6, 2, 4, 4
    Silence
    Silence
    Unvoiced 8, 13, 17, 6, 3
    Again 7, 0
    EndSpeech
.endproc

;; Says "WORKING": speech address $7BBC.
.proc SayWorking
    BeginSpeech
    Voiced 5, 45, 4, 18, 11, 11, 6, 5, 4, 2, 4, 3
    Voiced 9, 46, 9, 14, 10, 13, 8, 6, 0, 3, 4, 7
    Voiced 12, 43, 9, 18, 10, 11, 6, 6, 2, 3, 5, 7
    Voiced 14, 42, 11, 16, 10, 7, 7, 10, 3, 2, 4, 7
    Voiced 14, 42, 13, 13, 12, 8, 4, 11, 5, 2, 4, 7
    Voiced 14, 42, 12, 18, 12, 4, 5, 11, 6, 1, 6, 7
    Voiced 13, 40, 14, 19, 10, 2, 5, 12, 5, 2, 7, 7
    Again 10, 40
    Unvoiced 4, 13, 8, 4, 7
    Again 4, 0
    Again 4, 0
    Unvoiced 8, 13, 6, 6, 7
    Voiced 13, 42, 25, 17, 8, 6, 1, 6, 6, 6, 5, 3
    Again 14, 44
    Again 13, 45
    Voiced 11, 46, 22, 14, 6, 3, 3, 9, 8, 4, 2, 2
    Voiced 10, 47, 16, 13, 3, 4, 10, 9, 7, 3, 2, 4
    Voiced 6, 47, 7, 13, 8, 7, 12, 5, 7, 3, 1, 2
    Voiced 6, 47, 7, 13, 6, 8, 12, 3, 8, 3, 3, 2
    Voiced 5, 47, 7, 12, 6, 10, 13, 3, 9, 3, 3, 3
    Voiced 4, 47, 9, 12, 5, 9, 14, 3, 8, 3, 3, 2
    Voiced 4, 47, 13, 12, 0, 9, 11, 4, 9, 3, 4, 3
    Voiced 3, 46, 15, 12, 2, 5, 8, 3, 6, 3, 3, 3
    Voiced 4, 47, 19, 19, 5, 5, 7, 1, 4, 3, 3, 4
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "RIGHT" or "WRITE": speech address $7C38.
.proc SayRight
    BeginSpeech
    Voiced 4, 45, 6, 16, 9, 7, 7, 3, 8, 3, 4, 3
    Voiced 4, 43, 5, 24, 8, 4, 8, 6, 9, 3, 4, 3
    Voiced 5, 43, 5, 24, 7, 4, 8, 11, 8, 2, 4, 4
    Voiced 6, 44, 7, 26, 5, 3, 8, 12, 6, 3, 4, 4
    Voiced 9, 44, 11, 28, 1, 9, 10, 5, 4, 3, 5, 7
    Voiced 13, 43, 12, 17, 10, 12, 7, 3, 5, 6, 3, 6
    Again 14, 43
    Voiced 14, 42, 16, 19, 9, 9, 7, 3, 11, 4, 3, 4
    Again 14, 42
    Voiced 14, 42, 17, 21, 9, 9, 6, 4, 11, 4, 3, 5
    Voiced 14, 43, 18, 24, 7, 9, 3, 7, 9, 5, 3, 5
    Voiced 14, 44, 19, 20, 4, 4, 6, 8, 10, 5, 2, 2
    Again 12, 46
    Voiced 9, 47, 18, 19, 3, 4, 8, 11, 10, 5, 0, 3
    Voiced 6, 48, 12, 9, 6, 4, 9, 9, 7, 3, 2, 0
    Silence
    Silence
    Silence
    Unvoiced 5, 23, 10, 7, 8
    EndSpeech
.endproc

;; Says "X": speech address $7C8D.
.proc SayLetterX
    BeginSpeech
    Voiced 10, 40, 20, 17, 10, 6, 4, 6, 8, 7, 5, 4
    Again 14, 42
    Voiced 14, 43, 18, 20, 8, 6, 6, 5, 11, 6, 3, 4
    Again 14, 43
    Again 14, 43
    Again 12, 44
    Again 8, 45
    Silence
    Silence
    Silence
    Silence
    Silence
    Silence
    Unvoiced 6, 30, 18, 7, 6
    Unvoiced 5, 31, 21, 5, 7
    Again 4, 0
    Again 3, 0
    Again 3, 0
    Again 1, 0
    Again 1, 0
    EndSpeech
.endproc

;; Says "Y": speech address $7CB2.
.proc SayLetterY
    BeginSpeech
    Voiced 4, 46, 3, 15, 11, 15, 5, 0, 6, 3, 3, 5
    Voiced 7, 44, 7, 14, 9, 15, 6, 4, 2, 3, 5, 4
    Voiced 10, 44, 8, 17, 11, 15, 3, 4, 3, 4, 7, 4
    Voiced 13, 43, 11, 21, 13, 10, 5, 4, 8, 5, 4, 5
    Again 13, 43
    Again 13, 43
    Voiced 14, 43, 16, 12, 12, 13, 6, 5, 7, 5, 2, 4
    Again 14, 43
    Voiced 13, 43, 15, 16, 12, 10, 6, 6, 8, 5, 2, 4
    Voiced 13, 43, 17, 16, 13, 8, 5, 9, 5, 5, 3, 2
    Again 13, 42
    Voiced 12, 42, 16, 21, 5, 6, 5, 10, 11, 3, 3, 3
    Again 11, 42
    Again 9, 42
    Voiced 9, 42, 18, 17, 4, 5, 3, 7, 10, 4, 2, 2
    Again 6, 42
    Again 5, 42
    EndSpeech
    .res 2
.endproc

;; Says "YELLOW": speech address $7CF8.
.proc SayYellow
    BeginSpeech
    Voiced 7, 46, 27, 18, 0, 4, 4, 7, 11, 7, 2, 2
    Again 8, 46
    Voiced 9, 46, 25, 15, 0, 5, 4, 7, 12, 7, 2, 2
    Voiced 10, 44, 24, 11, 4, 5, 2, 7, 13, 7, 4, 3
    Voiced 14, 42, 21, 13, 7, 5, 3, 8, 11, 6, 5, 4
    Voiced 14, 40, 17, 15, 6, 8, 7, 8, 9, 6, 4, 3
    Voiced 14, 40, 16, 15, 7, 11, 7, 6, 7, 5, 5, 3
    Voiced 12, 40, 15, 14, 7, 12, 9, 3, 8, 5, 4, 4
    Voiced 10, 42, 16, 13, 7, 13, 10, 4, 3, 5, 5, 6
    Again 11, 44
    Again 13, 44
    Voiced 11, 46, 10, 19, 9, 15, 5, 5, 4, 5, 5, 4
    Again 10, 47
    Voiced 8, 47, 9, 19, 12, 14, 3, 6, 4, 5, 5, 4
    Voiced 6, 48, 7, 24, 11, 10, 4, 6, 3, 5, 5, 2
    Voiced 5, 48, 7, 20, 13, 10, 4, 6, 5, 2, 6, 2
    Voiced 5, 48, 13, 16, 4, 9, 12, 6, 7, 1, 3, 3
    Voiced 4, 47, 15, 17, 4, 3, 7, 3, 7, 4, 5, 4
    EndSpeech
    .res 2
.endproc

;; Says "YES": speech address $7D58.
.proc SayYes
    BeginSpeech
    Voiced 5, 42, 25, 14, 0, 5, 4, 10, 12, 6, 2, 3
    Again 8, 44
    Again 10, 45
    Voiced 13, 45, 25, 21, 7, 6, 0, 3, 6, 7, 5, 5
    Voiced 14, 44, 20, 17, 7, 5, 5, 8, 8, 7, 5, 4
    Again 14, 45
    Voiced 14, 45, 20, 19, 7, 7, 5, 6, 7, 6, 4, 5
    Voiced 13, 45, 17, 22, 7, 9, 3, 5, 13, 3, 3, 5
    Again 12, 43
    Voiced 11, 42, 16, 24, 8, 9, 1, 6, 11, 3, 3, 4
    Voiced 8, 42, 13, 17, 7, 5, 4, 6, 11, 4, 2, 0
    Again 8, 39
    Unvoiced 6, 31, 12, 4, 6
    Again 5, 0
    Again 5, 0
    Again 4, 0
    Again 3, 0
    Again 2, 0
    Again 2, 0
    Again 1, 0
    EndSpeech
.endproc

;; Says "YET": speech address $7D99.
.proc SayYet
    BeginSpeech
    Voiced 7, 47, 25, 13, 0, 6, 3, 9, 13, 6, 1, 2
    Again 8, 48
    Voiced 10, 47, 23, 16, 6, 4, 0, 8, 11, 7, 3, 4
    Voiced 13, 47, 21, 18, 6, 4, 1, 8, 10, 7, 4, 3
    Voiced 14, 47, 22, 21, 9, 6, 2, 5, 3, 7, 6, 7
    Voiced 14, 45, 20, 21, 6, 8, 6, 6, 7, 7, 4, 5
    Again 14, 46
    Again 14, 45
    Voiced 13, 44, 17, 19, 5, 10, 4, 7, 10, 6, 3, 4
    Voiced 10, 43, 17, 17, 4, 12, 5, 6, 13, 4, 4, 1
    Voiced 3, 39, 9, 10, 7, 6, 11, 6, 7, 3, 4, 2
    Silence
    Silence
    Unvoiced 5, 19, 11, 7, 6
    Unvoiced 4, 18, 17, 9, 3
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "YOU WIN": speech address $7DDB.
.proc SayYouWin
    BeginSpeech
    Voiced 6, 38, 20, 8, 2, 5, 4, 13, 13, 5, 1, 3
    Voiced 9, 45, 24, 16, 1, 4, 3, 6, 10, 7, 3, 3
    Voiced 10, 46, 23, 18, 2, 4, 1, 8, 10, 7, 3, 2
    Voiced 14, 44, 21, 22, 7, 4, 0, 7, 7, 7, 5, 5
    Voiced 14, 42, 22, 22, 10, 6, 0, 6, 1, 5, 7, 7
    Voiced 12, 38, 17, 13, 5, 5, 5, 10, 5, 7, 6, 4
    Voiced 10, 35, 7, 12, 11, 10, 12, 1, 4, 5, 4, 6
    Again 9, 34
    Again 9, 35
    Again 8, 36
    Voiced 7, 38, 6, 14, 15, 8, 6, 3, 4, 5, 4, 5
    Voiced 11, 39, 12, 9, 9, 12, 6, 6, 1, 4, 6, 5
    Voiced 14, 42, 19, 8, 7, 9, 6, 10, 1, 5, 6, 5
    Voiced 14, 43, 21, 17, 9, 5, 5, 8, 4, 6, 5, 4
    Again 14, 44
    Again 14, 45
    Again 14, 45
    Again 14, 45
    Voiced 9, 46, 9, 13, 6, 6, 7, 7, 7, 5, 4, 3
    Again 7, 45
    Voiced 5, 45, 5, 16, 6, 8, 6, 9, 10, 4, 2, 3
    Voiced 5, 44, 5, 15, 7, 10, 5, 8, 12, 2, 3, 3
    Voiced 4, 43, 2, 19, 8, 9, 7, 9, 11, 3, 3, 4
    Voiced 4, 42, 3, 14, 9, 11, 9, 6, 10, 2, 3, 4
    EndSpeech
    .res 2
.endproc

;; Says "YOUR": speech address $7E4D.
.proc SayYour
    BeginSpeech
    Voiced 6, 42, 24, 11, 0, 6, 4, 9, 11, 7, 2, 2
    Again 7, 42
    Again 8, 42
    Again 9, 42
    Voiced 12, 42, 17, 15, 5, 7, 4, 8, 6, 6, 6, 4
    Again 11, 42
    Voiced 11, 42, 13, 17, 6, 8, 10, 7, 3, 2, 4, 7
    Again 11, 43
    Again 11, 44
    Voiced 9, 46, 10, 25, 4, 9, 13, 4, 5, 4, 6, 5
    Again 9, 48
    Voiced 9, 48, 12, 26, 4, 7, 13, 6, 4, 4, 7, 4
    Voiced 9, 48, 11, 24, 4, 6, 15, 3, 9, 2, 6, 2
    Voiced 10, 48, 13, 23, 4, 4, 13, 6, 7, 2, 5, 3
    Voiced 7, 48, 16, 26, 2, 3, 8, 5, 8, 2, 6, 3
    Voiced 6, 48, 10, 18, 6, 5, 8, 7, 7, 3, 3, 2
    Voiced 4, 48, 12, 17, 5, 3, 8, 6, 7, 3, 5, 4
    Silence
    EndSpeech
    .res 2
.endproc

;; Says "Z": speech address $7E99.
.proc SayLetterZ
    BeginSpeech
    Voiced 10, 42, 18, 4, 8, 6, 6, 3, 9, 4, 7, 3
    Voiced 12, 43, 27, 7, 7, 6, 5, 3, 3, 3, 7, 5
    Again 13, 44
    Voiced 11, 44, 31, 15, 6, 5, 6, 1, 5, 3, 5, 6
    Voiced 13, 40, 23, 12, 10, 5, 4, 3, 4, 5, 7, 4
    Voiced 14, 39, 20, 19, 9, 4, 4, 3, 6, 6, 6, 3
    Voiced 14, 38, 21, 18, 7, 1, 3, 8, 9, 7, 4, 4
    Again 14, 38
    Voiced 13, 39, 21, 17, 4, 1, 4, 9, 11, 6, 3, 4
    Again 13, 42
    Again 12, 42
    Again 12, 44
    Again 11, 46
    Voiced 8, 46, 19, 14, 2, 3, 8, 11, 12, 6, 1, 3
    EndSpeech
.endproc

    ; The rest of the second chip is empty.
    .res VOCABULARY_SIZE - *
