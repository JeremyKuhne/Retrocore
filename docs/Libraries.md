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

A library is named by its name or its folder. A title, release or image is named by its id, the first four or more
characters of one, a title's name or an image's path. `--title` takes a name, or the eight characters that `find` shows.

| Command | What it does |
| --- | --- |
| `list` | Lists the libraries on this PC |
| `create <folder>` | Makes a folder an [archive](Devices.md#archives), or with `--shared` a shared library, and lists it |
| `add <library> <image>...` | Copies images into the library, under a title, which it makes when there is none of that name. An image the library already has is not copied again. Without `--title`, the title is what the first image says of itself, or its file's name |
| `find [<word>...]` | Finds the titles that have every word, and images in no title. `--platform` and `--kind` find only titles |
| `show <library> [<entry>]` | Shows a library's titles, or all that it says of one entry |
| `set <library> [<entry>] <detail>=<value>...` | Sets details of an entry, or of the library itself. No value takes a detail out |
| `accept <library> [<entry>]` | Accepts the details an agent filled in |
| `remove <library> <entry>` | Takes an entry out of the titles. Its images stay in the folder |
| `check <library>` | Says what is missing, changed, moved or there twice, with an exit code of 1 when something is |
| `pack <library> <zip>` | Zips the library, or with `--details-only` what it says and its images' hashes, without the images |

`list`, `find`, `show` and `check` take `--json`.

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
| Image | `label`, `side`, `use`, `notes`, `origin` |

`machines` are the catalog's machine ids, such as `apple2-iie`. A release with some is listed only for those machines.
`tags` and `machines` are lists, with commas between. `use` says what a system's disk is for, such as `startup` or
`install`, and `origin` where something is from, such as a web address.

## What an agent fills in

`add` and `set` take `--from`, which says where a detail was found, such as a web page or a page of the manual. A detail
given with it waits to be reviewed, as do the ones `add` reads from an image itself. `check` counts them, `show` with an
entry or `--json` gives each one's source, and `accept` accepts them. A detail that a person sets, without `--from`,
needs no review, and one an agent changes later waits again.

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
          "images": [
            {
              "id": "c165a4aff9bd49b8940693268d5751ae",
              "path": "Apple DOS/master.dsk",
              "sha256": "37afad35d7ef636b9406d9f825095edcf10efd886783be1461725deb88e399c8",
              "label": "System Master",
              "use": "startup"
            }
          ]
        }
      ]
    }
  ]
}
```

A library with no titles is `format` 1.
