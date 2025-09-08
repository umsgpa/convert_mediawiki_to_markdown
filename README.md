# MediaWiki to Markdown Converter (PowerShell)

A PowerShell port of Philip Ashlock's [mediawiki-to-markdown](https://github.com/philipashlock/mediawiki-to-markdown) converter, allowing you to convert MediaWiki XML exports to GitHub Flavored Markdown without requiring PHP.

## Overview

This PowerShell script converts MediaWiki XML export files into individual Markdown files using Pandoc. It preserves the wiki structure while converting the content to clean, readable Markdown format suitable for GitHub, GitLab, or other Markdown-based documentation systems.

This code was ported using **Vibe Coding** due to time constraints on a few tasks, then applied some manual fixes and changes. Avoiding installing PHP on my notebook.

## Features

- **Pure PowerShell Implementation** - No PHP dependency required
- **Batch Conversion** - Converts all pages from a MediaWiki XML export in one go
- **Flexible Output Formats** - Supports any Pandoc output format (defaults to GitHub Flavored Markdown)
- **Directory Structure Preservation** - Maintains wiki namespace/page hierarchy or flattens if preferred
- **Metadata Support** - Optional front matter with permalinks
- **Index Generation** - Automatically creates directory index files
- **Progress Tracking** - Visual progress bar during conversion
- **Safe Filename Handling** - Automatically sanitizes filenames for filesystem compatibility

## Requirements

- **PowerShell 5.1 or later** (Windows PowerShell or PowerShell Core)
- **Pandoc** - Must be installed and accessible from PATH
  - Download from: https://pandoc.org/installing.html
  - Verify installation: `pandoc --version`

## Installation

1. Download the script file `convert_mediawiki_to_markdown.ps1`
2. Ensure Pandoc is installed and in your system PATH
3. Make the script executable (if on Unix-like systems):
   ```bash
   chmod +x convert_mediawiki_to_markdown.ps1
   ```

## Usage

### Basic Usage

```powershell
./convert_mediawiki_to_markdown.ps1 -Filename "export.xml"
```

### Advanced Usage

```powershell
./convert_mediawiki_to_markdown.ps1 -Filename "export.xml" -Output "./converted" -Format "gfm" -AddMeta -Flatten -Indexes
```

### Parameters

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `-Filename` | String | **Yes** | - | Path to the MediaWiki XML export file |
| `-Output` | String | No | `./output` | Directory where converted files will be saved |
| `-Format` | String | No | `gfm` | Pandoc output format (gfm, markdown, html, etc.) |
| `-AddMeta` | Switch | No | False | Add YAML front matter with title and permalink |
| `-Flatten` | Switch | No | False | Save all files in a single directory |
| `-Indexes` | Switch | No | False | Generate README.md index files for directories |
| `-Help` | Switch | No | False | Display help information |

### Export MediaWiki Content

To get the XML file needed for conversion:

1. Go to your MediaWiki site's **Special:Export** page
2. Select the pages you want to export (or export all pages)
3. Check "Include only the current revision, not the full history"
4. Click "Export" to download the XML file

## Examples

### Convert with Default Settings
```powershell
./convert_mediawiki_to_markdown.ps1 -Filename "my-wiki-export.xml"
```
Creates Markdown files in `./output/` maintaining the original directory structure.

### Flatten Structure with Metadata
```powershell
./convert_mediawiki_to_markdown.ps1 -Filename "export.xml" -Output "./docs" -AddMeta -Flatten
```
Saves all files in `./docs/` directory with YAML front matter.

### Generate Documentation Site
```powershell
./convert_mediawiki_to_markdown.ps1 -Filename "export.xml" -Output "./wiki-docs" -Indexes -AddMeta
```
Creates a structured documentation site with index files and metadata.

### Convert to Different Format
```powershell
./convert_mediawiki_to_markdown.ps1 -Filename "export.xml" -Format "html" -Output "./html-docs"
```
Converts to HTML instead of Markdown.

## Output Structure

### With Directory Structure (Default)
```
output/
├── Main_Page.md
├── User/
│   ├── README.md (if -Indexes used)
│   ├── John_Doe.md
│   └── Jane_Smith.md
└── Project/
    ├── README.md (if -Indexes used)
    ├── Overview.md
    └── Documentation/
        ├── README.md (if -Indexes used)
        └── API_Guide.md
```

### Flattened Structure (-Flatten)
```
output/
├── Main_Page.md
├── User_John_Doe.md
├── User_Jane_Smith.md
├── Project_Overview.md
└── Project_Documentation_API_Guide.md
```

## Metadata Format

When using `-AddMeta`, each file gets YAML front matter:

```markdown
---
title: Page Title
permalink: /123/
---

# Page Content

Your converted markdown content here...
```

## Supported Pandoc Formats

The script supports any Pandoc output format:
- `gfm` - GitHub Flavored Markdown (default)
- `markdown` - Standard Markdown
- `html` - HTML
- `docx` - Microsoft Word
- `pdf` - PDF (requires LaTeX)
- And many more...

## Troubleshooting

### Pandoc Not Found
```
Error: Pandoc is required but not found in PATH
```
**Solution**: Install Pandoc from https://pandoc.org/ and ensure it's in your system PATH.

### Input File Not Found
```
Error: Input file 'export.xml' not found
```
**Solution**: Verify the XML file path is correct and the file exists.

### Conversion Warnings
```
Warning: Pandoc conversion failed for page: PageName
```
**Solution**: Some MediaWiki syntax may not convert perfectly. The original content will be preserved in these cases.

### Permission Errors
**Solution**: Ensure you have write permissions to the output directory.

## Differences from Original PHP Version

This PowerShell port includes several improvements:

- **Progress Bar**: Visual feedback during conversion
- **Better Error Handling**: More descriptive error messages
- **Cross-Platform**: Works on Windows, macOS, and Linux with PowerShell Core
- **Improved File Naming**: Better handling of special characters in filenames
- **Memory Efficiency**: Processes large exports without memory issues

## Contributing

This script is based on the excellent work by [Philip Ashlock](https://github.com/philipashlock/mediawiki-to-markdown). Contributions, bug reports, and feature requests are welcome.

## License

This project maintains the same license as the original mediawiki-to-markdown project.

## Credits

- **Original PHP Version**: [Philip Ashlock](https://github.com/philipashlock/mediawiki-to-markdown)
- **PowerShell Port**: Created using AI-assisted development with manual refinements
- **Pandoc**: The powerful document converter that makes this all possible

## Changelog

### Version 1.0
- Initial PowerShell port from PHP version
- Added progress bar and improved error handling
- Cross-platform PowerShell Core support
- Enhanced filename sanitization