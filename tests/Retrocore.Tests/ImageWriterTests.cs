// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Diagnostics;
using System.IO.Pipes;

namespace Retrocore.Tests;

/// <summary>
///  The image writer's revision checks, external writer window and host lock, with barriers rather than timing guesses.
/// </summary>
[TestClass]
public sealed class ImageWriterTests
{
    private const string ChildMode = "RETROCORE_IMAGE_WRITER_CHILD";
    private const string ChildPath = "RETROCORE_IMAGE_WRITER_PATH";
    private const string ChildResult = "RETROCORE_IMAGE_WRITER_RESULT";
    private const string ChildPipe = "RETROCORE_IMAGE_WRITER_PIPE";
    private const string ChildLocal = "RETROCORE_IMAGE_WRITER_LOCAL";
    private static readonly TimeSpan s_barrierTimeout = TimeSpan.FromSeconds(60);
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-image-writer-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  An external writer that does not take Retrocore's lock can change the target after the first revision check;
    ///  the final check leaves its bytes and the previous backup untouched.
    /// </summary>
    [TestMethod]
    public void AnExternalWriterAfterTheRevisionCheckIsAConflict()
    {
        string path = Path.Join(s_root, $"external-{Guid.NewGuid():N}.img");
        File.WriteAllBytes(path, [1, 2, 3]);
        FileRevision baseline = FileRevision.Read(path) ?? throw new InvalidOperationException("No revision.");
        string backup = LocalData.BackupFor(path);
        Directory.CreateDirectory(Path.GetDirectoryName(backup) ?? LocalData.Root);
        File.WriteAllBytes(backup, [7, 8]);
        string result = Path.Join(s_root, $"external-result-{Guid.NewGuid():N}");
        string pipeName = $"retrocore-image-{Guid.NewGuid():N}";
        using NamedPipeServerStream pipe = new(pipeName, PipeDirection.InOut, maxNumberOfServerInstances: 1, PipeTransmissionMode.Byte, PipeOptions.Asynchronous);
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        using Process child = Child("external", path, result, pipeName);
        bool go = false;

        pipe.WaitForConnectionAsync().WaitAsync(s_barrierTimeout).GetAwaiter().GetResult();
        StreamReader reader = new(pipe);
        StreamWriter writer = new(pipe) { AutoFlush = true };
        Read(reader).Should().Be("ready");
        Task<ImageWrite> first = Writer(path, baseline, staged, release);

        try
        {
            staged.Wait(s_barrierTimeout).Should().BeTrue("the image was staged before replacement");
            writer.WriteLine("go");
            go = true;
            child.WaitForExit((int)s_barrierTimeout.TotalMilliseconds).Should().BeTrue("the external writer finished");
            child.ExitCode.Should().Be(0);
            File.ReadAllText(result).Should().Be("written");
        }
        finally
        {
            if (!go && pipe.IsConnected) { writer.WriteLine("go"); }
            release.Set();
        }

        ImageWrite answer = first.GetAwaiter().GetResult();
        answer.Outcome.Should().Be("conflict");
        answer.Revision?.Sha256.Should().Be(FileRevision.Read(path)?.Sha256);
        File.ReadAllBytes(path).Should().Equal(9, 8);
        File.ReadAllBytes(backup).Should().Equal([7, 8], "a refused write does not replace the previous backup");
    }

