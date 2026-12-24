// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Xerox's Trident software from the diagnostics pack (<c>diags.dsk</c> in <c>RETROCORE_ALTO_MEDIA</c>): TRIEX, the
///  exerciser, and TFU, the file utility, with their own microcode in the control RAM.
/// </summary>
[TestClass]
public class AltoTridentSoftwareTests
{
    /// <summary>
    ///  TRIEX's Init Labels writes the headers of a blank pack's first two cylinders, and no more.
    /// </summary>
    [TestMethod]
    public void TriexFormatsAPack()
    {
        TridentPack pack = new(TridentModel.T80);
        AltoMachine alto = Boot(pack);
        Type(alto, "triex\r", 20);

        // Its warning asks for this to enable writing; Init Labels, confirmed, sets the menu for a format, and the last
        // cylinder is clicked, typed and clicked again before Do Test.
        Type(alto, "_", 20);
        ClickAt(alto, 140, 84);
        ClickAt(alto, 140, 84);
        ClickAt(alto, 160, 144);
        Type(alto, "1\r", 2);
        ClickAt(alto, 160, 144);
        ClickAt(alto, 440, 72);

        int last = pack.Index(1, 4, 8);
        RunUntil(alto, () => pack.ReadWords(last)[1] != 0).Should().BeTrue("TRIEX writes both cylinders");
        for (int index = 0; index <= last; index++)
        {
            // A header is the cylinder, then the head and the sector, one less than its place from the index pulse.
            int track = Math.DivRem(index, 9, out int sector);
            int cylinder = Math.DivRem(track, 5, out int head);
            pack.ReadWords(index)[..2].Should().Equal((ushort)cylinder, (ushort)((head << 8) | ((sector + 8) % 9)));
        }

        pack.ReadWords(last + 1).Should().OnlyContain(word => word == 0);
    }

    /// <summary>
    ///  TFU makes a file system on a formatted pack, copies a file to it, and copies the file back with a bad bit in it,
    ///  which it corrects from the controller's remainders.
    /// </summary>
    [TestMethod]
    public void TfuCopiesAndCorrects()
    {
        const string Text = "TFU.RUN copy com.cm _ dp0:com.cm";
        TridentPack pack = Formatted();
        AltoMachine alto = Boot(pack);
        Type(alto, "tfu erase 5\r", 30);
        Type(alto, "OK\r", 0);

        // The directory names the file that holds the free pages.
        RunUntil(alto, () => Sector(pack, "DiskDescriptor") >= 0).Should().BeTrue("TFU makes a directory");
        AltoDisplayTests.RunFor(alto, 20_000_000);

        // Com.cm is the command line itself.
        Type(alto, "tfu copy com.cm _ dp0:com.cm\r", 0);
        RunUntil(alto, () => Sector(pack, Text) >= 0).Should().BeTrue("TFU copies the file");
        AltoDisplayTests.RunFor(alto, 20_000_000);

        // The data starts at word 69 of the sector; this makes "TFU" "TFQ".
        int index = Sector(pack, Text);
        const int Cell = 70 * 16;
        pack.Track(index).Read(Cell).Should().Be(0x552E, "\"U.\" is under the heads there");
        pack.Write(index, Cell, 0x512E);

        // Com.cm still holds the text here, so the copy is in a sector that doesn't.
        DiabloPack diablo = alto.Disk.Drives[0].Pack ?? throw new InvalidOperationException("No pack.");
        HashSet<int> before = [.. Holding(diablo, Text)];
        Type(alto, "tfu copy dp0:x.cm _ com.cm\r", 0);
        bool Copied() => Holding(diablo, Text).Any(sector => !before.Contains(sector));
        RunUntil(alto, Copied).Should().BeTrue("TFU corrects the bit");
        pack.Track(index).Read(Cell).Should().Be(0x512E, "it is still bad on the pack");
    }

    /// <summary>
    ///  TFU reads a file from a pack that Retrocore made, and Retrocore reads the one that TFU writes to it.
    /// </summary>
    [TestMethod]
    public void TfuTakesAPackMadeHere()
    {
        byte[] contents = [.. Enumerable.Range(0, 5000).Select(value => (byte)(value * 7 / 3))];
        byte[] image = NewImage.Create(NewImage.Kinds.Single(kind => kind.Id == "alto-trident"), ".dsk80");
        image = ((IEditableVolume)AltoVolume.ReadTrident(image)[0]).Write("Made.Here", contents);
        TridentPack pack = TridentPack.FromImage(image);
        AltoMachine alto = Boot(pack);
        DiabloPack diablo = alto.Disk.Drives[0].Pack ?? throw new InvalidOperationException("No pack.");
        Type(alto, "tfu copy dp0:x.cm _ made.here\r", 0);
        bool Copied() => AltoVolume.Read(diablo.ToImage()) is { } volume
            && volume.List().Any(file => file.Name.Equals("x.cm", StringComparison.OrdinalIgnoreCase) && file.Problem is null && file.Length == 5000);

        RunUntil(alto, Copied).Should().BeTrue("TFU copies the file");
        AltoVolume.Read(diablo.ToImage())?.Read("x.cm").Should().Equal(contents);
        AltoDisplayTests.RunFor(alto, 20_000_000);

        Type(alto, "tfu copy back.cm _ dp0:com.cm\r", 0);
        AltoVolume Trident() => AltoVolume.ReadTrident(pack.ToImage())[0];
        bool IsBack() => Trident().List().Any(file => file.Name.Equals("back.cm", StringComparison.OrdinalIgnoreCase) && file.Problem is null && file.Length > 0);
        for (int wait = 0; wait < 20 && !IsBack(); wait++) { AltoDisplayTests.RunFor(alto, 10_000_000); }
        AltoVolume changed = Trident();
        changed.Problems.Should().BeEmpty();
        changed.Read("made.here").Should().Equal(contents);
        System.Text.Encoding.Latin1.GetString(changed.Read("back.cm")).Should().StartWith("TFU.RUN copy back.cm _ dp0:com.cm");
    }

