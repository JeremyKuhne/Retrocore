// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Pc;
using Retrocore.Machines.Tandy1000;
using Retrocore.Media.Floppy;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Ad Lib card by itself and in the IBM PC, the PC AT and both Tandy 1000s, with Ad Lib's own programs when there
///  are disks.
/// </summary>
/// <remarks>
///  <para>
///   <c>RETROCORE_IBMPC_MEDIA</c> names a folder with PC DOS and Ad Lib's disks (the plans repository's
///   <c>RetroCore/assets/ibmpc-media</c>), and <c>RETROCORE_TANDY1000_MEDIA</c> one with MS-DOS 3.20
///   (<c>RetroCore/assets/tandy1000-media</c>).
///  </para>
/// </remarks>
[TestClass]
public class AdLibCardTests
{
    private const string Pc = "pc";
    private const string At = "at";
    private const string FastAt = "at8";
    private const string Tandy = "tandy1000";
    private const string TandySx = "tandy1000sx";

    // A slot at its loudest.
    private const double Loudest = 4080 / 32768.0;

    /// <summary>
    ///  The card has two of the channel's 1,024 ports, whatever the lines above the tenth say.
    /// </summary>
    [TestMethod]
    public void HasTwoPorts()
    {
        AdLibCard card = new();
        Enumerable.Range(0, 0x400).Where(card.HasPort).Should().Equal(0x388, 0x389);
        Enumerable.Range(0x400, 0x400).Where(card.HasPort).Should().Equal(0x788, 0x789);
        card.ReadPort(0x388).Should().Be(0x06);
        card.ReadPort(0x389).Should().Be(0xFF);
        card.IsReady.Should().BeTrue();
    }

    /// <summary>
    ///  Each machine reaches the card at its ports, and has nothing there without it.
    /// </summary>
    /// <param name="name">The machine.</param>
    [TestMethod]
    [DataRow(Pc)]
    [DataRow(At)]
    [DataRow(Tandy)]
    [DataRow(TandySx)]
    public void MachinesReachTheCard(string name)
    {
        (IMachine bare, AdLibCard? none) = Create(name, PcSoundCard.None);
        none.Should().BeNull();
        ReadPort(bare, 0x388).Should().Be(0xFF);
        WritePort(bare, 0x388, 0x20);
        ReadPort(bare, 0x388).Should().Be(0xFF);

        (IMachine machine, AdLibCard card) = CreateWithCard(name);
        ReadPort(machine, 0x388).Should().Be(0x06);
        WritePort(machine, 0x388, 0x43);
        WritePort(machine, 0x389, 0x5A);
        card.Chip.Register(0x43).Should().Be(0x5A);
        ((IMachineLifecycle)machine).Reset(ResetKind.Warm);
        card.Chip.Register(0x43).Should().Be(0);
    }

    /// <summary>
    ///  The card's timer keeps the crystal's time on each machine, a sample every 288 dots, whether or not anyone
    ///  listens.
    /// </summary>
    /// <param name="name">The machine.</param>
    /// <param name="listens">Whether someone listens.</param>
    [TestMethod]
    [DataRow(Pc, false)]
    [DataRow(Pc, true)]
    [DataRow(At, false)]
    [DataRow(FastAt, true)]
    [DataRow(Tandy, false)]
    [DataRow(TandySx, true)]
    public void TimersKeepTime(string name, bool listens)
    {
        (IMachine machine, AdLibCard card) = CreateWithCard(name);
        if (listens) { ((IAudioSource)machine).Attach(new CollectingAudioSink()); }
        IMachineClock clock = (IMachineClock)machine;
        double second = clock.TicksPerSecond.Hertz;

        // Timer 2 counts 16 samples at a time: 100 of those are 1,600.
        Set(card, 0x03, 256 - 100);
        Set(card, 0x04, 0x02);
        double before = clock.Ticks;
        while ((card.ReadPort(0x388) & 0x20) == 0) { machine.Run(16); }
        double first = (clock.Ticks - before) / second;
        first.Should().BeApproximately(1600 / 49715.9, 17 / 49715.9);

        // The flag is seen up to 16 clocks late, so ten periods together are measured more finely.
        before = clock.Ticks;
        for (int turn = 0; turn < 10; turn++)
        {
            Set(card, 0x04, 0x80);
            while ((card.ReadPort(0x388) & 0x20) == 0) { machine.Run(16); }
        }

        ((clock.Ticks - before) / second).Should().BeApproximately(16000 / 49715.9, 0.00002);
    }

