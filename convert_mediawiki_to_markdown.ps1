#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Convert MediaWiki pages to GitHub flavored Markdown

.DESCRIPTION
    This script converts MediaWiki XML export files to individual Markdown files.
    It parses the XML export and uses Pandoc to convert each page to Markdown format.
    Based on the original PHP version by Philip Ashlock.
    https://github.com/philipashlock/mediawiki-to-markdown/blob/master/convert.php

.PARAMETER Filename
    Location of the MediaWiki exported XML file to convert (Required)

.PARAMETER Output
    Location where converted files should be saved (Default: ./output)

.PARAMETER Format
    Output format for Pandoc conversion (Default: gfm)

.PARAMETER AddMeta
    Add permalink metadata to each file

.PARAMETER Flatten
    Save all pages in a single directory, flattening the structure

.PARAMETER Indexes
    Generate index files for directories

.PARAMETER Help
    Show help message

.EXAMPLE
    ./Convert-MediaWikiToMarkdown.ps1 -Filename "export.xml" -Output "./converted"

.EXAMPLE
    ./Convert-MediaWikiToMarkdown.ps1 -Filename "export.xml" -Output "./converted" -Format "gfm" -AddMeta -Flatten
#>

param(
    [Parameter(Mandatory=$true, HelpMessage="Path to MediaWiki XML export file")]
    [string]$Filename,
    
    [Parameter(HelpMessage="Output directory for converted files")]
    [string]$Output = "./output",
    
    [Parameter(HelpMessage="Pandoc output format")]
    [string]$Format = "gfm",
    
    [Parameter(HelpMessage="Add permalink metadata to files")]
    [switch]$AddMeta,
    
    [Parameter(HelpMessage="Flatten directory structure")]
    [switch]$Flatten,
    
    [Parameter(HelpMessage="Generate directory index files")]
    [switch]$Indexes,
    
    [Parameter(HelpMessage="Show help")]
    [switch]$Help
)

# Global variables
$script:namespaces = @{}
$script:pages = @()
$script:outputDir = ""
$script:totalPages = 0
$script:processedPages = 0

function Write-Help {
    Write-Host @"
MediaWiki to Markdown Converter (PowerShell Version)
===================================================

USAGE:
    ./Convert-MediaWikiToMarkdown.ps1 -Filename <path> [OPTIONS]

PARAMETERS:
    -Filename <path>    : Location of MediaWiki XML export file (Required)
    -Output <path>      : Output directory (Default: ./output)
    -Format <format>    : Pandoc output format (Default: gfm)
    -AddMeta           : Add permalink metadata
    -Flatten           : Flatten directory structure
    -Indexes           : Generate directory index files
    -Help              : Show this help

EXAMPLES:
    ./Convert-MediaWikiToMarkdown.ps1 -Filename "export.xml"
    ./Convert-MediaWikiToMarkdown.ps1 -Filename "export.xml" -Output "./converted" -AddMeta -Flatten

REQUIREMENTS:
    - PowerShell 5.1 or later
    - Pandoc (must be installed and in PATH)

"@
}

function Test-Requirements {
    # Check if Pandoc is available
    try {
        $pandocVersion = & pandoc --version 2>$null
        if ($LASTEXITCODE -ne 0) {
            throw "Pandoc not found"
        }

        Write-Host "Pandoc found: $($pandocVersion[0])" -ForegroundColor Green
    }
    catch {
        Write-Error "Pandoc is required but not found in PATH. Please install Pandoc from https://pandoc.org/"
        exit 1
    }
    
    # Check if input file exists
    if (-not (Test-Path $Filename)) {
        Write-Error "Input file '$Filename' not found."
        exit 1
    }
    

    Write-Host "Input file found: $Filename" -ForegroundColor Green
}

function Initialize-OutputDirectory {
    $script:outputDir = (Resolve-Path $Output -ErrorAction SilentlyContinue)
    if (-not $script:outputDir) {
        $script:outputDir = (New-Item -Path $Output -ItemType Directory -Force).FullName
    }
    
    if (-not (Test-Path $script:outputDir)) {
        New-Item -Path $script:outputDir -ItemType Directory -Force | Out-Null
    }
    
    Write-Host "Output directory: $script:outputDir" -ForegroundColor Green
}

