$ErrorActionPreference = 'Stop'
$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$fixtureRoot = Join-Path (Join-Path $projectRoot 'builds') ('darkestcards-ux-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $fixtureRoot, (Join-Path $fixtureRoot 'test-user'), (Join-Path $fixtureRoot '.godot') -Force | Out-Null
# Copies also work on restricted hosts where directory junctions are unavailable.
foreach ($directory in @('scripts', 'scenes', 'data', 'tests', 'localization', 'assets', 'fonts', 'fx', 'addons')) {
    Copy-Item -LiteralPath (Join-Path $projectRoot $directory) -Destination (Join-Path $fixtureRoot $directory) -Recurse
}
Copy-Item -LiteralPath (Join-Path $projectRoot '.godot/imported') -Destination (Join-Path $fixtureRoot '.godot/imported') -Recurse
foreach ($file in @('global_script_class_cache.cfg', 'uid_cache.bin', 'extension_list.cfg')) {
    Copy-Item -LiteralPath (Join-Path $projectRoot ".godot/$file") -Destination (Join-Path $fixtureRoot ".godot/$file")
}
Get-ChildItem -LiteralPath (Join-Path $fixtureRoot 'scripts'), (Join-Path $fixtureRoot 'scenes') -Filter '*.gd' -Recurse | ForEach-Object {
    $source = [System.IO.File]::ReadAllText($_.FullName)
    [System.IO.File]::WriteAllText($_.FullName, $source.Replace('user://', 'res://test-user/'))
}
$project = [System.IO.File]::ReadAllText((Join-Path $projectRoot 'project.godot'))
$project = $project.Replace('initialization/processes/initialize_on_startup=true', 'initialization/processes/initialize_on_startup=false')
$project = $project.Replace('*res://scripts/autoload/NetworkManager.gd', '*res://tests/match_features_network.gd')
$project = $project.Replace('window/size/mode=3', "window/size/mode=0`nwindow/size/viewport_width=1280`nwindow/size/viewport_height=720")
[System.IO.File]::WriteAllText((Join-Path $fixtureRoot 'project.godot'), $project)
$mainPath = Join-Path $fixtureRoot 'scenes/main/Main.tscn'
$main = [System.IO.File]::ReadAllText($mainPath).Replace('script = ExtResource("1_main")', "script = ExtResource(`"1_main`")`ngreeting_enabled = false")
[System.IO.File]::WriteAllText($mainPath, $main)
Copy-Item -LiteralPath (Join-Path $projectRoot 'default_bus_layout.tres') -Destination $fixtureRoot
Write-Output $fixtureRoot
