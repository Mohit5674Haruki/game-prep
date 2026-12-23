# Game Prep

Game Prep shows which optional Windows apps are using memory and lets you close selected apps before a game. It runs without administrator privileges on 64-bit Windows with Windows PowerShell 5.1 and .NET Framework 4.x. The executable includes the script and uses Windows components already on the machine.

1. Open `Game Prep.exe` and review **Before gaming**. Everything starts unchecked.
2. Check apps you can spare, then choose **Close checked apps**. A tray app may need to be quit from its own menu. **End checked tasks** asks for confirmation and is available for a limited set of optional apps.
3. Review **Startup guide** for suggestions based on entries detected on your PC. Use Windows Startup Apps to make any changes yourself.
4. Use **Process watch** to sample new processes during a game. Select **Copy list** to save the results elsewhere. The watch samples every three seconds, so it can miss a short-lived process.

Game Prep targets a fixed list of optional app executables in recognized installation locations. Windows services, drivers, and security settings are outside its scope. The RAM next to each app is its approximate working set, which can include shared memory. The available RAM reading reflects the whole PC.

To build from source, run `powershell.exe -NoProfile -File Build.ps1` from this folder. The build writes `dist\Game Prep.exe` and runs its self-test. The binary is unsigned.
