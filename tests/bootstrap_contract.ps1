# Exercise both consumer bootstraps (kit.ps1, fetch_kit.sh) against an isolated cache.
# -Bash: the bash that runs fetch_kit.sh (on Windows, Git Bash, not WSL).
param([string]$Bash = "bash")
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "../bootstrap/kit.ps1")
$tempRoot = (Get-Item -LiteralPath ([IO.Path]::GetTempPath())).FullName.TrimEnd('\', '/')
$repo = Join-Path $tempRoot ("wowtestkit-cache-" + [guid]::NewGuid())
$tests = New-Item -ItemType Directory -Path (Join-Path $repo "tests")
$pin = Join-Path $tests.FullName "kit.pin"
$oldLocal = $env:LOCALAPPDATA
$oldKit = $env:WOWTESTKIT
$oldProtocol = $env:GIT_ALLOW_PROTOCOL
$fetchKit = (Join-Path $PSScriptRoot "../bootstrap/fetch_kit.sh").Replace('\', '/')
$fetches = 0
# fetch_kit.sh on the current tests/kit.pin, into a fresh destination. The
# fetch itself is refused offline (GIT_ALLOW_PROTOCOL), after the pin is read.
function Invoke-FetchKit {
    $script:fetches++
    $dest = (Join-Path $repo "fetch-$script:fetches").Replace('\', '/')
    Push-Location $repo
    try { $out = & $Bash $fetchKit $dest 2>&1; $code = $LASTEXITCODE } finally { Pop-Location }
    [pscustomobject]@{ Code = $code; Output = ($out -join "`n") }
}
try {
    $env:LOCALAPPDATA = $repo
    $env:GIT_ALLOW_PROTOCOL = 'file'
    $cache = New-Item -ItemType Directory -Path (Join-Path $repo "WowTestKit/bad-pin")
    $sentinel = Join-Path $cache.FullName "keep.txt"
    Set-Content -LiteralPath $sentinel -Value 'keep'
    # Each case is the pin's sha= line(s). The last one counts, in both
    # bootstraps: a valid sha= followed by a malformed one is refused.
    $valid = 'a' * 40
    $cases = 'sha=bad-pin', "sha=$('g' * 40)", "sha=$('a' * 41)", "sha=$('A' * 40)",
        "sha=$valid extra", "sha=$valid`nsha=$valid extra"
    foreach ($case in $cases) {
        $sha = $case
        Set-Content -LiteralPath $pin -Value (@($case -split "`n") + 'build=70532')
        try {
            Get-WowTestKit -RepoRoot $repo
            throw "Bootstrap accepted an invalid pin"
        } catch {
            if (!$_.Exception.Message.Contains('40-hex sha')) { throw }
        }
        if ((Get-Content -LiteralPath $sentinel) -ne 'keep') { throw "Cache sentinel changed" }
        $r = Invoke-FetchKit
        if ($r.Code -ne 1 -or !$r.Output.Contains('no 40-hex sha=')) {
            throw "fetch_kit.sh accepted the pin sha=$sha (exit $($r.Code)): $($r.Output)"
        }
    }
    $checkout = Join-Path $repo 'checkout'
    git init --quiet $checkout
    if ($LASTEXITCODE) { throw "Cannot initialize fixture" }
    git -C $checkout -c user.name=Fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false commit --quiet --allow-empty -m fixture
    if ($LASTEXITCODE) { throw "Cannot commit fixture" }
    $sha = git -C $checkout rev-parse HEAD
    $expected = Join-Path $cache.Parent.FullName $sha
    if ((Resolve-Path -LiteralPath $checkout).Path -ne $checkout -or
        [IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($expected)) -ne $cache.Parent.FullName) {
        throw "Invalid fixture path"
    }
    Move-Item -LiteralPath $checkout -Destination $expected
    Set-Content -LiteralPath $pin -Value "sha=$sha # pinned kit", 'build=70532'
    if ((Get-WowTestKit -RepoRoot $repo) -ne $expected) { throw "Valid cached checkout was not reused" }
    # fetch_kit.sh takes the same pin (the comment dropped) and goes on to fetch it.
    $r = Invoke-FetchKit
    if ($r.Code -eq 0 -or $r.Output.Contains('no 40-hex sha=')) {
        throw "fetch_kit.sh did not take the valid pin with a comment (exit $($r.Code)): $($r.Output)"
    }

    # Filling the cache: one process at a time per sha, under <sha>.lock (#138).
    $cacheRoot = $cache.Parent.FullName
    $commitFixture = {
        param($name)
        $d = Join-Path $repo $name
        git init --quiet $d
        Set-Content -LiteralPath (Join-Path $d "kit.txt") -Value $name
        git -C $d add -A
        git -C $d -c user.name=Fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false commit --quiet -m $name
        if ($LASTEXITCODE) { throw "Cannot commit fixture $name" }
        @{ Dir = $d; Sha = (git -C $d rev-parse HEAD) }
    }
    # Get-WowTestKit in a process of its own, its output in a file.
    $started = 0
    $startBootstrap = {
        $script:started++
        $out = Join-Path $repo "bootstrap-$script:started.out"
        $cmd = ". '$(Join-Path $PSScriptRoot "../bootstrap/kit.ps1")'; try { Get-WowTestKit -RepoRoot '$repo' | Out-Null; exit 0 } catch { Write-Host ""FAILED: `$_""; exit 1 }"
        $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
        $p = Start-Process -FilePath (Get-Process -Id $PID).Path -NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError "$out.err" `
            -ArgumentList '-NoProfile', '-EncodedCommand', $encoded
        $null = $p.Handle   # keeps the exit code readable
        @{ Process = $p; Out = $out }
    }
    $finish = {
        param($b, $what)
        if (-not $b.Process.WaitForExit(120000)) { $b.Process.Kill(); throw "${what}: Get-WowTestKit didn't finish" }
        $text = (@(Get-Content -LiteralPath $b.Out, "$($b.Out).err" -ErrorAction SilentlyContinue) -join "`n")
        if ($b.Process.ExitCode -ne 0) { throw "${what}: Get-WowTestKit exit $($b.Process.ExitCode): $text" }
        $text
    }

    # A: another process holds the lock (as when it fills the folder). Get-WowTestKit
    # waits, and once the folder is filled and the lock let go, takes it as it
    # is: no fetch (none could succeed here), nothing replaced.
    $late = & $commitFixture "late"
    Set-Content -LiteralPath $pin -Value "sha=$($late.Sha)", 'build=70532'
    $held = [IO.File]::Open((Join-Path $cacheRoot "$($late.Sha).lock"), [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    try {
        $b = & $startBootstrap
        $until = [DateTime]::UtcNow.AddSeconds(60)
        while (-not ((Get-Content -LiteralPath $b.Out -Raw -ErrorAction SilentlyContinue) -match 'waiting for another process filling')) {
            if ($b.Process.HasExited -or [DateTime]::UtcNow -gt $until) {
                throw "Get-WowTestKit didn't wait for the held lock: $(Get-Content -LiteralPath $b.Out, "$($b.Out).err" -Raw -ErrorAction SilentlyContinue)"
            }
            Start-Sleep -Milliseconds 100
        }
        Set-Content -LiteralPath (Join-Path $late.Dir "filled-by-the-holder.txt") -Value "keep"
        Move-Item -LiteralPath $late.Dir -Destination (Join-Path $cacheRoot $late.Sha)
    } finally { $held.Dispose() }
    & $finish $b "A held lock" | Out-Null
    if (-not (Test-Path -LiteralPath (Join-Path $cacheRoot "$($late.Sha)/filled-by-the-holder.txt"))) {
        throw "Get-WowTestKit replaced the folder the lock's holder filled"
    }

    # B: three processes fetch one uncached sha at once (from a local remote
    # standing in for GitHub): each gets the kit, none breaks another's fetch.
    $remote = & $commitFixture "remote"
    $saveConfig = @{}
    foreach ($k in 'GIT_CONFIG_COUNT', 'GIT_CONFIG_KEY_0', 'GIT_CONFIG_VALUE_0') { $saveConfig[$k] = [Environment]::GetEnvironmentVariable($k) }
    $env:GIT_CONFIG_COUNT = '1'
    $env:GIT_CONFIG_KEY_0 = "url.file:///$($remote.Dir.Replace('\', '/').TrimStart('/')).insteadOf"
    $env:GIT_CONFIG_VALUE_0 = 'https://github.com/Spotnick2/WowTestKit.git'
    try {
        Set-Content -LiteralPath $pin -Value "sha=$($remote.Sha)", 'build=70532'
        $all = @(1..3 | ForEach-Object { & $startBootstrap })
        foreach ($b in $all) { & $finish $b "B concurrent fills" | Out-Null }
    } finally { foreach ($k in $saveConfig.Keys) { [Environment]::SetEnvironmentVariable($k, $saveConfig[$k]) } }
    $filled = Join-Path $cacheRoot $remote.Sha
    if ((git -C $filled rev-parse HEAD) -ne $remote.Sha -or (Get-Content -LiteralPath (Join-Path $filled "kit.txt")) -ne "remote") {
        throw "The concurrent fills left $filled broken"
    }
    Write-Host "Both bootstraps refused the malformed pins and took the valid one; the cache was preserved."
    Write-Host "Get-WowTestKit waited for a held cache lock and kept what its holder filled; three concurrent fills of one sha all succeeded."
} finally {
    $env:LOCALAPPDATA = $oldLocal
    $env:WOWTESTKIT = $oldKit
    $env:GIT_ALLOW_PROTOCOL = $oldProtocol
    $resolved = (Resolve-Path -LiteralPath $repo).Path
    if ($resolved -eq $repo -and [IO.Path]::GetDirectoryName($resolved) -eq $tempRoot) {
        Remove-Item -LiteralPath $resolved -Force -Recurse
    }
}
exit 0
