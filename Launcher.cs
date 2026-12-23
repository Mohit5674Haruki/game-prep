using System;
using System.IO;
using System.Management.Automation;
using System.Management.Automation.Runspaces;
using System.Reflection;
using System.Threading;
using System.Windows.Forms;

[assembly: AssemblyTitle("Game Prep")]
[assembly: AssemblyDescription("Review optional Windows apps before gaming")]
[assembly: AssemblyVersion("1.0.0.0")]
[assembly: AssemblyFileVersion("1.0.0.0")]

internal static class Launcher
{
    [STAThread]
    private static int Main(string[] args)
    {
        bool selfTest = args.Length == 1 && args[0] == "--self-test";
        try
        {
            using (Stream source = Assembly.GetExecutingAssembly().GetManifestResourceStream("GamePrep.ps1"))
            using (var reader = new StreamReader(source))
            using (Runspace runspace = RunspaceFactory.CreateRunspace())
            using (PowerShell shell = PowerShell.Create())
            {
                runspace.ApartmentState = ApartmentState.STA;
                runspace.ThreadOptions = PSThreadOptions.UseCurrentThread;
                runspace.Open();
                shell.Runspace = runspace;
                shell.AddScript(reader.ReadToEnd());
                if (selfTest)
                {
                    shell.AddParameter("SelfTest");
                }
                shell.Invoke();
                if (shell.HadErrors)
                {
                    throw new InvalidOperationException(shell.Streams.Error[0].ToString());
                }
            }
            return 0;
        }
        catch (Exception exception)
        {
            if (selfTest) Console.Error.WriteLine(exception);
            else MessageBox.Show(exception.Message, "Game Prep", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }
}
