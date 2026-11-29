# Compile the report into build/main.pdf.
#   .\build.ps1          build
#   .\build.ps1 -Clean   delete build/
# A local latexmk is used when there is one; otherwise the texlive/texlive Docker image.
param([switch]$Clean)

Set-Location $PSScriptRoot

if ($Clean) {
    if (Test-Path build) { Remove-Item -Recurse -Force build }
    Write-Host "build/ deleted"
    exit 0
}

if (Get-Command latexmk -ErrorAction SilentlyContinue) {
    latexmk main.tex
} elseif (Get-Command docker -ErrorAction SilentlyContinue) {
    docker run --rm -v "${PWD}:/doc" -w /doc texlive/texlive:latest latexmk main.tex
} else {
    Write-Error "Found neither latexmk nor docker: install TeX Live (or MiKTeX) or Docker Desktop."
    exit 1
}
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "PDF ready: build/main.pdf"
