// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.RegularExpressions;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Apple3;
using Retrocore.Machines.Chips.ProFile;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  SOS 1.3 on the Apple III, from Apple's disks: the System Utilities boot, format and copy, on floppies and on a
///  ProFile, and Business BASIC runs and saves a program and reads the joysticks.
/// </summary>
/// <remarks>
///  <para>
///   The disks are in <c>RETROCORE_APPLE3_DISKS</c> or <c>%USERPROFILE%\Retrocore\apple3-disks</c>; the tests are
///   inconclusive without them (the ROM is the dump or the SDK's build). Each waits for text on the screen rather than
///   for a time.
///  </para>
/// </remarks>
[TestClass]
public class Apple3SosTests
{
    private const string Utilities = "Apple3SOS1.3SysUtils.dsk";
    private const string BusinessBasic = "Apple3BusBasic1.23.dsk";

    private static string Disks => Environment.GetEnvironmentVariable("RETROCORE_APPLE3_DISKS")
        ?? Path.Join(ExternalTestData.Root, "apple3-disks");

    /// <summary>
    ///  The System Utilities format a blank disk in .D2, copy the boot disk onto it, and the copy boots to their menu.
    /// </summary>
    [TestMethod]
    public void UtilitiesFormatAndCopyADiskThatBoots()
    {
        Apple3Machine machine = Boot(Utilities);
        machine.Drives[1].Insert(WozDisk.CreateBlank(), "blank", "WOZ");
        RunUntil(machine, "Please select a command", seconds: 90);

        Type(machine, "D");
        RunUntil(machine, "Device Handling Commands Menu", seconds: 10);
        Type(machine, "F");
        RunUntil(machine, "with the new volume name", seconds: 10);
        Type(machine, "\r");
        machine.RunFor(TimeSpan.FromSeconds(1));
        Type(machine, "TEST\r");
        RunUntil(machine, "Formatting successful", seconds: 60, disk: MediaSpeed.Normal);

        Type(machine, "\u001B");
        RunUntil(machine, "Device Handling Commands Menu", seconds: 10);
        Type(machine, "C");
        RunUntil(machine, "With the new volume name", seconds: 10);
        Type(machine, ".D1\r");
        machine.RunFor(TimeSpan.FromSeconds(1));
        Type(machine, ".D2\r");
        machine.RunFor(TimeSpan.FromSeconds(1));
        Type(machine, "\r");
        RunUntil(machine, "Destroy old /TEST", seconds: 20);
        Type(machine, "Y");
        RunUntil(machine, "Copy successful", seconds: 120, disk: MediaSpeed.Normal);

        WozDisk copy = machine.Drives[1].Eject() ?? throw new InvalidOperationException("The copy left the drive.");
        Apple3Machine second = Apple3MachineTests.Machine();
        second.Drives[0].Insert(WozDisk.Load(copy.Export()), "copy", "WOZ");
        RunUntil(second, "Please select a command", seconds: 90);
        Screen(second).Should().Contain("Apple /// Utilities");
    }

