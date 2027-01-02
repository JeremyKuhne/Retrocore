---
title: TRS-80 Model 100 and Tandy 102
short: Model 100
maker: Radio Shack
group: Tandy and Radio Shack
order: 4
years: 1983 and 1986
machines: trs80-model100, tandy102
search: model 100
border: #aab59b
ink: #1c2415
screen: model-100.png
aspect: 240/64
ready: It shows a menu, with **BASIC** chosen. Press Enter, and it is ready when you see **Ok**.
end: When the picture is finished, press any key to get back to your program.
change: To stretch both waves, type these two lines:
line: 30 PSET(X,31-28*SIN(X/38))|40 PSET(X,31-28*COS(X/38))
summary: A computer for the briefcase, with a real keyboard, eight lines of text and a battery. Reporters loved it.
guide: Trs80Model100.md
---
```listing
10 CLS
20 FOR X=0 TO 239
30 PSET(X,31-28*SIN(X/19))
40 PSET(X,31-28*COS(X/19))
50 NEXT
60 IF INKEY$="" THEN 60
RUN
```

## The other programs in its menu

**TEXT** is a small word processor, **SCHEDL** and **ADDRSS** look things up in notes that you write with it, and **TELCOM** is for
a modem. **F8** goes back to the menu. What you write stays in the machine's memory between sessions, as its battery kept it, once you have saved the machine.

## Keys that differ

**F1** to **F8** are its function keys. BREAK, LABEL and the others are buttons under the keyboard icon.
