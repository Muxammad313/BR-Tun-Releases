using System;using System.IO;using System.Diagnostics;using System.Threading;using System.Windows.Forms;using Microsoft.Win32;
class Uninstall {
 const string Version="0.7.3";
 static string Root=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Programs","BR Tun",Version);
 static bool Valid(){return File.Exists(Path.Combine(Root,"install.marker"))&&File.ReadAllText(Path.Combine(Root,"install.marker"))=="BR-TUN-INSTALL-"+Version;}
 [STAThread]static void Main(string[] args){
  if(args.Length==1&&args[0]=="--cleanup"){Thread.Sleep(2000);if(!Valid())return;try{Directory.Delete(Root,true);}catch{MessageBox.Show("Закрой BR Tun и удали оставшуюся папку:\n"+Root);}return;}
  Application.EnableVisualStyles();if(!Valid())return;if(MessageBox.Show("Удалить BR Tun "+Version+"?\nЛичные подписки и настройки будут сохранены.","BR Tun",MessageBoxButtons.YesNo,MessageBoxIcon.Question)!=DialogResult.Yes)return;
  try{
   foreach(var folder in new[]{Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),Environment.GetFolderPath(Environment.SpecialFolder.Programs)}){var path=Path.Combine(folder,"BR Tun.lnk");if(File.Exists(path)){Type type=Type.GetTypeFromProgID("WScript.Shell");dynamic shell=Activator.CreateInstance(type);dynamic shortcut=shell.CreateShortcut(path);if(string.Equals((string)shortcut.TargetPath,Path.Combine(Root,"BR Tun.exe"),StringComparison.OrdinalIgnoreCase))File.Delete(path);}}
   using(var key=Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Uninstall\BRTun")){if(key!=null&&string.Equals(key.GetValue("InstallLocation")as string,Root,StringComparison.OrdinalIgnoreCase))Registry.CurrentUser.DeleteSubKeyTree(@"Software\Microsoft\Windows\CurrentVersion\Uninstall\BRTun",false);}
   string helper=Path.Combine(Path.GetTempPath(),"BRTun-Uninstall-"+Guid.NewGuid()+".exe");File.Copy(Application.ExecutablePath,helper);Process.Start(new ProcessStartInfo(helper,"--cleanup"){UseShellExecute=false,CreateNoWindow=true});
  }catch(Exception e){MessageBox.Show(e.Message,"Удаление BR Tun");}
 }
}
