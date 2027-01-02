// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;

namespace Retrocore.Hosting;

/// <summary>
///  The Altair 8800's and the IMSAI 8080's front panels.
/// </summary>
/// <remarks>
///  <para>
///   The Altair's follows the drawing on the cover of MITS's <i>Altair 8800 Assembly Manual</i> (1975), its
///   Display/Control Board (p. 20), which spaces the lights and switches, and the <i>Operator's Manual</i>'s list of them
///   (pp. 28-32). Its proportions, colors and nameplate follow photographs of two machines, the Smithsonian's and one
///   with colored caps on its switches. The IMSAI's follows the photograph in IMSAI's May 1976 sales brochure (p. 2), the colors of the one
///   on its 1974 brochure's cover, and the <i>User Manual</i> (pp. 4-23 to 4-28).
///  </para>
/// </remarks>
internal static class S100PanelLayouts
{
    private const string Blue = "blue";
    private const string Red = "red";
    private const string Green = "green";
    private const string White = "white";
    private const string Yellow = "yellow";
    private const string Metal = "metal";

    /// <summary>
    ///  Gets the Altair 8800's panel. Its own light is PROT, and it calls INTA INT.
    /// </summary>
    internal static PanelLayout Altair { get; } = CreateAltair();

    /// <summary>
    ///  Gets the IMSAI 8080's panel. Its own lights are RUN and the PROGRAMMED OUTPUT's bits 0-7.
    /// </summary>
    internal static PanelLayout Imsai { get; } = CreateImsai();

