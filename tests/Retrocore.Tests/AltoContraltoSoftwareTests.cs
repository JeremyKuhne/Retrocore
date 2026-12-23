// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.Json;
using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Xerox's programs used by a script, typing and pointing, against ContrAlto 2 run as an oracle: each screen it kept
///  appears here, point for point.
/// </summary>
/// <remarks>
///  <para>
///   The oracle's results are <c>alto-run-*.json</c>, which the plans repository's
///   <c>RetroCore/tools/contralto-oracle</c> runner writes; each has its pack's name and its script. They are found as
///   <see cref="AltoContraltoOracleTests"/> finds its suite; without them, or without the packs, the tests are
///   inconclusive.
///  </para>
///  <para>
///   This machine's disk is slower than ContrAlto 2's, as <see cref="AltoContraltoBootTests"/> says, so a screen can
///   take longer to appear than the script waited for it there.
///  </para>
/// </remarks>
[TestClass]
public class AltoContraltoSoftwareTests
{
    private const int BootCycles = 60_000_000;
    private const ulong LongestWait = 400_000_000;

    /// <summary>
    ///  A program looks as it does on ContrAlto 2 each time the script keeps the screen.
    /// </summary>
    /// <param name="session">The session's name.</param>
    [TestMethod]
    [DataRow("alto1-bravo")]
    [DataRow("alto1-pinball")]
    [DataRow("alto1-smalltalk72")]
    [DataRow("bravo")]
    [DataRow("calculator")]
    [DataRow("draw")]
    [DataRow("laurel")]
    [DataRow("neptune")]
    [DataRow("othello")]
    [DataRow("pinball")]
    [DataRow("sil")]
    [DataRow("smalltalk72")]
    [DataRow("smalltalk76")]
    [DataRow("spacewar")]
    [DataRow("ti55")]
    public void RunsAsOnContralto(string session) => Run(session, controlStore: null);

    /// <summary>
    ///  Laurel looks the same with 3K of control RAM, where its Mesa microcode is in the second bank and not in a ROM.
    /// </summary>
    [TestMethod]
    public void LaurelRunsWithThreeKRam()
    {
        AltoMachine alto = Run("laurel", AltoControlStoreConfiguration.ThreeKRam);
        alto.Engine.Ram(1).ContainsAnyExcept(0u).Should().BeTrue("RunMesa loads what ROM1 would have");
    }

    private static AltoMachine Run(string session, AltoControlStoreConfiguration? controlStore)
    {
        string results = AltoContraltoOracleTests.OracleFile($"alto-run-{session}.json");
        using JsonDocument document = JsonDocument.Parse(File.ReadAllBytes(results));
        JsonElement oracle = document.RootElement;
        string pack = oracle.GetProperty("pack").GetString() ?? "";
        string script = oracle.GetProperty("script").GetString() ?? "";
        Queue<byte[]> screens = new();
        foreach (JsonElement screen in oracle.GetProperty("screens").EnumerateArray())
        {
            screens.Enqueue(AltoContraltoBootTests.Points(screen.GetBytesFromBase64()));
        }

        screens.Should().NotBeEmpty();

        // The oracle's machine: some programs run only with one ROM.
        bool oneRom = oracle.GetProperty("roms").GetInt32() == 1;
        AltoControlStoreConfiguration roms = oneRom
            ? AltoControlStoreConfiguration.OneKRam
            : AltoControlStoreConfiguration.TwoKRom;

        AltoModel model = oracle.TryGetProperty("altoI", out JsonElement altoI) && altoI.GetBoolean()
            ? AltoModel.AltoI
            : AltoModel.AltoII;

        AltoMachine alto = new(controlStore: controlStore ?? roms, model: model);
        byte[] image = File.ReadAllBytes(AltoDiskTests.MediaFile(pack));
        alto.Disk.Drives[0].Insert(DiabloPack.FromImage(image), pack, DiabloPackCodec.Name);
        alto.Boot();
        AltoDisplayTests.RunFor(alto, BootCycles);

        for (int at = 0; at < script.Length; at++)
        {
            if (script[at] != '{')
            {
                Type(alto, script[at] == '~' ? '\r' : script[at]);
                continue;
            }

            int end = script.IndexOf('}', at);
            string[] words = script[(at + 1)..end].Split(' ');
            at = end;
            switch (words[0])
            {
                case "wait":
                    AltoDisplayTests.RunFor(alto, Number(words[1]) * 1_000_000);
                    break;
                case "shot":
                    Appears(alto, screens.Dequeue()).Should().BeTrue($"the screen at {at} in '{script}' is ContrAlto 2's");
                    break;
                case "esc":
                    Type(alto, '\e');
                    break;
                case "lf":
                    Type(alto, '\n');
                    break;
                case "mouse":
                    alto.Mouse.Move(Number(words[1]), Number(words[2]));
                    AltoDisplayTests.RunFor(alto, 3_000_000);
                    break;
                case "click":
                    alto.Mouse.SetButtons(AltoMouseButtons.Red, down: true);
                    AltoDisplayTests.RunFor(alto, 600_000);
                    alto.Mouse.SetButtons(AltoMouseButtons.Red, down: false);
                    AltoDisplayTests.RunFor(alto, 600_000);
                    break;
                default:
                    throw new AssertFailedException($"The script has '{words[0]}'.");
            }
        }

        screens.Should().BeEmpty();
        return alto;
    }

    private static int Number(string word) => int.Parse(word, NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture);

    private static void Type(AltoMachine alto, char character)
    {
        alto.Keyboard.Type(character).Should().BeTrue($"a key types '{character}'");
        while (alto.Keyboard.Pending != 0)
        {
            alto.Step();
        }

        AltoDisplayTests.RunFor(alto, AltoKeyboard.TypingCycles);
    }

    // Whether the screen is the one given, now or at the end of a later field.
    private static bool Appears(AltoMachine alto, byte[] screen)
    {
        ulong last = alto.Engine.Cycles + LongestWait;
        long fields = alto.Display.Fields;
        while (!alto.Display.Frame.SequenceEqual(screen))
        {
            while (alto.Display.Fields == fields)
            {
                alto.Step();
            }

            fields = alto.Display.Fields;
            if (alto.Engine.Cycles > last) { return false; }
        }

        return true;
    }
}