    // A pack as TFU's Certify leaves it: every header right, and nothing else.
    private static TridentPack Formatted()
    {
        TridentPack pack = new(TridentModel.T80);
        ushort[] words = new ushort[TridentPack.SectorWords];
        for (int index = 0; index < TridentModel.T80.SectorCount; index++)
        {
            int track = Math.DivRem(index, 9, out int sector);
            words[0] = (ushort)Math.DivRem(track, 5, out int head);
            words[1] = (ushort)((head << 8) | ((sector + 8) % 9));
            pack.SetWords(index, words);
        }

        return pack;
    }

    // The diagnostics pack's Executive, with the Ethernet board that both programs want.
    private static AltoMachine Boot(TridentPack pack)
    {
        DiabloPack diags = DiabloPack.FromImage(File.ReadAllBytes(AltoDiskTests.MediaFile("diags.dsk")));
        AltoMachine alto = new(hostAddress: 34, tridentDrives: 1);
        alto.Disk.Drives[0].Insert(diags, "diags.dsk", DiabloPackCodec.Name);
        TridentController trident = alto.Trident ?? throw new InvalidOperationException("No Trident controller.");
        trident.Drives[0].Insert(pack, "pack", TridentPackCodec.Name);
        alto.Boot();
        AltoDisplayTests.RunFor(alto, 60_000_000);
        return alto;
    }

    private static void Type(AltoMachine alto, string text, int thenMegacycles)
    {
        foreach (char c in text)
        {
            alto.Keyboard.Type(c);
            while (alto.Keyboard.Pending != 0)
            {
                AltoDisplayTests.RunFor(alto, 1000);
            }

            AltoDisplayTests.RunFor(alto, 200_000);
        }

        AltoDisplayTests.RunFor(alto, thenMegacycles * 1_000_000);
    }

    // Moves the mouse until the Alto's own coordinates for it, at 424B and 425B, are these, and clicks.
    private static void ClickAt(AltoMachine alto, int x, int y)
    {
        for (int i = 0; i < 60; i++)
        {
            int across = x - alto.Memory.Bank(0)[0x114];
            int down = y - alto.Memory.Bank(0)[0x115];
            if (across == 0 && down == 0)
            {
                break;
            }

            alto.Mouse.Move(Math.Clamp(across, -20, 20), Math.Clamp(down, -20, 20));
            AltoDisplayTests.RunFor(alto, 300_000);
        }

        alto.Mouse.SetButtons(AltoMouseButtons.Red, down: true);
        AltoDisplayTests.RunFor(alto, 1_000_000);
        alto.Mouse.SetButtons(AltoMouseButtons.Red, down: false);
        AltoDisplayTests.RunFor(alto, 1_000_000);
    }

    private static bool RunUntil(AltoMachine alto, Func<bool> done)
    {
        for (int i = 0; i < 100; i++)
        {
            if (done())
            {
                return true;
            }

            AltoDisplayTests.RunFor(alto, 2_000_000);
        }

        return false;
    }

    // The first of the pack's early sectors that holds a text, two characters a word, or -1.
    private static int Sector(TridentPack pack, string text) => Enumerable.Range(0, 5 * 5 * 9)
        .FirstOrDefault(index => Characters(pack.ReadWords(index)).Contains(text, StringComparison.Ordinal), -1);

    private static IEnumerable<int> Holding(DiabloPack pack, string text) => Enumerable.Range(0, pack.Model.SectorCount)
        .Where(index => Characters(pack.Words(index)).Contains(text, StringComparison.Ordinal));

    private static string Characters(ReadOnlySpan<ushort> words)
    {
        char[] text = new char[words.Length * 2];
        for (int i = 0; i < words.Length; i++)
        {
            text[i * 2] = (char)(words[i] >> 8);
            text[(i * 2) + 1] = (char)(words[i] & 0xFF);
        }

        return new(text);
    }
}