    /// <summary>
    ///  Two fresh hosts serialize on the same image: the second waits for the first and then sees a conflict against its
    ///  old baseline instead of overwriting the first host's commit.
    /// </summary>
    [TestMethod]
    public void TwoHostsSerializeAndTheStaleWriterConflicts()
    {
        string path = Path.Join(s_root, $"hosts-{Guid.NewGuid():N}.img");
        File.WriteAllBytes(path, [1, 2, 3]);
        FileRevision baseline = FileRevision.Read(path) ?? throw new InvalidOperationException("No revision.");
        string result = Path.Join(s_root, $"hosts-result-{Guid.NewGuid():N}");
        string pipeName = $"retrocore-image-{Guid.NewGuid():N}";
        using NamedPipeServerStream pipe = new(pipeName, PipeDirection.InOut, maxNumberOfServerInstances: 1, PipeTransmissionMode.Byte, PipeOptions.Asynchronous);
        using ManualResetEventSlim staged = new();
        using ManualResetEventSlim release = new();
        using Process child = Child("host", path, result, pipeName);
        bool go = false;
        StreamWriter? writer = null;

        Task<ImageWrite> first = Writer(path, baseline, staged, release);

        try
        {
            staged.Wait(s_barrierTimeout).Should().BeTrue("the first host held the image lock");
            pipe.WaitForConnectionAsync().WaitAsync(s_barrierTimeout).GetAwaiter().GetResult();
            StreamReader reader = new(pipe);
            writer = new(pipe) { AutoFlush = true };
            Read(reader).Should().Be("ready");
            writer.WriteLine("go");
            go = true;
            Read(reader).Should().Be("contended");
            child.HasExited.Should().BeFalse("the second host waits for the first");
        }
        finally
        {
            if (!go && pipe.IsConnected) { writer?.WriteLine("go"); }
            release.Set();
        }

        first.GetAwaiter().GetResult().Outcome.Should().Be("written");
        child.WaitForExit((int)s_barrierTimeout.TotalMilliseconds).Should().BeTrue("the second host finished");
        child.ExitCode.Should().Be(0);
        File.ReadAllText(result).Should().Be("conflict");
        File.ReadAllBytes(path).Should().Equal(4, 5);
        File.ReadAllBytes(LocalData.BackupFor(path)).Should().Equal(1, 2, 3);
    }

    /// <summary>
    ///  A sharing retry rechecks the revision, and a conflict restores the backup that was there before the attempt.
    /// </summary>
    [TestMethod]
    public void AConflictDuringAReplaceRetryRestoresThePreviousBackup()
    {
        string path = Path.Join(s_root, $"retry-{Guid.NewGuid():N}.img");
        File.WriteAllBytes(path, [1, 2, 3]);
        FileRevision baseline = FileRevision.Read(path) ?? throw new InvalidOperationException("No revision.");
        string backup = LocalData.BackupFor(path);
        Directory.CreateDirectory(Path.GetDirectoryName(backup) ?? LocalData.Root);
        File.WriteAllBytes(backup, [7, 8]);
        int attempts = 0;

        ImageWrite answer = ImageWriter.Write(path, [4, 5], baseline, beforeReplace: _ =>
        {
            if (++attempts != 1) { return; }
            File.WriteAllBytes(path, [9, 8]);
            throw new IOException("sharing violation", 32);
        });

        attempts.Should().Be(1, "the next attempt finds the changed revision before calling its replacement");
        answer.Outcome.Should().Be("conflict");
        File.ReadAllBytes(path).Should().Equal(9, 8);
        File.ReadAllBytes(backup).Should().Equal(7, 8);
    }

    /// <summary>
    ///  A destination confirmed absent is moved without overwrite, so a file that appears after the final check wins.
    /// </summary>
    [TestMethod]
    public void AFileAppearingAfterTheAbsentCheckIsNotOverwritten()
    {
        string path = Path.Join(s_root, $"absent-{Guid.NewGuid():N}.img");
        ImageWrite answer = ImageWriter.Write(path, [4, 5], expected: null, beforeReplace: _ => File.WriteAllBytes(path, [9, 8]));
        answer.Outcome.Should().Be("conflict");
        File.ReadAllBytes(path).Should().Equal(9, 8);
        File.Exists(LocalData.BackupFor(path)).Should().BeFalse();
    }

