# Libraries

A library is a folder of disks, tapes and other images that machines are built from. `retrocore library` makes one, says
what its images are, finds them, and packs the library to give to someone. A drive's **Insert** in Retrocore Desktop and
VS Code then lists the images by their titles. [Devices](Devices.md#libraries) has how machines use them.

```text
> retrocore library create "OS Disks"
OS Disks is an archive at C:\Disks\OS Disks.

> retrocore library add "OS Disks" master.dsk --title "Apple DOS" --release 3.3 --platform "Apple II" --label "System Master" --use startup
> retrocore library set "OS Disks" "Apple DOS" publisher="Apple Computer" year=1980 kind=system tags=dos,system

> retrocore library find dos
Apple DOS (Apple Computer, 1980, system, OS Disks)  6ef8cde1
  Apple II, 3.3  ce7fbfd1
    System Master: Apple DOS/master.dsk  c165a4af
```

A library is named by its name or its folder. A title, release, image or start is named by its id, the first four or more
characters of one, a title's name or an image's path. `--title` takes a name, or the eight characters that `find` shows.

| Command | What it does |
| --- | --- |
| `list` | Lists the libraries on this PC |
| `create <folder>` | Makes a folder an [archive](Devices.md#archives), or with `--shared` a shared library, and lists it. `--compress` makes an archive that [stores its images compressed](#compressed-libraries) |
| `add <library> <image>...` | Copies images into the library, under a title, which it makes when there is none of that name. An image the library already has is not copied again. Without `--title`, the title is what the first image says of itself, or its file's name |
| `attach <library> <entry> <file>...` | Adds [cheat sheets, manuals and pictures](#cheat-sheets-manuals-and-pictures) to a title or a release |
| `sort <library> [<path>...]` | Sorts files, folders, zips, `.gz` images and ShrinkIt archives into titles, or the library's own images in no title, and says what they would be. `--add` [adds them](#sorting-many-images) |
| `find [<word>...]` | Finds the titles that have every word, and images in no title. `--platform` and `--kind` find only titles |
| `show <library> [<entry>]` | Shows a library's titles, or all that it says of one entry |
| `set <library> [<entry>] <detail>=<value>...` | Sets details of an entry, or of the library itself. No value takes a detail out |
| `start <library> <entry>` | Says [how a release starts](#how-a-release-starts) |
| `test <library> <entry>` | [Starts it](#testing-a-start) without a window, and gives what its screen shows |
| `machines [<machine>]` | Lists the machines a start can name, or a machine's settings and their values |
| `accept <library> [<entry>]` | Accepts the details an agent filled in |
| `remove <library> <entry>` | Takes an entry out of the titles. Its images stay in the folder |
| `check <library>` | Says what is missing, changed, moved or there twice, and which starts can't work, with an exit code of 1 when something is |
| `pack <library> <zip>` | Zips the library, or with `--details-only` what it says and its images' hashes, without the images. `--name` and `--version` are what the pack says, and leave the library as it is. A library with no `id` yet gets one, by which `replace` knows its later packs |
| `use <folder or zip>` | Lists a folder that is a library already, or [a .zip file](#packs), where it is |
| `extract <library> <folder>` | Extracts a library that is a .zip file to a folder, which takes its place in the list |
| `compare <library> <zip>` | Says how another version of a library that is a .zip file differs from it |
| `replace <library> <zip>` | Uses that version instead, and says the same |
| `compress <library>` | Compresses an archive's images, and those added from then on; `--undo` [unpacks them](#compressed-libraries) again |
| `fill <library> <path>...` | Looks for the library's [missing images](#missing-images) in files, folders and zips of yours, and copies them in |

`list`, `sort`, `find`, `show`, `check`, `test` and `machines` take `--json`.

## Titles, releases and images

A **title** is a work, such as Apple DOS. A **release** is one edition of it for one platform, such as 3.3 for the Apple
II. A release has its **images** in order. Two releases can have the same image. An image in no title can still be used,
under its file's name. One that is moved in the library keeps its title, unless it is larger than 64 MB; `check` says
where such a one is now.

| Entry | Details |
| --- | --- |
| Library | `author`, `version`, `origin`, `rights`, `notes` |
| Title | `name`, `publisher`, `developer`, `year`, `kind`, `system`, `tags`, `notes`, `origin`, `rights` |
| Release | `name`, `platform`, `machines`, `version`, `publisher`, `year`, `language`, `tags`, `notes`, `origin`, `rights` |
| Image | `label`, `side`, `use`, `originalName`, `notes`, `origin` |
| Start | `name`, `notes`, and what `start` gives it |

`machines` are the catalog's machine ids, such as `apple2-iie`. A release with some is listed only for those machines.
`tags` and `machines` are lists, with commas between. `use` says what a system's disk is for, such as `startup` or
`install`, and `origin` where something is from, such as a web address.

## Cheat sheets, manuals and pictures

A title or a release can have more than images: files that go with it, which are ordinary files in the library's folder. `attach`
copies them there, into the title's folder, or lists one that is there already.

| `--kind` | What it can be |
| --- | --- |
| `cheat-sheet` | Markdown (`.md`), at most 1 MB. What a Markdown file is without `--kind` |
| `manual` | A PDF, Markdown or a picture. What a PDF is without `--kind` |
| `map` | A picture or a PDF |
| `box`, `label`, `screenshot` | A picture: `.png`, `.jpg` or `.gif` |

```
> retrocore library attach "Games" "Sample Adventure" keys.md
Cheat sheet: Sample Adventure/keys.md  90b1c2d3
> retrocore library test "Games" "Sample Adventure" --picture title.png
> retrocore library attach "Games" "Sample Adventure" title.png --kind screenshot
```

`--name` is what to show it as, `--origin` is as for `add`, and `--from` says where these two were found. As a library can come from anyone, a file is used only if it really
is the text, PDF or picture that its name says, and `check` says which are not. Files of these types are never images, so a
library does not list one that no title has. `pack` puts all of them in the pack, and with `--details-only` only the cheat
sheets, as the others are large and can be someone else's.

In Retrocore Desktop's media library a title's details show the pictures of the title and of the release selected: one large, which is the one
shown first, or else the box, a screenshot, a label or a map, and the first few small under it, with how many more there are. Where a title has several releases, the pictures
of the one selected come before the title's own. **Add** beside those adds more. A click on the large one opens the pictures
over the window:

- **Kind** says what a picture is of, **Release** which release has it, or all of them, and **Notes** what else there is to say.
- **Show First** makes it the picture that the title is known by, which its cover shows.
- **Remove** takes it out of the title, and leaves its file in the library's folder.
- The left and right arrows go through the pictures, and Escape closes them. Ctrl+Z in the media library then takes back each change.

**Manuals and Cheat Sheets**, under the pictures, lists the other files. The **+** there, or **Attach…** in the **…** menu, adds more, and
**Remove from Title** in a file's menu takes it out. A cheat sheet opens over the window, and a PDF in your PDF viewer. A picture of
more than 150 million pixels is not opened. In a cheat sheet, headings, lists, tables, bold, italic and code show as Markdown has them. Its links are
only words, and nothing it names is fetched. A table with two columns and no headings suits keys and commands:

```markdown
| | |
|---|---|
| `N` `S` `E` `W` | Go that way |
| `SAVE` | Save your game |
```

A machine started from a title shows the title's cheat sheet beside its screen, with links to the manual and pictures. Close it, and
the next title's does not open by itself either, until the page in the status bar opens one again. The same pane
offers to save a disk that has changed. **Use as Screenshot** in it adds the machine's picture to the title, in the library.

## Sorting many images

```console
> retrocore library sort "My Library" Downloads/disks
> retrocore library sort "My Library" Downloads/disks --add
```

`sort` finds the images in the folders, .zip files, [compressed images](DiskImages.md#compressed-images) and [ShrinkIt archives](DiskImages.md#shrinkit-archives) given, and says which titles they would be, before anything is
added. A title is what the image says of itself, or what its file name says, as in the names collections use:
`Maze, The v1.2 (1983)(Example Software)(Disk 1 of 2)[a]` is disk 1 of The Maze, release 1.2 [a], of 1983. Its other
marks, such as `[a]` or `(PAL)`, keep an alternate copy or another edition as a release of its own. Names that differ
only from a version on, such as `Apple DOS 3.1 Master` and `Apple DOS 3.2 Utility`, are releases of one title, Apple DOS. Disks and sides of one title are kept together, and the
platform is that of the machine the image is most likely for.

It says which titles to look at first, and why: the title is only a file's or a volume's name, the sides are guessed from
names such as `mazea` and `mazeb`, the version is guessed from the name, an image is nearly the same as another, the image could be for several platforms, or the
library has a title of that name. An image that a title in this library has, or that any other library has, is not added
again, nor is the same file twice; one over 64 MB is only known where a title has it. A disk is known in any format, such as
a `.po` of a `.dsk`, when all its sectors read (`sectorsSha256`, [below](#the-file)); any other image only as the same file.

An image that has at least nine in ten of the sectors of one in a library, or of another being sorted, is listed with how many
differ, such as `Differs from Apple DOS 3.3 in 4 sectors`. Only the sectors count, so a copy in ProDOS's sector order, or a WOZ
or NIB of the disk, has the same sectors. It is still added unless you leave it out. In Retrocore Desktop, **Compare** under that shows [what
differs](DiskImages.md#comparing-two-images).

`--add` adds every title listed, those to look at too, and copies images from outside the library into it. What it says of them waits to
be [reviewed](#what-an-agent-fills-in), with where it is from: `image`, `file name`,
`volume name`, or `Retrocore` for a platform it guessed from the image's contents and extension. With `--json`, an agent
can read the whole list. KryoFlux captures, which have a file for each track, are left out.

In an archive, `add` and `sort --add` name each file they copy after its title and release, such as
`Apple DOS 3.3 (Disk 2, Side A).dsk`, and keep the name it had as the detail `originalName`, which searches find too. In a shared
library a file keeps its name, as programs (`.prg`, `.app`, `.tos`, `.ttp`) and the tracks of a KryoFlux capture always do. `--names title` or `--names original` chooses for the others.

In Retrocore Desktop, **Add Files…** on a library's row in the media library sorts files, a folder, the library's own images in no
title, or the disk in a drive. So does dropping files or folders on the library, and **Add to a Library…** on files in a folder.
It lists the titles before any is added: those that are ready, those that need a look and why, and the files that are
skipped. There a title can be renamed, given another release, platform, publisher, year or labels, grouped with others as one, split
into its images, or left out. What you type is yours, and only the rest waits for review. **Copy** leaves the files where they are.
**Move** deletes each once the library has a checked copy, but not one in a .zip or .gz file or a ShrinkIt archive, in another library, in the machine's
drives, or with changes that are not saved.

| Key | What it does |
| --- | --- |
| Space | Includes or skips the titles selected |
| F2 | Edits the title, or what several selected can share |
| Ctrl+G | Groups the titles selected as one |
| Escape | Goes back to the list, or closes it |

## How a release starts

Most releases need nothing said: Retrocore knows which machine an image is most likely for, and the load command that
many disks and tapes need. A release's **starts** say only what it would get wrong, or offer more than one way:

```text
> retrocore library start Games Elite --machine c64 --setting video=pal --type "LOAD\"*\",8,1" --type RUN
> retrocore library start Games Elite --name "Two drives" --machine c64 --image disk1.d64 --image disk2.d64
```

| Option | What it gives | When left out |
| --- | --- | --- |
| `--name` | The start's name. One of that name in the release is changed | The release's first start, or a new one named Start |
| `--machine` | A machine that `machines` lists | The likeliest for the image, or the first of the release's `machines` that takes it when that is none of them |
| `--image` | An image of the release for each drive, in order, by its file's name, label or id. Apple II models start with one | The one whose `use` is `startup`, or the first |
| `--setting` | A setting that `machines <machine>` lists, such as `video=pal` or `diskSpeed=normal`. No value takes it out | What a new machine has |
| `--type` | A line to type at the machine's prompt, with RETURN after it | The load command the image is known to need |
| `--steps` | A JSON file with a [startup script](Devices.md#startup-scripts)'s steps | |

In Retrocore Desktop, [**More Settings…**](#changing-how-a-title-starts), in **Startup**'s list of machines, changes the same.

A title's name is enough while it has one release. A start is refused when the machine does not
take its image or has no such setting. Settings are only those `machines` lists, and never a file on the PC or a network,
so another person's library can start only its own images, which can't be links to other files.

### In the media library

The floppy disk in front of books, in Retrocore Desktop's activity bar, opens the media library, a window with the
libraries on the left, their titles in the middle and the details of the title selected on the right.

**All Titles** lists the titles of every library with their publisher, year and platforms, and a library lists its own. **Covers**, over the list at
the right, shows them by their pictures in place of the list, and **List** goes back. A library with no titles
opens as its folder. **Find titles**, over the list, takes words in any order from what describes a title, such as its names, publisher, year, platforms and tags,
as `retrocore library find` does: `infocom commodore`. **Search inside images…** under it, or Ctrl+Shift+F, looks in the
files on one library's images, and shows what it finds in the image explorer.

**Not in a Title** lists the images of every library that are in no title yet, with the platform that each is likely for. **Sort into Titles…**
over them, or in the menu of those selected, [groups them into titles](#sorting-many-images), of one library at a time, and you check
the groups before anything changes. **Delete Files…** in their menu deletes them, after asking. An image's icon, here and in the image explorer, says whether it is a tape, a cartridge, a hard disk, or which size of disk.

The button beside **Libraries** adds one. A library's row says whether it is an archive or a pack and how much it has. It has a
button to [add files](#sorting-many-images), and a menu:

| Choice | What it does |
| --- | --- |
| Add Files… | [Sorts disks and tapes into titles](#sorting-many-images), and copies or moves them in |
| Find Missing Files… | See [Missing images](#missing-images) |
| Check Library… | Looks for missing, changed and damaged images, and says how many details wait for review, as `check` does |
| Compress Contents…, Decompress Contents… | Has an archive [store its images compressed](#compressed-libraries), or as they were. It says first how many it will change, and what it skips and why |
| Convert Image Formats… | [Stores the images](#converting-and-removing-images) of all its titles in another format |
| Edit Details… | Changes the library's own details: who made it, its version, origin and rights, and notes |
| Make Shared, Make Archive | Says whether machines save to its images, or to copies of their own. The message that says so has **Undo**. A compressed archive has to be decompressed before it can be shared |
| Make Zip Pack…, Extract to Folder…, Replace with Newer Version… | See [Packs](#packs) |
| Open in File Explorer | Opens its folder, or the one that a pack is in. It is **Open in Finder** on a Mac, and **Open Containing Folder** on Linux |
| Remove from List… | Takes it off the list. Its files stay |

A read-only library has only those that change nothing in it.

Over the list, titles are also chosen by **platform** and by **kind**, such as game or system, from those that the listed
titles have. **Can Start** leaves only titles with a release that starts on a machine whose ROMs you have, or that has
the SDK's own; with a platform chosen, a release for that platform. Finding them reads
images and builds each different machine once, which can take a few seconds; images that are in the cloud only are not
downloaded for it, so their titles are left out. Back returns to a list with the words and choices it had.

A title's details have its pictures, its **Info**, its **Releases**, **Startup**, and its manuals and cheat sheets. **Preview**, which
is closed at first, shows how the library describes it. **Show Releases** in
a title's menu lists its releases in the middle, and **Show Images** in a release's lists its images.

A release says which formats its images are in, or that it can't start, with a warning sign whose tip says why. One with several
images opens to them, and **Insert** and **Explore Files** at the top then act on the image selected. An image's menu has **Explore Files**, **Compare
With…**, the drives to insert it in, and **Start with This Image**, and a release's has the first two.

**Startup** has the machine that **Start** uses for the release selected. It opens to the machines that take the release's
image, and the one picked is kept in the library; **More Settings…** changes the rest of how it starts. A read-only library's
only shows. **Start**, or Enter in the list, makes a machine named for the
title, such as "Zork I on Commodore 64", which the Machine Library lists like one that a disk was opened in. The menu
names the starts when the release has more than one.

**Explore Files** shows the files on the release's image in the image explorer, and asks which image when there are several. It is in the menu of
a title and of a release too.

**Continue** takes the place of Start once a title has a machine started from it: it goes back to the one used last, with what was saved
in it, starts it when it is off, and types what loads the software again if the library still has that release. **Start
New** makes another. With more than one, **Your Machines** lists them, the last used first, and a click on one continues
it. Ctrl+Enter does the same for the row selected: a title or a release continues or starts. The machine file keeps the title's id, so this works after the machine is
renamed or saved with **Save as Machine**, and the library renamed or moved. Machines started before this was added are
not known.

**Check Out…**, in the **…** menu, copies a release's images, and leaves the library's as they are. It asks where the copies go:

- **New Machine** starts the release as Start does, from copies in the new machine's folder, with the release's other
  images, such as a second disk, beside them. The folder then has all of the machine and can be taken elsewhere.
- **A drive of the machine shown** gets a copy in that machine's folder. If the image is in an archive and the machine
  has a copy already, that one goes in, with what was saved on it.
- **Folder…** copies them into a folder you choose.

**Insert** puts the release's image in a drive of the machine shown: the library's own, or the copy that the machine has
of an archive's. The button names the drive, and has the others beside it when the machine has more than one that takes the image. It asks which image when there are several.

The drives in the activity bar offer the libraries' disks and tapes too. A drive's pane, and the drive's row in the Machine
view once it is open, show the same of its disk. The buttons at the top make, open and eject a disk, save it, switch its
lock, explore its files and show its history. Under them are:

- **Info**: the publisher, release, platform, year, label and notes that the disk's library gives, the image's folder
  and what the disk holds. Its pencil edits what the library says. An image that no title has yet has **Add to Library…** there instead.
- **Same Title**: the other disks of the title in the drive.
- **Suggested**: the disks for the machine, with a search of every library.

A click on a disk listed inserts it. **Open from media library** at the top opens this window with only the titles that
the drive takes, and **Insert in** that
drive, or Enter, puts the title selected in it, asking which image when several fit. **Show All** lists every title again.

A release opens to its images, and **Explore Files**, or Enter, on one shows its files in the [image
explorer](DiskImages.md#the-image-explorer). **Compare With…** in the menu of a title, a release or an image in no title asks
for another image to [compare](DiskImages.md#comparing-two-images) it with, and **Compare Files**, there and
beside the list, compares several that are selected with the first.

### Converting and removing images

**Convert Image Format…** and **Remove from Library…** are in the menu of titles, releases and images, for all those
selected in one library. A read-only library has neither.

- **Convert Image Format…** lists the formats that hold the images, with how many of them each would change and
  [what it would lose](DiskImages.md#another-format). An archive can also store each [compressed](#compressed-libraries),
  such as `.woz.gz`. The new files go beside the originals, are read back, and take their places in the titles. The
  originals are kept, in no title, or deleted, as you choose.
- **Remove from Library…** takes the entries out, and asks whether to keep their files or delete them. Those kept stay
  in the library's folder, in no title. A release or title left with no images goes too.

A file always stays when another title has it, it is in a drive, a saved machine uses it, or it has changes that are not
saved, and an image in a drive or with such changes is not converted. The message says which was left and why.

Deleted files go to the Recycle Bin, or the Trash on a Mac or a Linux desktop that has GLib's `gio`. Without one, the
question says that they can't be brought back. **Undo** takes back a change that deleted nothing, and leaves
the files that a conversion made. A change is not taken back once a file is deleted
from where its titles say it is.

### Changing how a title starts

**More Settings…**, in the list of machines under **Startup**, opens a page with the release's starts, of which the first is what
**Start** uses:

- **Machine**: the start's name, its computer, the image in each drive and the machine's settings. What is not chosen shows what
  it is then, such as the likeliest computer for the image.
- **Speed and notes**: settings that change only how fast it runs, its sound, and why it needs what it does.
- **Loading**: **Automatic** types the command that the image is known to need, **Type Commands** types lines of yours, each once
  the machine is ready, and **Steps** also waits for a prompt, for text on the screen or for some seconds, as a
  [startup script](Devices.md#startup-scripts) does.

**Test** tries it as it is on the page, before it is saved, as [`test`](#testing-a-start) does, and shows the screen. **Stop** ends it.
**Use as Screenshot** adds that picture to the title. **Save**, or Ctrl+S, saves all of the release's starts at once, and
Ctrl+Z in the list takes that back.

### In VS Code

The extension's [Libraries view](../extension/README.md#libraries) lists the same titles, and starts and continues them in a
debug session. There a machine started from a title has what loads its image typed each time it starts, while a drive has the
image, unless it has a startup script of its own. Retrocore Desktop types it with **Start** and **Continue**. The language server's part is in
[TitleRequests.cs](../src/Retrocore.Hosting/TitleRequests.cs).

### Go To

**Go To** (Ctrl+Shift+P, or the magnifying glass over the Machine Library) is one box, in Retrocore
Desktop's main window, media library and image explorer, that finds your machines, the libraries' titles, and images: those in the libraries that no title has, in the
machine's drives, and opened lately. Words can be in any order, so `infocom apple` lists Infocom's titles for the Apple
II.

- **Enter** shows a machine, a title's releases or an image.
- **Ctrl+Enter** starts it: a machine, a title with one release, or an image in the machine it is most likely for. A
  title that has a machine continues it. One with none and several releases opens to choose one, and a disk or tape in a drive opens.
- **Show All Titles With**, the last row, lists the titles that have the words in the media library.

## Testing a start

`test` starts a release, one of its images or one of its starts (`--name`) as fast as the PC can. It types the startup
script, runs for 30 more seconds of the machine's own time, or `--seconds`, and prints the text on the screen:

```text
> retrocore library test Games Hello --seconds 2
Commodore 64, after 8 seconds of its own time:

    **** COMMODORE 64 BASIC V2 ****

 64K RAM SYSTEM  38911 BASIC BYTES FREE

READY.
LOAD"*",8,1

SEARCHING FOR *
LOADING
READY.
RUN
HELLO FROM DISK

READY.
```

`--picture` writes the screen to a PNG file, which is all there is for software that shows no text and for machines whose
text can't be read, such as the Macintosh. `--roms` names a folder with ROM files for machines that need them. The exit
code is 1 when the machine can't start, or stops, or the script waits for something that does not come. It is 0 when the
software only shows an error, so read the screen. The machine has copies of the images, so the library is not changed.

## Moving titles, releases and images

**Move To…**, or F6, on what is selected in the media library changes what is part of what in one library. Ctrl+Z takes it back.

- **Titles** become part of another, for disks that were taken for two titles. The other keeps its name and all it says, and
  takes from them only what it does not say.
- **Releases** go to another title or a new one. One keeps the publisher and year it had of its title when the other says
  something else.
- **Images** go to another release or a new one. A start goes with its images when all of them go, with a number after its
  name when the release has one of that name, and loses those that go when only some do.

A release that comes to a title with one alike in name, platform, machines, version and language, with nothing else that
differs and no starts in either, becomes one with it. A release or a title that is left with nothing goes. What it said is
kept where its last part went, if nothing else is said there, but not a release's name, platform, machines, version or
language when its images go to another. The files stay where they are in the library's folder. A machine
started from what was moved is still listed for **Continue** with the title it was started from, while that is there.

## Copying titles between libraries

**Copy to Another Library…**, or F5, on titles selected in the media library copies them to one picked from a list. They go
with their releases, images, starts and details. **Move To…**, or F6, lists the other libraries too, and moves them. Titles are not moved from a read-only library.

A page says first how many are new and how many the library has already: a title that was copied there before, or one of the
same name that is not another publisher's. For those it has, one choice is for all, or **Choose for Each…** lists them one by one:

- **Add What's Missing** adds the releases, images and details that the library's title lacks. A release is there already when
  it was copied before, or the library's title has one with all of its images that is not for another platform. How it starts
  stays as the library says, if it says.
- **Leave as It Is** does not copy or move the title.
- **Add as a New Title** puts it beside the one there.
- Where the two say something else, such as the year, **Keep Mine** leaves the library's own and **Take Theirs** takes the
  one copied.

An image that the library has already is kept once. An image whose file is missing is copied as its details only, and gets its
file when the title is copied again from a library that has it. A title with an image that can't be read is left out, and the
others are copied. **Stop** copies none.

A title is moved once its copy is in the other library, and then the files of its images are deleted from the first. A file
stays where it is when another title there has it, it is in a drive, or a machine that Retrocore lists uses it, and so do the
other tracks of its disk. Ctrl+Z takes the whole copy or move back, unless a title or a moved image changed since. A file that
was copied stays if a machine uses it or has written to it.

## Packs

A **pack** is a plain .zip file of a library's folder, which `pack` makes and other zip programs can make too: of the
folder, or of what is in it. Retrocore uses it as a library where it is, so you need not extract it. In Retrocore
Desktop, **Add Library...** asks for a folder or a pack. A .zip file of images with no `library.retrocore` can be used as well, and is named for the
file.

A pack is always an [archive](Devices.md#archives), whatever it says, so machines save to copies of their own, and nothing
in it is changed. Retrocore unpacks what it holds to its local data (`Packs`) once, and again when the file changed. Until
that is done, and when the new file is damaged, what it held before is used, and the list of libraries says so. A pack with a name that leads out of
its folder, with two files of one name, or for which the disk has no room is refused. **Remove from List** leaves the .zip file. What
was unpacked is deleted once it has been on no list for a week, as a machine can still have a disk of it.

**Make Zip Pack…** in a library's menu asks whether the pack has the images or only the details, by which someone who has the
images can find them, and for its name and version. It says how many images are missing and how many details nobody has
[reviewed](#what-an-agent-fills-in), which stay marked so in the pack. The library keeps the version for the next pack.

**Extract to Folder…** on a pack in the media library, or `extract`, makes a folder of it that can be changed like any other
library. The folder takes the pack's place and is an archive too. Machines find their disks and their own copies, as it has the pack's name. When both are
in the list, the folder is used.

**Replace with Newer Version…** on a pack asks for another .zip file of the same library, and says what differs before it
takes the first one's place in the list: the version, the library's own details, the titles that are new, changed (and which details) or gone, how many images are, and whether your machines use one that changed or is
gone. Both files stay, so you can go back the same way. A library in a folder is never replaced, as it can have changes of
yours.

### Compressed libraries

An archive can store its images compressed, each as a gzip file under its own name and `.gz`, such as `Maze/maze.dsk.gz`:

```console
> retrocore library compress "My Library"
> retrocore library compress "My Library" --undo
```

The first compresses the images the library has, and `add`, `sort` and copies from other libraries compress what they add from
then on. `fill` stores an image as the library names it, so one that was missing when the others were compressed is not. `--undo` unpacks them all, and new ones stay as they are. Each image is read back and compared before its other form is
deleted, and the library is used as before: an image has the same titles and details, and the same hashes, which are always those of
the unpacked image. `library.retrocore` says so with `"compress": true`. An archive can also have compressed images without it.

A drive takes a compressed image as any other of an archive's, from an unpacked copy in local data's `Unzipped`, and a machine that
saves to the disk gets its own copy, which is not compressed. A shared library cannot be compressed, as machines write to its
images where they are, and an archive that stores its own compressed is decompressed before it is made shared.

In Retrocore Desktop's media library, **Compress Contents…** and **Decompress Contents…** in an archive's menu do the same. They skip an
image that is in a drive or has changes that are not saved, and one that is in the cloud only.

Some images are never compressed: those over 64 MB, those that hold compressed data already, such as CHD, NBZ, TD0 and
ShrinkIt files, and programs (`.prg`, `.app`, `.tos`, `.ttp`), as an Atari ST's can need a file beside it. A track of a KryoFlux capture stays as it is too, as its disk is all of its tracks.

### Missing images

A pack of only details, or a library whose images were moved or deleted, says how many are missing. **Find Missing Files…** looks for them in folders of
yours and the .zip and .gz files in them, and copies those it finds to where the library says they are. It knows an image by its SHA-256, whatever its
file is called, so only the very same image is found. In the media library, a pack is extracted to a folder first; `fill` refuses one. Your own files stay as they are.

## What an agent fills in

`add`, `attach`, `set` and `start` take `--from`, which says where a detail was found, such as a web page or a page of the manual. A detail
given with it waits to be reviewed, as do the ones `add` reads from an image itself. `check` counts them, `show` with an
entry or `--json` gives each one's source, and `accept` accepts them. A detail that a person sets, without `--from`,
needs no review, and one an agent changes later waits again.

In Retrocore Desktop's media library, **To Review** lists the titles and releases with details that wait, and how many each
has. It is there while any do. **Review Details…** in a title's menu lists that title's alone. In a title's own details, a click on how many wait shows
them there, a release at a time: **Skip** leaves a release's for later, and the arrow goes back to the title. **Find in this list** takes words of the
title, the detail, its value, its source or the library.

Beside the list are the details of the one selected: the release, each of its images and how it starts, each with where it was
found and a check. Untick those to come back to: they stay in the list, which then says how many are left.

| Action | Key | What it does |
| --- | --- | --- |
| Accept | Ctrl+Enter | The details that are ticked are right, and wait no longer. The next in the list is selected. With several selected, it accepts those of all of them |
| Click a value | F2 goes to the first, Enter opens it | Corrects it, which is then yours and has no source. What a start does is changed with **More Settings…**, in **Startup**'s list of machines |
| Clear, in a value's menu | | Takes it out of the library |

**Edit Details…**, or F2, on a title, a release or an image changes everything the library says of it. Only what you change
becomes yours. In the lists of titles, releases and details, Ctrl+Z
takes back each of these changes, and Ctrl+Y makes it again, until the window closes. A detail that
an agent changed in the meantime is left as it is. A read-only library's details can't be changed.

## The file

`library.retrocore`, at the library's root, is JSON ([LibraryFile.cs](../src/Retrocore.Hosting/LibraryFile.cs),
[LibraryTitles.cs](../src/Retrocore.Hosting/LibraryTitles.cs)). The commands change it under a lock, so an agent and an
open window don't lose each other's changes; use them rather than editing it. Keys Retrocore does not know are kept.

```json
{
  "format": 2,
  "name": "OS Disks",
  "id": "f6c21528babd48bda3d54abfe673bef6",
  "archive": true,
  "items": {},
  "titles": [
    {
      "id": "6ef8cde16ca5431781e49f0bcdfb4dfd",
      "name": "Apple DOS",
      "publisher": "Apple Computer",
      "year": 1980,
      "sources": { "year": { "from": "the manual, page 2", "reviewed": true } },
      "releases": [
        {
          "id": "ce7fbfd15469491e93ce4a3c3fa517b6",
          "name": "3.3",
          "platform": "Apple II",
          "extras": [
            { "id": "90b1c2d3a6f34e0c8a17be5b6f1d2c3e", "kind": "cheat-sheet", "path": "Apple DOS/commands.md" }
          ],
          "images": [
            {
              "id": "c165a4aff9bd49b8940693268d5751ae",
              "path": "Apple DOS/master.dsk",
              "sha256": "37afad35d7ef636b9406d9f825095edcf10efd886783be1461725deb88e399c8",
              "sectorsSha256": "37afad35d7ef636b9406d9f825095edcf10efd886783be1461725deb88e399c8",
              "label": "System Master",
              "use": "startup"
            }
          ],
          "starts": [
            {
              "id": "0d5b7c1e5f0a4a3c8a55be0a1f5c7d3b",
              "name": "Start",
              "machine": "apple2-iiplus",
              "settings": { "diskSpeed": "normal" }
            }
          ]
        }
      ]
    }
  ]
}
```

A picture that was chosen with **Show First** has `"cover": true`.

`sha256` is the hash of the image's file. `sectorsSha256` is that of its disk's sectors, which is the same in nearly any format that the
image is in: those of each track and side in the order of their numbers, an Apple II's 5.25-inch disk by DOS's numbers. It is what
the file's hash is for a plain image of a whole disk in that order, such as a DOS-order `.dsk`. A tape or a cartridge has none, nor does a disk whose
sectors don't all read, once and the same each time, such as many with copy protection. An Atari's double-density disk has another
as an `.atr` than as an `.atx`, where its first three sectors can have 256 bytes.

A library with no titles is `format` 1.