    /// <summary>
    ///  The status reads that Ad Lib's driver waits with, 6 after an address and 35 after a value, take the 12 and 84
    ///  clocks that the chip needs also on the fastest machine.
    /// </summary>
    /// <param name="reads">The reads.</param>
    /// <param name="clocks">The chip's clocks.</param>
    [TestMethod]
    [DataRow(6, 12)]
    [DataRow(35, 84)]
    public void DriversReadsWaitLongEnough(int reads, int clocks)
    {
        // Writes 1 to a register, reads the status, writes 2 to the register and stays there. An address and a
        // value are written with the same instruction and bus cycle, so the reads between two values show both waits.
        byte[] program =
        [
            0xBA, 0x88, 0x03, 0xB0, 0xA0, 0xEE, 0x42, 0xB0, 0x01, 0xEE, 0x4A,
            .. Enumerable.Repeat((byte)0xEC, reads),
            0x42, 0xB0, 0x02, 0xEE, 0xEB, 0xFE
        ];

        byte[] bios = new byte[AtRoms.HalfSize * 2];
        program.CopyTo(bios, bios.Length - 0x100);
        byte[] start = [0xEA, 0x00, 0xFF, 0x00, 0xF0];
        start.CopyTo(bios, bios.Length - 0x10);
        AtRoms roms = new(
            [.. bios.Where((_, index) => index % 2 == 0)],
            [.. bios.Where((_, index) => index % 2 != 0)],
            new byte[PcRoms.CharacterSize]);

        AtMachine machine = new(roms, new()
        {
            ClockHertz = 8_000_000,
            Adapter = PcAdapter.Cga,
            SoundCard = PcSoundCard.AdLib
        });

        double first = WaitForValue(1);
        (WaitForValue(2) - first).Should().BeGreaterThan(clocks / 3_579_545.0);

        double WaitForValue(int value)
        {
            for (int turn = 0; turn < 100_000; turn++)
            {
                if (machine.AdLib?.Chip.Register(0xA0) == value)
                {
                    return ((IMachineClock)machine).Ticks / ((IMachineClock)machine).TicksPerSecond.Hertz;
                }

                ((IMachine)machine).Run(1);
            }

            throw new AssertFailedException($"The program didn't write {value}.");
        }
    }

    /// <summary>
    ///  A note is heard at its pitch in the machine's sound, as far up and down as the speaker's.
    /// </summary>
    /// <param name="name">The machine.</param>
    [TestMethod]
    [DataRow(Pc)]
    [DataRow(At)]
    [DataRow(FastAt)]
    [DataRow(Tandy)]
    [DataRow(TandySx)]
    public void NotesJoinTheMachinesSound(string name)
    {
        (IMachine machine, AdLibCard card) = CreateWithCard(name);
        CollectingAudioSink sink = new();
        IAudioSource audio = (IAudioSource)machine;
        audio.Attach(sink);
        PlayNote(card, octave: 4, frequency: 577);
        machine.Run((ulong)((IMachineClock)machine).ReferenceHertz);
        audio.Flush();

        // The first quarter of a second has the beginning, which the sound's high-pass filter takes in.
        float[] samples = [.. sink.Samples.ToArray().Where((_, index) => index % 2 == 0).Skip(audio.SampleRate / 4)];
        ((double)samples.Max()).Should().BeApproximately(Loudest, 0.002);
        ((double)samples.Min()).Should().BeApproximately(-Loudest, 0.002);
        int rises = samples.Skip(1).Zip(samples).Count(pair => pair.First > 0 && pair.Second <= 0);
        ((double)rises / samples.Length * audio.SampleRate).Should().BeApproximately(437.5, 2);
    }

