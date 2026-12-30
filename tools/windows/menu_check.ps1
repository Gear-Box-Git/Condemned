# Plays the exported exe on Windows the way a person does: real key presses from the title to
# a race, a picture of the screen at each step, then a second start that must find the save.
# Usage: tools/windows/menu_check.ps1 EXE DIR
param([string]$exe, [string]$dir)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace Win -Name Keys -MemberDefinition @'
[DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, System.UIntPtr extra);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(System.IntPtr window);
'@
New-Item -ItemType Directory -Force $dir | Out-Null
$save = Join-Path $env:APPDATA "Godot\app_userdata"

function Start-Game([string]$log) {
	$options = "--rendering-driver", "d3d12", "--audio-driver", "Dummy", "--resolution", "640x360", "--log-file", "$dir\$log"
	$game = Start-Process $exe -ArgumentList $options -PassThru
	Start-Sleep 15
	Assert-Alive $game
	[Win.Keys]::SetForegroundWindow($game.MainWindowHandle) | Out-Null
	return $game
}

function Assert-Alive($game) {
	$game.Refresh()
	if ($game.HasExited) { throw "The game stopped with code $($game.ExitCode)" }
}

function Save-Screen([string]$name) {
	$size = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
	$picture = New-Object System.Drawing.Bitmap $size.Width, $size.Height
	$canvas = [System.Drawing.Graphics]::FromImage($picture)
	$canvas.CopyFromScreen(0, 0, 0, 0, $picture.Size)
	$picture.Save("$dir\$name.png")
	$canvas.Dispose()
	$picture.Dispose()
}

function Send-Space {
	[Win.Keys]::keybd_event(0x20, 0x39, 0, [UIntPtr]::Zero)
	Start-Sleep -Milliseconds 600
	[Win.Keys]::keybd_event(0x20, 0x39, 2, [UIntPtr]::Zero)
	Start-Sleep 4
}

if (Get-ChildItem $save -Recurse -Filter "save.json*" -ErrorAction SilentlyContinue) {
	throw "There is a save under $save already. Run this on a machine nobody plays on."
}
# A player of the first test builds has a save under the working title. It must carry over.
$old = Join-Path $save "Condemned (working title)"
New-Item -ItemType Directory -Force $old | Out-Null
$before = '{"version": 1, "settings": {"music": 0.35}, "medals": {"old_town": {"medal": 3, "best": 41.5}}, "setup": {"map": "top_deck"}}'
Set-Content "$old\save.json" $before -NoNewline

$game = Start-Game "menus.log"
Save-Screen "1_title"
foreach ($page in "2_modes", "3_players", "4_ready", "5_maps") {
	Send-Space
	Assert-Alive $game
	Save-Screen $page
}
Send-Space
Start-Sleep 20
Assert-Alive $game
Save-Screen "6_race"
Stop-Process $game
$game.WaitForExit()

if ((Get-Content "$old\save.json" -Raw) -ne $before) { throw "The old save was changed" }
$found = @(Get-ChildItem $save -Recurse -Filter save.json | Where-Object { $_.DirectoryName -ne $old })
if ($found.Count -ne 1) { throw "Expected one new save.json under $save, found $($found.Count)" }
$text = Get-Content $found[0].FullName -Raw
Write-Output $found[0].FullName $text
$now = $text | ConvertFrom-Json
if ($now.medals.old_town.medal -ne 3 -or $now.settings.music -ne 0.35) { throw "The old save did not carry over" }
if (-not $now.setup.car) { throw "The save does not remember the match setup" }

$game = Start-Game "second_start.log"
Save-Screen "7_second_start"
Stop-Process $game
if (Select-String -Path "$dir\*.log" -Pattern "SCRIPT ERROR|Failed loading|is damaged|Cannot write") { throw "The game logged an error" }
