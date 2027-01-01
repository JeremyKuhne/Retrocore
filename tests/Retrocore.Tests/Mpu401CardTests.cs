// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Pc;
using Retrocore.Machines.Tandy1000;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The MPU-401 card by itself and in the IBM PC, the PC AT, the 286 clone and both Tandy 1000s, with BASICA when
///  there are disks, and the sound modules that it plays on when there are ROMs.
/// </summary>
/// <remarks>
///  <para>
///   <c>RETROCORE_IBMPC_MEDIA</c> names a folder with PC DOS 3.30 (the plans repository's
///   <c>RetroCore/assets/ibmpc-media</c>), and <c>RETROCORE_ROLAND_ROMS</c> one with Roland's ROMs (its
///   <c>RetroCore/assets/roland-roms/mame-versioned</c>).
///  </para>
/// </remarks>
[TestClass]
public partial class Mpu401CardTests
{
    private const string Pc = "pc";
    private const string At = "at";
    private const string Clone = "clone286";
    private const string Tandy = "tandy1000";
    private const string TandySx = "tandy1000sx";

    /// <summary>
    ///  The card has two of the channel's 1,024 ports, whatever the lines above the tenth say.
    /// </summary>
    [TestMethod]
    public void HasTwoPorts()
    {
        Mpu401Card card = new(ClockRate.FromHertz(1_000_000));
        Enumerable.Range(0, 0x800).Where(card.HasPort).Should().Equal(0x330, 0x331, 0x730, 0x731);
        card.ReadPort(0x331).Should().Be(0xBF);
        card.IsReady.Should().BeTrue();
    }

    /// <summary>
    ///  Each machine reaches the card at its ports, hears its interrupt, gives it time and has nothing there without it.
    /// </summary>
    /// <param name="name">The machine.</param>
    [TestMethod]
    [DataRow(Pc)]
    [DataRow(At)]
    [DataRow(Clone)]
    [DataRow(Tandy)]
    [DataRow(TandySx)]
    public void MachinesReachTheCard(string name)
    {
        (IMachine bare, Mpu401Card? none) = Create(name, hasCard: false);
        none.Should().BeNull();
        ReadPort(bare, 0x331).Should().Be(0xFF);
        bare.Devices.Should().NotContain(device => device.Id == "midi");

        (IMachine machine, Mpu401Card? found) = Create(name, hasCard: true);
        Mpu401Card card = found ?? throw new AssertFailedException("There is no card.");
        machine.Devices.Should().Contain(card.Device);
        List<byte> sent = [];
        Action<byte>? device = card.Unit.Transmitted;
        card.Unit.Transmitted = value =>
        {
            sent.Add(value);
            device?.Invoke(value);
        };

        // Long enough for the adapters to rest.
        Run(machine, 0.001);
        ReadPort(machine, 0x331).Should().Be(0xBF);
        IsRequested().Should().BeFalse();
        WritePort(machine, 0x331, 0x3F);
        Run(machine, 0.001);
        ReadPort(machine, 0x331).Should().Be(0x3F);
        IsRequested().Should().BeTrue();
        ReadPort(machine, 0x330).Should().Be(0xFE);
        Run(machine, 0.001);
        IsRequested().Should().BeFalse();

        WritePort(machine, 0x330, 0x90);
        Run(machine, 0.0003);
        sent.Should().BeEmpty();
        Run(machine, 0.0001);
        sent.Should().Equal(0x90);

        // Only a file gets what is sent from when it is named.
        card.Device.Held.Length.Should().Be(0);
        using MemoryStream file = new();
        card.Device.Attach(file, "midi.bin", "BIN");
        WritePort(machine, 0x330, 0x45);
        Run(machine, 0.001);
        card.Device.Flush();
        file.ToArray().Should().Equal(0x45);

        card.Unit.Receive(0x42);
        Run(machine, 0.001);
        IsRequested().Should().BeTrue();
        ((IMachineLifecycle)machine).Reset(ResetKind.Warm);
        card.Unit.IsUart.Should().BeFalse();
        card.Unit.Interrupt.Should().BeFalse();

        // The AT and its clone join the channel's IRQ 2 to its second controller's line 1.
        bool IsRequested()
        {
            bool isAt = name is At or Clone;
            int port = isAt ? 0xA0 : 0x20;
            WritePort(machine, port, 0x0A);
            return (ReadPort(machine, port) & (isAt ? 0x02 : 0x04)) != 0;
        }
    }

