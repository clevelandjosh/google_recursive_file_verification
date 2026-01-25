# google_drive_hash_script

A Google Apps Script that scans a Google Drive folder (recursively), collects file metadata and MD5 checksums (when available), and writes the results to a CSV file in your Google Drive in the folder being scanned.

---

## Quick summary
Run a small script in script.google.com, grant it permission, set the folder ID in the script (or use a specific folder ID), and run the starter function `startHashing()` to create a timestamped CSV in your Drive containing: path, filename, MIME type, MD5 hash (or `NOT_AVAILABLE`), and modification date.

---

## What this script does
- Recursively scans the chosen folder and subfolders in Google Drive.
- Collects file metadata:
  - `path` — full path from the scanned folder root
  - `name` — file name
  - `file_kind` — MIME type
  - `md5_value` — MD5 checksum (or `NOT_AVAILABLE`)
  - `modification_date` — ISO 8601 timestamp
- Saves results as a timestamped CSV in your Google Drive root.

What it does not do:
- It does not download file contents.
- It cannot produce hashes for Google Workspace native files (Docs, Sheets, Slides) — those do not provide MD5 checksums via the Drive API.

---

## Who this is for
- Non-technical users who want a simple, browser-based way to export file hashes and metadata.
- People who prefer not to install or run command-line tools.
- Anyone needing a CSV report of Drive files.

---

## Differences from the original command-line script
- Old (command-line) script:
  - Runs on your computer (bash).
  - Requires manually obtaining and storing an OAuth access token.
  - Uses curl and other command-line tools.
- New `google_drive_hash_script`:
  - Runs in your browser via Google Apps Script (script.google.com).
  - Uses Google’s built-in OAuth flow — no manual token handling.
  - Creates the CSV directly in your Google Drive.
  - Easier for non-technical users.

---

## Step-by-step: Use google_drive_hash_script (non-technical)
1. Open Google Apps Script
   - Visit https://script.google.com/ and sign in with the same Google account you use for Drive.
   - If you don't already see a script called "google_drive_hash_script", Click “New project”.

2. Paste the script
   - In the editor, delete any default code.
   - Copy the entire script from the “Script code” section in this README and paste it into the editor (it will become `Code.gs`).

3. Save and name the project
   - Click the save icon or press Ctrl/Cmd+S.
   - Give the project a clear name, e.g. `google_drive_hash_script`.
   - IMPORTANT: Edit the `PARENT_FOLDER_ID` constant near the top of the script and set it to the folder ID you want to scan (or to a specific folder ID for a subfolder). The script uses that value as the starting folder.

4. Authorize the script
   - In the editor, choose the function `startHashing` from the function dropdown.
   - Click the Run (▶) button.
   - A permission dialog will appear. Review and allow the script to access your Google Drive. This is required so it can read metadata and create the CSV.

5. Run the export
   - After granting permission, run `startHashing` (the same function) to begin the scan.
     - The script reads the `PARENT_FOLDER_ID` you set in the code, initializes state, and starts processing.
     - Processing may run in chunks. The function `processChunk()` is used internally and may be scheduled automatically by the script to resume until the entire folder tree is scanned.
   - The script creates a CSV file in your Drive root (or in the same folder as configured) with a filename beginning with `drive_hashes_` and including an ISO timestamp.

6. Open or download the CSV
   - Go to Google Drive and search for files named `drive_hashes_`.
   - Open or download the CSV.

7. Stopping or cancelling
   - To stop and clear the script state manually, run the function `cancelHashing()` from the function dropdown. This deletes saved state and any scheduled resume triggers.

---

## Optional example: scan only a single subfolder by ID
If you want to scan a single subfolder, set `PARENT_FOLDER_ID` in the script to that subfolder’s ID (do not rely on runtime prompts). Example:
1. Open the subfolder in Google Drive and copy its ID from the URL:
   `https://drive.google.com/drive/folders/1XyZ_Example_Subfolder_ID_Abc123`
   - Subfolder ID: `1XyZ_Example_Subfolder_ID_Abc123`
2. Edit the script and set `const PARENT_FOLDER_ID = "1XyZ_Example_Subfolder_ID_Abc123";`
3. Run `startHashing()` from the Apps Script editor.
4. The CSV will contain paths relative to that subfolder (e.g., `/SubfolderName/file.pdf`) and will only include files within that subfolder and its children.

This is useful when you only need to check a specific project folder instead of your entire drive.

---

Usage:
1. Replace `'FOLDER_ID_1'`, `'FOLDER_ID_2'`, ... with actual subfolder IDs you want to scan in this batch.
2. Optionally set `BATCH_LIMIT` small (e.g., 50–200) before running.
3. Run `startHashingForFolderList()` once. The script will process those folder entries (and their subfolders) in small chunks and schedule resumes as needed.