    /// <summary>
    ///  A destination replaced or removed after staging's revision check, before its backup opens, is a conflict
    ///  rather than an error; the prior backup stays in place.
    /// </summary>
    /// <param name="removed">Whether the external writer removes the destination rather than replacing it.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void AChangeBeforeOpeningTheBackupIsAConflict(bool removed)
    {
        string path = Path.Join(s_root, $"before-backup-{Guid.NewGuid():N}.img");
        File.WriteAllBytes(path, [1, 2, 3]);
        FileRevision baseline = FileRevision.Read(path) ?? throw new InvalidOperationException("No revision.");
        string backup = LocalData.BackupFor(path);
        Directory.CreateDirectory(Path.GetDirectoryName(backup) ?? LocalData.Root);
        File.WriteAllBytes(backup, [7, 8]);
        string replacement = $"{path}.external";
        File.WriteAllBytes(replacement, [9, 8, 7]);

        ImageWrite answer = ImageWriter.Write(path, [4, 5], baseline, beforeBackup: () =>
        {
            if (removed) { File.Delete(path); }
            else { File.Move(replacement, path, overwrite: true); }
        });

        answer.Outcome.Should().Be("conflict");
        if (removed)
        {
            answer.Revision.Should().BeNull();
            File.Exists(path).Should().BeFalse();
        }
        else
        {
            answer.Revision?.Sha256.Should().Be(FileRevision.Read(path)?.Sha256);
            File.ReadAllBytes(path).Should().Equal(9, 8, 7);
        }

        File.ReadAllBytes(backup).Should().Equal(7, 8);
    }

    /// <summary>
    ///  A child host for the race tests; run normally it verifies that a host can take and release its image lock.
    /// </summary>
    [TestMethod]
    public void HostProcess()
    {
        string? mode = Environment.GetEnvironmentVariable(ChildMode);
        if (mode is null)
        {
            string path = Path.Join(s_root, $"lock-{Guid.NewGuid():N}.img");
            using (ImageWriter.Lock(path)) { File.Exists(LocalData.LockFor(path)).Should().BeTrue(); }
            return;
        }

        Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, Environment.GetEnvironmentVariable(ChildLocal));
        string target = Environment.GetEnvironmentVariable(ChildPath) ?? throw new InvalidOperationException("No child path.");
        string result = Environment.GetEnvironmentVariable(ChildResult) ?? throw new InvalidOperationException("No child result.");
        string pipeName = Environment.GetEnvironmentVariable(ChildPipe) ?? throw new InvalidOperationException("No child pipe.");
        using NamedPipeClientStream pipe = new(".", pipeName, PipeDirection.InOut, PipeOptions.Asynchronous);
        pipe.Connect((int)s_barrierTimeout.TotalMilliseconds);
        using StreamReader reader = new(pipe);
        using StreamWriter writer = new(pipe) { AutoFlush = true };
        FileRevision? baseline = mode == "host" ? FileRevision.Read(target) : null;
        writer.WriteLine("ready");
        if (Read(reader) != "go") { throw new IOException("child barrier timed out"); }

        if (mode == "external")
        {
            File.WriteAllBytes(target, [9, 8]);
            File.WriteAllText(result, "written");
        }
        else
        {
            int contended = 0;
            ImageWrite answer = ImageWriter.Write(target, [2, 3], baseline, lockContended: () =>
            {
                if (Interlocked.Exchange(ref contended, 1) == 0) { writer.WriteLine("contended"); }
            });

            File.WriteAllText(result, answer.Outcome);
        }
    }

    private static string? Read(StreamReader reader) => reader.ReadLineAsync().WaitAsync(s_barrierTimeout).GetAwaiter().GetResult();

    private static Task<ImageWrite> Writer(string path, FileRevision baseline, ManualResetEventSlim staged, ManualResetEventSlim release) =>
        Task.Factory.StartNew(() => ImageWriter.Write(path, [4, 5], baseline, beforeCommit: () =>
        {
            staged.Set();
            if (!release.Wait(s_barrierTimeout)) { throw new IOException("image barrier timed out"); }
        }), CancellationToken.None, TaskCreationOptions.LongRunning, TaskScheduler.Default);

    private static Process Child(string mode, string path, string result, string pipe)
    {
        ProcessStartInfo start = new("dotnet")
        {
            UseShellExecute = false,
        };

        start.ArgumentList.Add("vstest");
        start.ArgumentList.Add(typeof(ImageWriterTests).Assembly.Location);
        start.ArgumentList.Add("--TestCaseFilter:FullyQualifiedName=Retrocore.Tests.ImageWriterTests.HostProcess");
        start.Environment[ChildMode] = mode;
        start.Environment[ChildPath] = path;
        start.Environment[ChildResult] = result;
        start.Environment[ChildPipe] = pipe;
        start.Environment[ChildLocal] = LocalData.Root;
        return Process.Start(start) ?? throw new InvalidOperationException("The child host did not start.");
    }
}
