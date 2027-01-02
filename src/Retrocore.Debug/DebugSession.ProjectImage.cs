// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using Retrocore.Debug.Project;
using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using Retrocore.Media;
using Retrocore.Machines.Commodore;
using Retrocore.Media.Acorn;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Debug;

internal sealed partial class DebugSession
{
    // Where offset $0000 of the project target's program is: 0, but for an 8088's the address its segment starts at,
    // from its map or as the DOS picked it.
    private int _programBase;

    /// <summary>
    ///  Puts a project target's image in its drive and boots the machine from it, as a user would, until its
    ///  program's bytes are in memory and the CPU is at its entry; or, for a <c>dos33</c> or <c>prodos</c> target whose
    ///  entry is a BASIC program, leaves it at power-on, the disk in, to boot as it runs; for a <c>basic</c>,
    ///  <c>level2</c> or <c>colorbasic</c> one, once that program has loaded and <c>RUN</c> is typed; and for a
    ///  <c>diskbasic</c> one, once <c>RUN"&lt;NAME&gt;"</c> is typed.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The image is built fresh by the launch, so it goes in after the saved machine's media and the recovery
    ///   journal's disks: the program the launch debugs is the one it built. A changed disk it takes the place of is
    ///   kept, as one the machine ejects is, so its changes can still be saved. The image is in memory, from no file,
    ///   so nothing the run writes to it reaches the build's output.
    ///  </para>
    ///  <para>
    ///   The machine runs with nothing tracked, one cycle at a time, until an instruction starts at the entry with the
    ///   program's bytes all in place, so the launch stops there, or the program starts there, as a <c>bare</c> one
    ///   does.
    ///  </para>
    /// </remarks>
    /// <param name="build">The build, whose environment boots an image.</param>
    /// <exception cref="ProjectException">
    ///  The machine has no drive for the image, or does not reach the program's entry with its bytes loaded.
    /// </exception>
    private void BootImage(TargetBuild build)
    {
        ProjectTarget target = build.Target;
        string image = build.Media.Image ?? throw new ProjectException(
            $"{target.Project.File}: target {target.Name}: the '{target.Environment}' environment boots its image, so its image cannot be false to launch it.");

        string label = $"{target.Project.Name}/{target.Name}: {Path.GetFileName(image)}, as built";
        byte[] bytes = File.ReadAllBytes(image);
        string device;
        switch (Target)
        {
            case Apple2DebugTarget apple2 when target.Environment == "cpm":
                BootSoftCardCpm(build, apple2, bytes, label);
                return;
            case Apple2DebugTarget apple2:
                // Slot 6's drive 1, which the Disk II's firmware boots, the IIc's built-in drive or the IIc Plus's first outside; the dos33 and
                // prodos launches fit a slotted machine's Disk II. The image is converted to a disk before the one there is kept, so an image
                // that is not a disk leaves the drive and the kept disks as they were.
                // A prodos disk is in ProDOS's block order, a dos33 disk in DOS's.
                bool proDos = target.Environment == "prodos";
                WozDisk disk = SectorDiskConverter.Convert(bytes, proDosOrder: proDos);
                MediaActions.KeepReplaced(apple2.BootDrive, $"the build's {build.Media.ImageKind} took its place");
                apple2.InsertBootDisk(disk, label, proDos ? "PO" : "DSK");
                device = apple2.BootDrive.Id;
                break;
            case BbcDebugTarget bbc:
                // Drive 0, which SHIFT-BREAK boots.
                FloppyDisk floppy = AcornDfsDisk.Read(bytes).ToDisk();
                MediaActions.KeepReplaced(bbc.BootDrive, $"the build's {build.Media.ImageKind} took its place");
                bbc.BootDrive.Insert(floppy, label, "SSD");
                device = bbc.BootDrive.Id;
                break;
            case Apple3DebugTarget apple3:
                // The built-in drive, .D1, which the boot ROM boots.
                WozDisk sos = SectorDiskConverter.Convert(bytes, proDosOrder: false);
                MediaActions.KeepReplaced(apple3.BootDrive, $"the build's {build.Media.ImageKind} took its place");
                apple3.BootDrive.Insert(sos, label, "DSK");
                device = apple3.BootDrive.Id;
                break;
            case PetDebugTarget pet:
                BootCommodore(build, bytes, label, pet.BootDeck, () => pet.BootDiskDrive, () => pet.ShowsReady, pet, pet.RunTapeBootCycles);
                return;
            case C64DebugTarget c64:
                BootCommodore(build, bytes, label, c64.BootDeck, () => c64.BootDiskDrive, () => c64.ShowsReady, pet: null, fastTape: null);
                return;
            case Vic20DebugTarget vic20:
                BootCommodore(build, bytes, label, vic20.BootDeck, () => vic20.BootDiskDrive, () => vic20.ShowsReady, pet: null, fastTape: null);
                return;
            case Trs80DebugTarget model1:
                BootLevel2(build, model1.BootDeck, model3: false, bytes, label, model1.RunTapeBootCycles);
                return;
            case Trs80Model3DebugTarget model3 when target.Environment is "trsdos" or "cpm":
                BootTrsdos(build, model3, bytes, label, cpm: target.Environment == "cpm");
                return;
            case AltairDebugTarget altair when target.Environment == "cpm":
                BootAltairCpm(build, altair, bytes, label);
                return;
            case ImsaiDebugTarget imsai when target.Environment == "cpm":
                BootImsaiCpm(build, imsai, bytes, label);
                return;
            case SolDebugTarget sol when target.Environment == "solos":
                BootSolos(build, sol, bytes, label);
                return;
            case Trs80Model3DebugTarget { BootDeck: { } deck } model3:
                BootLevel2(build, deck, model3: true, bytes, label, model3.RunTapeBootCycles);
                return;
            case KayproDebugTarget kaypro:
                // Drive A, which CP/M boots, and once its prompt shows, the program's name, which the CCP runs.
                FloppyDisk cpm = KayproFormat.Read(bytes);
                MediaActions.KeepReplaced(kaypro.BootDrive, $"the build's {build.Media.ImageKind} took its place");
                kaypro.BootDrive.Insert(cpm, label, "IMG");
                ForgetBoundaries();
                long booted = (long)kaypro.CycleCount;

                // CP/M's boot and the program's load both read drive A, so the whole boot is the disk's load, paced and
                // reported as the others are.
                MediaSpeed cpmMode = MediaSpeedSettings.Boot(tape: false);
                long cpmBegan = Stopwatch.GetTimestamp();
                ImageBootPace cpmPace = cpmMode == MediaSpeed.Normal ? new ImageBootPace(cpmBegan, _speed, Target.ClockHertz) : default;
                try
                {
                    kaypro.TypeAtPrompt(
                        CpmEnvironment.ProgramName(target),
                        target.Built?.BootSeconds ?? 0,
                        cycles => cpmPace.Wait(cycles, _transport));
                }
                catch (InvalidOperationException)
                {
                    throw new ProjectException(
                        $"{target.Project.File}: target {target.Name}: booted from its {build.Media.ImageKind}, CP/M did not show its prompt within {target.Built?.BootSeconds} seconds; the disk did not boot, or the machine stopped at an error.");
                }

                // TypeAtPrompt runs in steps, so it may return a little past the boot's limit; the entry then has a cycle.
                // The pace carries on across both, counting from the boot's start.
                long ran = (long)kaypro.CycleCount - booted;
                long left = ((long)(target.Built?.BootSeconds ?? 0) * Target.ClockHertz) - ran;
                RunToEntry(build, Math.Max(1, left), cpmPace with { Start = -ran });
                RecordImageLoad(tape: false, cpmMode, kaypro.BootDrive.Id, skipped: false, (ulong)booted, cpmBegan);
                return;
            case PcDebugTarget pc:
                device = BootDos(build, pc.BootDrive, pc.PassMemoryTest, bytes, label);
                break;
            case AtDebugTarget at:
                device = BootDos(build, at.BootDrive, at.PassMemoryTest, bytes, label);
                break;
            case PcjrDebugTarget pcjr:
                device = BootDos(build, pcjr.BootDrive, pcjr.PassMemoryTest, bytes, label);
                break;
            case Tandy1000DebugTarget tandy:
                device = BootDos(build, tandy.BootDrive, tandy.PassMemoryTest, bytes, label);
                break;
            case CocoDebugTarget coco when target.Environment == "diskbasic":
                // Drive 0, which LOADM reads by default; the launch fits the disk controller.
                Machines.Chips.FloppyDrive drive = coco.BootDrive ?? throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: a diskbasic target boots its disk in drive 0, but the machine has no disk controller.");

                FloppyDisk jvc = Media.Trs80.JvcFormat.Read(bytes);
                MediaActions.KeepReplaced(drive, $"the build's {build.Media.ImageKind} took its place");
                drive.Insert(jvc, label, "JVC");
                BootDiskBasic(build, drive);
                return;
            case CocoDebugTarget coco:
                BootColorBasic(build, coco.BootDeck, bytes, label);
                return;
            default:
                throw new ProjectException($"{target.Project.File}: target {target.Name}: {target.Machine.Id} cannot boot the '{target.Environment}' environment's image yet.");
        }

        MediaSpeed mode = MediaSpeedSettings.Boot(tape: false);
        ulong start = Target.CycleCount;
        long began = Stopwatch.GetTimestamp();
        RunToEntry(build, pace: mode == MediaSpeed.Normal ? new ImageBootPace(began, _speed, Target.MachineHertz) : default);

        // With a BASIC entry nothing has booted yet, so there is no boot to report.
        bool skipped = MediaSpeedSettings.TakeControllerReport() is not null;
        if (target.BasicEntry is null) { RecordImageLoad(tape: false, mode, device, skipped, start, began); }
    }