Method C — Manual "slice and run" approach
- If you prefer manual control: run the script separately for each subfolder by editing `PARENT_FOLDER_ID` to one subfolder at a time and calling `startHashing()` for each. This avoids large state and makes each CSV smaller—either use distinct CSV_BASENAME values per run or merge results later.
- Pros: Predictable per-subfolder results; easy to parallelize across accounts or projects.
- Cons: Manual overhead to change and run the script for every subfolder.

Monitoring and resuming
- The script logs progress (Logger.log). Check the execution logs in the Apps Script editor (View > Logs) to see "Chunk complete..." messages and the remaining queue length.
- The state is stored under the PropertiesService key defined by `PROP_KEY` (default: 'file_hashing_state'). If something goes wrong, you can inspect or modify that property manually via a small helper or by re-running `startHashing()` to reinitialize.
- To cancel a run and clear state, call `cancelHashing()`.

Notes about duplicates and processed set
- If the same file could appear in more than one of your chosen roots, enable `USE_PROCESSED_SET = true` to avoid duplicate rows. Beware that storing many processed IDs in PropertiesService can hit size limits. If you expect millions of files, consider using a Google Sheet or external store instead of PropertiesService.

---

## Output format
CSV columns (in order):
- `path` — full path from the scanned folder root (e.g., `/My Drive/Folder/Subfolder/file.pdf`)
- `name` — file name (e.g., `file.pdf`)
- `file_kind` — MIME type (e.g., `application/pdf`)
- `md5_value` — MD5 hash string or `NOT_AVAILABLE`
- `modification_date` — last modified timestamp in ISO 8601

Example CSV row:
"/My Drive/Images/photo.jpg","photo.jpg","image/jpeg","098f6bcd4621d373cade4e832627b4f6","2024-09-01T10:30:00.000Z"

---

## Script code (copy/paste into script.google.com -> Code.gs)
Copy the entire block below and paste it into the Apps Script editor. Once it is imported, save it as google_drive_hash_script.