    /// <summary>
    ///  With a ProFile card in slot 4, where the System Utilities disk's SOS.DRIVER has .PROFILE, the Utilities format
    ///  the ProFile, copy SOS.KERNEL onto it and list it; the file's bytes are the floppy's, and a second boot lists
    ///  the volume SOS wrote.
    /// </summary>
    [TestMethod]
    public void UtilitiesFormatAProFileAndCopyAFileToIt()
    {
        Apple3Machine machine = Boot(Utilities);
        byte[] blocks = new byte[512 * 9728];
        machine.Bus.InstallProFile(4).Drive.Insert(new MemoryBlockDevice(blocks, isReadOnly: false), "profile", "PO");
        RunUntil(machine, "Please select a command", seconds: 90);

        Type(machine, "D");
        RunUntil(machine, "Device Handling Commands Menu", seconds: 10);
        Type(machine, "F");
        RunUntil(machine, "with the new volume name", seconds: 10);
        Type(machine, ".PROFILE\r");
        machine.RunFor(TimeSpan.FromSeconds(1));
        Type(machine, "HARD\r");
        RunUntil(machine, "Formatting successful", seconds: 60, disk: MediaSpeed.Normal);

        Type(machine, "\u001B");
        RunUntil(machine, "Device Handling Commands Menu", seconds: 10);
        Type(machine, "\u001B");
        RunUntil(machine, "F - File handling commands", seconds: 10);
        Type(machine, "F");
        RunUntil(machine, "File Handling Commands Menu", seconds: 10);
        Type(machine, "C");
        RunUntil(machine, "Copy the files:", seconds: 10);
        Type(machine, "SOS.KERNEL\r");
        machine.RunFor(TimeSpan.FromSeconds(1));
        Type(machine, "/HARD/SOS.KERNEL\r");
        RunUntil(machine, "---> /HARD/SOS.KERNEL", seconds: 60, disk: MediaSpeed.Normal);

        Type(machine, "\u001B");
        RunUntil(machine, "File Handling Commands Menu", seconds: 10);
        ListHard(machine);
        Screen(machine).Should().Contain("SOS.KERNEL");

        // What SOS wrote through .PROFILE is a SOS volume holding the floppy's file.
        byte[] image = Image(machine.Bus.ProFileIn(4)?.Drive);
        SosVolume hard = SosVolume.ReadBlocks(image);
        hard.Name.Should().Be("HARD");
        byte[] floppy = SosVolume.Read(File.ReadAllBytes(Path.Join(Disks, Utilities)), proDosOrder: false).ReadFile("SOS.KERNEL");
        hard.ReadFile("SOS.KERNEL").Should().Equal(floppy);

        // A fresh machine reads the volume from the ProFile.
        Apple3Machine second = Boot(Utilities);
        second.Bus.InstallProFile(4).Drive.Insert(new MemoryBlockDevice(image, isReadOnly: false), "profile", "PO");
        RunUntil(second, "Please select a command", seconds: 90);
        Type(second, "F");
        RunUntil(second, "File Handling Commands Menu", seconds: 10);
        ListHard(second);
        Screen(second).Should().Contain("SOS.KERNEL");
    }

    /// <summary>
    ///  Business BASIC runs a typed program, with shifted symbols, and saves it where an unlocked and deleted file
    ///  was.
    /// </summary>
    [TestMethod]
    public void BusinessBasicRunsAndSavesAProgram()
    {
        Apple3Machine machine = Boot(BusinessBasic);
        RunUntil(machine, "TOTAL BLOCKS", seconds: 90);
        machine.RunFor(TimeSpan.FromSeconds(2));

        Type(machine, "HOME\r10 PRINT 6*7;\"!\"\rRUN\r");
        RunUntil(machine, "42!", seconds: 10);

        // HELLO ends with NEW, so the program in memory, read through BASIC's banked pointers, is the typed line.
        BasicProgram typed = BasicProgram.Read(BasicDialect.BusinessBasic, new Apple3BasicMemory(machine.Bus));
        typed.ToText().Should().Be("10 PRINT 6*7;\"!\"\n");

        Type(machine, "UNLOCK RENUMBER.DOC\rDELETE RENUMBER.DOC\rSAVE SIX\rCATALOG\r");
        RunUntil(machine, "BLOCKS FREE", seconds: 30, disk: MediaSpeed.Normal);
        machine.RunFor(TimeSpan.FromSeconds(1));
        Screen(machine).Should().Contain(" SIX ");

        // The volume on the disk lists what CATALOG does: each lock, type, block count, name, date
        // of change, and length, and the free blocks.
        WozDisk disk = machine.Drives[0].Eject() ?? throw new InvalidOperationException("The disk left the drive.");
        byte[] image = SectorDiskReader.Read(disk, proDosOrder: false);
        IMediaVolume volume = MediaRecognizer.Read(image, "dsk")[0].Volumes[0];
        volume.FileSystem.Should().Be("SOS");
        string screen = Screen(machine);
        screen.Should().Contain($"BLOCKS FREE: {volume.Space?.Free} ");
        foreach (MediaFile file in volume.List().TakeLast(16))
        {
            string changed = file.Modified?.ToString("MM/dd/yy HH:mm", CultureInfo.InvariantCulture) ?? "";
            string locked = file.Locked ? @"\*" : " ";
            screen.Should().MatchRegex($@"{locked}{file.Type,-7}{file.Sectors:00000} {Regex.Escape(file.Name)} +{changed} \S+ \S+  {file.Length} ");
        }
    }