    // Puts an msdos target's disk in drive A, which the BIOS boots, and passes the memory test, which with 640 KB takes
    // about 15 seconds on the Tandy and most of a minute on the PC.
    private static string BootDos(TargetBuild build, Machines.Chips.FloppyDrive? drive, Action passTest, byte[] bytes, string label)
    {
        if (drive is null)
        {
            throw new ProjectException(
                $"{build.Target.Project.File}: target {build.Target.Name}: an msdos target boots its disk in drive A, but the machine has no floppy drive.");
        }

        (FloppyDisk disk, string format) = Trs80DiskImage.ReadPc(bytes, ".img");
        MediaActions.KeepReplaced(drive, $"the build's {build.Media.ImageKind} took its place");
        drive.Insert(disk, label, format);
        passTest();
        return drive.Id;
    }

    // Boots a PET, a 64 or a VIC-20 from a basic target's tape, in its Datasette with PLAY down, or its disk, in device
    // 8: at BASIC's prompt the launch types LOAD, or LOAD"<NAME>",8, then RUN once the program is in memory and the
    // tape or the drive has stopped, so the keys are not typed while the load has the keyboard's interrupt. The PET's
    // tape can skip its pulses, and its Fast mode runs in slices of its own; the 64's and the VIC-20's run unthrottled
    // in either.
    private void BootCommodore(
        TargetBuild build,
        byte[] bytes,
        string label,
        CommodoreDatasette deck,
        Func<CommodoreFloppyDrive> diskDrive,
        Func<bool> showsReady,
        PetDebugTarget? pet,
        Action<int>? fastTape)
    {
        ProjectTarget target = build.Target;
        string name = BasicEnvironment.ProgramName(target);
        bool cassette = target.ImageBoot != "disk";
        MediaSpeed mode = MediaSpeedSettings.Boot(cassette);
        ITapeSkip? tapeSkip = null;
        Machines.Devices.IDevice drive;
        string load;
        if (target.ImageBoot == "disk")
        {
            CommodoreDisk disk = CbmDosDisk.FromD64(bytes).ToDisk();
            CommodoreFloppyDrive floppy = diskDrive();
            MediaActions.KeepReplaced(floppy, $"the build's {build.Media.ImageKind} took its place");
            floppy.Insert(disk, label, "D64");
            drive = floppy;
            load = $"LOAD\"{(target.BasicEntry is { } entry ? BasicEnvironment.BasicName(entry) : name)}\",8\r";
        }
        else
        {
            (CommodoreTape tape, _) = CommodoreTapeCodec.Load(bytes);
            MediaActions.KeepReplaced(deck, $"the build's {build.Media.ImageKind} took its place");
            deck.Insert(tape, label, "TAP");
            deck.Play();
            tapeSkip = pet is null || mode != MediaSpeed.Skip ? null : PetTapeSkip.Prepare(pet.Machine, deck);
            drive = deck;
            load = "LOAD\r";
        }

        // With a BASIC entry the load is that program's, at BASIC's start, which loads the program itself as it runs.
        (int start, byte[] program) = target.BasicEntry is { } basicEntry
            ? (BasicEnvironment.BasicStart(target), BasicEnvironment.BasicPrg(target, basicEntry)[2..])
            : ProjectBuild.Image(build);

        ForgetBoundaries();
        long limit = (long)(target.Built?.BootSeconds ?? 0) * Target.ClockHertz;
        long used = 0;
        RunUntil(build, showsReady, "BASIC's READY prompt", limit, ref used);
        long began = Stopwatch.GetTimestamp();
        ulong before = Target.CycleCount;
        foreach (char key in load) { Target.Input.Key(key); }
        bool skipped = RunUntil(
            build, () => drive.Activity == Machines.Devices.DeviceActivity.Idle && Loaded(start, program),
            "the program loaded", limit, ref used, tapeSkip,
            mode == MediaSpeed.Normal ? new ImageBootPace(began, _speed, Target.ClockHertz, used) : default,
            fastTape: cassette && mode == MediaSpeed.Fast ? fastTape : null);

        RecordImageLoad(cassette, mode, drive.Id, skipped, before, began);
        foreach (char key in "RUN\r") { Target.Input.Key(key); }
        RunToEntry(build, limit - used);
    }

