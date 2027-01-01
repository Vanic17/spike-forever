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
        var info = new ProcessStartInfo(engine, "--windowed --path \"" + root.TrimEnd(Path.DirectorySeparatorChar) + "\"" +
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
            if (File.Exists(ready + ".progress")) File.Delete(ready + ".progress");
        }
    }

    private sealed class LoadingWindow : Form
    {
        private readonly Bitmap atlas;
        private readonly ProcessStartInfo startInfo;
        private readonly string readyFile;
        private readonly Stopwatch clock = new Stopwatch();
        private readonly Timer timer = new Timer { Interval = 15 };
        private volatile Process game;
        private System.Threading.Timer progressPoll;
        private volatile int pendingProgress;
        private volatile bool menuReady;
        private int targetProgress;
        private double shownProgress;
        private double lastTick;
        private double readyAt = -1;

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
                if (game != null && game.HasExited)
                {
                    Close();
                    return;
                }
                double now = clock.Elapsed.TotalSeconds;
                targetProgress = pendingProgress;
                if (readyAt < 0 && menuReady) readyAt = now;
                if (readyAt >= 0)
                {
                    targetProgress = 100;
                    if (now - readyAt >= .20)
                    {
                        Close();
                        return;
                    }
                }
                shownProgress = Math.Min(targetProgress, shownProgress + 155 * (now - lastTick));
                lastTick = now;
                Invalidate(AnimationBounds());
            };
        }

        private void ReadProgress(object state)
        {
            if (File.Exists(readyFile)) menuReady = true;
            if (!File.Exists(readyFile + ".progress")) return;
            try
            {
                using (var stream = new FileStream(readyFile + ".progress", FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
                {
                    int value = stream.ReadByte();
                    if (value >= 0 && value <= 100) pendingProgress = Math.Max(pendingProgress, value);
                }
            }
            catch (IOException)
            {
                // A stage may be writing the next value. Keep the last complete value.
            }
        }

        protected override void OnShown(EventArgs args)
        {
            base.OnShown(args);
            clock.Start();
            timer.Start();
            progressPoll = new System.Threading.Timer(ReadProgress, null, 0, 75);
            System.Threading.ThreadPool.QueueUserWorkItem(delegate
            {
                try { game = Process.Start(startInfo); }
                catch (Exception error)
                {
                    if (!IsDisposed && IsHandleCreated)
                        BeginInvoke((MethodInvoker)delegate
                        {
                            MessageBox.Show(this, error.Message, Text);
                            Close();
                        });
                }
            });
        }

        private Rectangle AnimationBounds()
        {
            int edge = Math.Min(400, ClientSize.Height / 3);
            int width = Math.Max(edge, Math.Min(430, ClientSize.Width * 3 / 5));
            return new Rectangle((ClientSize.Width - width) / 2 - 2,
                (ClientSize.Height - edge - 84) / 2 - 2, width + 4, edge + 65);
        }

        protected override void OnPaint(PaintEventArgs args)
        {
            base.OnPaint(args);
            int frame = (int)(clock.Elapsed.TotalSeconds * 60) % 180;
            int edge = Math.Min(400, ClientSize.Height / 3);
            var ball = new Rectangle((ClientSize.Width - edge) / 2, (ClientSize.Height - edge - 84) / 2, edge, edge);
            var source = new Rectangle((frame % 12) * 196 + 2, (frame / 12) * 196 + 2, 192, 192);
            args.Graphics.InterpolationMode = InterpolationMode.Bilinear;
            args.Graphics.DrawImage(atlas, ball, source, GraphicsUnit.Pixel);
            int width = Math.Min(430, ClientSize.Width * 3 / 5);
            int x = (ClientSize.Width - width) / 2;
            int y = ball.Bottom + 53;
            const int height = 8;
            args.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            using (var track = new SolidBrush(Color.FromArgb(36, 54, 75)))
            using (var fill = new SolidBrush(Color.FromArgb(255, 205, 64)))
            {
                RoundBar(args.Graphics, track, x, y, width, height);
                int filled = (int)Math.Round(width * shownProgress / 100);
                if (filled > 0) RoundBar(args.Graphics, fill, x, y, filled, height);
            }
            var label = new Rectangle(x, y - 32, width, 24);
            TextRenderer.DrawText(args.Graphics, ((int)shownProgress) + "%", Font, label,
                Color.WhiteSmoke, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
        }

        private static void RoundBar(Graphics graphics, Brush brush, int x, int y, int width, int height)
        {
            int diameter = Math.Min(width, height);
            using (var path = new GraphicsPath())
            {
                path.AddArc(x, y, diameter, height, 90, 180);
                path.AddArc(x + width - diameter, y, diameter, height, 270, 180);
                path.CloseFigure();
                graphics.FillPath(brush, path);
            }
        }

        protected override void OnFormClosed(FormClosedEventArgs args)
        {
            base.OnFormClosed(args);
            if (readyAt >= 0)
                File.Delete(readyFile);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing)
            {
                timer.Dispose();
                if (progressPoll != null) progressPoll.Dispose();
                atlas.Dispose();
                if (game != null) game.Dispose();
            }
            base.Dispose(disposing);
        }
    }
}