```javascript
// google_drive_hash_script - Google Apps Script
// Paste into script.google.com and run exportDriveHashes()

// CONFIG
const PARENT_FOLDER_ID = "FOLDER_NAME_GOES_HERE"; // set your folder id
const CSV_BASENAME = 'FileHashes_progress_USE_UNIQUE_DATE_HERE.csv'; //change the name to something unique like by adding a timestamp for each run
const BATCH_LIMIT = 5000;            // max files processed per run (tune, currently set to max out at 5000)
const SAFE_MS = 240000;             // stop if elapsed > SAFE_MS (4 minutes)
const PROP_KEY = 'file_hashing_state'; // PropertiesService key for queue/state
const PROCESSED_KEY = 'file_hashing_processed_ids'; // optional processed IDs store
const USE_PROCESSED_SET = false;    // set true to enable duplicate avoidance (watch storage limits)

/**
 * Initialize state and start processing.
 * Run this once to begin (from the editor).
 */
function startHashing() {
  const props = PropertiesService.getScriptProperties();
  const parentFolder = DriveApp.getFolderById(PARENT_FOLDER_ID);
  const initialState = {
    queue: [ { id: PARENT_FOLDER_ID, path: parentFolder.getName() } ],
    csvFileId: null,
    running: true
  };
  props.setProperty(PROP_KEY, JSON.stringify(initialState));
  if (USE_PROCESSED_SET) {
    PropertiesService.getScriptProperties().setProperty(PROCESSED_KEY, JSON.stringify({}));
  }
  ensureCsvHeader(initialState);
  processChunk();
}

/**
 * Main chunk processor. Uses Drive API md5Checksum when present; falls back to computing MD5 locally.
 * Implements:
 *  - per-folder resumeAfterId cursor
 *  - graceful fallback if resume marker not found (won't stall)
 *  - optional processed-IDs set to avoid duplicates
 */
function processChunk() {
  const startTs = Date.now();
  const props = PropertiesService.getScriptProperties();
  const raw = props.getProperty(PROP_KEY);
  if (!raw) {
    Logger.log('No state found. Call startHashing() to initialize.');
    return;
  }
  const state = JSON.parse(raw);
  if (!state.running) {
    Logger.log('Processing already completed.');
    return;
  }

  ensureCsvHeader(state);

  // Load processed IDs if enabled
  let processedIds = {};
  if (USE_PROCESSED_SET) {
    const rawProcessed = props.getProperty(PROCESSED_KEY) || '{}';
    try { processedIds = JSON.parse(rawProcessed); } catch (e) { processedIds = {}; }
  }

  let processedThisRun = 0;
  const csvLines = [];

  while (state.queue.length > 0) {
    const folderEntry = state.queue.shift(); // {id, path, resumeAfterId?}
    let folder;
    try {
      folder = DriveApp.getFolderById(folderEntry.id);
    } catch (e) {
      Logger.log('Cannot open folder ' + folderEntry.id + ': ' + e.message);
      continue;
    }

    // Query files in this folder using Drive API to get md5Checksum metadata
    const q = `'${folderEntry.id}' in parents and trashed = false`;
    let pageToken = null;
    const resumeAfterId = folderEntry.resumeAfterId || null;
    let skipping = !!resumeAfterId;
    let foundMarker = !resumeAfterId; // if no marker, we already "found" it

    do {
      const list = Drive.Files.list({
        q: q,
        fields: 'nextPageToken, files(id, name, mimeType, md5Checksum)',
        maxResults: 1000,
        pageToken: pageToken
      });

      const files = list.files || [];
      for (let i = 0; i < files.length; i++) {
        const f = files[i];

        // If resuming within this folder, skip until we find the marker
        if (skipping) {
          if (f.id === resumeAfterId) {
            foundMarker = true;
            skipping = false; // found marker, resume with next file
            continue;         // skip the marker itself
          } else {
            continue; // still skipping
          }
        }

        // If processed set enabled and file already processed, skip
        if (USE_PROCESSED_SET && processedIds[f.id]) {
          continue;
        }

        try {
          let md5 = f.md5Checksum || null;
          if (!md5) {
            // Fallback: compute MD5 locally by downloading blob bytes
            // For Google-native files you may want to export to a specific format first.
            const fileObj = DriveApp.getFileById(f.id);
            const blob = fileObj.getBlob();
            const digest = Utilities.computeDigest(Utilities.DigestAlgorithm.MD5, blob.getBytes());
            md5 = digest.map(b => (b & 0xFF).toString(16).padStart(2, '0')).join('');
          }

          // CSV-safe escaping for name and path
          const nameEsc = f.name.includes(',') ? '"' + f.name.replace(/"/g, '""') + '"' : f.name;
          const pathEsc = folderEntry.path.includes(',') ? '"' + folderEntry.path.replace(/"/g, '""') + '"' : folderEntry.path;
          const mime = f.mimeType || '';
          csvLines.push([nameEsc, f.id, pathEsc, md5, mime].join(','));

          // Mark processed if enabled
          if (USE_PROCESSED_SET) {
            processedIds[f.id] = true;
          }
        } catch (e) {
          Logger.log('Error processing file ' + f.name + ' (' + f.id + '): ' + e.message);
        }

        processedThisRun++;
        // Check time and batch limits
        if (processedThisRun >= BATCH_LIMIT || (Date.now() - startTs) > SAFE_MS) {
          // Save resume state for this folder: set resumeAfterId to current file id
          folderEntry.resumeAfterId = f.id;
          state.queue.unshift(folderEntry); // put folder back at front to continue next run
          break;
        }
      } // end for files

      // If we hit limits, break out of paging loop
      if (processedThisRun >= BATCH_LIMIT || (Date.now() - startTs) > SAFE_MS) {
        break;
      }

      pageToken = list.nextPageToken;
    } while (pageToken);

    // If we had a resume marker but never found it in any page, handle gracefully:
    if (resumeAfterId && !foundMarker) {
      Logger.log('Resume marker ' + resumeAfterId + ' not found in folder ' + folderEntry.id + '. Continuing from start of folder.');
      // Clear resumeAfterId so next run processes from beginning of folder
      delete folderEntry.resumeAfterId;
      // We do NOT re-add the folderEntry here because we already processed pages; continue normally.
    }

    // Add subfolders to queue (so recursion is handled iteratively)
    try {
      const subFolders = folder.getFolders();
      while (subFolders.hasNext()) {
        const sf = subFolders.next();
        state.queue.push({ id: sf.getId(), path: folderEntry.path + '/' + sf.getName() });
      }
    } catch (e) {
      Logger.log('Error enumerating subfolders of ' + folderEntry.id + ': ' + e.message);
    }

    // If we hit limits, break outer loop to persist state and schedule resume
    if (processedThisRun >= BATCH_LIMIT || (Date.now() - startTs) > SAFE_MS) {
      break;
    }
  } // end queue loop

  // Append CSV lines to file if any
  if (csvLines.length > 0) {
    appendLinesToCsv(state.csvFileId, csvLines);
  }

  // Persist processed IDs if enabled (be mindful of size limits)
  if (USE_PROCESSED_SET) {
    try {
      props.setProperty(PROCESSED_KEY, JSON.stringify(processedIds));
    } catch (e) {
      Logger.log('Failed to persist processed IDs: ' + e.message);
      // If persistence fails due to size, consider disabling USE_PROCESSED_SET or using a Sheet.
    }
  }

  // Decide whether to continue or finish
  if (state.queue.length === 0) {
    state.running = false;
    props.setProperty(PROP_KEY, JSON.stringify(state));
    deleteResumeTriggers();
    Logger.log('Processing complete. CSV file id: ' + state.csvFileId);
    return;
  } else {
    props.setProperty(PROP_KEY, JSON.stringify(state));
    createResumeTrigger();
    Logger.log('Chunk complete. Processed ' + processedThisRun + ' files. Remaining queue length: ' + state.queue.length);
    return;
  }
}

/**
 * Ensure CSV exists in parent folder and set state.csvFileId if missing.
 */
function ensureCsvHeader(state) {
  if (state.csvFileId) {
    try {
      DriveApp.getFileById(state.csvFileId);
      return;
    } catch (e) {
      state.csvFileId = null;
    }
  }

  const parent = DriveApp.getFolderById(PARENT_FOLDER_ID);
  const files = parent.getFilesByName(CSV_BASENAME);
  if (files.hasNext()) {
    const f = files.next();
    state.csvFileId = f.getId();
  } else {
    const header = ['File Name','File ID','Path','MD5 Hash','MimeType'].join(',') + '\n';
    const f = parent.createFile(CSV_BASENAME, header, MimeType.CSV);
    state.csvFileId = f.getId();
  }
  PropertiesService.getScriptProperties().setProperty(PROP_KEY, JSON.stringify(state));
}

/**
 * Append lines to the CSV file by reading existing content and writing back with appended lines.
 * For very large CSVs consider switching to Google Sheets appendRow or Drive API streaming.
 */
function appendLinesToCsv(csvFileId, lines) {
  const file = DriveApp.getFileById(csvFileId);
  const existing = file.getBlob().getDataAsString();
  const newContent = existing + lines.join('\n') + '\n';
  file.setContent(newContent);
}

/**
 * Create a one-time time trigger to resume processing in ~1 minute.
 * Avoid duplicate triggers for processChunk.
 */
function createResumeTrigger() {
  const triggers = ScriptApp.getProjectTriggers();
  for (let i = 0; i < triggers.length; i++) {
    if (triggers[i].getHandlerFunction() === 'processChunk') {
      return;
    }
  }
  ScriptApp.newTrigger('processChunk').timeBased().after(60 * 1000).create();
}

/**
 * Delete any existing triggers for processChunk to avoid duplicates.
 */
function deleteResumeTriggers() {
  const triggers = ScriptApp.getProjectTriggers();
  for (let i = 0; i < triggers.length; i++) {
    if (triggers[i].getHandlerFunction() === 'processChunk') {
      ScriptApp.deleteTrigger(triggers[i]);
    }
  }
}

/**
 * Utility to stop processing and clear state (manual cancel).
 */
function cancelHashing() {
  PropertiesService.getScriptProperties().deleteProperty(PROP_KEY);
  PropertiesService.getScriptProperties().deleteProperty(PROCESSED_KEY);
  deleteResumeTriggers();
  Logger.log('Hashing cancelled and state cleared.');
}

```