    // Boots a Color Computer from a colorbasic target's tape in its cassette recorder, as a user would: CLOADM"<NAME>"
    // at BASIC's OK, then EXEC once the program is in memory, the tape has stopped and OK is back, which jumps to the
    // address the tape's name file gives, the entry. CLOADM clears the screen as it searches, then shows F and the name
    // it found at the top, and BASIC's OK below once the file is in. With a BASIC entry, first on the tape, the launch
    // types CLOAD"<NAME>" instead and, once that program is in and the tape has stopped, RUN; the program loads the
    // rest itself as it runs.
    private void BootColorBasic(TargetBuild build, Machines.Coco.CocoCassetteDrive deck, byte[] bytes, string label)
    {
        ProjectTarget target = build.Target;
        MediaActions.KeepReplaced(deck, $"the build's {build.Media.ImageKind} took its place");
        deck.Play(new Media.Trs80.CassetteImage(bytes), label);

        string? basicEntry = target.BasicEntry;
        (int start, byte[] program) = basicEntry is null
            ? ProjectBuild.Image(build)
            : (ColorbasicEnvironment.BasicStart, ColorbasicEnvironment.BasicImage(build, basicEntry, ColorbasicEnvironment.BasicStart, disk: 0));

        ForgetBoundaries();
        long limit = (long)((target.Built?.BootSeconds ?? 0) * Target.MachineHertz);
        long used = 0;
        RunUntil(build, () => CocoRowsStarting("OK") == 1, "BASIC's OK prompt", limit, ref used);
        string name = basicEntry is null ? ColorbasicEnvironment.ProgramName(target) : ColorbasicEnvironment.BasicName(basicEntry);
        TypeWhenReady(build, $"{(basicEntry is null ? "CLOADM" : "CLOAD")}\"{name}\"\r", limit, ref used);
        MediaSpeed mode = MediaSpeedSettings.Boot(tape: true);
        long began = Stopwatch.GetTimestamp();
        ulong before = Target.CycleCount;
        RunUntil(
            build,
            () => Loaded(start, program)
                && deck.Activity == Machines.Devices.DeviceActivity.Idle
                && CocoRowsStarting($"F {name}") == 1
                && CocoRowsStarting("OK") == 1,
            basicEntry is null ? "the program loaded and BASIC's OK prompt again" : "the BASIC program loaded and BASIC's OK prompt again",
            limit,
            ref used,
            pace: mode == MediaSpeed.Normal ? new ImageBootPace(began, _speed, Target.MachineHertz, used) : default);

        RecordImageLoad(tape: true, mode, deck.Id, skipped: false, before, began);
        TypeWhenReady(build, basicEntry is null ? "EXEC\r" : "RUN\r", limit, ref used);
        RunToEntry(build, limit - used);
    }

    // Boots a Color Computer with Disk BASIC, its target's disk in drive 0, as a user would: LOADM"<NAME>" at BASIC's
    // OK, then EXEC once OK is back and the drive has stopped, with the program in memory, which jumps to the address
    // the file's last record gives, the entry. OK back without the program means LOADM failed, and the launch says how.
    // With a BASIC entry, the launch types RUN"<NAME>" instead, which loads and runs that program, and leaves it to run
    // as the machine does; the program loads the rest itself.
    private void BootDiskBasic(TargetBuild build, Machines.Chips.FloppyDrive drive)
    {
        ProjectTarget target = build.Target;
        ForgetBoundaries();
        long limit = (long)((target.Built?.BootSeconds ?? 0) * Target.MachineHertz);
        long used = 0;
        RunUntil(build, () => CocoRowsStarting("OK") == 1, "BASIC's OK prompt", limit, ref used);
        if (target.BasicEntry is { } basicEntry)
        {
            TypeWhenReady(build, $"RUN\"{ColorbasicEnvironment.BasicName(basicEntry)}\"\r", limit, ref used);
            return;
        }

        (int start, byte[] program) = ProjectBuild.Image(build);
        TypeWhenReady(build, $"LOADM\"{DiskbasicEnvironment.ProgramName(target)}\"\r", limit, ref used);
        MediaSpeed mode = MediaSpeedSettings.Boot(tape: false);
        long began = Stopwatch.GetTimestamp();
        ulong before = Target.CycleCount;
        RunUntil(
            build,
            () => CocoRowsStarting("OK") == 2 && drive.Activity == Machines.Devices.DeviceActivity.Idle,
            "LOADM's end and BASIC's OK prompt again",
            limit,
            ref used,
            pace: mode == MediaSpeed.Normal ? new ImageBootPace(began, _speed, Target.MachineHertz, used) : default);

        RecordImageLoad(tape: false, mode, drive.Id, skipped: false, before, began);

        if (!Loaded(start, program))
        {
            throw new ProjectException(
                $"{target.Project.File}: target {target.Name}: booted from its {build.Media.ImageKind}, LOADM did not load the program: the screen shows {CocoRows()}.");
        }

        TypeWhenReady(build, "EXEC\r", limit, ref used);
        RunToEntry(build, limit - used);
    }

