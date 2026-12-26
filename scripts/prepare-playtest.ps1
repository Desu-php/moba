param([ValidateSet('Hero', 'OrangeNinja', 'Neji', 'Guy', 'Kakashi', 'Nagato', 'Madara', 'Obito')][string]$ProfileName = 'Hero')

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$release = Get-Item -LiteralPath (Join-Path $root 'releases/Naruto-Legend.rbxlx')
$build = New-Item -ItemType Directory -Force -Path (Join-Path $root 'build')
$output = Join-Path $build.FullName "Naruto-Legend-$ProfileName.rbxlx"
$setup = Get-Item -LiteralPath (Join-Path $PSScriptRoot 'solo-playtest.server.luau')
$inputs = $release, $setup, (Get-Item -LiteralPath $PSCommandPath)
if (Test-Path -LiteralPath $output) {
    $built = (Get-Item -LiteralPath $output).LastWriteTimeUtc
    if (-not ($inputs | Where-Object { $_.LastWriteTimeUtc -gt $built })) { return }
}

$place = New-Object System.Xml.XmlDocument
$place.Load($release.FullName)
$server = $place.SelectSingleNode("/roblox/Item[@class='ServerScriptService']")
if (-not $server) { throw 'Playtest release has no ServerScriptService' }
$scriptNode = $place.CreateElement('Item')
$scriptNode.SetAttribute('class', 'Script')
$scriptNode.SetAttribute('referent', ('RBX' + [Guid]::NewGuid().ToString('N')))
$props = $scriptNode.AppendChild($place.CreateElement('Properties'))
$name = $props.AppendChild($place.CreateElement('string'))
$name.SetAttribute('name', 'Name')
$name.InnerText = $ProfileName + 'SoloPlaytestSetup'
$source = $props.AppendChild($place.CreateElement('ProtectedString'))
$source.SetAttribute('name', 'Source')
$source.InnerText = [IO.File]::ReadAllText($setup.FullName)
if ($ProfileName -ne 'Hero') {
    $choice = $scriptNode.AppendChild($place.CreateElement('Item'))
    $choice.SetAttribute('class', 'StringValue')
    $choice.SetAttribute('referent', ('RBX' + [Guid]::NewGuid().ToString('N')))
    $choice.InnerXml = '<Properties><string name="Name">HeroId</string><string name="Value"/></Properties>'
    $choice.SelectSingleNode("Properties/string[@name='Value']").InnerText = $ProfileName
}
[void]$server.AppendChild($scriptNode)

$temp = Join-Path $build.FullName ([IO.Path]::GetRandomFileName())
try {
    $settings = New-Object System.Xml.XmlWriterSettings
    $settings.Encoding = New-Object System.Text.UTF8Encoding($false)
    $settings.OmitXmlDeclaration = $true
    $writer = [Xml.XmlWriter]::Create($temp, $settings)
    try { $place.Save($writer) } finally { $writer.Dispose() }
    if ([IO.File]::Exists($output)) {
        [IO.File]::Replace($temp, $output, [NullString]::Value)
    } else {
        [IO.File]::Move($temp, $output)
    }
} finally {
    if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
}