---

## Troubleshooting
- Authorization prompt didn’t appear or access denied:
  - Run the script again and follow the prompts.
  - If you previously denied access, revoke the app in your Google Account security settings and run again.
- Script seems slow or stops:
  - Scanning a very large Drive can take time and may hit API quotas. Try scanning smaller folders.
  - If you hit a quota error, wait a few minutes and run again.
- CSV file not found:
  - Search your Drive for filenames beginning with `drive_hashes_`. The file is created in your Drive root.
- Folder ID not valid:
  - Double-check the ID from the Drive URL and ensure you have view access to that folder.
- To abort a running/resuming job: run `cancelHashing()` in the Apps Script editor.

---

## Security & privacy
- The script uses your Google account’s OAuth authorization — you explicitly grant it permission to read metadata and create files in your Drive.
- The script only reads file metadata (including MD5 when available); it does not download file contents.
- Do not share the CSV publicly if it contains sensitive file names or paths.
- You can review and revoke the script’s access in your Google Account -> Security -> Third-party apps with account access.

---

## Tips
- Scan one folder at a time for very large drives.
- If you need repeatable automated exports, consider adding a menu to a bound spreadsheet or setting a time-driven trigger (advanced).
- The CSV is quoted to handle filenames with commas or quotes.

---

## Limitations
- MD5 is only available for non-native Google files stored as blobs in Drive (not for Google Docs/Sheets/Slides).
- Google Apps Script runtime limits and Drive API quotas may limit very large or frequent scans.
- Page size is set to 1000 files per request; very large folders will use multiple API requests.

---

## License
This script is provided as-is. Use it at your own risk.