    // Types keys once BASIC has run a quarter of a second at its prompt: BASIC prints OK before it reads the keyboard,
    // and a key typed at once can be lost, as the first key of CLOADM was at start-up.
    private void TypeWhenReady(TargetBuild build, string keys, long limit, ref long used)
    {
        for (long ready = used + (long)(Target.MachineHertz / 4); used < ready;)
        {
            if (used >= limit)
            {
                ProjectTarget target = build.Target;
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: booted from its {build.Media.ImageKind}, the machine did not reach BASIC's keyboard within {target.Built?.BootSeconds} seconds.");
            }

            used += StepMachineTime();
        }

        foreach (char key in keys) { Target.Input.Key(key); }
    }

    // The Color Computer's text screen's rows that show something, read as CocoRowsStarting reads them, joined by " / ".
    private string CocoRows()
    {
        const int Video = 0x0400;
        const int Columns = 32;
        List<string> rows = [];
        for (int row = 0; row < 16; row++)
        {
            char[] characters = new char[Columns];
            for (int column = 0; column < Columns; column++)
            {
                int value = Target.Processor.Peek((ushort)(Video + (row * Columns) + column)) & 0x3F;
                characters[column] = (char)(value < 0x20 ? value + 0x40 : value);
            }

            string text = new string(characters).TrimEnd();
            if (text.Length != 0) { rows.Add(text); }
        }

        return rows.Count == 0 ? "nothing" : string.Join(" / ", rows);
    }

    // How many of the Color Computer's 16 text rows at $0400 start with text: OK, or the F and name CLOADM shows when it
    // finds the file, rather than the same letters inside a file's name. The VDG shows a character's low six bits,
    // $00-$1F as @ to _ and $20-$3F as space to ?; this reads normal and inverse characters alike.
    private int CocoRowsStarting(string text)
    {
        const int Video = 0x0400;
        const int Columns = 32;
        const int Rows = 16;
        int count = 0;
        for (int row = 0; row < Rows; row++)
        {
            bool starts = true;
            for (int column = 0; column < text.Length && starts; column++)
            {
                int value = Target.Processor.Peek((ushort)(Video + (row * Columns) + column)) & 0x3F;
                starts = (char)(value < 0x20 ? value + 0x40 : value) == text[column];
            }

            if (starts) { count++; }
        }

        return count;
    }

    // Boots a Model III or 4 from a trsdos target's DOS disk in drive 0, as a user would: the DOS's date and time
    // answered, and at its prompt the program's name, which the DOS loads from the disk and starts at its entry; or a
    // Model 4 from a cpm target's CP/M disk, which asks nothing and whose prompt is A>. The
    // DOS's boot and the program's load both read drive 0, so the whole boot is the disk's load, paced and reported as
    // the others are.
    private void BootTrsdos(TargetBuild build, Trs80Model3DebugTarget model3, byte[] bytes, string label, bool cpm)
    {
        ProjectTarget target = build.Target;
        string dos = cpm ? "CP/M" : "the DOS";
        Machines.Chips.FloppyDrive drive = model3.BootDrive ?? throw new ProjectException(
            $"{target.Project.File}: target {target.Name}: a {target.Environment} target boots its disk in drive 0, but the machine has no disk controller.");

        FloppyDisk disk = DmkFormat.Read(bytes);
        MediaActions.KeepReplaced(drive, $"the build's {build.Media.ImageKind} took its place");
        drive.Insert(disk, label, "DMK");
        ForgetBoundaries();
        long booted = (long)model3.CycleCount;
        MediaSpeed mode = MediaSpeedSettings.Boot(tape: false);
        long began = Stopwatch.GetTimestamp();

        // The boot is paced in the machine's time, as T-states of its normal clock, which the Model 4 doubles under
        // TRSDOS 6; the run on to the entry at the clock it then runs at.
        ImageBootPace pace = mode == MediaSpeed.Normal ? new ImageBootPace(began, _speed, Machines.Trs80.Trs80Model3Timing.ClockHertz) : default;
        double took;
        try
        {
            string name = cpm ? CpmEnvironment.ProgramName(target) : TrsdosEnvironment.ProgramName(target);
            took = model3.TypeAtDosPrompt(name, target.Built?.BootSeconds ?? 0, cycles => pace.Wait(cycles, _transport), cpm);
        }
        catch (TimeoutException)
        {
            throw new ProjectException(
                $"{target.Project.File}: target {target.Name}: booted from its {build.Media.ImageKind}, {dos} did not show its prompt within {target.Built?.BootSeconds} seconds; the disk did not boot, or the machine stopped at an error.");
        }

        // TypeAtDosPrompt runs in steps, so it may return a little past the boot's limit; the entry then has a cycle. The
        // time left is in the machine's seconds, at the clock it now runs at, as the Model 4 runs fast under TRSDOS 6.
        long left = (long)(((target.Built?.BootSeconds ?? 0) - took) * Target.ClockHertz);
        ImageBootPace onward = mode == MediaSpeed.Normal ? new ImageBootPace(Stopwatch.GetTimestamp(), _speed, Target.ClockHertz) : default;
        RunToEntry(build, Math.Max(1, left), onward);
        RecordImageLoad(tape: false, mode, drive.Id, skipped: false, (ulong)booted, began);
    }