function Read-MediaWikiXML {
    Write-Host "Reading MediaWiki XML export..." -ForegroundColor Yellow
    
    try {
        [xml]$xml = Get-Content -Path $Filename -Raw -Encoding UTF8
    }
    catch {
        Write-Error "Failed to read XML file: $_"
        exit 1
    }
    
    # Parse namespaces
    if ($xml.mediawiki.siteinfo.namespaces.namespace) {
        foreach ($ns in $xml.mediawiki.siteinfo.namespaces.namespace) {
            $key = if ($ns.key) { $ns.key } else { "0" }
            $name = if ($ns.'#text') { $ns.'#text' } else { "" }
            $script:namespaces[$key] = $name
        }
    }
    
    # Parse pages
    if ($xml.mediawiki.page) {
        $script:pages = @($xml.mediawiki.page)
        $script:totalPages = $script:pages.Count

        Write-Host "Found $($script:totalPages) pages to convert" -ForegroundColor Green
    }
    else {
        Write-Error "No pages found in XML export"
        exit 1
    }
}

function Get-SafeFilename {
    param([string]$filename)
    
    # Remove or replace invalid filename characters
    $invalid = [System.IO.Path]::GetInvalidFileNameChars() + @(':', '*', '?', '"', '<', '>', '|')
    $safe = $filename
    
    foreach ($char in $invalid) {
        $safe = $safe.Replace($char, '_')
    }
    
    # Replace multiple underscores with single
    $safe = $safe -replace '_+', '_'
    
    # Trim underscores from start/end
    $safe = $safe.Trim('_')
    
    # Ensure filename isn't empty
    if ([string]::IsNullOrWhiteSpace($safe)) {
        $safe = "unnamed"
    }
    
    return $safe
}

function Get-OutputPath {
    param([string]$title)
    
    if ($Flatten) {
        $safeName = Get-SafeFilename $title
        return Join-Path $script:outputDir "$safeName.md"
    }
    else {
        # Handle namespace/subdirectory structure
        $parts = $title -split '/', -1
        $filename = Get-SafeFilename $parts[-1]
        
        if ($parts.Length -gt 1) {
            $subdirs = $parts[0..($parts.Length-2)] | ForEach-Object { Get-SafeFilename $_ }
            $dirPath = Join-Path $script:outputDir ($subdirs -join [System.IO.Path]::DirectorySeparatorChar)
            
            if (-not (Test-Path $dirPath)) {
                New-Item -Path $dirPath -ItemType Directory -Force | Out-Null
            }
            
            return Join-Path $dirPath "$filename.md"
        }
        else {
            return Join-Path $script:outputDir "$filename.md"
        }
    }
}

function Convert-PageContent {
    param([string]$content, [string]$title)
    
    # Create temporary input file
    $tempInput = [System.IO.Path]::GetTempFileName()
    $tempOutput = [System.IO.Path]::GetTempFileName()
    
    try {
        # Write content to temp file with UTF-8 encoding
        $content | Out-File -FilePath $tempInput -Encoding UTF8 -NoNewline
        
        # Run Pandoc conversion
        $pandocArgs = @(
            "-f", "mediawiki"
            "-t", $Format
            "--wrap=none"
            $tempInput
            "-o", $tempOutput
        )
        
        & pandoc @pandocArgs 2>$null
        
        if ($LASTEXITCODE -ne 0) {
            Write-Warning "Pandoc conversion failed for page: $title"
            return $content
        }
        
        # Read converted content
        $converted = Get-Content -Path $tempOutput -Raw -Encoding UTF8
        
        if ([string]::IsNullOrEmpty($converted)) {
            return ""
        }
        
        return $converted
    }
    catch {
        Write-Warning "Error converting page '$title': $_"
        return $content
    }
    finally {
        # Cleanup temp files
        if (Test-Path $tempInput) { Remove-Item $tempInput -Force }
        if (Test-Path $tempOutput) { Remove-Item $tempOutput -Force }
    }
}

