using System;
using System.IO;
using System.IO.Compression;
using System.Diagnostics;
using System.Reflection;
using System.Security.Cryptography;
using System.Security.Principal;
using System.Threading;

[assembly: AssemblyTitle("PIA WireGuard Patch Installer: __VARIANT_DESCRIPTION__")]
[assembly: AssemblyDescription("Unofficial patch installer for PIA 3.8.0+08539 Windows x64")]
[assembly: AssemblyVersion("0.4.0.0")]
[assembly: AssemblyFileVersion("0.4.0.0")]

internal static class Installer
{
    private const string PayloadSHA256 = "__PAYLOAD_SHA256__";

    private static string Hash(Stream input)
    {
        using (var sha = SHA256.Create())
            return BitConverter.ToString(sha.ComputeHash(input)).Replace("-", "");
    }

    private static void AssertPlainPath(string path)
    {
        for (var dir = new DirectoryInfo(path); dir != null; dir = dir.Parent)
            if (dir.Exists && (dir.Attributes & FileAttributes.ReparsePoint) != 0)
                throw new IOException("Refusing a directory containing a junction or symbolic link.");
    }

    private static byte[] ReadPayload()
    {
        using (var resource = Assembly.GetExecutingAssembly().GetManifestResourceStream("payload.zip"))
        using (var memory = new MemoryStream())
        {
            if (resource == null) throw new IOException("Missing embedded package.");
            resource.CopyTo(memory);
            memory.Position = 0;
            if (!String.Equals(Hash(memory), PayloadSHA256, StringComparison.OrdinalIgnoreCase))
                throw new IOException("Embedded package hash mismatch.");
            return memory.ToArray();
        }
    }

    private static int Run(string mode, byte[] payload)
    {
        var root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "PIA WireGuard Port Retry");
        AssertPlainPath(root);
        Directory.CreateDirectory(root);
        var stage = Path.Combine(root, "package-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(stage);
        try
        {
            using (var memory = new MemoryStream(payload))
            using (var archive = new ZipArchive(memory, ZipArchiveMode.Read))
            {
                foreach (var entry in archive.Entries)
                {
                    if (entry.FullName != entry.Name || String.IsNullOrWhiteSpace(entry.Name))
                        throw new IOException("Invalid package entry.");
                    using (var source = entry.Open())
                    using (var target = new FileStream(Path.Combine(stage, entry.Name), FileMode.CreateNew))
                        source.CopyTo(target);
                }
            }
            var powershell = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System),
                "WindowsPowerShell", "v1.0", "powershell.exe");
            var script = Path.Combine(stage, "Install-PiaPatch.ps1");
            var arguments = "-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \"" + script + "\"";
            if (mode == "--restore") arguments += " -Restore";
            var start = new ProcessStartInfo(powershell, arguments) { UseShellExecute = false };
            using (var process = Process.Start(start))
            {
                process.WaitForExit();
                return process.ExitCode;
            }
        }
        finally
        {
            try { Directory.Delete(stage, true); }
            catch { Console.Error.WriteLine("Temporary package cleanup failed: " + stage); }
        }
    }

    private static int Main(string[] args)
    {
        bool interactive = args.Length == 0;
        int result = 1;
        try
        {
            string mode = interactive ? "--install" : args[0];
            if (args.Length > 1 || (mode != "--install" && mode != "--restore" && mode != "--verify-package"))
                throw new ArgumentException("Usage: installer.exe [--install | --restore | --verify-package]");
            byte[] payload = ReadPayload();
            if (mode == "--verify-package")
            {
                using (var memory = new MemoryStream(payload))
                using (var archive = new ZipArchive(memory, ZipArchiveMode.Read))
                {
                    foreach (var entry in archive.Entries) Console.WriteLine(entry.FullName);
                    Console.WriteLine("Embedded package SHA-256 verified.");
                }
                return 0;
            }
            Console.WriteLine("Unofficial PIA 3.8.0+08539 Windows x64 patch v0.4.0: __VARIANT_DESCRIPTION__");
            Console.WriteLine("__PRIVACY_NOTICE__");
            Console.WriteLine("The service build and this installer are unsigned community software.");
            Console.WriteLine("Installation restarts the PIA service and briefly interrupts VPN connectivity.");
            Console.WriteLine("An original service backup is retained for --restore. Port recovery is not guaranteed.");
            if (interactive)
            {
                Console.Write("Install the patch? [y/N] ");
                if (!String.Equals(Console.ReadLine(), "y", StringComparison.OrdinalIgnoreCase)) return 0;
            }
            var identity = WindowsIdentity.GetCurrent();
            bool admin = new WindowsPrincipal(identity).IsInRole(WindowsBuiltInRole.Administrator);
            if (!admin)
            {
                var start = new ProcessStartInfo(Assembly.GetExecutingAssembly().Location, mode)
                { UseShellExecute = true, Verb = "runas" };
                using (var process = Process.Start(start))
                {
                    process.WaitForExit();
                    result = process.ExitCode;
                    if (result != 0) Console.Error.WriteLine("For service errors, see %ProgramFiles%\\PIA WireGuard Port Retry\\last-result.txt");
                }
            }
            else
            {
                bool acquired;
                using (var mutex = new Mutex(true, "Global\\PIAWireGuardPortRetryInstaller", out acquired))
                {
                    if (!acquired) throw new IOException("Another patch installer is running.");
                    try { result = Run(mode, payload); }
                    finally { mutex.ReleaseMutex(); }
                }
            }
        }
        catch (Exception error) { Console.Error.WriteLine(error.Message); result = 1; }
        if (interactive && !Console.IsInputRedirected)
        {
            Console.WriteLine(result == 0 ? "Completed. Press Enter to close." : "Failed. Read the error above. Press Enter to close.");
            Console.ReadLine();
        }
        return result;
    }
}
