// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68000;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Chips.Scsi;
using Retrocore.Media.Floppy;
using System.Globalization;
using System.Text;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class StDebugTarget
{
    // The bit of the status register that is set in supervisor mode.
    private const int Supervisor = 0x2000;

    // How long TOS has to start a program: it takes 7 seconds from power-on with a short one, 16 on the STE and 12 on
    // the Mega STE, and a disk's 720 KB take 40 more to read.
    private const int SecondsToStart = 90;

    private const string DesktopFile = "DESKTOP.INF";

    // TOS 2's desktop reads this file first.
    private const string NewDesktopFile = "NEWDESK.INF";

    // What the desktop of TOS 1.04, and the STE's, saves (Options, Save Desktop) with a program installed to start by
    // itself (Options, Install Application, Auto): the #Z line, whose 01 is a GEM program's and 00 a TOS one's. No
    // window is open.
    private const string DesktopSettings = """
        #a000000
        #b000000
        #c7770007000600070055200505552220770557075055507703111103
        #d                                             
        #Z {0} A:\{1}@ 
        #E 18 11 
        #W 00 00 00 07 26 0C 08 @
        #W 00 00 02 0B 26 09 00 @
        #W 00 00 0A 0F 1A 09 00 @
        #W 00 00 0E 01 1A 09 00 @
        #M 00 00 00 FF A FLOPPY DISK@ @ 
        #M 00 01 00 FF B FLOPPY DISK@ @ 
        #T 00 03 02 FF   TRASH@ @ 
        #F FF 04   @ *.*@ 
        #D FF 01   @ *.*@ 
        #G 03 FF   *.APP@ @ 
        #G 03 FF   *.PRG@ @ 
        #P 03 FF   *.TTP@ @ 
        #F 03 04   *.TOS@ @ 

        """;

    // What TOS 2's saves, which has more windows, icons for a cartridge and a hard disk, and .GTP programs.
    private const string NewDesktopSettings = """
        #a000000
        #b000000
        #c7770007000600070055200505552220770557075055507703111103
        #d                                             
        #Z {0} A:\{1}@ 
        #E 18 03 00 06 43 
        #W 00 00 00 07 4C 0C 00 @
        #W 00 00 02 0B 4C 09 00 @
        #W 00 00 0A 0F 34 09 00 @
        #W 00 00 0E 01 34 09 00 @
        #W 00 00 04 07 4C 0C 00 @
        #W 00 00 0C 0B 4C 09 00 @
        #W 00 00 08 0F 34 09 00 @
        #W 00 00 06 01 34 09 00 @
        #M 00 00 00 FF A FLOPPY DISK@ @ 
        #M 01 00 00 FF B FLOPPY DISK@ @ 
        #T 00 07 02 FF   TRASH@ @ 
        #F FF 04   @ *.*@ 
        #D FF 01   @ *.*@ 
        #G 03 FF   *.APP@ @ 
        #G 03 FF   *.PRG@ @ 
        #Y 03 FF   *.GTP@ @ 
        #P 03 FF   *.TTP@ @ 
        #F 03 04   *.TOS@ @ 

        """;

    private StLaunchProgram? _launchProgram;
    private FloppyDisk? _programDisk;

    /// <summary>
    ///  Gets the program the launch starts from a disk built for it, or null.
    /// </summary>
    internal StLaunchProgram? LaunchProgram => _launchProgram;

    /// <summary>
    ///  Gets the disk that starts the program, as built, wherever it is now, or null without one.
    /// </summary>
    internal FloppyDisk? ProgramDisk => _programDisk;

    // The launch's executable option, with commandLine and programFiles, which do nothing without it, or null.
    private static StLaunchProgram? ReadProgram(JsonObject args, string tos, string?[] disks, string?[] hardDisks)
    {
        if (args.String("executable") is not { Length: > 0 } path) { return null; }
        string[] files = args.FilePaths("programFiles");
        string commandLine = args.String("commandLine") ?? "";
        if (tos != DefaultTos && !s_steVersions.ContainsKey(tos) && !s_megaSteVersions.ContainsKey(tos))
        {
            string rom = tos == BootRom ? "The boot ROM" : $"TOS {tos}";
            throw new ArgumentException(
                $"{rom} can't start a program by itself: executable needs tos {DefaultTos}, or an STE's or Mega STE's.");
        }

        if ((disks.Length != 0 && disks[0] is not null) || hardDisks.Any(disk => disk is not null))
        {
            throw new ArgumentException(
                "An executable starts from a disk in drive A, so disks can have only drive B's and hardDisks none.");
        }

        if (args.String("source") is not null || args.String("program") is not null)
        {
            throw new ArgumentException("Give one of source, program and executable.");
        }

        if (args.Double("bootSeconds") is > 0)
        {
            throw new ArgumentException("An executable starts as TOS does, so it takes no bootSeconds.");
        }

        if (commandLine.Length > StBasepage.LongestCommandLine
            || commandLine.Any(character => character is < ' ' or > '~'))
        {
            throw new ArgumentException(
                $"commandLine is up to {StBasepage.LongestCommandLine} ASCII characters.");
        }

        StProgram program = new(File.ReadAllBytes(path));
        return new(path, program, commandLine, BuildDisk(path, program, files, s_megaSteVersions.ContainsKey(tos)));
    }

    // A disk with the program, the files and the desktop's settings that start the program. A .TTP is on it as a .TOS,
    // as the desktop would ask for its parameters.
    private static byte[] BuildDisk(string path, StProgram program, string[] beside, bool isTos2)
    {
        bool gem = Path.GetExtension(path).ToUpperInvariant() is ".PRG" or ".APP";
        string? own = StFileDisk.Name(Path.GetFileNameWithoutExtension(path) + (gem ? ".PRG" : ".TOS"));

        // An @ ends the name in the desktop's settings.
        string name = own is null || own.Contains('@') ? (gem ? "PROGRAM.PRG" : "PROGRAM.TOS") : own;

        string settings = string.Format(
            CultureInfo.InvariantCulture,
            (isTos2 ? NewDesktopSettings : DesktopSettings).ReplaceLineEndings("\r\n"),
            gem ? "01" : "00",
            name);

        List<(string Name, byte[] Bytes)> files =
        [
            (name, program.Bytes),
            (isTos2 ? NewDesktopFile : DesktopFile, Encoding.ASCII.GetBytes($"{settings}\x1A"))
        ];

        // The program's resource file goes with it, unless it is given or has a name the program can't open.
        string? resource = StFileDisk.Name($"{Path.GetFileNameWithoutExtension(path)}.RSC");
        bool given = beside.Any(file => StFileDisk.Name(Path.GetFileName(file)) == resource);
        string? found = resource is null || given
            ? null
            : Directory.EnumerateFiles(Path.GetDirectoryName(Path.GetFullPath(path)) ?? ".")
                .FirstOrDefault(file => StFileDisk.Name(Path.GetFileName(file)) == resource);

        foreach (string file in found is null ? beside : [.. beside, found])
        {
            files.Add((
                StFileDisk.Name(Path.GetFileName(file))
                    ?? throw new ArgumentException(
                        $"{Path.GetFileName(file)} isn't a name GEMDOS has: 8 characters, a dot and 3."),
                File.ReadAllBytes(file)));
        }

        return StFileDisk.Build(files);
    }

    // Puts the disk that starts the launch's program in drive A.
    private void InsertProgramDisk(StLaunchProgram launch)
    {
        _programDisk = StDiskFormat.Read(launch.Disk);
        _machine.Drives[0].Insert(_programDisk, $"{Path.GetFileName(launch.Path)}, on a disk built for it", "ST");
    }

    /// <summary>
    ///  Puts the program's disk back in drive A if it isn't there, and runs TOS until GEMDOS starts the program: it is
    ///  then at its first instruction, with the launch's command line in its basepage.
    /// </summary>
    /// <param name="poll">Runs now and then on the way, and throws to stop.</param>
    /// <returns>The program's symbols, where it loaded.</returns>
    /// <exception cref="InvalidOperationException">
    ///  There is no program, or TOS didn't start it in <see cref="SecondsToStart"/> seconds.
    /// </exception>
    internal StProgramModule StartProgram(Action poll)
    {
        StLaunchProgram launch = _launchProgram ?? throw new InvalidOperationException("There is no program to start.");

        // A hard disk that a saved machine or its journal put back would start instead of drive A.
        foreach (ScsiHardDiskSlot disk in _machine.Bus.HardDisks)
        {
            MediaActions.KeepReplaced(disk, "the program starts from drive A");
            disk.Eject();
        }

        FloppyDrive drive = _machine.Drives[0];
        if (drive.Disk is null || !ReferenceEquals(drive.Disk, _programDisk))
        {
            MediaActions.KeepReplaced(drive, "the program's disk took its place");
            InsertProgramDisk(launch);
        }

        ulong end = _machine.Clock + (SecondsToStart * (ulong)StMachine.ClocksPerSecond);
        ulong? key = _machine.Clock + (KeySeconds * (ulong)StMachine.ClocksPerSecond);
        ulong next = _machine.Clock;
        while (_machine.Clock < end)
        {
            if (AtProgram(launch.Program) is { } basepage)
            {
                StBasepage.SetCommandLine(Poke, basepage, launch.CommandLine);
                Stepper.Forget();
                return new(launch.Program, basepage);
            }

            if (_machine.Clock >= next)
            {
                poll();
                next = _machine.Clock + (StMachine.ClocksPerSecond / 10);
            }

            if (_machine.Clock >= key)
            {
                EndHardDiskWait();
                key = null;
            }

            _machine.Step();
        }

        throw new InvalidOperationException(
            $"TOS didn't start {Path.GetFileName(launch.Path)} in {SecondsToStart} seconds: is there memory for it?");
    }

    // The basepage of the program, if the 68000 is at its start: in user mode, at the start of the text, with the
    // basepage's address above the return address on the stack.
    private uint? AtProgram(StProgram program)
    {
        if (!_machine.Processor.IsInstructionBoundary) { return null; }
        M68000Registers registers = _machine.Processor.Registers;
        if ((registers.StatusRegister & Supervisor) != 0) { return null; }
        uint text = registers.ProgramCounter & M68000Frames.AddressMask;
        uint basepage = text - StBasepage.Length;
        return StBasepage.IsOf(Peek, basepage, text)
            && StBasepage.Describes(Peek, basepage, program)
            && LongAt(registers.A7 + 4) == basepage
                ? basepage
                : null;
    }

    private uint LongAt(uint address) => ((uint)WordAt(address) << 16) | WordAt(address + 2);
}
