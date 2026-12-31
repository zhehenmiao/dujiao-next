param(
    [switch]$PushUpstreamBranch,
    [int]$Limit = 30
)

$ErrorActionPreference = "Stop"

Write-Host "==> Fetching upstream (dujiao-next/dujiao-next)..." -ForegroundColor Cyan
git fetch upstream main --tags
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "==> Updating local upstream-main branch to upstream/main..." -ForegroundColor Cyan
git branch -f upstream-main upstream/main
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

if ($PushUpstreamBranch) {
    Write-Host "==> Pushing upstream-main to origin..." -ForegroundColor Cyan
    git push origin upstream-main
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Host ""
Write-Host "==> Upstream commits not yet in current branch (latest $Limit):" -ForegroundColor Green
$commits = git log --no-merges --oneline --max-count=$Limit "HEAD..upstream/main"
if (-not $commits) {
    Write-Host "    Already up to date with upstream/main!" -ForegroundColor Yellow
} else {
    $commits | ForEach-Object { Write-Host "    $_" }
    Write-Host ""
    Write-Host "Selective apply examples:" -ForegroundColor Cyan
    Write-Host "  1) Inspect a commit:     git show <sha>"
    Write-Host "  2) Pick one commit:      git cherry-pick <sha>"
    Write-Host "  3) Pick a range:         git cherry-pick <old_sha>^..<new_sha>"
    Write-Host "  4) Full merge upstream:  git merge upstream/main"
}
