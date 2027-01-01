# Contributing to Retrocore

Bug reports, fixes, documentation and new emulation are all welcome. For a new machine, a new device or another large
change, open an [issue](https://github.com/JeremyKuhne/Retrocore/issues) first, so that we can agree on the approach
before you put the time in.

## Report a problem

Say which machine and model you used, what you did, what happened, and what you expected. If a program misbehaves, name
it and its version. If you know how the real machine behaves, say how you know: a manual, a video, or your own hardware.
Don't attach ROMs or commercial software.

## Coding with AI agents

You can use AI coding agents. The rules here are the same however the code was written, and you answer for what you
submit: read it, understand it and test it before you open a pull request. Agents should follow [AGENTS.md](AGENTS.md).

## Code and licenses

Retrocore is under the [MIT License](LICENSE), and contributions are accepted under it.

**Include or work from someone else's code only if its license doesn't force Retrocore's license to change.**

| License | May you use it? |
| --- | --- |
| MIT, BSD, ISC, zlib, Apache-2.0, Unlicense, CC0 and similar | Yes, with attribution (and for Apache-2.0, its NOTICE text) |
| GPL, LGPL, AGPL and other copyleft licenses | No. Don't copy, port, translate or paraphrase it, and don't have an agent read it for the work |
| None, custom or unclear | No, unless we have agreed on it in an issue |

Check the license of each file, because one project can have several. MAME does.
[Converting sources](docs/ConvertingSources.md) has the rules for the assembly sources of ROMs and operating systems.

You may run any emulator as a separate program, whatever its license, and compare its behavior with Retrocore's.

### Attribute what you use

If you include or adapt code, or learn something from it that the documents don't tell you and use that:

- add an entry to [THIRD-PARTY-NOTICES](THIRD-PARTY-NOTICES) with the project, its version or commit, the files, what you
  took, the copyright holders and the license text; and
- say in a comment on the class or source file what came from it.

Don't add ROM dumps, commercial software or scanned manuals to the repository. Cite a manual, with a link if it is online.

## Changes to emulation

**Document every change to emulated behavior with primary sources wherever they exist.** That covers processors, chips,
timing, devices, disk and tape formats, and ROM sources. Start from the sources, not from another emulator's code.

Good sources are:

- the maker's manuals, data sheets, schematics and technical references;
- published specifications, books and articles;
- discussions, such as those with people who designed or measured the hardware; and
- programs that you ran, best of all on the real machine, with what they showed.

Running a program in another emulator is useful supporting evidence. Where it disagrees with the documents, the documents
decide.

Put the details in two places:

- **In the code or the machine's guide**, next to the behavior: the document and its page, section or sheet.
- **In the pull request**: links to the sources, what they say, and how you checked the result.

If you can't find a source, say what you looked for, and ask in an issue before you take the behavior from another
emulator's code. If sources disagree, say which you followed and why.

## Open a pull request

1. Build and test as [Development](docs/Development.md#building-and-testing) describes. Run the tests that your change
   affects, and say what you couldn't run. CI runs the tests for the areas that the change touches.
2. Add or update a test for changed behavior. For emulation, take the expected result from the source, not from what
   Retrocore does now.
3. Update the guides if what they say has changed.
4. Keep each pull request to one change, and fill in the template.

Assembly and ROM sources have their own style: read [Assembly style](docs/AssemblyStyle.md) and
[Converting sources](docs/ConvertingSources.md) first.