    /// <summary>
    ///  The filter loses what the four poles of the card's two stages do.
    /// </summary>
    /// <param name="octave">The note's octave.</param>
    /// <param name="frequency">Its frequency number.</param>
    /// <param name="multiple">Its multiple.</param>
    /// <param name="tolerance">How far off the loss may be, in decibels.</param>
    [TestMethod]
    [DataRow(4, 659, 2, 0.1)]
    [DataRow(6, 824, 2, 0.1)]
    [DataRow(7, 824, 2, 0.1)]
    [DataRow(7, 634, 4, 0.1)]
    [DataRow(7, 824, 4, 0.2)]
    [DataRow(7, 942, 4, 0.3)]
    public void FilterLosesWhatTheCircuitDoes(int octave, int frequency, int multiple, double tolerance)
    {
        const double SampleRate = 3579545.4545 / 72;
        AdLibCard card = new();
        PlayNote(card, octave, frequency, multiple);
        double hertz = frequency * (double)(1 << octave) * multiple * SampleRate / (1 << 20);
        for (int i = 0; i < 100; i++) { card.Sample(); }

        System.Numerics.Complex before = 0;
        System.Numerics.Complex after = 0;
        for (int i = 0; i < 49716; i++)
        {
            card.Sample();
            double angle = -2 * Math.PI * hertz * i / SampleRate;
            System.Numerics.Complex turn = System.Numerics.Complex.FromPolarCoordinates(1, angle);
            before += card.Chip.Output * turn;
            after += card.Level * turn;
        }

        double loss = 20 * Math.Log10(before.Magnitude / after.Magnitude);
        loss.Should().BeApproximately(Stage(2.2) + Stage(1.15), tolerance);

        // A stage of two equal resistors and capacitors around an amplifier.
        double Stage(double gain)
        {
            double s = 2 * Math.PI * hertz * 2200 * 4.7e-9;
            double real = 1 - (s * s);
            double imaginary = (3 - gain) * s;
            return 10 * Math.Log10((real * real) + (imaginary * imaginary));
        }
    }

    /// <summary>
    ///  Once the chip is silent the card is too, to the last bit.
    /// </summary>
    [TestMethod]
    public void NothingIsLeftAfterANote()
    {
        AdLibCard card = new();
        PlayNote(card, octave: 4, frequency: 577);
        for (int i = 0; i < 100; i++) { card.Sample(); }
        card.Level.Should().NotBe(0);
        Set(card, 0xB0, 0x00);
        for (int i = 0; i < 400; i++) { card.Sample(); }
        card.Chip.Output.Should().Be(0);
        card.Level.Should().Be(0);
    }

    /// <summary>
    ///  Ad Lib's <c>TEST.EXE</c> looks for the card with its timers, and says so when there is none.
    /// </summary>
    /// <param name="name">The machine.</param>
    [TestMethod]
    [DataRow(Pc)]
    [DataRow(TandySx)]
    public void AdLibsTestMissesTheCard(string name)
    {
        IMachine machine = StartDos(name, PcSoundCard.None, "adlib-jukebox-164.img", out _);
        Type(machine, "TEST\r");
        WaitFor(machine, "not found", seconds: 40);
    }

