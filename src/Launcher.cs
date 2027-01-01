using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Windows.Forms;

internal static class Launcher
{
    [STAThread]
    private static void Main()
    {
        string root = AppDomain.CurrentDomain.BaseDirectory;
        string engine = Path.Combine(root, "tools", "godot", "Godot_v4.5.1-stable_win64.exe");
        if (!File.Exists(engine) || !File.Exists(Path.Combine(root, "project.godot")))
        {
            MessageBox.Show("Mantieni Spike Forever.exe nella cartella del gioco, insieme a tools, assets e src.", "Spike Forever");
            return;
        }
        string roaming = Path.Combine(root, ".runtime", "roaming");
        string local = Path.Combine(root, ".runtime", "local");
        Directory.CreateDirectory(roaming);
        Directory.CreateDirectory(local);
        string model = Convert.ToString(Microsoft.Win32.Registry.GetValue(
            @"HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\BIOS", "SystemProductName", ""));
        bool claw8 = model.IndexOf("Claw 8 AI", StringComparison.OrdinalIgnoreCase) >= 0 ||
            model.IndexOf("A2VM", StringComparison.OrdinalIgnoreCase) >= 0;
        var info = new ProcessStartInfo(engine, "--path \"" + root.TrimEnd(Path.DirectorySeparatorChar) + "\"" +
            (claw8 ? " -- --claw8" : ""));
        info.WorkingDirectory = root;
        info.UseShellExecute = false;
        info.CreateNoWindow = true;
        info.EnvironmentVariables["APPDATA"] = roaming;
        info.EnvironmentVariables["LOCALAPPDATA"] = local;
        string atlas = Path.Combine(root, "assets", "ui", "volleyball-spin.png");
        string ready = Path.Combine(local, "startup-" + Guid.NewGuid().ToString("N") + ".ready");

        try
        {
            using (var splash = new LoadingWindow(atlas, info, ready))
                Application.Run(splash);
        }
        catch (Exception error)
        {
            MessageBox.Show(error.Message, "Spike Forever");
        }
        finally
        {
            if (File.Exists(ready)) File.Delete(ready);
        }
    }

    private sealed class LoadingWindow : Form
    {
        private readonly Bitmap atlas;
        private readonly ProcessStartInfo startInfo;
        private readonly string readyFile;
        private readonly Stopwatch clock = new Stopwatch();
        private readonly Timer timer = new Timer { Interval = 15 };
        private Process game;

        public LoadingWindow(string imagePath, ProcessStartInfo info, string marker)
        {
            atlas = new Bitmap(imagePath);
            startInfo = info;
            readyFile = marker;
            startInfo.EnvironmentVariables["SPIKE_STARTUP_READY"] = marker;
            Text = "Spike Forever";
            Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            BackColor = Color.FromArgb(7, 18, 30);
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.Manual;
            Bounds = Screen.FromPoint(Cursor.Position).Bounds;
            TopMost = true;
            ShowInTaskbar = false;
            DoubleBuffered = true;
            timer.Tick += delegate
            {
                if (game != null && (game.HasExited || File.Exists(readyFile)))
                {
                    Close();
                    return;
                }
                Invalidate();
            };
        }

        protected override void OnShown(EventArgs args)
        {
            base.OnShown(args);
            clock.Start();
            timer.Start();
            BeginInvoke((MethodInvoker)delegate
            {
                try { game = Process.Start(startInfo); }
                catch (Exception error)
                {
                    MessageBox.Show(this, error.Message, Text);
                    Close();
                }
            });
        }

        protected override void OnPaint(PaintEventArgs args)
        {
            base.OnPaint(args);
            int frame = (int)(clock.Elapsed.TotalSeconds * 60) % 180;
            int edge = Math.Min(400, ClientSize.Height / 3);
            var ball = new Rectangle((ClientSize.Width - edge) / 2, (ClientSize.Height - edge) / 2, edge, edge);
            var source = new Rectangle((frame % 12) * 196 + 2, (frame / 12) * 196 + 2, 192, 192);
            args.Graphics.InterpolationMode = InterpolationMode.HighQualityBilinear;
            args.Graphics.DrawImage(atlas, ball, source, GraphicsUnit.Pixel);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing)
            {
                timer.Dispose();
                atlas.Dispose();
                if (game != null) game.Dispose();
            }
            base.Dispose(disposing);
        }
    }
}
