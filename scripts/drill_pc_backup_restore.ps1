#Requires -Version 7.0
param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[0-9a-f]{64}$')][string]$SnapshotId,
    [Parameter(Mandatory = $true)][ValidatePattern('^buy_modern_[0-9]{8}-[0-9]{6}\.dump$')][string]$BackupName,
    [string]$BackupRoot = 'C:/Users/Egor/Projects/BuyModern-backups',
    [string]$ResticExe = 'restic.exe',
    [string]$DockerExe = 'docker.exe'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/pull_staging_backup.ps1" -ResticExe $ResticExe -BackupRoot $BackupRoot

function Invoke-DrillDocker {
    param([string[]]$Arguments)
    $output = @(& $DockerExe @Arguments 2>$null)
    if ($LASTEXITCODE -ne 0) { throw 'A Docker operation failed; inspect Docker Desktop status.' }
    $output
}

$image = 'postgres:16@sha256:71e27bf60b70bded003791b5573f8b808365613f341df20ffcf0c1ed7bc13ddf'
$repository = Join-Path $BackupRoot 'repository'
$temporaryRoot = Join-Path $BackupRoot '.drill'
$temporaryDirectory = $null
$containerId = $null
$password = $null
$ownedFiles = [Collections.Generic.List[string]]::new()
$lock = $null
try {
    if (-not $IsWindows) { throw 'The PC restore drill requires Windows and PowerShell 7.' }
    if (-not [IO.Path]::IsPathFullyQualified($BackupRoot)) { throw 'BackupRoot must be an absolute local directory.' }
    Assert-NoReparseAncestors $BackupRoot
    Assert-NoReparseAncestors $repository
    Assert-NoReparseAncestors $temporaryRoot
    if (-not (Test-Path -LiteralPath (Join-Path $repository 'config') -PathType Leaf)) {
        throw 'The initialized Restic repository was not found.'
    }
    $restic = @(Get-Command -Name $ResticExe -CommandType Application -ErrorAction Stop)
    $docker = @(Get-Command -Name $DockerExe -CommandType Application -ErrorAction Stop)
    if ($restic.Count -ne 1 -or $docker.Count -ne 1) { throw 'Expected one Restic and one Docker executable.' }
    $ResticExe = $restic[0].Source
    $DockerExe = $docker[0].Source
    [void](Invoke-DrillDocker @('version', '--format', '{{.Server.Version}}'))

    $lockPath = Join-Path $BackupRoot '.pull.lock'
    Assert-NoReparseAncestors $lockPath
    try {
        $lock = [IO.File]::Open($lockPath, [IO.FileMode]::OpenOrCreate,
            [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    }
    catch { throw 'A backup pull or another restore drill is running.' }
    Set-PrivateBackupDirectory $temporaryRoot
    $temporaryDirectory = Join-Path $temporaryRoot ([Guid]::NewGuid().ToString('N'))
    Set-PrivateBackupDirectory $temporaryDirectory
    $sidecarPath = Join-Path $temporaryDirectory "$BackupName.sha256"
    $dumpPath = Join-Path $temporaryDirectory $BackupName
    $ownedFiles.Add($sidecarPath)
    $ownedFiles.Add($dumpPath)
    $password = Read-Host 'Restic recovery password' -AsSecureString
    if ($null -eq $password -or $password.Length -eq 0) { throw 'A nonempty Restic password is required.' }
    $resticBase = @('--repo', $repository, '--no-cache')
    Invoke-BackupChildProcess $ResticExe ($resticBase + @('dump', $SnapshotId, "$BackupName.sha256")) `
        $temporaryDirectory $sidecarPath 256 $password
    $expectedHash = Get-ExpectedBackupHash (Read-BoundedUtf8 $sidecarPath 256) $BackupName
    Invoke-BackupChildProcess $ResticExe ($resticBase + @('dump', $SnapshotId, $BackupName)) `
        $temporaryDirectory $dumpPath 10737418240 $password
    if ((Get-Item -LiteralPath $dumpPath).Length -eq 0) { throw 'The restored dump is empty.' }
    $actualHash = (Get-FileHash -LiteralPath $dumpPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualHash -cne $expectedHash) { throw 'The restored dump failed SHA-256 verification.' }

    $suffix = [Guid]::NewGuid().ToString('N')
    $project = "buy-pc-drill-$suffix"
    $containerName = "buy-modern-pc-drill-$suffix"
    $database = 'drill_db'
    $databasePassword = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(24))
    $containerId = @(Invoke-DrillDocker @('run', '-d', '--rm', '--pull', 'never',
        '--name', $containerName, '--network', 'none', '--memory', '384m', '--cpus', '1',
        '--pids-limit', '100', '--label', "com.docker.compose.project=$project",
        '--label', 'com.docker.compose.service=postgres',
        '--tmpfs', '/var/lib/postgresql/data:rw,nosuid,size=256m',
        '-e', 'POSTGRES_USER=drill', '-e', "POSTGRES_DB=$database",
        '-e', "POSTGRES_PASSWORD=$databasePassword", $image)) | Select-Object -Last 1
    if ($containerId -cnotmatch '^[0-9a-f]{64}$') { throw 'Docker did not return a new container identifier.' }
    $ready = $false
    for ($attempt = 0; $attempt -lt 30; $attempt++) {
        Start-Sleep -Seconds 1
        & $DockerExe exec $containerId pg_isready -U drill -d $database 1>$null 2>$null
        if ($LASTEXITCODE -eq 0) { $ready = $true; break }
    }
    if (-not $ready) { throw 'The isolated PostgreSQL container did not become ready.' }
    & "$PSScriptRoot/restore_postgres.ps1" -BackupFile $dumpPath -ComposeProject $project `
        -ExpectedDatabase $database -ConfirmRestore "$project/$database" 1>$null
    if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) { throw 'PostgreSQL restore failed.' }
    $query = @'
SELECT (SELECT version_num FROM alembic_version),
       (SELECT count(*) FROM users),
       (SELECT count(*) FROM products),
       (SELECT count(*) FROM documents),
       (SELECT count(*) FROM payments),
       (SELECT count(*) FROM stock_balances),
       (SELECT count(*) FROM cash_operations);
'@
    $result = @(Invoke-DrillDocker @('exec', $containerId, 'psql', '-X', '-v', 'ON_ERROR_STOP=1',
        '-U', 'drill', '-d', $database, '-At', '-F', '|', '-c', $query)) | Select-Object -Last 1
    $values = $result.Split('|')
    if ($values.Count -ne 7 -or $values[0] -cne '0018_reconcile_model_schema') {
        throw 'The restored database failed revision/count verification.'
    }
    [pscustomobject]@{
        status = 'success'
        snapshot = $SnapshotId
        backup = $BackupName
        sha256_verified = $true
        database_restored = $true
        schema_revision = $values[0]
        users = [int]$values[1]
        products = [int]$values[2]
        documents = [int]$values[3]
        payments = [int]$values[4]
        stock_balances = [int]$values[5]
        cash_operations = [int]$values[6]
    } | ConvertTo-Json -Compress
}
catch {
    [pscustomobject]@{ status = 'error'; message = $_.Exception.Message } | ConvertTo-Json -Compress
    exit 1
}
finally {
    if ($containerId -and $containerId -cmatch '^[0-9a-f]{64}$') {
        & $DockerExe stop $containerId 1>$null 2>$null
        if ($LASTEXITCODE -ne 0) { Write-Warning 'Could not stop the isolated drill container; inspect Docker.' }
    }
    if ($temporaryDirectory) {
        try {
            if (-not [StringComparer]::OrdinalIgnoreCase.Equals(
                [IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($temporaryDirectory)),
                [IO.Path]::GetFullPath($temporaryRoot))) {
                throw 'Temporary directory ownership validation failed.'
            }
            Assert-NoReparseAncestors $temporaryDirectory
            foreach ($path in $ownedFiles) {
                if (Test-Path -LiteralPath $path) {
                    Assert-NoReparseAncestors $path
                    [IO.File]::Delete($path)
                }
            }
            [IO.Directory]::Delete($temporaryDirectory, $false)
        }
        catch { Write-Warning 'Could not remove the drill plaintext; inspect the private .drill directory.' }
    }
    if ($null -ne $password) { $password.Dispose() }
    if ($null -ne $lock) { $lock.Dispose() }
}