    // Boots an Altair from a cpm target's CP/M 2.2b disk in drive 0, through DBL, which the launch fits and starts at, and
    // at CP/M's A> types the program's name, which the CCP loads and starts at its entry. CP/M's boot and the program's
    // load both read drive 0, so the whole boot is the disk's load, paced and reported as the others are.
    private void BootAltairCpm(TargetBuild build, AltairDebugTarget altair, byte[] bytes, string label)
    {
        ProjectTarget target = build.Target;
        if (altair.Drives.Count == 0)
        {
            throw new ProjectException(
                $"{target.Project.File}: target {target.Name}: a cpm target boots its disk in drive 0, but the machine has no 88-DCDD.");
        }

        Machines.Altair.AltairDiskDrive drive = altair.Drives[0];
        MediaActions.KeepReplaced(drive, $"the build's {build.Media.ImageKind} took its place");
        drive.Insert(Media.Altair.AltairDisk.Load(bytes), label, Media.Altair.AltairDiskCodec.Name);
        BootSerialCpm(build, drive.Id, altair.TypeAtPrompt);
    }

    // Boots an IMSAI from a cpm target's CP/M 2.2 disk in drive 0, as BootAltairCpm does an Altair: the launch fits the
    // FIF, whose firmware puts its boot loader in memory at the reset.
    private void BootImsaiCpm(TargetBuild build, ImsaiDebugTarget imsai, byte[] bytes, string label)
    {
        Machines.Imsai.ImsaiFloppyDrive drive = imsai.Drives[0];
        MediaActions.KeepReplaced(drive, $"the build's {build.Media.ImageKind} took its place");
        drive.Insert(Media.Floppy.Ibm3740Format.Read(bytes), label, Media.Floppy.Ibm3740Format.Name);

        // The reset is the boot's: the debugger would stop for it at the program's own jump to 0, its warm boot.
        imsai.Reset();
        _ = imsai.TakeResetStop();
        BootSerialCpm(build, drive.Id, imsai.TypeAtPrompt);
    }

    // Runs a machine with a serial terminal, whose drive 0 has the build's disk, to CP/M's prompt, has the program's
    // name typed there, and runs to the program's entry.
    private void BootSerialCpm(TargetBuild build, string drive, Action<string, double, Action<long>?> typeAtPrompt)
    {
        ProjectTarget target = build.Target;
        ForgetBoundaries();
        long booted = (long)Target.CycleCount;
        MediaSpeed mode = MediaSpeedSettings.Boot(tape: false);
        long began = Stopwatch.GetTimestamp();
        ImageBootPace pace = mode == MediaSpeed.Normal ? new ImageBootPace(began, _speed, Target.ClockHertz) : default;
        try
        {
            typeAtPrompt(CpmEnvironment.ProgramName(target), target.Built?.BootSeconds ?? 0, cycles => pace.Wait(cycles, _transport));
        }
        catch (TimeoutException)
        {
            throw new ProjectException(
                $"{target.Project.File}: target {target.Name}: booted from its {build.Media.ImageKind}, CP/M did not show its prompt within {target.Built?.BootSeconds} seconds; the disk did not boot, or the machine stopped at an error.");
        }

        // TypeAtPrompt runs in steps, so it may return a little past the boot's limit; the entry then has a cycle. The
        // pace carries on across both, counting from the boot's start.
        long ran = (long)Target.CycleCount - booted;
        long left = ((long)(target.Built?.BootSeconds ?? 0) * Target.ClockHertz) - ran;
        RunToEntry(build, Math.Max(1, left), pace with { Start = -ran });
        RecordImageLoad(tape: false, mode, drive, skipped: false, (ulong)booted, began);
    }

