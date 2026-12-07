param([string]$AssetEditor, [string]$Geometry)
$ErrorActionPreference = 'Stop'
$env:Path = "$AssetEditor;$env:Path"
Set-Location -LiteralPath $AssetEditor
foreach ($assembly in 'Firaxis.CivTech.dll','Firaxis.Granny.dll','Firaxis.Granny.Impl.dll') {
    [void][Reflection.Assembly]::LoadFrom((Join-Path $AssetEditor $assembly))
}
$service = [Lazy[Firaxis.CivTech.ICivTechService]]::new([Func[Firaxis.CivTech.ICivTechService]]{return $null})
[Firaxis.CivTech.CivTechRegistry].GetField('s_civTechService','NonPublic,Static').SetValue($null,$service)
$registry = [Lazy[Firaxis.CivTech.IArtDefRegistry]]::new([Func[Firaxis.CivTech.IArtDefRegistry]]{return $null})
[Firaxis.CivTech.CivTechRegistry].GetField('s_artDefRegistry','NonPublic,Static').SetValue($null,$registry)
$reader = New-Object Firaxis.Granny.GrannyContext
$file = $reader.LoadGrannyFile($Geometry)
if ($file.Meshes.Count -ne 1 -or $file.Models.Count -ne 1) { throw "Expected a single landmark mesh in $Geometry" }
$mesh = $file.Meshes[0]
$groups = @(foreach ($group in $mesh.TriangleMaterialGroups) {
    @{material=$mesh.MaterialBindings[$group.MaterialIndex].Name; first=$group.TriFirst; count=$group.TriCount}
})
@{name=$mesh.Name; vertices=$mesh.VertexCount; indices=$mesh.IndexCount; groups=$groups} | ConvertTo-Json -Depth 4 -Compress
