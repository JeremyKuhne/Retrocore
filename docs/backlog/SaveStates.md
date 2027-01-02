# Backlog: save states

Retrocore Desktop saves and loads the state of an Apple II, II Plus and IIe, and carries on a machine that was closed
while it ran ([Desktop.md](../Desktop.md#starting-machines)). This is how it works and what is left.

## How it works

- **`[Stateful]` on a partial class** has `StatefulGenerator` write its save and load from its fields. A field that can
  change and that the generator can't save is a build error (RCGEN040), until its type is `[Stateful]` too or the field
  says why it is left out: `[NotState("ROM")]`. `[NotStateYet]` marks a part that can't be saved so far, and refuses the
  save while the machine has one. So a field added later can't be forgotten.
- **A load builds the machine as usual**, from the saved cards and media, mounts the state's disks, and then reads the
  values into its parts. Nothing of the machine is made from the file.
- **The file**, `*.state.retrocore`, is a zip: `state.json` (the cards, the media and the system ROM's SHA-256),
  `values`, `screen.png` and each floppy in `disks` (`SavedState`). Each class's layout is checked, so a state from a
  version whose fields differ is refused, not misread.
- **A closed machine's place** is the same file in local data's `Places`. Its disks must be those that the recovery
  journal and the images have when it is opened again, as anything else was changed later.

## What is left

- **Naming and deleting states**, which also unpins their hard disks in the media history.
- **Export State...**, which puts the hard disks in the file, for another PC.
- **The IIc and IIc Plus**, the 3.5 Disk Controller Card, and machines with a printer attached.
- **The other machines**, a family at a time. A target gets `IStateTarget` once its parts are `[Stateful]`. The
  handwritten `IMachineState` of the IIe, TRS-80 Model I and Model 100 then goes.
- **The cards' own ROMs** aren't in the check of the system ROM.
- **VS Code**, and rewinding.