    // Boots a TRS-80 from a level2 target's SYSTEM tape in its cassette recorder, as a user would: the Model III's
    // Cass? answered L, for the tape's 500 baud, MEMORY SIZE? (or MEM SIZE?) with Return, SYSTEM at BASIC's READY, the
    // tape's name at the *? prompt, and once the program is in memory and the prompt is back, a bare /, which jumps to
    // the tape's entry; with a BASIC entry, MEMORY SIZE? is answered below the program, and BREAK at the *? prompt,
    // CLOAD and RUN follow instead (Level2Environment). A fast load runs the tape in the target's slices (fastTape), as the load is most of a minute of
    // the machine's time for each 3K the program has. A skipped one runs the same way until the tape could have played
    // the name, then a cycle at a time, and once the ROM has matched the name, the transfer Trs80TapeSkip prepared
    // completes if it verified the ROM and the tape; otherwise, as for a tape with BASIC programs after the program,
    // it loads as fast.
    private void BootLevel2(
        TargetBuild build, Machines.Trs80.Trs80CassetteDrive deck, bool model3, byte[] bytes, string label, Action<int> fastTape)
    {
        ProjectTarget target = build.Target;
        MediaActions.KeepReplaced(deck, $"the build's {build.Media.ImageKind} took its place");
        deck.Play(new Media.Trs80.CassetteImage(bytes), label);

        (int start, byte[] program) = ProjectBuild.Image(build);
        ForgetBoundaries();
        long limit = (long)(target.Built?.BootSeconds ?? 0) * Target.ClockHertz;
        long used = 0;
        void Type(string keys)
        {
            foreach (char key in keys) { Target.Input.Key(key); }
        }

        if (model3)
        {
            RunUntil(build, () => Trs80ScreenShows("Cass?"), "the Model III's Cass? question", limit, ref used);
            Type("L");
        }

        // Level II 1.2 asks MEMORY SIZE?, 1.3 MEM SIZE?, and the Model III Memory Size?.
        // With a BASIC entry, BASIC keeps below the program, which it calls.
        RunUntil(build, () => Trs80ScreenShows(model3 ? "Size?" : "SIZE?"), "the MEMORY SIZE? question", limit, ref used);
        Type(target.BasicEntry is null ? "\r" : $"{start - 1}\r");
        RunUntil(build, () => Trs80ScreenShows("READY"), "BASIC's READY prompt", limit, ref used);
        Type("SYSTEM\r");
        RunUntil(build, () => Trs80ScreenCount("*?") == 1, "SYSTEM's *? prompt", limit, ref used);
        MediaSpeed mode = MediaSpeedSettings.Boot(tape: true);
        string name = Level2Environment.ProgramName(target);
        ITapeSkip? skip = mode != MediaSpeed.Skip ? null : Target switch
        {
            Trs80DebugTarget model1 => Trs80TapeSkip.Prepare(model1, name, start, program, build.Entry),
            Trs80Model3DebugTarget model3Target => Trs80TapeSkip.Prepare(model3Target, name, start, program, build.Entry),
            _ => null
        };

        long began = Stopwatch.GetTimestamp();
        ulong before = Target.CycleCount;
        Type($"{name}\r");
        bool skipped = RunUntil(
            build,
            () => deck.Activity == Machines.Devices.DeviceActivity.Idle && Loaded(start, program) && Trs80ScreenCount("*?") == 2,
            "the program loaded and SYSTEM's *? prompt again",
            limit,
            ref used,
            skip,
            mode == MediaSpeed.Normal ? new ImageBootPace(began, _speed, Target.ClockHertz, used) : default,
            mode == MediaSpeed.Normal ? null : fastTape);

        RecordImageLoad(tape: true, mode, deck.Id, skipped, before, began);
        if (target.BasicEntry is { } basicEntry)
        {
            // BREAK leaves SYSTEM for BASIC, which CLOADs the entry, next on the tape, and RUNs it once it is in. On
            // the Model III, SYSTEM's BREAK goes to $06CC, which returns through the loader's fresh stack and restarts
            // the machine, so the launch answers its questions again; the program stays in memory.
            Type("\u0001");
            if (model3)
            {
                RunUntil(build, () => Trs80ScreenShows("Cass?") && !Trs80ScreenShows("READY"), "the Model III's Cass? question again", limit, ref used);
                Type("L");
                RunUntil(build, () => Trs80ScreenShows("Size?"), "the MEMORY SIZE? question again", limit, ref used);
                Type($"{start - 1}\r");
                RunUntil(build, () => Trs80ScreenShows("READY"), "BASIC's READY prompt after the restart", limit, ref used);
            }
            else
            {
                RunUntil(build, () => Trs80ScreenCount("READY") == 2, "BASIC's READY prompt after SYSTEM", limit, ref used);
            }

            int basicStart = Level2Environment.BasicStart(target);
            byte[] basic = Level2Environment.BasicProgram(target, basicEntry).ToImage(address: basicStart);
            Type($"CLOAD\"{Level2Environment.BasicName(basicEntry)}\"\r");
            RunUntil(
                build,
                () => deck.Activity == Machines.Devices.DeviceActivity.Idle && Loaded(basicStart, basic),
                "the BASIC program loaded",
                limit,
                ref used,
                fastTape: mode == MediaSpeed.Normal ? null : fastTape);

            Type("RUN\r");
        }
        else
        {
            Type("/\r");
        }

        RunToEntry(build, limit - used);
    }

    // Whether the TRS-80's screen, 64 columns by 16 rows from $3C00, shows text.
    private bool Trs80ScreenShows(string text) => Trs80ScreenCount(text) != 0;

    // How many times the TRS-80's screen shows text. Each byte is a character in its low 7 bits; the Model I's video
    // RAM has no bit 6 without the lowercase modification, so a byte below $20 is the capital or symbol 64 above it.
    private int Trs80ScreenCount(string text)
    {
        const int Video = 0x3C00;
        const int Size = 64 * 16;
        char[] screen = new char[Size];
        for (int index = 0; index < Size; index++)
        {
            int value = Target.Processor.Peek((ushort)(Video + index)) & 0x7F;
            screen[index] = (char)(value < 0x20 ? value + 0x40 : value);
        }

        int count = 0;
        for (int at = new string(screen).IndexOf(text, StringComparison.Ordinal); at >= 0; at = new string(screen).IndexOf(text, at + 1, StringComparison.Ordinal))
        {
            count++;
        }

        return count;
    }

