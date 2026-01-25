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

---

## New: Google Apps Script version (easier, no command line — recommended for non-technical users)

This repository now includes a Google Apps Script version that performs the same task without using the command line. The Google Apps Script runs inside your Google account and creates a CSV file in your Drive with file paths, metadata, and MD5 hashes (where available).

If you are not comfortable with the command line, follow these simple steps to use the new Google Apps Script version.

1. Open the Google Apps Script editor:
   - Visit https://script.google.com/ and sign in with the same Google account you use for Drive.
   - Click "New project".

2. Create the script:
   - In the editor replace the default code with the script code provided below. (You can copy/paste the code.)

3. Give the script permissions:
   - Click the "Run" ▶️ button and follow the prompts to authorize the script.
   - You will be asked to allow the script to access your Google Drive. This is required so it can read file metadata and create the CSV file.

4. Run the script:
   - After authorization, run the function named `exportDriveHashes` from the dropdown and click Run.
   - When prompted, enter a folder ID (or type `root` to scan your entire My Drive). The script will scan that folder and its subfolders.

5. Find the output CSV:
   - When the script finishes it will create a CSV file in your Drive (at the top level) named like `drive_hashes_2024-10-14T15:52:17Z.csv`.
   - Download or open it from Google Drive.

Notes for non-technical users:
- A "folder ID" is the long string in a Drive folder's URL. Example: in
  `https://drive.google.com/drive/folders/1A2B3C4D5E6F7G8H9I0J` the folder ID is `1A2B3C4D5E6F7G8H9I0J`.
- If you choose `root` the script scans your entire My Drive — for very large drives this may take a long time.
- The script will skip Google Workspace native files (Docs/Sheets/Slides) because they don't have MD5 hashes.

Script code to paste into Apps Script (copy/paste entire block into Code.gs):

```javascript
// Simple Google Apps Script to export Drive file metadata and MD5 checksums to a CSV file.
// - Paste into script.google.com
// - Run exportDriveHashes()

function exportDriveHashes() {
  var ui = SpreadsheetApp.getUi();
  var input = Browser.inputBox('Enter folder ID to scan (or type root for My Drive):');
  if (!input || input == 'cancel') return;
  var folderId = input.trim();
  var token = ScriptApp.getOAuthToken();
  var rows = [['path','name','file_kind','md5_value','modification_date']];

  // Start with a friendly root name
  var rootName = (folderId === 'root') ? 'My Drive' : '';
  if (!rootName) {
    // Try to get folder name for nicer paths
    var folderMeta = getFileMetadata(folderId, token);
    rootName = folderMeta && folderMeta.name ? folderMeta.name : 'Folder';
  }

  scanFolder(folderId, '/' + rootName, token, rows);

  // Convert rows to CSV
  var csv = rows.map(function(r){
    return r.map(function(c){
      return '"' + String(c || '').replace(/"/g,'""') + '"';
    }).join(',');
  }).join('\n');

  // Save to Drive root
  DriveApp.createFile('drive_hashes_' + new Date().toISOString() + '.csv', csv, MimeType.PLAIN_TEXT);
  Browser.msgBox('CSV created in your Drive root. Search for files named "drive_hashes_"');
}

function scanFolder(folderId, currentPath, token, rows) {
  var pageToken = null;
  do {
    var q = encodeURIComponent("'" + folderId + "' in parents and trashed = false");
    var url = 'https://www.googleapis.com/drive/v3/files?pageSize=1000&fields=nextPageToken,files(id,name,mimeType,md5Checksum,modifiedTime)&q=' + q + (pageToken ? '&pageToken=' + pageToken : '');
    var res = UrlFetchApp.fetch(url, {headers: {Authorization: 'Bearer ' + token}, muteHttpExceptions: true});
    if (res.getResponseCode() !== 200) {
      Logger.log('Error fetching files: ' + res.getContentText());
      return;
    }
    var data = JSON.parse(res.getContentText());
    (data.files || []).forEach(function(f){
      if (f.mimeType === 'application/vnd.google-apps.folder') {
        scanFolder(f.id, currentPath + '/' + f.name, token, rows);
      } else {
        rows.push([currentPath + '/' + (f.name || ''), f.name || '', f.mimeType || '', f.md5Checksum || 'NOT_AVAILABLE', f.modifiedTime || '']);
      }
    });
    pageToken = data.nextPageToken;
  } while (pageToken);
}

function getFileMetadata(fileId, token) {
  try {
    var url = 'https://www.googleapis.com/drive/v3/files/' + encodeURIComponent(fileId) + '?fields=id,name';
    var res = UrlFetchApp.fetch(url, {headers: {Authorization: 'Bearer ' + token}});
    return JSON.parse(res.getContentText());
  } catch (e) { return null; }
}