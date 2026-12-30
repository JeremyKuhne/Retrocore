// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  The Grappler+ as a launch and Add Card install it, and as a debugger sees its firmware.
/// </summary>
[TestClass]
public sealed class GrapplerLaunchTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  The launch puts cards in their slots with their switches, and the switches change.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheLaunchInstallsCards()
    {
        using DapTestClient client = new();
        Launch(client, Arguments(new JsonArray(
            new JsonObject { ["slot"] = 1, ["printer"] = "okidata84", ["sevenBits"] = true },
            new JsonObject { ["slot"] = 2 })));

        JsonObject body = client.Request("retro/devices", []);
        (body.Array("devices") ?? []).OfType<JsonObject>().Select(device => device.String("id"))
            .Should().Contain(["slot1printer", "slot2printer"]);

        body.Object("configuration").Object("cards").String("1").Should().Be("grappler");
        Row(client, "slot1").String("value").Should().Be("Grappler+ for an Okidata 84");
        Settings(client, "slot1").Should().Equal(true, false, false, true);
        Row(client, "slot2").String("value").Should().Be("Grappler+ for an Epson");
        Settings(client, "slot2").Should().Equal(false, true, true, true);
        Set(client, "switch4", value: false);
        Set(client, "switch1", value: true);
        Row(client, "slot2").String("value").Should().Be("Grappler+ for a C.Itoh or NEC 8023");
        Settings(client, "slot2").Should().Equal(true, true, true, false);
        client.Request("retro/hardware", new() { ["id"] = "slot2", ["action"] = "removeCard" });
        client.Request("retro/devices", []).Object("configuration").Object("cards").String("2").Should().Be("empty");
    }

    /// <summary>
    ///  A saved machine puts back the card it had, and a launch says what is wrong with an option.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void SavedCardsComeBackAndMistakesAreNamed()
    {
        using (DapTestClient client = new())
        {
            JsonObject arguments = Arguments(cards: null);
            arguments["machineState"] = new JsonObject { ["cards"] = new JsonObject { ["1"] = "grappler" } };
            Launch(client, arguments);
            client.Request("retro/devices", []).Object("configuration").Object("cards").String("1").Should().Be("grappler");
        }

        string small = Path.GetTempFileName();
        try
        {
            Refused(new JsonObject { ["slot"] = 1, ["rom"] = small }).Should().Contain("4 KB");
        }
        finally
        {
            File.Delete(small);
        }

        Refused(new JsonObject { ["slot"] = 1, ["rom"] = small }).Should().Contain("not found");
        Refused(new JsonObject { ["slot"] = 1, ["printer"] = "laser" }).Should().Contain("cItoh");
        Refused(new JsonObject { ["printer"] = "epson" }).Should().Contain("slot");

        static string Refused(JsonObject card) =>
            ((Action)(() => Apple2DebugTarget.Launch(Arguments([card])))).Should().Throw<ArgumentException>().Which.Message;
    }

    /// <summary>
    ///  A card has one of the printers on it when it names one, or when the launch does: the launch's goes on the first
    ///  card that names none, or brings a card in slot 1.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheLaunchConnectsPrinters()
    {
        JsonObject arguments = Arguments(cards: null);
        arguments["printer"] = "fx80";
        arguments["printerSpeed"] = "full";
        arguments["printerLayout"] = "printed";
        Check(arguments, "slot1", "Grappler+ and Epson FX-80", isInstant: true, keepsLines: true);

        arguments["grapplerCards"] = new JsonArray(
            new JsonObject { ["slot"] = 2, ["printer"] = "mx80" },
            new JsonObject { ["slot"] = 4 },
            new JsonObject { ["slot"] = 5, ["printer"] = "star" });

        Check(arguments, "slot2", "Grappler+ and Epson MX-80", isInstant: true, keepsLines: true);
        Check(arguments, "slot4", "Grappler+ and Epson FX-80", isInstant: true, keepsLines: true);
        HardwareRow plain = Row(Apple2DebugTarget.Launch(arguments), "slot5");
        plain.Value.Should().Be("Grappler+ for a Star");
        plain.Settings.Should().HaveCount(4);

        arguments = Arguments([new JsonObject { ["slot"] = 1, ["printer"] = "fx850" }]);
        Check(arguments, "slot1", "Grappler+ and Epson FX-850", isInstant: false, keepsLines: false);
        arguments["printer"] = "none";
        Check(arguments, "slot1", "Grappler+ and Epson FX-850", isInstant: false, keepsLines: false);

        // The switches are set for the Gemini's kind of printer.
        arguments = Arguments([new JsonObject { ["slot"] = 1, ["printer"] = "gemini10x" }]);
        Check(arguments, "slot1", "Grappler+ and Star Gemini-10X", isInstant: false, keepsLines: false, isStar: true);

        // The knob of a Centronics 779 is the launch's too.
        arguments = Arguments([new JsonObject { ["slot"] = 1, ["printer"] = "centronics779" }]);
        arguments["printerDensity"] = 12;
        Check(arguments, "slot1", "Grappler+ and Centronics 779", isInstant: false, keepsLines: false);
        ParallelPort port = new(ticksPerSecond: 1000, "a test");
        GrapplerCards.Connector(GrapplerCards.LaunchCards(arguments, takesPrinter: true).Single().Args)?.Invoke(port);
        port.Printer.Should().BeAssignableTo<IPagePrinter>().Which.Paper.ColumnsPerInch.Should().Be(720);
        Refused("printerDensity", 17, arguments).Should().Contain("from 10 to 16.5");

        Refused("printer", "mx80", arguments).Should().Contain("names its own");
        Refused("printer", "daisy", Arguments(cards: null)).Should().Be("printer must be none, mx80, fx80, jx80, fx850, gemini10x, ml80, ml82a, ml83a, centronics779 or dmp100.");
        Refused("printerSpeed", "fast", arguments).Should().Be("printerSpeed must be real or full.");
        arguments = Arguments(cards: null);
        arguments["superSerialCards"] = new JsonArray(new JsonObject { ["slot"] = 1 });
        Refused("printer", "mx80", arguments).Should().Contain("slot 1 is not free");

        static void Check(JsonObject arguments, string slot, string value, bool isInstant, bool keepsLines, bool isStar = false)
        {
            Apple2DebugTarget target = Apple2DebugTarget.Launch(arguments);
            HardwareRow row = Row(target, slot);
            row.Value.Should().Be(value);
            row.Settings?.Select(setting => setting.Value).Should().Equal(false, true, !isStar, true, isInstant, keepsLines, false, false);
            OutputDevice device = target.Devices.Installed.OfType<OutputDevice>().Single(device => device.Id == $"{slot}printer");
            device.Job.Should().BeOfType<PrinterJob>().Which.KeepsLines.Should().Be(keepsLines);
        }

        static string Refused(string option, JsonNode value, JsonObject arguments)
        {
            JsonObject changed = (JsonObject)arguments.DeepClone();
            changed[option] = value;
            return ((Action)(() => Apple2DebugTarget.Launch(changed))).Should().Throw<ArgumentException>().Which.Message;
        }
    }

    /// <summary>
    ///  Add Card's printers go in on an Apple II and an Apple IIgs, their settings change, and a saved machine has them
    ///  again. Each printer is found by the name its device has.
    /// </summary>
    /// <param name="gs">Whether the machine is an Apple IIgs.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    [Timeout(120000)]
    public void SavedPrintersComeBack(bool gs)
    {
        DebugTargetBase target = Machine();
        string machine = gs ? "apple2gs" : "apple2";
        Card[] offered = [.. Card.For("slot1", machine).Where(card => card.Arguments?.ContainsKey("printer") == true)];
        offered.Select(card => card.Arguments?["printer"]).Should().Equal(PrinterModel.Parallel.Select(model => model.Id));
        foreach ((PrinterModel model, Card card) in PrinterModel.Parallel.Zip(offered))
        {
            target.HardwareAction("slot1", card.Action, new JsonObject { ["printer"] = model.Id });
            Row(target, "slot1").Value.Should().Be($"Grappler+ and {model.Name}");
            card.Label.Should().Be($"Grappler+ and {model.Name}");
            Set("fullSpeed", value: true);
            Set("keepsLines", value: true);
            Set("switch4", value: false);
            string kind = model.Id switch
            {
                "gemini10x" => "an Anadex",
                "ml80" or "ml82a" or "ml83a" => "an Apple Dot Matrix Printer",
                _ => "a C.Itoh or NEC 8023"
            };

            Row(target, "slot1").Value.Should().Be($"Grappler+ and {model.Name}, set for {kind}");
            JsonObject saved = MachineConfiguration.Capture(target);
            saved.Object("cards").String("1").Should().BeEquivalentTo($"grappler{model.Id}");

            DebugTargetBase another = Machine();
            MachineConfiguration.Restore(another, saved).Should().BeEmpty();
            Row(another, "slot1").Should().BeEquivalentTo(Row(target, "slot1"));
            another.Cards()?.ToJsonString().Should().Be(target.Cards()?.ToJsonString());
            target.HardwareAction("slot1", "removeCard", []);
        }

        void Set(string setting, bool value) =>
            target.HardwareAction("slot1", "setSetting", new JsonObject { ["setting"] = setting, ["value"] = value });

        DebugTargetBase Machine()
        {
            JsonObject arguments = Arguments(cards: null);
            if (!gs) { return Apple2DebugTarget.Launch(arguments); }
            arguments["machine"] = "apple2gs";
            arguments.Remove("model");
            return Apple2gsDebugTarget.Launch(arguments);
        }
    }

    /// <summary>
    ///  A ROM the launch names runs instead of the SDK's firmware.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheLaunchTakesARom()
    {
        string path = Path.GetTempFileName();
        try
        {
            byte[] rom = new byte[0x1000];
            rom[0] = 0x60;
            rom[1] = 0xA5;
            File.WriteAllBytes(path, rom);
            JsonObject card = new() { ["slot"] = 1, ["rom"] = path };
            Apple2DebugTarget target = Apple2DebugTarget.Launch(Arguments([card]));
            target.Memory.Read(0xC101).Should().Be(0xA5u);
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  Breakpoints in the firmware's source stop in the card's own page and in each of its banks, once the card is in,
    ///  also with a Super Serial Card beside it, whose firmware shares the addresses.
    /// </summary>
    [TestMethod]
    [Timeout(120000)]
    public void TheFirmwareHasItsSource()
    {
        using DapTestClient client = new();
        JsonObject arguments = Arguments(cards: null);
        arguments["model"] = "iiplus";
        arguments["superSerialCards"] = new JsonArray(new JsonObject { ["slot"] = 1 });
        Launch(client, arguments);
        client.Request("retro/hardware", new()
        {
            ["id"] = "slot2",
            ["action"] = "addGrappler"
        });

        int page = BreakAt(client, "GrapplerPage.asm", ".proc FindSlot", "cld");
        int bank1 = BreakAt(client, "GrapplerCard.asm", ".proc PrintPicture", "sta SelectBank2,y");
        int bank2 = BreakAt(client, "GrapplerBank2.asm", ".proc PrintPictureEntry", "jmp PrintAny");

        // Starting takes the first key it finds.
        client.Request("retro/type", new() { ["text"] = "\rPR#2\r\tG\r" });
        client.Request("continue", new() { ["threadId"] = 1 });
        Stop(client).Should().Be(("GrapplerPage.asm", page));
        BreakAt(client, "GrapplerPage.asm", after: null, code: null);
        client.Request("continue", new() { ["threadId"] = 1 });
        Stop(client).Should().Be(("GrapplerCard.asm", bank1));
        client.Request("continue", new() { ["threadId"] = 1 });
        Stop(client).Should().Be(("GrapplerBank2.asm", bank2));
    }

    private static (string? File, int? Line) Stop(DapTestClient client)
    {
        client.Event("stopped");
        JsonObject frame = (client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"] as JsonArray ?? [])
            .OfType<JsonObject>()
            .First();

        return (Path.GetFileName(frame.Object("source").String("path")), frame.Int("line"));
    }

    // Sets a breakpoint at the first line with some code after another, or takes a file's away.
    private static int BreakAt(DapTestClient client, string file, string? after, string? code)
    {
        string path = Path.Join(Inputs, "Apple2", "Grappler", file);
        JsonArray breakpoints = [];
        int line = 0;
        if (after is not null)
        {
            string[] lines = File.ReadAllLines(path);
            int start = Array.FindIndex(lines, text => text.StartsWith(after, StringComparison.Ordinal));
            line = Array.FindIndex(lines, start, text => text.Trim() == code) + 1;
            line.Should().BeGreaterThan(1);
            breakpoints.Add(new JsonObject { ["line"] = line });
        }

        JsonObject set = client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = path },
            ["breakpoints"] = breakpoints
        });

        (set.Array("breakpoints") ?? []).OfType<JsonObject>().Should().OnlyContain(point => (bool?)point["verified"] == true, $"{file}:{line} has code");
        return line;
    }

    private static HardwareRow Row(DebugTargetBase target, string id) => target.Hardware().Single(row => row.Id == id);

    private static JsonObject Row(DapTestClient client, string id) =>
        (client.Request("retro/devices", []).Array("hardware") ?? []).OfType<JsonObject>().Single(row => row.String("id") == id);

    private static IEnumerable<bool?> Settings(DapTestClient client, string id) =>
        (Row(client, id).Array("settings") ?? []).OfType<JsonObject>().Select(setting => setting.Bool("value"));

    private static void Set(DapTestClient client, string setting, bool value) => client.Request("retro/hardware", new()
    {
        ["id"] = "slot2",
        ["action"] = "setSetting",
        ["setting"] = setting,
        ["value"] = value
    });

    private static JsonObject Arguments(JsonArray? cards) => new()
    {
        ["machine"] = "apple2",
        ["model"] = "iie-enhanced",
        ["sdkRoms"] = Inputs,
        ["grapplerCards"] = cards,
        ["controllers"] = false,
        ["stopOnEntry"] = true,
        ["speed"] = "max",
        ["sound"] = "off"
    };

    private static void Launch(DapTestClient client, JsonObject arguments)
    {
        client.Request("initialize", []);
        client.Request("launch", arguments);
        client.Request("configurationDone", []);
        client.Event("stopped");
    }
}