    // Boots a Sol-20 or Sol-10 from a solos target's CUTS WAV tape in Recorder 1: waits for SOLOS's > prompt, types
    // XEQ, waits for the motor to run and stop, and stops on the first instruction of build.Entry with the program's
    // bytes loaded (checking PC at every instruction boundary after motor stop so PrintHeader's length cannot race
    // past the entry).
    private void BootSolos(TargetBuild build, SolDebugTarget sol, byte[] bytes, string label)
    {
        ProjectTarget target = build.Target;
        LevelTape tape = LevelTape.FromWave(bytes);
        tape.IsWriteProtected = true;
        MediaActions.KeepReplaced(sol.Machine.Cassette1, $"the build's {build.Media.ImageKind} took its place");
        sol.Machine.Cassette1.Eject();
        sol.Machine.Cassette1.Play(tape, label, LevelTapeCodec.Name);

        (int start, byte[] program) = ProjectBuild.Image(build);
        ForgetBoundaries();
        long limit = (long)(target.Built?.BootSeconds ?? 0) * Target.ClockHertz;
        long used = 0;

        bool ShowsPrompt()
        {
            for (int row = 0; row < Machines.Sol.SolTiming.ActiveRows; row++)
            {
                if (sol.Machine.Display.Line(row).TrimEnd().EndsWith('>'))
                {
                    return true;
                }
            }

            return false;
        }

        bool ShowsTapeError()
        {
            for (int row = 0; row < Machines.Sol.SolTiming.ActiveRows; row++)
            {
                if (sol.Machine.Display.Line(row).StartsWith("ERROR ", StringComparison.Ordinal))
                {
                    return true;
                }
            }

            return false;
        }

        RunUntil(build, ShowsPrompt, "SOLOS's > prompt", limit, ref used);
        MediaSpeed mode = MediaSpeedSettings.Boot(tape: true);
        long began = Stopwatch.GetTimestamp();
        ulong before = Target.CycleCount;
        bool savedFast = sol.FastCassette;
        sol.FastCassette = mode != MediaSpeed.Normal;
        try
        {
            foreach (char key in "XEQ\r")
            {
                sol.Key(key);
            }

            ImageBootPace pace = mode == MediaSpeed.Normal
                ? new ImageBootPace(began, _speed, Target.ClockHertz, used)
                : default;

            IDebugProcessor processor = ProgramProcessor(build);
            bool motorStarted = false;
            bool motorStopped = false;
            long nextPoll = used;
            for (long tested = used - 4096; ;)
            {
                if (mode != MediaSpeed.Normal
                    && motorStarted
                    && !motorStopped
                    && sol.Machine.Cassette.Tape1Motor
                    && processor.IsInstructionBoundary
                    && used < limit)
                {
                    if (used >= nextPoll)
                    {
                        pace.Wait(used, _transport);
                        nextPoll = used + 4096;
                    }

                    int slice = (int)Math.Min(4096, limit - used);
                    used += sol.RunTapeBootCycles(slice);
                    continue;
                }

                if (processor.IsInstructionBoundary)
                {
                    if (!motorStarted)
                    {
                        if (sol.Machine.Cassette.Tape1Motor) { motorStarted = true; }
                    }
                    else if (!motorStopped)
                    {
                        if (!sol.Machine.Cassette.Tape1Motor)
                        {
                            motorStopped = true;
                            ForgetBoundaries();
                            RecordImageLoad(tape: true, mode, sol.Machine.Cassette1.Id, skipped: false, before, began);
                        }
                    }
                    else if (processor.ProgramCounter == build.Entry && Loaded(processor, start, program))
                    {
                        _programBase = 0;
                        Target.Processor.CallStack.Reset();
                        processor.CallStack.Reset();
                        break;
                    }

                    if (motorStopped && used - tested >= 4096)
                    {
                        tested = used;
                        if (ShowsTapeError())
                        {
                            throw new ProjectException(
                                $"{target.Project.File}: target {target.Name}: booted from its "
                                    + $"{build.Media.ImageKind}, SOLOS reported a tape error while loading.");
                        }
                    }
                }

                if (used >= limit)
                {
                    throw new ProjectException(
                        $"{target.Project.File}: target {target.Name}: booted from its {build.Media.ImageKind}, "
                            + $"SOLOS did not start the program at ${build.Entry:X4} within "
                            + $"{target.Built?.BootSeconds} seconds.");
                }

                if (used >= nextPoll)
                {
                    pace.Wait(used, _transport);
                    nextPoll = used + 4096;
                }

                used += StepMachineTime();
            }
        }
        finally
        {
            sol.FastCassette = savedFast;
        }
    }

    // Runs the machine until a condition holds at an instruction's start, counting the machine ticks it
    // takes against the boot's limit. The condition, which may read the screen or the program's bytes, is tested every
    // 4,096 ticks, about 4 ms of a 1 MHz machine's time, not at every instruction. A fast tape's load runs in the
    // target's slices between the tests (fastTape), which keep its call stack with less work than a cycle at a time. A
    // skip (skip) runs to its earliest cycle in those slices, or without them in RunCycles, then a cycle at a time to
    // its boundary.
    private bool RunUntil(
        TargetBuild build, Func<bool> done, string what, long limit, ref long used,
        ITapeSkip? skip = null, ImageBootPace pace = default, Action<int>? fastTape = null)
    {
        const int Interval = 4096;
        bool skipped = false;
        long nextPoll = used;
        for (long tested = used - Interval; ;)
        {
            if (used - tested >= Interval && Target.Processor.IsInstructionBoundary)
            {
                tested = used;
                if (done()) { return skipped; }

                // A skip that can no longer complete stops holding the launch to its boundary between arrivals.
                if (skip is not null && skip.Expired) { skip = null; }
            }

            if (used >= limit)
            {
                ProjectTarget target = build.Target;
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: booted from its {build.Media.ImageKind}, the machine did not reach {what} within {target.Built?.BootSeconds} seconds.");
            }

            if (used >= nextPoll)
            {
                pace.Wait(used, _transport);
                nextPoll = used + Interval;
            }

            bool beforeSkip = skip is not null && Target.CycleCount < skip.EarliestCycle;
            if (fastTape is not null && (skip is null || beforeSkip) && used - tested < Interval)
            {
                // Stop at the earlier of the next probe, cancellation poll or boot limit, and the skip's earliest cycle.
                long untilCheck = Math.Min(Interval - (used - tested), limit - used);
                int untilPoll = (int)(nextPoll - used);
                int count = (int)Math.Min(untilCheck, untilPoll);
                if (skip is not null) { count = (int)Math.Min((ulong)count, skip.EarliestCycle - Target.CycleCount); }
                fastTape(count);
                used += count;
                continue;
            }

            if (skip is not null && beforeSkip && used - tested < Interval)
            {
                _transport?.ThrowIfLaunchCancelled();
                long untilCheck = Math.Min(Interval - (used - tested), limit - used);
                int count = (int)Math.Min((ulong)untilCheck, skip.EarliestCycle - Target.CycleCount);
                Target.RunCycles(count);
                used += count;
                continue;
            }

            if (skip is not null
                && Target.Processor.ProgramCounter == skip.Boundary
                && Target.Processor.IsInstructionBoundary)
            {
                _transport?.ThrowIfLaunchCancelled();
                // A transient refusal, such as an interrupt due on this instruction, changes nothing; the ROM's next
                // arrival at the entry, after the interrupt returns, tries again until the skip has expired.
                skipped = skip.TryComplete();
                if (skipped || skip.Expired) { skip = null; }
            }

            used += StepMachineTime();
        }
    }