    /// <summary>
    ///  Business BASIC, through SOS, reads the first controller as joystick 0 and the second as joystick 1.
    /// </summary>
    [TestMethod]
    public void BusinessBasicReadsTheJoysticks()
    {
        Apple3Machine machine = Boot(BusinessBasic);
        RunUntil(machine, "TOTAL BLOCKS", seconds: 90);
        machine.RunFor(TimeSpan.FromSeconds(2));

        // Sticks at X 10, Y 215 up from the bottom, and X 250, Y 5.
        ControllerState first = new("First", (10 << 8) - 32768, (40 << 8) - 32768, ControllerButtons.South);
        ControllerState second = new("Second", (250 << 8) - 32768, (250 << 8) - 32768, ControllerButtons.East);
        machine.Bus.Joysticks.Apply([first, second]);
        Type(machine, "HOME\rPRINT PDL(0);\"/\";PDL(1);\"/\";PDL(2);\"/\";PDL(3);\"!\"\r");
        int[] axes = Numbers('!');

        // SOS's polling adds up to 27 microseconds, over three steps of 8.
        int[] expected = [10, 215, 250, 5];
        for (int axis = 0; axis < 4; axis++) { axes[axis].Should().BeCloseTo(expected[axis], 3, $"pdl({axis})"); }
        Type(machine, "PRINT BUTTON(0);\"/\";BUTTON(1);\"/\";BUTTON(2);\"/\";BUTTON(3);\"?\"\r");
        Numbers('?').Should().Equal([255, 0, 0, 255], "the first's pushbutton and the second's switch");

        // Fully right and up reads 255 every time: SOS's rounding would wrap a slightly shorter ramp to 0.
        machine.Bus.Joysticks.Apply([new("First", 0, 0, ControllerButtons.Right | ControllerButtons.Up)]);
        Type(machine, "NEW\r10 X=255:Y=255:FOR I=1 TO 40:P=PDL(0):Q=PDL(1)\r20 IF P<X THEN X=P\r");
        Type(machine, "30 IF Q<Y THEN Y=Q\r40 NEXT:PRINT X;\"/\";Y;\"&\"\rRUN\r");
        Numbers('&').Should().Equal([255, 255]);

        int[] Numbers(char end)
        {
            bool Printed(string row) => row.TrimEnd().EndsWith(end) && char.IsAsciiDigit(row.TrimStart()[0]);
            Apple3DebugTarget target = new(machine);
            ulong budget = 10 * (ulong)target.ClockHertz;
            bool Done() => Screen(machine).Split('\n').Any(Printed);
            MediaRun.Until(target, Done, budget, $"Business BASIC printing numbers that end with {end}");
            string row = Screen(machine).Split('\n').Last(Printed);
            string[] numbers = row.Trim().TrimEnd(end).Split('/');
            return [.. numbers.Select(number => int.Parse(number, CultureInfo.InvariantCulture))];
        }
    }