    /// <summary>
    ///  A program in BASICA resets the unit, has it send a note at once, and has it play a track of its own.
    /// </summary>
    /// <param name="name">The machine.</param>
    [TestMethod]
    [DataRow(Pc)]
    [DataRow(At)]
    public void BasicPlays(string name)
    {
        byte[] dos = Load("RETROCORE_IBMPC_MEDIA", "pcdos330-disk1.img");
        byte[] basic = Load("RETROCORE_IBMPC_MEDIA", "pcdos330-disk2.img");
        (IMachine machine, Mpu401Card? found) = Create(name, hasCard: true, hasRoms: true);
        Mpu401Card card = found ?? throw new AssertFailedException("There is no card.");
        List<byte> sent = [];
        card.Unit.Transmitted = value => { if (value != 0xF8) { sent.Add(value); } };
        IReadOnlyList<FloppyDrive> drives = machine is AtMachine at
            ? at.Bus.Diskettes.Slots
            : ((PcMachine)machine).Bus.Diskettes.Slots;

        drives[0].Insert(ReadImage(dos), "dos", "img");
        drives[1].Insert(ReadImage(basic), "basic", "img");
        (machine as AtMachine)?.Bus.Keyboard.Keyboard.EndPowerOn();

        // Leaves the memory test out, as Ctrl+Alt+Del does.
        ((IMemoryInspection)machine).Poke(0x472, 0x34);
        ((IMemoryInspection)machine).Poke(0x473, 0x12);
        WaitFor(machine, "Enter new date", seconds: 60);
        Type(machine, "\r");
        WaitFor(machine, "Enter new time", seconds: 10);
        Type(machine, "\r");
        WaitFor(machine, "\nA>", seconds: 20);
        Type(machine, "B:BASICA\r");
        WaitFor(machine, "Ok", seconds: 30);
        Type(
            machine,
            """
            10 C=255:GOSUB 100:C=208:GOSUB 100:D=144:GOSUB 200:D=60:GOSUB 200:D=64:GOSUB 200
            20 C=236:GOSUB 100:D=1:GOSUB 200:C=184:GOSUB 100:C=10:GOSUB 100
            30 GOSUB 300:PRINT HEX$(D):FOR I=1 TO 4:READ D:GOSUB 200:NEXT
            40 GOSUB 300:PRINT HEX$(D):FOR I=1 TO 2:READ D:GOSUB 200:NEXT
            50 GOSUB 300:PRINT HEX$(D);"DONE":END
            60 DATA 50,149,62,64,50,252
            100 GOSUB 210:OUT &H331,C
            110 GOSUB 300:IF D<>254 THEN 110 ELSE RETURN
            200 GOSUB 210:OUT &H330,D:RETURN
            210 IF INP(&H331) AND 64 THEN 210 ELSE RETURN
            300 IF INP(&H331) AND 128 THEN 300 ELSE D=INP(&H330):RETURN
            RUN

            """.ReplaceLineEndings("\r"));

        WaitFor(machine, "FCDONE", seconds: 20);
        Screen(machine).Split('\n').Count(line => line.TrimEnd() == "F0").Should().Be(2);
        sent.Should().Equal(0x90, 0x3C, 0x40, 0xFA, 0x95, 0x3E, 0x40);
    }

    /// <summary>
    ///  The hardware view says what the unit does.
    /// </summary>
    [TestMethod]
    public void RowSaysWhatTheUnitDoes()
    {
        Mpu401Card card = new(ClockRate.FromHertz(1_000_000));
        string intelligent = PcLaunch.MidiCardRow(card).Value;
        card.WritePort(0x331, 0x3F);
        card.Advance(1000);
        PcLaunch.MidiCardRow(card).Value.Should().NotBe(intelligent).And.Contain("UART");
    }

    private static void Run(IMachine machine, double seconds) =>
        machine.Run((ulong)(((IMachineClock)machine).ReferenceHertz * seconds));

    private static (IMachine Machine, Mpu401Card? Card) Create(string name, bool hasCard, bool hasRoms = false)
    {
        string inputs = Path.Join(AppContext.BaseDirectory, "Inputs", "Pc");
        switch (name)
        {
            case Pc:
                PcMachine pc = new(
                    hasRoms ? PcSdkModules.Build(inputs) : PcMachineTests.EmptyRoms,
                    new() { RamKilobytes = 512, HasMidiCard = hasCard });

                return (pc, pc.Midi);
            case At:
                AtRoms roms = hasRoms
                    ? PcSdkModules.BuildAt(inputs, 1, PcAdapter.Cga)
                    : new(new byte[AtRoms.HalfSize], new byte[AtRoms.HalfSize], new byte[PcRoms.CharacterSize]);

                AtMachine at = new(roms, new() { RamKilobytes = 512, Adapter = PcAdapter.Cga, HasMidiCard = hasCard });
                return (at, at.Midi);
            case Clone:
                AtRoms empty = new(new byte[AtRoms.HalfSize], new byte[AtRoms.HalfSize], new byte[PcRoms.CharacterSize]);
                AtMachine clone = new(empty, AtMachineTests.CloneOptions(25_000_000) with { HasMidiCard = hasCard });
                return (clone, clone.Midi);
            default:
                Tandy1000Machine tandy = new(
                    new(new byte[Tandy1000Roms.BiosSpace / 2], new byte[Tandy1000Video.CharacterSize]),
                    name == Tandy ? Tandy1000Model.Tandy1000 : Tandy1000Model.Tandy1000Sx,
                    memory: 0x80000,
                    hasMidiCard: hasCard);

                return (tandy, tandy.Bus.Midi);
        }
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
}
