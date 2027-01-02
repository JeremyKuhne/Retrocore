---
title: BBC Micro
maker: Acorn
group: Britain
order: 3
home: 5
years: 1981
machines: bbcb, bbca
search: bbc micro model b
border: #000
screen: bbc-micro.png
ready: It is ready when you see **&gt;**.
end: Press **Esc** to stop it. (The [Model A](#the-model-a) needs another mode.)
change: To draw lines instead of triangles, type this one:
line: 40 PLOT 5,RND(1279),RND(1023)
summary: Made for a television series about computers, and found in most British schools.
guide: BbcMicro.md
---
```listing
10 MODE 2
20 REPEAT
30 GCOL 0,RND(7)
40 PLOT 85,RND(1279),RND(1023)
50 UNTIL FALSE
RUN
```

## Keys that differ

**Esc** is ESCAPE. **Ctrl+F12** is BREAK, and **Shift+Ctrl+F12** starts the disk in the drive.

## The Model A

It has 16 KB, too little for `MODE 2`. Use `MODE 5` in line 10, for four colors.