    /// <summary>
    ///  The variables a program sets read back from banked memory: each kind, an array element, and a string set
    ///  from outside, which BASIC then prints.
    /// </summary>
    [TestMethod]
    public void BusinessBasicVariablesReadAndWrite()
    {
        Apple3Machine machine = Boot(BusinessBasic);
        RunUntil(machine, "TOTAL BLOCKS", seconds: 90);
        machine.RunFor(TimeSpan.FromSeconds(2));
        Type(machine, "HOME\r10 A=1.5:B%=-7:C&=1234567890123:N$=\"HELLO\":DIM X(2,3):X(1,2)=9\rRUN\r");
        RunUntil(machine, ")RUN", seconds: 10);
        machine.RunFor(TimeSpan.FromSeconds(1));

        BasicVariables variables = new(BasicDialect.BusinessBasic, new Apple3BasicMemory(machine.Bus));
        variables.Simple().Select(variable => variable.Name).Should().Equal("A", "B%", "C&", "N$");
        BasicValue Read(string name)
        {
            BasicVariable variable = variables.Find(name) ?? throw new AssertFailedException($"{name} is missing");
            return variables.Read(variable.Kind, variable.ValueAddress);
        }

        Read("A").Number.Should().Be(1.5);
        Read("B%").Number.Should().Be(-7);
        Read("C&").Long.Should().Be(1234567890123);
        Read("N$").Text.Should().Equal("HELLO"u8.ToArray());

        BasicArray array = variables.FindArray("X").Should().NotBeNull().And.Subject.As<BasicArray>();
        array.Dimensions.Should().Equal(3, 4);
        variables.Read(array.Kind, array.ElementAddress([1, 2])).Number.Should().Be(9);

        // Expressions read the variables, with long integers exact, and numbers format as BASIC prints them.
        BasicEvaluator evaluator = new(BasicDialect.BusinessBasic, new Apple3BasicMemory(machine.Bus));
        string Evaluate(string expression) => evaluator.Format(evaluator.Evaluate(expression));
        Evaluate("A*2+B%").Should().Be("-4");
        Evaluate("C&+1").Should().Be("1234567890124");
        Evaluate("C& DIV 1000").Should().Be("1234567890");
        Evaluate("X(1,2)*2").Should().Be("18");
        Evaluate("N$+\"!\"").Should().Be("\"HELLO!\"");
        Evaluate("LEN(\"{{\")").Should().Be("1", "an expression is text as a program's is");
        Evaluate("LEN(N$)=5 AND NOT A=0").Should().Be("1", "NOT takes one value: (NOT A)=0");
        Evaluate("MID$(N$,2,3)").Should().Be("\"ELL\"");
        Evaluate("UNSET").Should().Be("0");
        Action mixed = () => evaluator.Evaluate("C&+0.5");
        mixed.Should().Throw<FormatException>().WithMessage("?TYPE MISMATCH*");
        Type(machine, "PRINT 1/3;\"/\";2^31;\"/\"\r");
        RunUntil(machine, "/", seconds: 10);
        machine.RunFor(TimeSpan.FromSeconds(1));
        string printed = Screen(machine).Split('\n').Last(row => row.Contains('/', StringComparison.Ordinal)).Trim();
        printed.Should().Be($"{Evaluate("1/3")}/{Evaluate("2^31")}/");

        // A string set from outside goes into string space, where BASIC finds it.
        BasicVariable n = variables.Find("N$") ?? throw new AssertFailedException("N$ is missing");
        variables.Write(n.Kind, n.ValueAddress, BasicValue.Of("CHANGED"u8.ToArray()));
        Type(machine, "PRINT N$;LEN(N$)\r");
        RunUntil(machine, "CHANGED7", seconds: 10);
    }

    /// <summary>
    ///  DEF FN functions read back from their entries and evaluate as BASIC evaluates them: the last DEF that ran, the
    ///  argument seen by a function the formula uses, and only reals.
    /// </summary>
    [TestMethod]
    public void BusinessBasicFunctionsReadAndEvaluate()
    {
        Apple3Machine machine = Boot(BusinessBasic);
        RunUntil(machine, "TOTAL BLOCKS", seconds: 90);
        machine.RunFor(TimeSpan.FromSeconds(2));
        string program = "10 X=3:L&=5:DEF FN SQ(X)=X:DEF FN SQ(X)=X*X+1\r"
            + "20 DEF FN SUM(Y.1)=FN SQ(Y.1)+X:DEF FN ADDX(X)=FN OUTER(1)+X:DEF FN OUTER(Z)=X*10+LEN(\":\")+Z\r"
            + "25 DEF FNABS(X)=FNMOD(X)-2:DEF FNMOD(X)=X+LEN(\"{MOD}\"):DEF FN ROUND(X)=X-16777216\r"
            + "26 DEF FN TAIL(X)=\"AB\"=\"AB\r"
            + "30 PRINT FNABS(1);\"/\";FN ROUND(16777217);\"/\":DIM A(20,2):A(4,1)=FN SUM(2):W=FN ADDX(7)\r";

        Type(machine, "HOME\r" + program + "RUN\r");
        RunUntil(machine, "4/0/", seconds: 10);
        machine.RunFor(TimeSpan.FromSeconds(1));

        Apple3BasicMemory memory = new(machine.Bus);
        BasicVariables variables = new(BasicDialect.BusinessBasic, memory);
        variables.BusinessDefinition("sq").Should().Be(("X", "X*X+1"), "the second DEF ran last");
        variables.BusinessDefinition("SUM").Should().Be(("Y.1", "FN SQ(Y.1)+X"));
        variables.BusinessDefinition("OUTER").Should().Be(("Z", "X*10+LEN(\":\")+Z"), "a colon in quotes is the formula's");
        variables.BusinessDefinition("X").Should().BeNull("X is a variable");

        BasicEvaluator evaluator = new(BasicDialect.BusinessBasic, memory);
        string Evaluate(string expression) => evaluator.Format(evaluator.Evaluate(expression));
        Evaluate("FN SQ(4)").Should().Be("17");
        Evaluate("fnsq(FN SQ(1))*2").Should().Be("10");
        Evaluate("FN SUM(2)=A(4,1) AND A(4,1)=8").Should().Be("1", "as BASIC worked it out");
        Evaluate("FN ADDX(7)=W AND W=79").Should().Be("1", "OUTER sees ADDX's X");
        Evaluate("X").Should().Be("3");

        // As the PRINT above gave: names that are reserved words when a space precedes them, a brace in a string, and
        // an argument rounded to what its variable keeps.
        Evaluate("FNABS(1)").Should().Be("4");
        Evaluate("FN ROUND(16777217)").Should().Be("0");
        Evaluate("FN TAIL(0)").Should().Be("1", "the line's end closes a string");

        void Refused(string expression, string message)
        {
            Action evaluate = () => evaluator.Evaluate(expression);
            evaluate.Should().Throw<FormatException>(expression).WithMessage(message);
        }

        Refused("FN SQ(L&)", "?TYPE MISMATCH*");
        Refused("FN SQ(\"A\")", "?TYPE MISMATCH*");
        Refused("FN NONE(1)", "?UNDEF'D FUNCTION*");
        Refused("FN SQ", "?SYNTAX*");
        Refused("FN SQ%(1)", "?SYNTAX*");
        Refused("FN ABS(1)", "?SYNTAX*");
        Refused("X GOTO", "?SYNTAX*");
        Refused("1AND 1", "?SYNTAX*");
        Refused("5MOD(3)", "?SYNTAX*'MOD ( 3 )' is left over*");
        Refused("FN MOD(1)", "?SYNTAX*");
        Refused("FN SQ(2^126*2)", "?OVERFLOW*");

        // A call makes an entry, all zero until its DEF runs.
        Type(machine, "PRINT FN NONE(1)\r");
        RunUntil(machine, "UNDEF'D FUNCTION", seconds: 10);
        variables.Simple().Should().Contain(variable => variable.Name == "NONE" && variable.Kind == BasicVariableKind.Function);
        variables.BusinessDefinition("NONE").Should().BeNull();
    }

