<#
    deploy-probe.ps1 - Deploy WowTestKitProbe, a ForeverProbe module (/fp tk),
    for the in-game measurements behind the core's models.

    It hands the work to ForeverProbe's own deploy (..\ForeverProbe, or
    $env:FOREVERPROBE) with -Module: the host first, then this module, after
    checking it (its TOC depends on ForeverProbe, its listed files exist,
    luac -p passes). A refusal copies nothing, the host included. The copy's
    TOC is stamped with the commit (## X-FP-Commit), the module's globals are
    linted (warnings only), and a file the module no longer lists is removed.

    In game, /reload loads it, a brand-new addon folder included
    (PORTING-TBC-TO-FOREVER.md, section 5).

        pwsh tools/deploy-probe.ps1
        pwsh tools/deploy-probe.ps1 -AddOnsPath "D:\...\_forever_\Interface\AddOns"
#>

param(
    [string]$AddOnsPath = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns",
    [string]$Lua = "C:\Program Files (x86)\Lua\5.1\lua.exe"
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$ForeverProbe = if ($env:FOREVERPROBE) { $env:FOREVERPROBE } else { Join-Path (Split-Path -Parent $RepoRoot) "ForeverProbe" }

if (-not (Test-Path -LiteralPath $AddOnsPath)) { Write-Error "AddOns path not found: $AddOnsPath"; exit 1 }
$AddOnsPath = (Resolve-Path -LiteralPath $AddOnsPath).ProviderPath

$hostDeploy = Join-Path $ForeverProbe "Tools\deploy.ps1"
if (-not (Test-Path -LiteralPath $hostDeploy)) {
    Write-Error "ForeverProbe checkout not found at $ForeverProbe (or set `$env:FOREVERPROBE)"; exit 1
}
# A checkout from before ForeverProbe#47 has no -Module: PowerShell would put
# the argument in $args, deploy only the host and exit 0 (#131's review).
if (-not (Get-Command -Name $hostDeploy).Parameters.ContainsKey("Module")) {
    Write-Error "ForeverProbe at $ForeverProbe has no deploy.ps1 -Module (ForeverProbe#47): update that checkout"; exit 1
}
# ForeverProbe runs luac from the folder it deploys, so a relative -Lua is
# resolved here, against the caller's folder (#131's review).
$Lua = [IO.Path]::GetFullPath($Lua, (Get-Location).ProviderPath)
& pwsh -NoProfile -File $hostDeploy -AddOnsPath $AddOnsPath -Module (Join-Path $RepoRoot "tools\WowTestKitProbe") -Lua $Lua
if ($LASTEXITCODE -ne 0) { Write-Error "probe deploy refused"; exit 1 }
Write-Host "In game: /reload, then /fp steps tk reparent." -ForegroundColor Green
