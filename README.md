# Flutter Dev Cleanup Scripts

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

A collection of bash scripts to help Flutter & Dart developers reclaim dozens of gigabytes of disk space by cleaning up build artifacts, managing SDK versions, and analyzing project repositories.

**➡️ Read the full story: [Flutter Stole 48GB from My MacBook (And How I Got It Back)](https://bwnyasse.dev/posts/30-flutter-storage-cleanup/)**

---

## The Problem

As a Flutter developer, you know the pain:
- Dozens of `build/` folders eating up gigabytes.
- Multiple Flutter versions installed via `FVM` for "just in case" scenarios.
- A collection of Dart SDKs from `DVM`.
- Old, forgotten project clones gathering digital dust.

Before I knew it, **48GB** of my SSD had vanished. These scripts are how I got it back.

## Key Features

- ✅ **Safe & Interactive:** Scripts ask for confirmation before deleting anything.
- 📊 **Detailed Analysis:** Get a clear picture of what's taking up space before you clean.
- ⚙️ **Configurable:** Easily define which SDK versions to keep.
- 📂 **Smart Detection:** Identifies Flutter projects and even analyzes nested repositories in organizational folders.
- 🎨 **Color-Coded Output:** Quickly spot large files, old projects, and modified repos.

## The Scripts

- `flutter_build_cleaner.sh`: Finds and deletes `build/` folders from your Flutter projects.
- `fvm_cleaner.sh`: Manages your Flutter SDK versions installed via FVM.
- `dvm_cleaner.sh`: Manages your Dart SDK versions installed via DVM.
- `project_analyzer.sh`: Analyzes your code directories to find old, large, or uncommitted projects.

## 🚀 Quick Start

### 1. Installation

```bash
# Clone the repository
git clone https://github.com/bwnyasse/flutter-dev-cleanup-scripts.git
cd flutter-dev-cleanup-scripts

# Make the scripts executable
chmod +x *.sh
```

### 2. Usage Examples

```bash
# Analyze all your project directories for old or large repos
./project_analyzer.sh

# List only the projects that are candidates for cleanup (>6 months old)
./project_analyzer.sh --old

# List all FVM-installed Flutter versions and see which will be removed
./fvm_cleaner.sh --list

# Run the interactive FVM cleanup
./fvm_cleaner.sh --clean 
# (Note: --clean is the default action)

# Instantly delete all Flutter build folders (use with caution!)
./flutter_build_cleaner.sh --all
```

## Configuration

To prevent accidental deletion of important SDK versions, you can configure which versions to keep by editing the `KEEP_VERSIONS` array at the top of `fvm_cleaner.sh` and `dvm_cleaner.sh`.

**Example from `fvm_cleaner.sh`:**
```bash
# Versions to keep (customize as needed)
KEEP_VERSIONS=(
    "master"
    "stable" 
    "beta"
    "3.32.6"
    "3.32.4"
    "3.29.0"
)
```

## Contributing

Contributions, issues, and feature requests are welcome! Feel free to check the [issues page](https://github.com/bwnyasse/flutter-dev-cleanup-scripts/issues).

## License

This project is [MIT](https://opensource.org/licenses/MIT) licensed.