    private static Apple3Machine Boot(string disk)
    {
        string path = Path.Join(Disks, disk);
        if (!File.Exists(path)) { Assert.Inconclusive($"Set RETROCORE_APPLE3_DISKS to a folder with {disk}."); }
        Apple3Machine machine = Apple3MachineTests.Machine();

        // A converted image is read-only; a writable copy takes the tests' writes.
        WozDisk media = SectorDiskConverter.Convert(File.ReadAllBytes(path), proDosOrder: false);
        machine.Drives[0].Insert(media.Writable(), disk, "DSK");
        return machine;
    }

    // From the File Handling menu, lists /HARD's files on the screen.
    private static void ListHard(Apple3Machine machine)
    {
        Type(machine, "L");
        RunUntil(machine, "List the directory information", seconds: 10);
        Type(machine, "/HARD\r");
        machine.RunFor(TimeSpan.FromSeconds(1));
        Type(machine, "\r");
        machine.RunFor(TimeSpan.FromSeconds(1));
        Type(machine, "\r");
        RunUntil(machine, "1 files listed", seconds: 30);
    }

    // The blocks in a ProFile's image.
    private static byte[] Image(ProFileDrive? drive)
    {
        IBlockDevice device = drive?.Image ?? throw new InvalidOperationException("The ProFile has no image.");
        byte[] image = new byte[device.BlockCount * 512];
        for (uint block = 0; block < device.BlockCount; block++)
        {
            device.ReadBlock(block, image.AsSpan((int)block * 512, 512));
        }

        return image;
    }

    private static void Type(Apple3Machine machine, string keys)
    {
        foreach (char key in keys) { machine.Bus.QueueKey((byte)key); }
    }

    private static string Screen(Apple3Machine machine) => string.Join('\n', machine.ReadTextScreen());

    private static void RunUntil(Apple3Machine machine, string text, int seconds, MediaSpeed disk = MediaSpeed.Skip)
    {
        Apple3DebugTarget target = new(machine);
        MediaRun.Until(target, () => Screen(machine).Contains(text, StringComparison.Ordinal),
            (ulong)target.ClockHertz * (ulong)seconds, $"Apple III screen containing '{text}'", disk: disk);
    }
}