    private static PanelLayout CreateAltair()
    {
        // The case's blue frame is around the panel, so everything is this much in from the picture's corner.
        const double Frame = 34;
        const double Pitch = 68.5;
        const double StatusPitch = 69.5;
        const double ControlPitch = 140;
        const double Left = Frame + 238;
        const double DataRow = Frame + 126;
        const double AddressRow = Frame + 264;
        const double SwitchRow = Frame + 402;
        const double ControlRow = Frame + 540;
        const double Size = 16;
        const double Spacing = 1.4;
        const double Line = 2.6;
        const string Print = "#e9e8dc";

        // The address lights and switches stand in octal digits: A15 alone, and then threes.
        static double Column(int bit) => Frame + 1655 - (bit * Pitch) - (bit / 3 * 35);

        string[] statusRow = ["INTE", "PROT", "MEMR", "INP", "M1", "OUT", "HLTA", "STACK", "WO", "INTA"];
        Dictionary<string, (double X, double Y)> places = [];
        for (int index = 0; index < statusRow.Length; index++)
        {
            places[statusRow[index]] = (Left + (index * StatusPitch), DataRow);
        }

        places["WAIT"] = (Left, AddressRow);
        places["HLDA"] = (Left + StatusPitch, AddressRow);
        for (int bit = 0; bit < 16; bit++) { places[$"A{bit}"] = (Column(bit), AddressRow); }
        for (int bit = 0; bit < 8; bit++) { places[$"D{bit}"] = (Column(bit), DataRow); }

        List<PanelText> texts = [];
        foreach ((string name, (double x, double y)) in places) { Label(name == "INTA" ? "INT" : name, x, y - 29); }

        List<PanelSwitch> switches = [];
        for (int bit = 15; bit >= 0; bit--)
        {
            switches.Add(new($"a{bit}", Column(bit), SwitchRow, $"A{bit}", "", Metal, bit));
            Label(Number(bit), Column(bit), SwitchRow - 43);
        }

        double statusStart = places["MEMR"].X - 24;
        double statusEnd = places["INTA"].X + 24;
        List<PanelBar> bars = [new(statusStart, DataRow + 22.5, statusEnd - statusStart, 3)];
        Label("STATUS", (statusStart + statusEnd) / 2, DataRow + 37);

        // Dashes join each data light to the address light below it, and that to its switch.
        for (int bit = 0; bit < 16; bit++) { Dashes(Column(bit), AddressRow + 18, 16); }
        for (int bit = 0; bit < 8; bit++) { Dashes(Column(bit), DataRow + 18, 19); }

        // The digits' groups, by their highest and lowest bits, have a line for the address and one for the data.
        const double DataLine = SwitchRow + 38;
        const double AddressLine = DataLine + 8;
        foreach ((int high, int low) in new[] { (15, 15), (14, 12), (11, 9), (8, 6), (5, 3) })
        {
            bars.Add(new(Column(high) - 22, AddressLine - (Line / 2), Column(low) - Column(high) + 44, Line));
        }

        bars.Add(new(Column(7) - 19, DataLine - (Line / 2), Column(6) - Column(7) + 41, Line));
        bars.Add(new(Column(5) - 22, DataLine - (Line / 2), Column(3) - Column(5) + 44, Line));

        // The last group's two lines step up on their way out between their names.
        double step = Column(0) + 28;
        List<PanelShape> shapes =
        [
            new(Path($"M{Column(2) - 22} {DataLine}H{step}l7 -8H{step + 87}"), Print, Line),
            new(Path($"M{Column(2) - 22} {AddressLine}H{step + 2.8}l7 -8H{step + 87}"), Print, Line),

            // The sense switches' line starts at their name, and has a tick where each octal digit of the high byte ends.
            new(
                Path($"M{Column(15) - 76} {SwitchRow - 25}H{Column(15) - 52}L{Column(15) - 22} {DataLine}H{Column(8) + 25}v-25")
                    + Path($"M{(Column(14) + Column(13)) / 2} {DataLine}v-25M{(Column(11) + Column(10)) / 2} {DataLine}v-25"),
                Print,
                Line),
            new(AltairNameplate.Arrow, "#f6f4f0", 2.4),
            new(AltairNameplate.Arrow, "#2f7fc0"),
            new(AltairNameplate.Names, "#17171a")
        ];

        texts.Add(new("Data", step + 13, DataLine - 19, Size, Centered: false, Bold: true, Spacing: Spacing));
        texts.Add(new("Address", step + 13, DataLine + 12, Size, Centered: false, Bold: true, Spacing: Spacing));
        Label("SENSE SW.", Column(15) - 126, SwitchRow - 25);

        // The colors are those of the caps on the photographed machine's switches.
        Control("power", Frame + 112, "OFF", "ON", Red, rest: false);
        Control("run", Across(0), "STOP", "RUN", Green, PanelSwitchAction.Stop, PanelSwitchAction.Run);
        Control("step", Across(1), "SINGLE STEP", "", White, PanelSwitchAction.SingleStep);
        Control("examine", Across(2), "EXAMINE", "EXAMINE NEXT", Yellow, PanelSwitchAction.Examine, PanelSwitchAction.ExamineNext);
        Control("deposit", Across(3), "DEPOSIT", "DEPOSIT NEXT", Yellow, PanelSwitchAction.Deposit, PanelSwitchAction.DepositNext);
        Control("reset", Across(4), "RESET", "CLR", Green, PanelSwitchAction.Reset, PanelSwitchAction.ExternalClear);
        Control("protect", Across(5), "PROTECT", "UNPROTECT", Green);
        Control("aux1", Across(6), "AUX", "", Metal);
        Control("aux2", Across(7), "AUX", "", Metal);

        return new(
            "Altair 8800",
            1948,
            820,
            "#2d2f2f",
            PanelSwitchStyle.Bat,
            Place(places, [.. S100MachinePanel.CommonLights, "PROT"]),
            switches,
            texts,
            bars,
            [new(Frame, Frame + 615, 1948 - (2 * Frame), 89)],
            shapes,
            Frame);

        static double Across(int column) => Column(15) + (column * ControlPitch);

        static string Path(FormattableString path) => path.ToString(CultureInfo.InvariantCulture);

        // The panel's ones are plain bars, like a capital I.
        void Label(string text, double x, double y) =>
            texts.Add(new(text.Replace('1', 'I'), x, y, Size, Bold: true, Spacing: Spacing));

        void Dashes(double x, double top, double pitch)
        {
            for (int dash = 0; dash < 4; dash++)
            {
                bars.Add(new(x - 1.5, top + ((dash + 0.22) * pitch), 3, pitch / 2));
            }
        }

        void Control(
            string id,
            double x,
            string up,
            string down,
            string color,
            PanelSwitchAction upAction = PanelSwitchAction.None,
            PanelSwitchAction downAction = PanelSwitchAction.None,
            bool? rest = null)
        {
            switches.Add(new(id, x, ControlRow, up, down, color, Rest: rest, UpAction: upAction, DownAction: downAction));
            string[] above = up.Split(' ');
            for (int index = 0; index < above.Length; index++)
            {
                Label(above[index], x, ControlRow - 32 - ((above.Length - 1 - index) * Size));
            }

            // A switch that rests down reaches further.
            double first = ControlRow + (rest == false ? 44 : 30);
            string[] below = down.Split(' ');
            for (int index = 0; index < below.Length; index++)
            {
                if (below[index].Length != 0) { Label(below[index], x, first + (index * Size)); }
            }
        }
    }