    // Boots an Apple II from a cpm target's SoftCard CP/M disk in slot 6's drive 1, with the card in slot 4, and at
    // CP/M's A> types the program's name, which the CCP loads and starts at its entry on the card's Z80. CP/M's boot
    // and the program's load both read the disk, so the whole boot is the disk's load, paced and reported as the
    // others are.
    private void BootSoftCardCpm(TargetBuild build, Apple2DebugTarget apple2, byte[] bytes, string label)
    {
        ProjectTarget target = build.Target;
        WozDisk disk = SectorDiskConverter.Convert(bytes, proDosOrder: false);
        MediaActions.KeepReplaced(apple2.BootDrive, $"the build's {build.Media.ImageKind} took its place");
        apple2.InsertBootDisk(disk, label, "DSK");
        ForgetBoundaries();
        long booted = (long)apple2.CycleCount;
        MediaSpeed mode = MediaSpeedSettings.Boot(tape: false);
        long began = Stopwatch.GetTimestamp();
        ImageBootPace pace = mode == MediaSpeed.Normal ? new ImageBootPace(began, _speed, Target.ClockHertz) : default;
        try
        {
            apple2.TypeAtCpmPrompt(CpmEnvironment.ProgramName(target), target.Built?.BootSeconds ?? 0, cycles => pace.Wait(cycles, _transport));
        }
        catch (TimeoutException exception)
        {
            throw new ProjectException(
                $"{target.Project.File}: target {target.Name}: booted from its {build.Media.ImageKind}, {exception.Message}");
        }

        // TypeAtCpmPrompt runs in steps, so it may return a little past the boot's limit; the entry then has a cycle.
        // The pace carries on across both, counting from the boot's start.
        long ran = (long)apple2.CycleCount - booted;
        long left = ((long)(target.Built?.BootSeconds ?? 0) * Target.ClockHertz) - ran;
        RunToEntry(build, Math.Max(1, left), pace with { Start = -ran });
        RecordImageLoad(tape: false, mode, apple2.BootDrive.Id, skipped: false, (ulong)booted, began);
    }

    // The CPU a target's program runs on: a cpm target's on the Apple II runs on the SoftCard's Z80, the machine's
    // second processor; every other on the machine's own.
    private IDebugProcessor ProgramProcessor(TargetBuild build) =>
        build.Target.Environment == "cpm" && Target is Apple2DebugTarget && Target.Processors is [_, var z80, ..]
            ? z80
            : Target.Processor;

    // Runs the machine until an instruction starts at the program's entry with its bytes in memory: from power-on, for
    // as long as the environment takes to boot, or, after a boot's earlier steps, for the machine ticks they left it.
    // A target whose entry is a BASIC program has no entry to wait for: the program runs when BASIC calls it, if ever,
    // so the launch stops at power-on, or runs on from there, its boot then running at the session's speed.
    private void RunToEntry(TargetBuild build, long? cycles = null, ImageBootPace pace = default)
    {
        if (cycles is null) { ForgetBoundaries(); }
        if (build.Target.BasicEntry is not null) { return; }
        (int start, byte[] bytes) = ProjectBuild.Image(build);
        long limit = cycles ?? (long)((build.Target.Built?.BootSeconds ?? 0) * Target.MachineHertz);
        long seconds = (long)Math.Ceiling(limit / Target.MachineHertz);
        long nextPoll = 0;
        IDebugProcessor processor = ProgramProcessor(build);
        ISegmentedProgramLoader? segmented = Target as ISegmentedProgramLoader;
        for (long cycle = 0; ;)
        {
            if (processor.IsInstructionBoundary)
            {
                // The DOS picks an 8088 program's segment.
                int at = segmented is null ? 0 : segmented.CodeSegment << 4;
                if (processor.ProgramCounter == at + build.Entry && Loaded(processor, at + start, bytes))
                {
                    _programBase = at;
                    break;
                }
            }

            if (cycle >= limit)
            {
                ProjectTarget target = build.Target;
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: booted from its {build.Media.ImageKind}, the machine did not start the program at its entry, ${build.Entry:X4}, within the {seconds} seconds its boot had left.");
            }

            if (cycle >= nextPoll)
            {
                pace.Wait(cycle, _transport);
                nextPoll = cycle + 4096;
            }

            // A second processor with the bus, such as the SoftCard's Z80, steps in its own steps, a T-state each, so the
            // check sees each of its instruction boundaries; the machine's steps, an Apple cycle each, can pass one.
            cycle += ReferenceEquals(processor, Target.Processor) || !ReferenceEquals(Target.ActiveProcessor, processor)
                ? StepMachineTime()
                : StepProcessorTime(processor);
        }

        // Both CPUs' calls start afresh at the entry: the boot's are not the program's.
        Target.Processor.CallStack.Reset();
        processor.CallStack.Reset();
    }

    private void RecordImageLoad(bool tape, MediaSpeed mode, string device, bool skipped, ulong before, long began)
    {
        MediaSpeed effective = mode == MediaSpeed.Skip && !skipped ? MediaSpeed.Fast : mode;
        _bootMediaSpeed = MediaSpeedPolicy.Outcome(
            tape, mode, effective, device, mode == effective ? null : "unsupportedOperation");

        _bootMediaSpeed["cycles"] = Target.CycleCount - before;
        _bootMediaSpeed["elapsedMilliseconds"] = Stopwatch.GetElapsedTime(began).TotalMilliseconds;
    }

    // The memory areas a booted program's bytes are in as the CPU it runs on reads them, each once, in the segments'
    // order.
    private List<Enum> ProgramAreas(TargetBuild build)
    {
        IDebugProcessor processor = ProgramProcessor(build);
        List<Enum> areas = [];
        foreach ((int offset, ReadOnlyMemory<byte> bytes) in build.Segments)
        {
            int address = _programBase + offset;
            for (int at = address; at < address + bytes.Length; at += 0x100)
            {
                Enum area = processor.ReadArea((uint)at);
                if (!areas.Contains(area)) { areas.Add(area); }
            }

            Enum last = processor.ReadArea((uint)(address + bytes.Length - 1));
            if (!areas.Contains(last)) { areas.Add(last); }
        }

        return areas;
    }

    // Whether memory holds a program's bytes from its start, as the machine's CPU reads it.
    private bool Loaded(int start, byte[] bytes) => Loaded(Target.Processor, start, bytes);

    // Whether memory holds a program's bytes from its start, as a CPU reads it.
    private static bool Loaded(IDebugProcessor processor, int start, byte[] bytes)
    {
        for (int index = 0; index < bytes.Length; index++)
        {
            if (processor.Peek((uint)(start + index)) != bytes[index]) { return false; }
        }

        return true;
    }
}