    /// <summary>
    ///  Ad Lib's test programs play their tune: one that drives the card itself, and one that asks the driver of 1987,
    ///  <c>SOUND.COM</c>, which it stays under.
    /// </summary>
    /// <param name="name">The machine.</param>
    /// <param name="disk">The disk.</param>
    /// <param name="command">What to type.</param>
    /// <param name="beat">The seconds from a note to the next.</param>
    [TestMethod]
    [DataRow(Pc, "adlib-jukebox-164.img", "TEST", 0.548)]
    [DataRow(At, "adlib-jukebox-164.img", "TEST", 0.548)]
    [DataRow(FastAt, "adlib-jukebox-164.img", "TEST", 0.548)]
    [DataRow(Tandy, "adlib-jukebox-164.img", "TEST", 0.548)]
    [DataRow(TandySx, "adlib-jukebox-164.img", "TEST", 0.548)]
    [DataRow(Pc, "adlib-jukebox-150.img", "SOUND\rTEST1", 0.5)]
    [DataRow(At, "adlib-jukebox-150.img", "SOUND\rTEST1", 0.5)]
    [DataRow(FastAt, "adlib-jukebox-150.img", "SOUND\rTEST1", 0.5)]
    [DataRow(Tandy, "adlib-jukebox-150.img", "SOUND\rTEST1", 0.5)]
    [DataRow(TandySx, "adlib-jukebox-150.img", "SOUND\rTEST1", 0.5)]
    public void AdLibsTestsPlay(string name, string disk, string command, double beat)
    {
        IMachine machine = StartDos(name, PcSoundCard.AdLib, disk, out AdLibCard? found);
        AdLibCard card = found ?? throw new AssertFailedException("There is no card.");
        CollectingAudioSink sink = new();
        IAudioSource audio = (IAudioSource)machine;
        audio.Attach(sink);
        Type(machine, command + "\r");

        // The first five channels have the tune's first five notes, one each, and the others play along.
        List<double> starts = [];
        List<int> notes = [];
        ulong step = (ulong)((IMachineClock)machine).ReferenceHertz / 200;
        for (int turn = 0; turn < 60 * 200 && starts.Count < 5; turn++)
        {
            machine.Run(step);
            if ((card.Chip.Register(0xB0 + starts.Count) & 0x20) == 0) { continue; }
            notes.Add(Note(card, starts.Count));
            starts.Add(((IMachineClock)machine).Ticks / ((IMachineClock)machine).TicksPerSecond.Hertz);
        }

        audio.Flush();
        notes.Should().Equal(-24, -8, -5, -1, 2);
        for (int note = 2; note < starts.Count; note++)
        {
            (starts[note] - starts[note - 1]).Should().BeApproximately(beat, 0.02);
        }

        sink.Samples.ToArray().Max().Should().BeInRange(0.15f, 0.5f);

        // Semitones from the A of 440 Hz.
        static int Note(AdLibCard card, int channel)
        {
            int high = card.Chip.Register(0xB0 + channel);
            int frequency = ((high & 3) << 8) | card.Chip.Register(0xA0 + channel);
            double hertz = frequency * (double)(1 << ((high >> 2) & 7)) * 49715.9 / (1 << 20);
            return (int)Math.Round(12 * Math.Log2(hertz / 440));
        }
    }

