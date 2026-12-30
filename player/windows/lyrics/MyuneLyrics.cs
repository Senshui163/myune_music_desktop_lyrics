using System;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Effects;
using System.Windows.Shapes;
using System.Windows.Threading;
using Microsoft.Win32;

namespace Myune {
    // Only standard input is used. Closing the parent pipe closes the window.
    internal sealed class Overlay : Window {
        const int ExStyle=-20, Transparent=0x20, ToolWindow=0x80, NoActivate=0x08000000;
        [DllImport("user32.dll",EntryPoint="GetWindowLongW")]
        static extern int GetStyle(IntPtr handle,int index);
        [DllImport("user32.dll",EntryPoint="SetWindowLongW")]
        static extern int SetStyle(IntPtr handle,int index,int value);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode)]
        static extern int LCMapStringEx(string locale,uint flags,string src,int count,StringBuilder dest,int capacity,IntPtr version,IntPtr reserved,IntPtr sort);
        internal static string Simplified(string input) {
            if(String.IsNullOrEmpty(input)) return "";
            var result=new StringBuilder(input.Length*2+8);
            int n=LCMapStringEx("zh-CN",0x02000000,input,input.Length,result,result.Capacity,IntPtr.Zero,IntPtr.Zero,IntPtr.Zero);
            return n>0?result.ToString():input;
        }
        static readonly string Config=System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"MyuneMusic","desktop-lyrics.ini");
        static readonly Typeface Face=new Typeface(new FontFamily("Microsoft YaHei UI, Yu Gothic UI, Segoe UI"),FontStyles.Normal,FontWeights.Medium,FontStretches.Normal);
        static readonly Color[] Ink={Color.FromRgb(255,186,190),Color.FromRgb(255,255,255),Color.FromRgb(143,236,255),Color.FromRgb(255,223,148)};
        static readonly Color[] Edge={Color.FromRgb(214,69,80),Color.FromRgb(38,35,56),Color.FromRgb(23,83,127),Color.FromRgb(112,66,23)};
        readonly Border surface=new Border {CornerRadius=new CornerRadius(16)};
        readonly StackPanel tools=new StackPanel {Orientation=Orientation.Horizontal,HorizontalAlignment=HorizontalAlignment.Center};
        readonly StackPanel rows=new StackPanel {HorizontalAlignment=HorizontalAlignment.Center,VerticalAlignment=VerticalAlignment.Center};
        readonly JavaScriptSerializer json=new JavaScriptSerializer();
        int font=36, theme;
        string original="",translation="";
        bool locked;
        IntPtr handle;

        public Overlay() {
            Title="Myune · 桌面歌词 · 等待连接";
            WindowStyle=WindowStyle.None; AllowsTransparency=true; Background=Brushes.Transparent;
            ResizeMode=ResizeMode.NoResize; Topmost=true; ShowInTaskbar=false; ShowActivated=false;
            WindowStartupLocation=WindowStartupLocation.Manual;
            FontFamily=new FontFamily("Microsoft YaHei UI"); Cursor=Cursors.SizeAll;
            Content=surface;
            var layout=new Grid();
            surface.Child=layout;
            layout.RowDefinitions.Add(new RowDefinition{Height=new GridLength(37)});
            layout.RowDefinitions.Add(new RowDefinition());
            layout.Children.Add(tools);
            var fit=new Viewbox{Child=rows,StretchDirection=StretchDirection.DownOnly,Stretch=Stretch.Uniform,Margin=new Thickness(12,4,12,10)};
            Grid.SetRow(fit,1);layout.Children.Add(fit);
            tools.Children.Add(new TextBlock{Text="拖动移动",Foreground=Brushes.White,FontSize=12,VerticalAlignment=VerticalAlignment.Center,Margin=new Thickness(9,0,12,0)});
            Control("A−","缩小字号",delegate { ResizeText(-2); });
            Control("A+","放大字号",delegate { ResizeText(2); });
            Control("换色","切换歌词颜色",delegate { theme=(theme+1)%Ink.Length;Paint();Save(); });
            Control("复位","移回主屏下方",delegate { CenterBottom();Save(); });
            Control("×","关闭桌面歌词",Close);
            ResizeOverlay();
            CenterBottom();
            ReadSettings();
            ResizeOverlay();
            SetHover(false);
            SourceInitialized+=(s,e)=>{
                handle=new WindowInteropHelper(this).Handle;
                SetStyle(handle,ExStyle,GetStyle(handle,ExStyle)|ToolWindow|NoActivate);
                EnsureVisible();
            };
            MouseEnter+=(s,e)=>SetHover(true);
            MouseLeave+=(s,e)=>SetHover(false);
            MouseLeftButtonDown+=(s,e)=>{
                if(locked||e.ButtonState!=MouseButtonState.Pressed)return;
                try { DragMove(); } catch(InvalidOperationException) {}
                EnsureVisible();Save();SetHover(IsMouseOver);
            };
            MouseWheel+=(s,e)=>{ if(!locked) ResizeText(e.Delta>0?2:-2); };
            SystemEvents.DisplaySettingsChanged+=DisplayChanged;
            Closed+=(s,e)=>SystemEvents.DisplaySettingsChanged-=DisplayChanged;
        }
        void Control(string label,string hint,Action action) {
            var b=new Border{Background=Brushes.Transparent,Padding=new Thickness(10,3,10,4),Margin=new Thickness(2,4,2,0),
                CornerRadius=new CornerRadius(7),ToolTip=hint,Cursor=Cursors.Hand,
                Child=new TextBlock{Text=label,FontSize=label=="×"?18:13,VerticalAlignment=VerticalAlignment.Center,Foreground=Brushes.White}};
            b.MouseEnter+=(s,e)=>b.Background=new SolidColorBrush(Color.FromArgb(65,255,255,255));
            b.MouseLeave+=(s,e)=>b.Background=Brushes.Transparent;
            b.MouseLeftButtonDown+=(s,e)=>{ e.Handled=true; action(); };
            tools.Children.Add(b);
        }
        void SetHover(bool over) {
            bool show=over&&!locked;
            tools.Visibility=show?Visibility.Visible:Visibility.Hidden;
            surface.Background=show?new SolidColorBrush(Color.FromArgb(145,27,25,39)):Brushes.Transparent;
        }
        void ResizeText(int delta) {
            font=Math.Max(18,Math.Min(64,font+delta));
            double center=Top+Height/2;
            ResizeOverlay(); Top=center-Height/2;
            EnsureVisible();Paint();Save();
        }
        void ResizeOverlay() {
            Width=Math.Min(1160,Math.Max(300,SystemParameters.WorkArea.Width-24)); Height=66+font*2.34;
        }
        void CenterBottom() {
            Rect screen=SystemParameters.WorkArea;
            Left=screen.Left+(screen.Width-Width)/2;
            Top=Math.Max(screen.Top,screen.Bottom-Height-32);
        }
        void EnsureVisible() {
            if(!Double.IsNaN(Left) && !Double.IsNaN(Top)) {
                var dpi=VisualTreeHelper.GetDpi(this);
                var p=new System.Drawing.Point((int)((Left+Width/2)*dpi.DpiScaleX),(int)((Top+Height*.65)*dpi.DpiScaleY));
                foreach(var screen in System.Windows.Forms.Screen.AllScreens) if(screen.WorkingArea.Contains(p))return;
            }
            CenterBottom();
        }
        void DisplayChanged(object sender, EventArgs e) {
            Dispatcher.BeginInvoke(new Action(delegate {ResizeOverlay();EnsureVisible();}));
        }
        void Save() {
            try {
                Directory.CreateDirectory(System.IO.Path.GetDirectoryName(Config));
                File.WriteAllText(Config,String.Format(CultureInfo.InvariantCulture,"{0:R}|{1:R}|{2}|{3}",Left,Top,font,theme));
            } catch(IOException) {} catch(UnauthorizedAccessException) {}
        }
        void ReadSettings() {
            try {
                if(!File.Exists(Config))return;
                var fields=File.ReadAllText(Config).Split('|');
                double x,y;int f,c;
                if(fields.Length==4 && Double.TryParse(fields[0],NumberStyles.Float,CultureInfo.InvariantCulture,out x)
                    && Double.TryParse(fields[1],NumberStyles.Float,CultureInfo.InvariantCulture,out y)
                    && Math.Abs(x)<100000 && Math.Abs(y)<100000 && Int32.TryParse(fields[2],out f)&&Int32.TryParse(fields[3],out c)) {
                    Left=x; Top=y; font=Math.Max(18,Math.Min(64,f)); theme=(c>=0&&c<Ink.Length)?c:0;
                }
            } catch(IOException){} catch(UnauthorizedAccessException){}
        }
        UIElement Caption(string words,double size) {
            string clean=words.Replace('\n',' ').Replace('\r',' ').Replace('\t',' ').Trim();
            if(clean.Length>1200)clean=clean.Substring(0,1200)+"…";
            var line=new FormattedText(clean,CultureInfo.CurrentUICulture,FlowDirection.LeftToRight,Face,size,Brushes.Black,VisualTreeHelper.GetDpi(this).PixelsPerDip);
            Geometry shape=line.BuildGeometry(new Point(0,0));
            var frame=new Grid {Width=line.Width+12,Height=size*1.22,HorizontalAlignment=HorizontalAlignment.Center};
            var layer=new Canvas {Width=line.Width, Height=line.Height,VerticalAlignment=VerticalAlignment.Center,HorizontalAlignment=HorizontalAlignment.Center};
            frame.Children.Add(layer);
            layer.Children.Add(new System.Windows.Shapes.Path {Data=shape,Fill=new SolidColorBrush(Edge[theme]),Stroke=new SolidColorBrush(Edge[theme]),
                StrokeThickness=Math.Max(1.5,size*.056),StrokeLineJoin=PenLineJoin.Round,
                Effect=new DropShadowEffect{ShadowDepth=1.6,BlurRadius=4,Color=Colors.Black,Opacity=.66,Direction=270}});
            layer.Children.Add(new System.Windows.Shapes.Path{Data=shape,Fill=new LinearGradientBrush(Color.Add(Ink[theme],Color.FromArgb(0,26,28,28)),Ink[theme],90)});
            return frame;
        }
        void Paint() {
            rows.Children.Clear();
            if(original.Length!=0)rows.Children.Add(Caption(original,font));
            if(translation.Length!=0) {
                rows.Children.Add(new Border{Height=font*.24});
                rows.Children.Add(Caption(translation,font*.78));
            }
        }
        internal void Apply(string value) {
            var pair=json.Deserialize<object[]>(value);
            if(pair==null||pair.Length!=3||!(pair[0] is string)||!(pair[1] is string)||!(pair[2] is bool))return;
            original=(string)pair[0];translation=Simplified((string)pair[1]);
            if(locked!=(bool)pair[2]) {
                locked=(bool)pair[2];
                int style=GetStyle(handle,ExStyle);
                SetStyle(handle,ExStyle,locked?style|Transparent:style&~Transparent);
                SetHover(IsMouseOver);
            }
            Title=locked?"Myune · 桌面歌词 · 已锁定":"Myune · 桌面歌词";
            Paint();
        }
        [DllImport("kernel32.dll")]
        static extern IntPtr GetStdHandle(int id);

        void ReadPipe() {
            try {
                // .NET Framework Console streams can block after the first
                // line from a redirected Dart pipe. Read the pipe directly.
                var stdin=new Microsoft.Win32.SafeHandles.SafeFileHandle(GetStdHandle(-10),false);
                if(stdin.IsInvalid)return;
                using(var stream=new FileStream(stdin,FileAccess.Read,4096,false))
                using(var input=new StreamReader(stream,Encoding.UTF8)) {
                    string line;
                    while((line=input.ReadLine())!=null && !Dispatcher.HasShutdownStarted) {
                        string text=line;
                        Dispatcher.Invoke(new Action(delegate {Apply(text);}));
                    }
                }
            } catch(IOException) {} catch(OperationCanceledException) {}
            finally {if(!Dispatcher.HasShutdownStarted)Dispatcher.BeginInvoke(new Action(Close));}
        }
        [STAThread] static void Main(string[] args) {
            int parentId;
            if(args.Length!=1 || !Int32.TryParse(args[0],out parentId)) return;
            var app=new Application();
            var window=new Overlay();
            // A duplicated write handle can keep a pipe alive after player exit.
            // Also listen to the lifetime of this specific player process.
            try {
                using(var parent=System.Diagnostics.Process.GetProcessById(parentId)) {
                    parent.Exited+=(s,e)=>window.Dispatcher.BeginInvoke(new Action(window.Close));
                    parent.EnableRaisingEvents=true;
                    if(parent.HasExited)return;
                    window.Loaded+=(s,e)=>new Thread(window.ReadPipe){IsBackground=true}.Start();
                    app.Run(window);
                }
            } catch(ArgumentException) { /* Player already exited. */ }
        }
    }
}
