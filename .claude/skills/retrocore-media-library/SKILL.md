---
name: retrocore-media-library
description: Build and fill in a Retrocore media library, a folder of disk, tape and hard drive images with titles, releases, details, how each starts and where each fact came from, and check, test and pack it. Use when asked to gather system disks or software for a machine, make or extend a library, archive or pack, sort a folder of images into titles, look up what images are, or say how a title starts.
license: MIT
compatibility: Requires the .NET SDK. The commands are in Retrocore.Debug; docs/Libraries.md is the reference.
metadata:
   portability: repository
   applicability: retrocore
   risk: local-write
   maturity: canary
---

# Building media libraries

`retrocore library` does the filing, hashing, checking and starting. Your work is what it can't do: deciding what each
image is, finding facts and saying where they came from. Never edit `library.retrocore` yourself, or rename images into
place: the commands lock the file and keep the hashes right. [Libraries.md](../../../docs/Libraries.md) describes every
command and detail.

```powershell
dotnet build src/Retrocore.Debug -c Release
$retrocore = "artifacts/AnyCPU/Release/Retrocore.Debug/net11.0/Retrocore.Debug.dll"
dotnet $retrocore library list
```

## Where images come from

1. The person's own folders come first. Ask which, if they didn't say, and copy from them; `add` never moves or changes
   a file.
2. Then archive.org, for what is still missing. Download to a scratch folder, and give the item's page as `--origin`.
3. Anywhere else, ask first.

Whether a pack has the images or only their details is the person's choice, never yours. Ask when they want a pack and
have not said, and mention what `rights` you found.

## The steps

1. **See what is there.** `library list`, then `library show <library>` for the one to extend. Make a new one with
   `library create <folder>`, an archive unless the person wants machines to write to its images (`--shared`).
   `--compress` stores an archive's images as `.gz` files, when the person wants to save space.
2. **Identify each image** before adding it. `media info <image> --json` gives its format and volume names, `media ls`
   its files, and `media check` whether it is damaged. A file's name is a hint, not a fact. Prefer an unmodified,
   original disk to a cracked or altered one, and the original format (such as WOZ) when the software is copy-protected.
3. **Group them.** A title is the work (Apple DOS), a release one edition for one platform (3.3, Apple II), and the
   images are its disks in order. Two versions are two releases of one title, not two titles.
   For a folder or zip of many, `library sort <library> <path>... --json` gives this grouping from what the images and
   their names say, with why to look at each first (`look`); `--add` adds all of them, to correct with `set`.
   One that `Differs from` another in a few sectors is most likely a copy that was used or changed. Compare them, and add
   only the one that is right unless the person wants both.
4. **Add them** in the order the software asks for them:
   `library add <library> <image>... --title <title> --release <name> --platform <platform> --kind system --from <source>`.
   An archive names the files after the title and release, and the label and side of each disk after a release's first, so add
   each disk with its own `--label` and `--side`, as printed on it, and `--use startup` for the one that starts the machine.
   `library set <library> <image> label="System Master"` changes them later, but not the file's name.
5. **Look up the rest**: publisher, year, version, system needed. Use the manual, the disk's own title screen, then
   archive.org and other references. Set each with where you found it:
   `library set <library> <entry> year=1980 --from "DOS Manual, page ii"`. One source to a call, so that each fact has
   its own.
6. **Test each release**: `library test <library> <entry> --picture <file>`. Read the screen and look at the picture,
   since an exit code of 0 only says that the machine ran.
7. **Say how it starts only when the test shows it must**: the wrong machine, a command it needs, a second drive. Use
   `library machines <machine>` for the settings there are, `library start ... --from <source>`, and test again.
8. **Attach what goes with it**, when asked to or when it is at hand: a manual, box or map with its `--origin` and `--from`, the
   picture from a test that shows the title screen as `--kind screenshot`, and a cheat sheet that you write yourself, a short Markdown
   file with a table of the keys or commands: `library attach <library> <entry> <file>`.
9. **Check** with `library check <library>`, and fix what it lists.

## Rules

- `--from` goes with everything you found or worked out, which then waits for the person's review. Leave it out only for
  what the person told you. Never run `accept` unless they ask you to.
- Leave a detail out when no source has it. A gap is better than a guess. Where two sources disagree, set the better one
  and put the other in `notes`.
- A test that fails on a missing ROM is not the image's fault: say which ROM the message names, and try `--roms` with
  the person's folder.
- `diskSpeed` and `speed` change only how fast the machine runs against the clock, which `test` can't show. Set them only
  when the person or a source says that the software needs it, and say why in the start's `notes`.
- Work on what the person asked for. Don't change other titles in the library, and don't `remove` what you did not add.

## When done

Tell the person which titles were added, which passed the test and which did not and why, how many details wait for
review (`check` counts them), and what you could not find.