    /// <summary>
    ///  The sample, <c>sample/adlib</c>, plays both of its voices on each of its targets, whose own option puts the
    ///  card in.
    /// </summary>
    /// <param name="target">The sample's target.</param>
    [TestMethod]
    [DataRow("pc")]
    [DataRow("tandy1000")]
    [DataRow("tandy1000sx")]
    public void SamplePlays(string target)
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["project"] = Path.Join(RepositoryRoot(), "sample", "adlib"),
            ["target"] = target,
            ["stopOnEntry"] = false
        });

        client.Request("configurationDone", []);
        DateTime end = DateTime.UtcNow.AddSeconds(60);
        while (SoundCard() != "Ad Lib, 2 of 9 voices playing")
        {
            Thread.Sleep(50);
            DateTime.UtcNow.Should().BeBefore(end, $"the tune starts: {SoundCard()}");
        }

        string? SoundCard() => client.Request("retro/devices", [])["hardware"]?.AsArray()
            .Single(row => row.String("id") == "soundCard").String("value");
    }

    /// <summary>
    ///  The hardware view counts the voices whose keys are down, and the drums apart from them.
    /// </summary>
    [TestMethod]
    public void RowCountsVoicesAndDrums()
    {
        AdLibCard card = new();
        PlayNote(card, octave: 4, frequency: 577);
        Set(card, 0xB7, 0x20);
        PcLaunch.SoundCardRow(card).Value.Should().Be("Ad Lib, 2 of 9 voices playing");
        Set(card, 0xBD, 0x32);
        PcLaunch.SoundCardRow(card).Value.Should().Be("Ad Lib, 1 of 6 voices and 2 of 5 drums playing");
    }

    private static string RepositoryRoot()
    {
        string? root = AppContext.BaseDirectory;
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        return root ?? throw new InvalidOperationException("The repository root was not found.");
    }

    private static (IMachine Machine, AdLibCard Card) CreateWithCard(string name)
    {
        (IMachine machine, AdLibCard? card) = Create(name, PcSoundCard.AdLib);
        return (machine, card ?? throw new AssertFailedException("There is no card."));
    }

    private static (IMachine Machine, AdLibCard? Card) Create(string name, PcSoundCard soundCard, bool hasRoms = false)
    {
        string inputs = Path.Join(AppContext.BaseDirectory, "Inputs", "Pc");
        switch (name)
        {
            case Pc:
                PcMachine pc = new(
                    hasRoms ? PcSdkModules.Build(inputs) : PcMachineTests.EmptyRoms,
                    new() { RamKilobytes = 512, SoundCard = soundCard });

                return (pc, pc.AdLib);
            case At or FastAt:
                AtRoms roms = hasRoms
                    ? PcSdkModules.BuildAt(inputs, name == At ? 1 : 3, PcAdapter.Cga)
                    : new(new byte[AtRoms.HalfSize], new byte[AtRoms.HalfSize], new byte[PcRoms.CharacterSize]);

                AtMachine at = new(roms, new()
                {
                    ClockHertz = name == At ? 6_000_000 : 8_000_000,
                    RamKilobytes = 512,
                    Adapter = PcAdapter.Cga,
                    SoundCard = soundCard
                });

                return (at, at.AdLib);
            default:
                Tandy1000Model model = name == Tandy ? Tandy1000Model.Tandy1000 : Tandy1000Model.Tandy1000Sx;
                Tandy1000Roms tandyRoms = hasRoms
                    ? Tandy1000SdkModules.Build(directory: null, model, hasCard: false)
                    : new(new byte[Tandy1000Roms.BiosSpace / 2], new byte[Tandy1000Video.CharacterSize]);

                Tandy1000Machine tandy = new(tandyRoms, model, memory: 0x80000, soundCard: soundCard);

                return (tandy, tandy.Bus.AdLib);
        }
    }

    // Starts DOS from drive A and makes B, with one of Ad Lib's disks, the current drive.
    private static IMachine StartDos(string name, PcSoundCard soundCard, string disk, out AdLibCard? card)
    {
        bool isTandy = name is Tandy or TandySx;
        byte[] program = Load("RETROCORE_IBMPC_MEDIA", disk);
        byte[] dos = isTandy
            ? Load("RETROCORE_TANDY1000_MEDIA", "msdos320-disk1.img")
            : Load("RETROCORE_IBMPC_MEDIA", "pcdos330-disk1.img");

        (IMachine machine, card) = Create(name, soundCard, hasRoms: true);
        switch (machine)
        {
            case PcMachine pc:
                pc.Bus.Diskettes.Slots[0].Insert(ReadImage(dos), "dos", "img");
                pc.Bus.Diskettes.Slots[1].Insert(ReadImage(program), disk, "img");
                break;
            case AtMachine at:
                at.Bus.Diskettes.Slots[0].Insert(ReadImage(dos), "dos", "img");
                at.Bus.Diskettes.Slots[1].Insert(ReadImage(program), disk, "img");
                at.Bus.Keyboard.Keyboard.EndPowerOn();
                break;
            case Tandy1000Machine tandy:
                tandy.Bus.Floppy.Insert(0, ReadImage(dos));
                tandy.Bus.Floppy.Insert(1, ReadImage(program));
                break;
        }

        // Leaves the memory test out, as Ctrl+Alt+Del does.
        ((IMemoryInspection)machine).Poke(0x472, 0x34);
        ((IMemoryInspection)machine).Poke(0x473, 0x12);
        WaitFor(machine, "Enter new date", seconds: 60);
        Type(machine, "\r");
        WaitFor(machine, "Enter new time", seconds: 10);
        Type(machine, "\r");
        WaitFor(machine, "\nA>", seconds: 20);
        Type(machine, "B:\r");
        WaitFor(machine, "\nB>", seconds: 10);
        return machine;
    }

    private static byte[] Load(string variable, string file)
    {
        string? folder = Environment.GetEnvironmentVariable(variable);
        string path = Path.Join(folder, file);
        if (string.IsNullOrEmpty(folder) || !File.Exists(path))
        {
            Assert.Inconclusive($"Set {variable} to a folder with {file}.");
        }

        return File.ReadAllBytes(path);
    }

    // A disk of 40 tracks with 9 sectors on each side.
    private static FloppyDisk ReadImage(byte[] image)
    {
        FloppyDisk disk = new();
        for (int index = 0; index < image.Length / 512; index++)
        {
            byte cylinder = (byte)(index / 18);
            byte side = (byte)(index / 9 % 2);
            byte[] data = image[(index * 512)..((index + 1) * 512)];
            disk.Add(cylinder, side, new(cylinder, side, (byte)((index % 9) + 1), data, doubleDensity: true));
        }

        return disk;
    }

    private static void Type(IMachine machine, string text)
    {
        IKeyboard keyboard = (IKeyboard)machine;
        foreach (char character in text)
        {
            while (keyboard.Pending > 0) { machine.Run(10_000); }
            keyboard.Type(character).Should().BeTrue();
        }

        while (keyboard.Pending > 0) { machine.Run(10_000); }
    }

    private static void WaitFor(IMachine machine, string text, int seconds)
    {
        for (int step = 0; step < seconds * 10; step++)
        {
            if (Screen(machine).Contains(text, StringComparison.Ordinal)) { return; }
            machine.Run((ulong)(((IMachineClock)machine).ReferenceHertz / 10));
        }

        Assert.Fail($"No \"{text}\" in {seconds} s:{Screen(machine)}");
    }

    private static string Screen(IMachine machine)
    {
        const int Columns = 80;
        char[] text = new char[(Columns + 1) * 25];
        for (int position = 0, cell = 0; position < text.Length; position++)
        {
            if (position % (Columns + 1) == 0)
            {
                text[position] = '\n';
                continue;
            }

            byte code = machine.Peek((uint)(0xB8000 + (cell++ * 2)));
            text[position] = code is >= 0x20 and < 0x7F ? (char)code : ' ';
        }

        return new(text);
    }

    private static byte ReadPort(IMachine machine, int port)
    {
        switch (machine)
        {
            case PcMachine pc:
                return PcMachineTests.Read(pc, (uint)port);
            case AtMachine at:
                I80286BusAccess access = new(I80286BusCycle.IoRead, IsWord: false, IsLocked: false);
                ((ISignaledBus<uint, ushort, I80286BusAccess>)at.Bus).Read((uint)port, access, out ushort value);
                return (byte)value;
            default:
                return ((Tandy1000Machine)machine).Bus.In(port);
        }
    }

    private static void WritePort(IMachine machine, int port, byte value)
    {
        switch (machine)
        {
            case PcMachine pc:
                PcMachineTests.Write(pc, (uint)port, value);
                break;
            case AtMachine at:
                I80286BusAccess access = new(I80286BusCycle.IoWrite, IsWord: false, IsLocked: false);
                ((ISignaledBus<uint, ushort, I80286BusAccess>)at.Bus).Write((uint)port, access, value);
                break;
            default:
                ((Tandy1000Machine)machine).Bus.Out(port, value);
                break;
        }
    }

    private static void Set(AdLibCard card, int register, int value)
    {
        card.WritePort(0x388, (byte)register);
        card.WritePort(0x389, (byte)value);
    }

    // A carrier alone at full level.
    private static void PlayNote(AdLibCard card, int octave, int frequency, int multiple = 1)
    {
        Set(card, 0x23, 0x20 | multiple);
        Set(card, 0x63, 0xF0);
        Set(card, 0x83, 0x0F);
        Set(card, 0xA0, frequency & 0xFF);
        Set(card, 0xB0, 0x20 | (octave << 2) | (frequency >> 8));
    }
}
