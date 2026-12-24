// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;

namespace Retrocore.Tests;

/// <summary>
///  Tests of reading the listing that the Alto's assembler writes.
/// </summary>
[TestClass]
public class AltoAssemblyListingTests
{
    /// <summary>
    ///  The lines of the code are found in the source and in the files it takes, and not those of the statics. What a
    ///  file that isn't listed makes has no line, and neither has what one that is only on the pack does.
    /// </summary>
    [TestMethod]
    public void FindsEachLinesCode()
    {
        // As the assembler writes it, where a | is a tab.
        const string Listing = """
                                   1|.bext AddUp, Count
                                   2|.zrel
                 0       5         3|ptr: 5
                                   4|.srel
                 0       0         5|AddUp: .AddUp
                 1       0         6|Count: 0
                                   7|.nrel ; not .srel
                                   8|
                 0  123000         9|.AddUp:|add 1,0
                                  10|.get "one.d"
                                   1|; From one.
                 1  103000         2||add 0,0
                                   3|.GET "two.d"
                 2  177000         1||add 3,3
                 3  153000         4||add 2,2
                 4    5570        11|zork:|.txt "x .srel ; y"
                                  12|.getnolist "two.d"
                13    1401        13||jmp 1,3
                         5        14|five=5
                                  15|last: .srel ; not .nrel
                 2       7        16||7
                                  17|.end
            """;

        string folder = Directory.CreateTempSubdirectory("retrocore-asm-").FullName;
        try
        {
            string path = Path.Join(folder, "a.asm");
            File.WriteAllText(path, """
                .bext AddUp, Count
                .zrel
                ptr: 5
                .srel
                AddUp: .AddUp
                Count: 0
                .nrel ; not .srel

                .AddUp:	add 1,0
                .get "one.d"
                zork:	.txt "x .srel ; y"
                .getnolist "two.d"
                	jmp 1,3
                five=5
                last: .srel ; not .nrel
                	7
                .end
                """);

            string one = Path.Join(folder, "one.d");
            IReadOnlyList<BcplPlace> places = AltoAssemblyListing.Read(Listing.Replace('|', '\t'), path, Gets);
            places.Select(place => (place.Word, Path.GetFileName(place.Line?.Path), place.Line?.Line)).Should().Equal(
                (0, "a.asm", 9),
                (1, "one.d", 2),
                (2, null, null),
                (3, "one.d", 4),
                (4, "a.asm", 11),
                (5, null, null),
                (11, "a.asm", 13));

            IEnumerable<(string Name, string? Path, string[] Text)> Gets(string? from, string line)
            {
                if (line.Contains("one.d", StringComparison.Ordinal))
                {
                    yield return ("one.d", one, ["; From one.", "\tadd 0,0", ".GET \"two.d\"", "\tadd 2,2"]);
                }
                else if (line.Contains("two.d", StringComparison.Ordinal))
                {
                    yield return ("two.d", null, ["\tadd 3,3"]);
                }
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
