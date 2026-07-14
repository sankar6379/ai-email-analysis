$ErrorActionPreference = "Stop"

$railway = Join-Path $env:APPDATA "npm\railway.cmd"
$projectRoot = $PSScriptRoot
$appService = "inboxpilot-app"
$mysqlService = "MySQL"
$googleClientId = $env:GOOGLE_CLIENT_ID

if ([string]::IsNullOrWhiteSpace($googleClientId)) {
    $googleClientId = Read-Host "Google Client ID"
}

if ([string]::IsNullOrWhiteSpace($googleClientId)) {
    throw "The Google Client ID cannot be empty."
}

if (-not (Test-Path -LiteralPath $railway)) {
    throw "Railway CLI was not found at $railway"
}

Set-Location -LiteralPath $projectRoot

Write-Host "Checking Railway sign-in..." -ForegroundColor Cyan
& $railway whoami
if ($LASTEXITCODE -ne 0) {
    throw "Railway is not signed in. Run: & `"$railway`" login"
}

$null = & $railway status --json 2>$null
if ($LASTEXITCODE -ne 0) {
    Write-Host "Creating the Railway project..." -ForegroundColor Cyan
    & $railway init --name "inboxpilot-ai" --json | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "Could not create the Railway project."
    }
}
else {
    Write-Host "Using the existing linked Railway project." -ForegroundColor Green
}

$servicesJson = & $railway service list --json
if ($LASTEXITCODE -ne 0) {
    throw "Could not read the Railway services."
}
$servicesText = $servicesJson -join "`n"

if ($servicesText -notmatch ('(?i)"name"\s*:\s*"' + [regex]::Escape($mysqlService) + '"')) {
    Write-Host "Adding MySQL..." -ForegroundColor Cyan
    & $railway add --database mysql --json | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "Could not add the MySQL service."
    }
}
else {
    Write-Host "Using the existing MySQL service." -ForegroundColor Green
}

if ($servicesText -notmatch ('(?i)"name"\s*:\s*"' + [regex]::Escape($appService) + '"')) {
    Write-Host "Creating the InboxPilot application service..." -ForegroundColor Cyan
    & $railway add --service $appService --json | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "Could not create the application service."
    }
}
else {
    Write-Host "Using the existing InboxPilot application service." -ForegroundColor Green
}

Write-Host "Reading the public web address..." -ForegroundColor Cyan
$domainJson = & $railway domain list --service $appService --json
$domainMatch = [regex]::Match(($domainJson -join "`n"), '(?i)[a-z0-9-]+\.(?:up\.)?railway\.app')
if (-not $domainMatch.Success) {
    Write-Host "Creating the public web address..." -ForegroundColor Cyan
    $domainJson = & $railway domain --service $appService --port 8080 --json
    if ($LASTEXITCODE -ne 0) {
        throw "Could not create the public Railway address."
    }
    $domainMatch = [regex]::Match(($domainJson -join "`n"), '(?i)[a-z0-9-]+\.(?:up\.)?railway\.app')
}
$publicDomain = if ($domainMatch.Success) { $domainMatch.Value } else { $null }

Write-Host "Configuring MySQL and the production website..." -ForegroundColor Cyan
$variables = @(
    'DB_URL=jdbc:mysql://${{MySQL.MYSQLHOST}}:${{MySQL.MYSQLPORT}}/${{MySQL.MYSQLDATABASE}}?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC',
    'DB_USERNAME=${{MySQL.MYSQLUSER}}',
    'DB_PASSWORD=${{MySQL.MYSQLPASSWORD}}',
    "GOOGLE_CLIENT_ID=$googleClientId",
    'FRONTEND_URL=https://${{RAILWAY_PUBLIC_DOMAIN}}',
    'GOOGLE_REDIRECT_URI=https://${{RAILWAY_PUBLIC_DOMAIN}}/api/auth/google/callback',
    'SESSION_COOKIE_SECURE=true'
)

foreach ($variable in $variables) {
    $separator = $variable.IndexOf('=')
    $key = $variable.Substring(0, $separator)
    $value = $variable.Substring($separator + 1)
    $value | & $railway variable set $key --stdin --service $appService --skip-deploys | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "Could not configure the $key application variable."
    }
}

Write-Host "Paste the Google Client Secret when prompted." -ForegroundColor Yellow
Write-Host "It will stay hidden and will be sent directly to Railway." -ForegroundColor Yellow
$secureSecret = Read-Host "Google Client Secret" -AsSecureString
$secretPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureSecret)
try {
    $plainSecret = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($secretPointer)
    if ([string]::IsNullOrWhiteSpace($plainSecret)) {
        throw "The Google Client Secret cannot be empty."
    }

    $plainSecret | & $railway variable set GOOGLE_CLIENT_SECRET --stdin --service $appService --skip-deploys | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "Could not save the Google Client Secret."
    }
}
finally {
    if ($secretPointer -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($secretPointer)
    }
    $plainSecret = $null
    $secureSecret = $null
}

Write-Host "Uploading and deploying InboxPilot..." -ForegroundColor Cyan
& $railway up --service $appService --detach --yes --message "Initial InboxPilot deployment"
if ($LASTEXITCODE -ne 0) {
    throw "Railway could not start the deployment."
}

if (-not $publicDomain) {
    $domainsJson = & $railway domain list --service $appService --json
    if ($LASTEXITCODE -eq 0) {
        $domains = $domainsJson | ConvertFrom-Json
        $firstDomain = @($domains)[0]
        if ($firstDomain.domain) { $publicDomain = $firstDomain.domain }
        elseif ($firstDomain.url) { $publicDomain = $firstDomain.url }
        if ($publicDomain) {
            $publicDomain = $publicDomain -replace '^https?://', '' -replace '/$', ''
        }
    }
}

Write-Host "" 
Write-Host "Deployment started successfully." -ForegroundColor Green
if ($publicDomain) {
    Write-Host "Website: https://$publicDomain" -ForegroundColor Green
    Write-Host "Google redirect URI: https://$publicDomain/api/auth/google/callback" -ForegroundColor Green
}
Write-Host "Railway may need several minutes to build and start the application." -ForegroundColor Yellow
Write-Host "Keep this window open and send the final output to Codex." -ForegroundColor Yellow
