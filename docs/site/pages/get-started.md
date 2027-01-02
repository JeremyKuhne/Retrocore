---
title: Get started
nav: start
summary: From the download to your first program, in about ten minutes. You need no disks and no other files.
---
Choose your computer: [Windows](#windows), [Mac](#mac) or [Linux](#linux). Retrocore is free.

## Windows

You need Windows 10 or 11 on a 64-bit PC from about the last ten years. (Its processor needs AVX2. Retrocore tells you if it doesn't have it.)

1. <a class="get" href="{{windows}}">Download for Windows</a>
2. Open the downloaded file, **RetrocoreDesktop-win-Setup.exe**.
3. Windows may say **Windows protected your PC**, as it does for apps it hasn't seen often. Select **More info**, and then **Run anyway**.
4. Retrocore installs for your account only, so it doesn't need an administrator, and then opens. After that, you'll find it in the Start menu.

Now [start a computer](#start-a-computer).

## Mac

You need macOS 14 or later on a Mac with Apple silicon, which is an M1 or later.

1. <a class="get" href="{{mac}}">Download for Mac</a>
2. Open the downloaded file, **RetrocoreDesktop-osx-Setup.pkg**. macOS says that it didn't open the file, because Apple hasn't checked it. Select **Done** or **OK**.
3. Open **System Settings**, and then **Privacy & Security**. Scroll down to the line about RetrocoreDesktop, and select **Open Anyway**. macOS may ask once more, and for your password.
4. Follow the installer, and then open **Retrocore** from your Applications folder.

Now [start a computer](#start-a-computer).

## Linux

You need a 64-bit PC with a system from 2024 or later, such as Ubuntu 24.04, Debian 13 or Fedora 40. (It needs glibc 2.38, and AVX2.)

1. <a class="get" href="{{linux}}">Download for Linux</a>
2. Make the file executable. In most file managers that is in the file's **Properties**. In a terminal it is:

   ```
   chmod +x RetrocoreDesktop.AppImage
   ```

3. Open the file. There is nothing to install, so keep it wherever you like.

## Start a computer

These steps use a Commodore 64, which is ready at once. Any other computer that is [ready to type on](machines.md) starts in the same way.

1. Retrocore opens with its **Machine Library** on the left, and an Apple IIe that is off. Select **New Machine**, the small computer with a plus, at the top.

   <img class="wide" src="images/app/library.png" alt="The top of the Retrocore window. The New Machine button, a small computer with a plus, is circled beside the title Machine Library.">

2. Type `c64` in the search box, and press Enter to choose the **Commodore 64**.

   <img class="wide" src="images/app/picker.png" alt="The New Machine window with c64 typed in its search box and Commodore 64 first in the list.">

3. Select **Start This Machine**.
4. Click the blue screen. The pane on the left closes, and what you type goes to the Commodore 64. It is ready when you see **READY.**

If the Machine Library isn't there, select <img class="icon" src="images/app/machine-library.png" alt="the icon of books and a computer"> at the left edge of the window.

## Type a program

Type these lines, and press Enter after each one. Or select **Copy**, and paste them on the Commodore 64 with Shift+Insert or a right click, or Command+V on a Mac.

```listing
10 PRINT CHR$(205.5+RND(1));
20 GOTO 10
RUN
```

The screen fills with a maze. The program prints one of two slanted lines at random, again and again, and it never ends by itself.

<img class="wide" src="images/app/commodore-64.png" alt="The Commodore 64's screen with the program at the top and a maze below it.">

## Stop it and change it

Press **Esc**, the Commodore 64's Run/Stop key. It says **BREAK IN 10**, and then **READY.**

To change a line, type it again with the same number. This one makes the maze lean to one side:

```listing
10 PRINT CHR$(205.3+RND(1));
RUN
```

Type `LIST` and press Enter to see the whole program.

Some keys aren't where they are on your keyboard. Select the keyboard icon <img class="icon" src="images/app/keys.png" alt=""> at the bottom right of the window to see where they are, on any machine.

## Save your program

1. Stop the program with Esc, and select the icon with lines and a pencil <img class="icon" src="images/app/basic-program.png" alt="">, **BASIC program**, at the bottom right of the window. It shows your program as text, which you can also
   edit here. **Run** (F5) puts your changes on the machine and runs them.

   <img class="wide" src="images/app/basic.png" alt="The BASIC program window over the Commodore 64's screen, with the program's two lines.">

2. Press **Ctrl+Shift+S** (Command+Shift+S on a Mac), or select the last of the four icons at its top left, **Save to a File**. Choose a name and a folder.

To continue another day, start the same kind of machine, open **BASIC program** again, and press **Ctrl+O** (Command+O) to open your file. Then press F5.

On machines without this window, the icon is missing or dim. Save to a tape or a disk there, as people did then.

## What next

- [Find the computer you had](machines.md). Most have a page with a program of their own.
- [Use your old disks and tapes](disks-and-tapes.md), if you have copies of them as files.
- [Where do I get software?](disks-and-tapes.md#where-do-i-get-software)
- To keep a machine with what you changed on it, open its **...** menu in the pane on the left, and select **Save as Machine...**
- Retrocore looks for newer versions only if you ask it to, under the gear icon, in **About Retrocore**.

Something doesn't work? [Tell us]({{repository}}/issues).