function Add-Metadata {
    param([string]$content, [string]$title, [string]$id)
    
    if (-not $AddMeta) {
        return $content
    }
    
    $metadata = @"
---
title: $title
permalink: /$id/
---

$content
"@
    
    return $metadata
}

function Write-ProgressBar {
    $percent = [math]::Round(($script:processedPages / $script:totalPages) * 100)
    $completed = "#" * [math]::Floor($percent / 2)
    $remaining = "_" * (50 - [math]::Floor($percent / 2))
    
    Write-Host "`r[$completed$remaining] $percent% ($script:processedPages/$script:totalPages)" -NoNewline -ForegroundColor Cyan
}

function Convert-Pages {
    Write-Host "Converting pages..." -ForegroundColor Yellow
    $script:processedPages = 0
    
    foreach ($page in $script:pages) {
        $title = $page.title
        $id = $page.id
        
        # Get the latest revision
        $revision = if ($page.revision -is [array]) { 
            $page.revision[-1] 
        } else { 
            $page.revision 
        }
        
        if (-not $revision -or -not $revision.text.'#text') {
            Write-Warning "Skipping page '$title' - no content found"
            $script:processedPages++
            Write-ProgressBar
            continue
        }
        
        $content = $revision.text.'#text'
        
        # Convert content using Pandoc
        $converted = Convert-PageContent -content $content -title $title
        
        # Add metadata if requested
        $final = Add-Metadata -content $converted -title $title -id $id
        
        # Determine output path
        $outputPath = Get-OutputPath -title $title
        
        # Write file
        try {
            $final | Out-File -FilePath $outputPath -Encoding UTF8 -NoNewline
        }
        catch {
            Write-Warning "Failed to write file '$outputPath': $_"
        }
        
        $script:processedPages++
        Write-ProgressBar
    }
    
    Write-Host "" # New line after progress bar
    Write-Host "Conversion complete! $script:processedPages files created." -ForegroundColor Green
}

function New-IndexFiles {
    if (-not $Indexes -or $Flatten) {
        return
    }
    
    Write-Host "Generating index files..." -ForegroundColor Yellow
    
    # Get all directories in output
    $dirs = Get-ChildItem -Path $script:outputDir -Directory -Recurse
    
    foreach ($dir in $dirs) {
        $indexPath = Join-Path $dir.FullName "README.md"
     ##  $relativePath = $dir.FullName.Substring($script:outputDir.Length + 1)
        
        $indexContent = "# $($dir.Name)`n`n"
        
        # List markdown files in directory
        $mdFiles = Get-ChildItem -Path $dir.FullName -Filter "*.md" | Where-Object { $_.Name -ne "README.md" }
        
        if ($mdFiles) {
            $indexContent += "## Pages`n`n"
            foreach ($file in $mdFiles) {
                $name = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
                $indexContent += "- [$name](./$($file.Name))`n"
            }
        }
        
        # List subdirectories
        $subDirs = Get-ChildItem -Path $dir.FullName -Directory
        if ($subDirs) {
            $indexContent += "`n## Subdirectories`n`n"
            foreach ($subDir in $subDirs) {
                $indexContent += "- [$($subDir.Name)](./$($subDir.Name)/)`n"
            }
        }
        
        $indexContent | Out-File -FilePath $indexPath -Encoding UTF8 -NoNewline
    }
    
    Write-Host "Index files generated." -ForegroundColor Green
}

function Main {
    
    if ($Help -or $Filename -eq "help") {
        Write-Help
        exit 0
    }
    
    Write-Host "MediaWiki to Markdown Converter (PowerShell)" -ForegroundColor Cyan
    Write-Host "=============================================" -ForegroundColor Cyan
    
    Test-Requirements
    Initialize-OutputDirectory
    Read-MediaWikiXML
    Convert-Pages
    New-IndexFiles
    

    Write-Host "All done! Files saved to: $script:outputDir" -ForegroundColor Green
}

# Run main function
Main