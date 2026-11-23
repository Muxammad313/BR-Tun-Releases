using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

internal static class PortableLauncher {
    [STAThread]
    private static void Main() {
        string root = AppDomain.CurrentDomain.BaseDirectory;
        string python = Path.Combine(root, "runtime", "pythonw.exe");
        string script = Path.Combine(root, "desktop", "launch.py");
        if (!File.Exists(python) || !File.Exists(script)) {
            MessageBox.Show("Распакуйте архив BR Tun полностью и запустите приложение ещё раз.", "BR Tun", MessageBoxButtons.OK, MessageBoxIcon.Information);
            return;
        }
        try {
            var start = new ProcessStartInfo(python, "\"" + script + "\"");
            start.WorkingDirectory = root;
            start.UseShellExecute = false;
            start.CreateNoWindow = true;
            Process.Start(start);
        } catch (Exception) {
            MessageBox.Show("Не удалось запустить BR Tun. Попробуйте Start-BRTun.cmd из той же папки.", "BR Tun", MessageBoxButtons.OK, MessageBoxIcon.Warning);
        }
    }
}
