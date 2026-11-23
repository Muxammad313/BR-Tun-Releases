using System;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Windows.Forms;
using System.Threading.Tasks;
using System.Diagnostics;
using Microsoft.Win32;
class Installer {
 const string Version="0.7.3";
 static string Root=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Programs","BR Tun",Version);
 static void Extract(){
  Directory.CreateDirectory(Root);
  using(var resource=Assembly.GetExecutingAssembly().GetManifestResourceStream("Client.zip"))using(var zip=new ZipArchive(resource,ZipArchiveMode.Read)){
   foreach(var entry in zip.Entries){var name=entry.FullName;int slash=name.IndexOf('/');if(slash<0)continue;name=name.Substring(slash+1);if(name.Length==0)continue;
    string target=Path.GetFullPath(Path.Combine(Root,name.Replace('/',Path.DirectorySeparatorChar)));
    if(!target.StartsWith(Path.GetFullPath(Root)+Path.DirectorySeparatorChar,StringComparison.OrdinalIgnoreCase))throw new InvalidDataException("Недопустимый путь архива");
    if(entry.Name.Length==0){Directory.CreateDirectory(target);continue;}Directory.CreateDirectory(Path.GetDirectoryName(target));using(var input=entry.Open())using(var output=File.Create(target))input.CopyTo(output);
   }
  }
  using(var input=Assembly.GetExecutingAssembly().GetManifestResourceStream("Uninstall.exe"))using(var output=File.Create(Path.Combine(Root,"Uninstall.exe")))input.CopyTo(output);
  File.WriteAllText(Path.Combine(Root,"install.marker"),"BR-TUN-INSTALL-"+Version);
  string exe=Path.Combine(Root,"BR Tun.exe");
  foreach(var folder in new[]{Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),Environment.GetFolderPath(Environment.SpecialFolder.Programs)}){
   Directory.CreateDirectory(folder);Type type=Type.GetTypeFromProgID("WScript.Shell");dynamic shell=Activator.CreateInstance(type);dynamic shortcut=shell.CreateShortcut(Path.Combine(folder,"BR Tun.lnk"));shortcut.TargetPath=exe;shortcut.WorkingDirectory=Root;shortcut.IconLocation=exe+",0";shortcut.Save();
  }
  using(var key=Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\CurrentVersion\Uninstall\BRTun")){key.SetValue("DisplayName","BR Tun");key.SetValue("DisplayVersion",Version);key.SetValue("Publisher","BroVPN");key.SetValue("InstallLocation",Root);key.SetValue("DisplayIcon",exe);key.SetValue("UninstallString","\""+Path.Combine(Root,"Uninstall.exe")+"\"");key.SetValue("NoModify",1);key.SetValue("NoRepair",1);}
 }
 [STAThread] static void Main(string[] args){
  if(args.Length==1&&args[0]=="--verify-only"){try{bool client=false,python=false;using(var stream=Assembly.GetExecutingAssembly().GetManifestResourceStream("Client.zip"))using(var zip=new ZipArchive(stream,ZipArchiveMode.Read)){foreach(var e in zip.Entries){client|=e.FullName.EndsWith("/BR Tun.exe");python|=e.FullName.EndsWith("/runtime/python313.dll");using(var input=e.Open()){var buffer=new byte[65536];while(input.Read(buffer,0,buffer.Length)>0){}}}}Environment.Exit(client&&python?0:2);}catch{Environment.Exit(3);}return;}
  Application.EnableVisualStyles();var form=new Form{Text="Установка BR Tun",Width=570,Height=360,StartPosition=FormStartPosition.CenterScreen,FormBorderStyle=FormBorderStyle.FixedDialog,MaximizeBox=false};
  form.Controls.Add(new Label{Text="BR Tun  "+Version,Left=30,Top=25,Width=490,Height=40,Font=new System.Drawing.Font("Segoe UI",21)});
  form.Controls.Add(new Label{Text="Установим приложение для текущего пользователя.\nСоздадим ярлыки на рабочем столе и в меню «Пуск».\nПодписки и настройки хранятся отдельно.",Left=32,Top=85,Width=490,Height=70});
  form.Controls.Add(new Label{Text=Root,Left=32,Top=162,Width=490,Height=38});
  var open=new CheckBox{Text="Открыть BR Tun после установки",Left=32,Top=204,Width=440,Checked=true};form.Controls.Add(open);
  var status=new Label{Left=32,Top=240,Width=490,Height=30};form.Controls.Add(status);
  var button=new Button{Text="Установить",Left=340,Top=275,Width=180,Height=34};form.Controls.Add(button);
  bool installed=false;
  button.Click+=async(_,__)=>{if(installed){form.Close();return;}button.Enabled=false;status.Text="Распаковываю приложение…";try{await Task.Run(()=>Extract());status.Text="Готово. BR Tun установлен.";button.Text="Закрыть";button.Enabled=true;installed=true;if(open.Checked)Process.Start(new ProcessStartInfo(Path.Combine(Root,"BR Tun.exe")){WorkingDirectory=Root,UseShellExecute=true});}catch(Exception e){status.Text="Не удалось установить. Закрой BR Tun и повтори.";MessageBox.Show(form,e.Message,"Установка BR Tun");button.Enabled=true;}};
  Application.Run(form);
 }
}