    private static PanelLayout CreateImsai()
    {
        const double Pitch = 64.4;
        const double ControlPitch = 64.6;
        const double Left = 117;
        const double Middle = 700;
        const double Right = 1292;
        const double StatusRow = 227;
        const double AddressRow = 346;
        const double SwitchRow = 497;
        const double Small = 15;

        Dictionary<string, (double X, double Y)> places = [];
        List<PanelText> texts = [];
        List<PanelSwitch> switches = [];
        List<PanelBar> bars = [];

        string[] status = ["MEMR", "INP", "M1", "OUT", "HLTA", "STACK", "WO", "INTA"];
        for (int index = 0; index < 8; index++)
        {
            int bit = 7 - index;
            double left = Left + (index * Pitch);
            double middle = Middle + (index * Pitch);
            places[$"P{bit}"] = (left, 127);
            places[status[index]] = (left, StatusRow);
            places[$"D{bit}"] = (middle, StatusRow);
            places[$"A{bit + 8}"] = (left, AddressRow);
            places[$"A{bit}"] = (middle, AddressRow);

            string number = Number(bit);
            texts.Add(new(number, left, 162, Small));
            texts.Add(new(status[index], left, 200, Small));
            texts.Add(new(number, middle, 200, Small));
            texts.Add(new(Number(bit + 8), left, 384, Small));
            texts.Add(new(number, left, 408, Small));
            texts.Add(new(number, middle, 384, Small));
            foreach (double x in new[] { left, middle })
            {
                texts.Add(new(Number(1 << (bit % 4)), x, 281, Small));
                texts.Add(new(Number(1 << (bit % 3)), x, 305, Small));
            }

            string color = index < 4 ? Blue : Red;
            switches.Add(new($"a{bit + 8}", left, SwitchRow, $"A{bit + 8}", "", color, bit + 8));
            switches.Add(new($"a{bit}", middle, SwitchRow, $"A{bit}", "", color, bit));
        }

        // The rule between the hexadecimal and the octal digits of a byte, marked where each kind's digits end.
        foreach (double start in new[] { Left, Middle })
        {
            double edge = start - (Pitch / 2);
            bars.Add(new(edge, 292, Pitch * 8, 3));
            bars.Add(new(edge, 279, 3, 29));
            bars.Add(new(edge + (Pitch * 8) - 3, 279, 3, 29));
            bars.Add(new(edge + (Pitch * 4) - 1, 279, 3, 14));
            bars.Add(new(edge + (Pitch * 2) - 1, 294, 3, 14));
            bars.Add(new(edge + (Pitch * 5) - 1, 294, 3, 14));
        }

        bars.Add(new(Left - (Pitch / 2), 395, Pitch * 8, 2));
        double after = Left + (Pitch * 7) + 36;
        double end = Middle + (Pitch * 7) + 36;
        TwoLines("PROGRAMMED", "OUTPUT", after, 117);
        TwoLines("STATUS", "BYTE", after, StatusRow - 9);
        TwoLines("DATA", "BUS", end, StatusRow - 9);
        texts.Add(new("HEXADECIMAL", end, 281, Small, Centered: false));
        texts.Add(new("OCTAL", end, 305, Small, Centered: false));
        TwoLines("ADDRESS", "BUS", after, AddressRow - 9);
        TwoLines("ADDRESS", "BUS", end, AddressRow - 9);
        texts.Add(new("ADDRESS\u2013PROGRAMMED INPUT", Left + (Pitch * 3.5), 428, Small));
        texts.Add(new("ADDRESS\u2013DATA", Middle + (Pitch * 3.5), 428, Small));

        (string Light, string Label)[] states = [("INTE", "INTERRUPTS ENABLED"), ("RUN", "RUN"), ("WAIT", "WAIT"), ("HLDA", "HOLD")];
        for (int index = 0; index < states.Length; index++)
        {
            double x = Right + 122 + (index * ControlPitch);
            places[states[index].Light] = (x, AddressRow);
            Words(texts, states[index].Label, x, 314, 12, below: false);
        }

        Control(0, "examine", "EXAMINE", "EXAMINE NEXT", Blue, PanelSwitchAction.Examine, PanelSwitchAction.ExamineNext);
        Control(1, "deposit", "DEPOSIT", "DEPOSIT NEXT", Red, PanelSwitchAction.Deposit, PanelSwitchAction.DepositNext);
        Control(2, "reset", "RESET", "EXT. CLR.", Blue, PanelSwitchAction.Reset, PanelSwitchAction.ExternalClear);
        Control(3, "run", "RUN", "STOP", Red, PanelSwitchAction.Run, PanelSwitchAction.Stop);
        Control(4, "step", "SINGLE STEP", "SINGLE STEP", Blue, PanelSwitchAction.SingleStep, PanelSwitchAction.SingleStep);
        Control(5, "power", "PWR. ON", "PWR. OFF", Red, rest: true);

        texts.Add(new("IMSAI 8080", 1315, 86, 102, Bold: true));
        bars.Add(new(1030, 142, 360, 3));
        texts.Add(new("MICROCOMPUTER SYSTEM", 1507, 143, Small));

        return new(
            "IMSAI 8080",
            1745,
            590,
            "#241014",
            PanelSwitchStyle.Paddle,
            Place(places, [.. S100MachinePanel.CommonLights, "RUN", .. Enumerable.Range(0, 8).Select(bit => $"P{bit}")]),
            switches,
            texts,
            bars,
            [],
            []);

        void Control(
            int column,
            string id,
            string up,
            string down,
            string color,
            PanelSwitchAction upAction = PanelSwitchAction.None,
            PanelSwitchAction downAction = PanelSwitchAction.None,
            bool? rest = null)
        {
            double x = Right + (column * ControlPitch);
            switches.Add(new(id, x, SwitchRow, up, down, color, Rest: rest, UpAction: upAction, DownAction: downAction));
            Words(texts, up, x, 389, 12, below: false);
            bars.Add(new(x - 29, 401, 58, 3));
            Words(texts, down, x, 416, 12, below: true);
        }

        void TwoLines(string first, string second, double x, double y)
        {
            texts.Add(new(first, x, y, Small, Centered: false));
            texts.Add(new(second, x, y + 20, Small, Centered: false));
        }
    }

    private static string Number(int value) => value.ToString(CultureInfo.InvariantCulture);

    // Puts a label's words on lines of their own, down from its first line or up from its last.
    private static void Words(List<PanelText> texts, string label, double x, double y, double size, bool below)
    {
        if (label.Length == 0) { return; }
        string[] words = label.StartsWith("PWR", StringComparison.Ordinal) || label.StartsWith("EXT", StringComparison.Ordinal)
            ? [label]
            : label.Split(' ');

        double first = below ? y : y - ((words.Length - 1) * size);
        for (int index = 0; index < words.Length; index++)
        {
            texts.Add(new(words[index], x, first + (index * size), size));
        }
    }

    // The lights in the panel's order.
    private static PanelLight[] Place(Dictionary<string, (double X, double Y)> places, string[] names) =>
        [.. names.Select(name => new PanelLight(name, places[name].X, places[name].Y))];
}
