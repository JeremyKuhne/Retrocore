# Backlog: finishing the source conversions' alignment

Status: **nearly done.** The Apple II sources and the shared Microsoft BASIC modules follow one approach, which
[ConvertingSources.md](../ConvertingSources.md) and [AssemblyStyle.md](../AssemblyStyle.md) describe, with the owner's
decisions in it. What is left:

- **Switch tables.** A table of each converted source's build switches, as the shared BASIC modules'
  [README](../../src/Retrocore.Basic/Roms/Microsoft6502Basic/README.md) has.
- **Routine tests** where a boot leaves gaps, as [ConvertingSources.md](../ConvertingSources.md#routine-tests) describes
  them: RWTS's seek and read, the file manager's FindFile, and the Monitor's GetLine and arithmetic.
- **AssemblyStyle.md** does not have the rules for code several sources share, which are in
  [ConvertingSources.md](../ConvertingSources.md#code-several-sources-share).
