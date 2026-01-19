# Google Drive Hash CSV Generator

A bash script that uses the Google Drive API to recursively scan folders and generate a CSV file containing file metadata and MD5 hashes **without downloading any files**.

## Features

- 📂 Recursively scans Google Drive folders
- 🔐 Retrieves MD5 hashes directly from Google Drive API (no file downloads)
- 📊 Exports to CSV format with full file paths
- ⚡ Fast - no bandwidth usage for file downloads
- 🔒 Secure - uses OAuth2 authentication
- 🚫 Automatically skips Google Workspace files (.gdoc, .gsheet, etc.)
- 🔄 Built-in retry logic for rate limiting and API errors

## Requirements

- macOS (tested on macOS)
- Bash 3.2+ (default macOS bash)
- `curl` (pre-installed on macOS)
- Python 3 (for URL encoding, pre-installed on modern macOS)
- Google account with access to Google Drive

## Setup

### 1. Obtain Google Drive API Access Token

Run the setup command to see detailed instructions:

```bash
./script_gdrive_api.sh --setup
```

**Recommended: Use OAuth Playground (Easiest)**

1. Visit: https://developers.google.com/oauthplayground/
2. Click the gear icon (⚙️) in top right
3. Under "Step 1", find "Drive API v3" and check:
   - ☑ `https://www.googleapis.com/auth/drive.readonly`
   - ☑ `https://www.googleapis.com/auth/drive.metadata.readonly`
4. Click "Authorize APIs"
5. Sign in and grant permissions
6. Click "Exchange authorization code for tokens"
7. Copy the "Access token" (starts with `ya29...`)
8. Save it:
   ```bash
   echo "ya29.YOUR_TOKEN_HERE" > ~/.gdrive_api_token
   chmod 600 ~/.gdrive_api_token
   ```

### 2. Make Script Executable

```bash
chmod +x script_gdrive_api.sh
```

## Usage

### Basic Usage

Scan a specific folder by ID:
```bash
./script_gdrive_api.sh <folder-id>
```

Scan your entire My Drive:
```bash
./script_gdrive_api.sh root
```

### Finding Folder IDs

1. Open Google Drive in your browser
2. Navigate to the desired folder
3. Copy the ID from the URL:
   ```
   https://drive.google.com/drive/folders/1A2B3C4D5E6F7G8H9I0J
                                           ^^^^^^^^^^^^^^^^^^^^
                                           This is the folder ID
   ```

### Command-Line Options

```bash
./script_gdrive_api.sh [OPTIONS] <folder-id>

OPTIONS:
  -h, --help              Show help message
  -v, --version           Show version information
  -o, --output FILE       Specify output CSV filename (default: file_metadata_with_hash.csv)
  -t, --token TOKEN       Provide OAuth access token directly
  -q, --quiet             Quiet mode - minimal output
  -f, --force             Force overwrite existing output file without prompting
  --setup                 Show detailed setup instructions
```

### Examples

**Scan a folder with custom output filename:**
```bash
./script_gdrive_api.sh -o my_hashes.csv 1A2B3C4D5E6F7G8H9I0J
```

**Provide token directly:**
```bash
./script_gdrive_api.sh -t "ya29.a0A..." 1A2B3C4D5E6F7G8H9I0J
```

**Quiet mode (minimal output):**
```bash
./script_gdrive_api.sh -q root
```

**Force overwrite without prompting:**
```bash
./script_gdrive_api.sh -f -o output.csv 1A2B3C4D5E6F7G8H9I0J
```

## Output Format

The script generates a CSV file with the following columns:

| Column              | Description                                    | Example                                  |
|---------------------|------------------------------------------------|------------------------------------------|
| `path`              | Full path from root folder                     | `/My Drive/Projects/file.pdf`            |
| `name`              | File name                                      | `file.pdf`                               |
| `file_kind`         | MIME type                                      | `application/pdf`                        |
| `md5_value`         | MD5 hash (or NOT_AVAILABLE)                   | `5d41402abc4b2a76b9719d911017c592`       |
| `modification_date` | Last modified timestamp (ISO 8601)             | `2024-10-14T15:52:17.000Z`               |

### Example Output

```csv
path,name,file_kind,md5_value,modification_date
"/My Drive/Documents/report.pdf","report.pdf","application/pdf","5d41402abc4b2a76b9719d911017c592","2024-10-14T15:52:17.000Z"
"/My Drive/Images/photo.jpg","photo.jpg","image/jpeg","098f6bcd4621d373cade4e832627b4f6","2024-09-01T10:30:00.000Z"
```

## How It Works

1. **Authentication**: Uses OAuth2 to authenticate with Google Drive API
2. **Folder Traversal**: Recursively scans the specified folder and all subfolders
3. **Metadata Retrieval**: Makes API calls to retrieve file metadata including MD5 hashes
4. **CSV Generation**: Writes data to a temporary file, then moves to final output
5. **Cleanup**: Automatically removes temporary files on exit

### What Gets Skipped

- Google Workspace files (`.gdoc`, `.gsheet`, `.gslides`, etc.) - these don't have MD5 hashes
- Files in Trash
- Files without read permissions

## Limitations

- **Hash Algorithm**: Only MD5 is available via Google Drive API v3 (SHA1 and SHA256 are not provided by Google)
- **Token Expiration**: Access tokens expire after ~1 hour. You'll need to get a new token when it expires
- **API Rate Limits**: Google limits API requests to ~1000 queries per 100 seconds (script has built-in retry logic)
- **No File Downloads**: Hashes are retrieved from API metadata only - files are never downloaded
- **Workspace Files**: Google Workspace native files (Docs, Sheets, Slides) don't have hashes and are skipped

## Troubleshooting

### "Invalid credentials" Error

Your token has expired (they last ~1 hour). Get a new token:
```bash
./script_gdrive_api.sh --setup
```

### "File not found" Error

- Verify the folder ID is correct
- Ensure you have read access to the folder
- Check that the folder hasn't been deleted or moved to Trash

### "Rate limit exceeded" Error

The script automatically retries with exponential backoff. If this persists:
- Wait a few minutes before trying again
- Reduce the scan scope (use a smaller folder)

### Port 8080 Already in Use

If you see errors about port 8080, kill any orphaned processes:
```bash
lsof -ti:8080 | xargs kill -9 2>/dev/null
```

### Script Hangs During Authorization

Press Ctrl+C to cancel, then kill any background processes:
```bash
pkill -f "script_gdrive_api.sh"
```

## Security Notes

⚠️ **Important Security Considerations:**

- Your access token grants read access to your Google Drive
- Keep `~/.gdrive_api_token` secure (it's automatically set to 600 permissions)
- Don't commit tokens to version control
- Tokens expire after ~1 hour (must be refreshed)
- For long-term use, implement OAuth refresh token flow

## Performance

- **Small folders** (< 100 files): Completes in seconds
- **Medium folders** (100-1000 files): 1-2 minutes
- **Large folders** (1000+ files): Several minutes depending on folder depth

The script makes one API call per file to retrieve complete metadata, so performance scales linearly with file count.

## Version History

### v1.0.0
- Initial release
- OAuth2 authentication via OAuth Playground
- Recursive folder scanning
- MD5 hash retrieval
- CSV export with full paths
- Automatic retry logic
- Google Workspace file detection and skipping

## License

This script is provided as-is for personal and commercial use.

## Support

For issues or questions:
1. Check the troubleshooting section above
2. Review the detailed help: `./script_gdrive_api.sh --help`
3. Check setup instructions: `./script_gdrive_api.sh --setup`

## Tips

- Use `-q` (quiet mode) when running in automated scripts
- Use `-f` (force) to skip overwrite prompts in automation
- Keep your token file secure and don't share it
- For large scans, consider scanning subfolders separately
- The CSV output is properly quoted and handles special characters in filenames
