#!/bin/bash

# Colors for display
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Versions to keep (customize as needed)
KEEP_VERSIONS=(
    "master"
    "stable" 
    "beta"
    "3.32.6"
    "3.32.4"
    "3.29.0"
)

# Function to get the FVM cache directory
get_fvm_cache_dir() {
    local cache_dir=$(fvm list 2>/dev/null | grep "Cache Directory:" | awk '{print $3}')
    
    if [ -n "$cache_dir" ] && [ -d "$cache_dir" ]; then
        echo "$cache_dir"
    else
        # Default fallback directory
        echo "$HOME/fvm/versions"
    fi
}

# Function to check if a version should be kept
should_keep_version() {
    local version="$1"
    for keep in "${KEEP_VERSIONS[@]}"; do
        if [ "$version" = "$keep" ]; then
            return 0  # Keep
        fi
    done
    return 1  # Remove
}

# Function to calculate directory size
get_directory_size() {
    local dir="$1"
    if [ -d "$dir" ]; then
        du -sm "$dir" 2>/dev/null | cut -f1
    else
        echo "0"
    fi
}

# Function to list installed FVM versions
list_fvm_versions() {
    echo -e "${BLUE}=== Installed FVM Flutter Versions ===${NC}"
    echo ""
    
    local cache_dir=$(get_fvm_cache_dir)
    echo -e "Cache Directory: ${CYAN}$cache_dir${NC}"
    echo ""
    
    if [ ! -d "$cache_dir" ]; then
        echo -e "${RED}FVM cache directory not found!${NC}"
        return 1
    fi
    
    local total_size=0
    local keep_size=0
    local remove_size=0
    local keep_count=0
    local remove_count=0
    
    local global_version=$(fvm list 2>/dev/null | grep "(global)" | awk '{print $1}')
    
    echo -e "${GRAY}Format: [Size] Version - Status${NC}"
    echo ""
    
    for version_dir in "$cache_dir"/*; do
        if [ -d "$version_dir" ]; then
            local version=$(basename "$version_dir")
            local size_mb=$(get_directory_size "$version_dir")
            total_size=$((total_size + size_mb))
            
            local size_color="$GREEN"
            if [ "$size_mb" -gt 1000 ]; then
                size_color="$RED"
            elif [ "$size_mb" -gt 500 ]; then
                size_color="$YELLOW"
            fi
            
            local status=""
            local status_color=""
            
            if should_keep_version "$version"; then
                status="KEEP"
                status_color="$GREEN"
                keep_size=$((keep_size + size_mb))
                keep_count=$((keep_count + 1))
            else
                status="REMOVE"
                status_color="$RED"
                remove_size=$((remove_size + size_mb))
                remove_count=$((remove_count + 1))
            fi
            
            if [ "$version" = "$global_version" ]; then
                status="${status} (global)"
            fi
            
            printf "${size_color}[%4sM]${NC} %-20s ${status_color}%s${NC}\n" "$size_mb" "$version" "$status"
        fi
    done
    
    echo ""
    echo -e "${BLUE}=== Summary ===${NC}"
    echo -e "  ${GREEN}To Keep: $keep_count versions (${keep_size}MB)${NC}"
    echo -e "  ${RED}To Remove: $remove_count versions (${remove_size}MB)${NC}"
    echo -e "  ${CYAN}Total: $((keep_count + remove_count)) versions (${total_size}MB)${NC}"
    echo ""
    local remove_size_gb=$(echo "scale=1; $remove_size/1024" | bc -l 2>/dev/null || echo "$((remove_size/1024))")
    echo -e "  ${YELLOW}Potential space to be freed: ${remove_size}MB (~${remove_size_gb}GB)${NC}"
}

# Function to clean up FVM versions
cleanup_fvm_versions() {
    echo -e "${BLUE}=== Cleaning up FVM Flutter Versions ===${NC}"
    echo ""
    
    local cache_dir=$(get_fvm_cache_dir)
    
    if [ ! -d "$cache_dir" ]; then
        echo -e "${RED}FVM cache directory not found!${NC}"
        return 1
    fi
    
    echo -e "${YELLOW}The following versions will be deleted:${NC}"
    local versions_to_remove=()
    local total_to_remove=0
    
    for version_dir in "$cache_dir"/*; do
        if [ -d "$version_dir" ]; then
            local version=$(basename "$version_dir")
            if ! should_keep_version "$version"; then
                local size_mb=$(get_directory_size "$version_dir")
                total_to_remove=$((total_to_remove + size_mb))
                versions_to_remove+=("$version_dir")
                printf "  ${RED}%-20s (%sM)${NC}\n" "$version" "$size_mb"
            fi
        fi
    done
    
    if [ ${#versions_to_remove[@]} -eq 0 ]; then
        echo -e "${GREEN}No versions to remove. All installed versions are in the keep list.${NC}"
        return 0
    fi
    
    echo ""
    local total_gb=$(echo "scale=1; $total_to_remove/1024" | bc -l 2>/dev/null || echo "$((total_to_remove/1024))")
    echo -e "${YELLOW}Total space to be freed: ${total_to_remove}MB (~${total_gb}GB)${NC}"
    echo ""
    
    echo -e "${RED}WARNING: This will permanently delete these Flutter versions!${NC}"
    echo -e "${YELLOW}Versions to keep: ${KEEP_VERSIONS[*]}${NC}"
    echo ""
    read -p "Confirm deletion? (yes/no): " confirm
    
    if [[ "$confirm" != "yes" && "$confirm" != "y" ]]; then
        echo "Cancelled."
        return 0
    fi
    
    echo ""
    echo -e "${BLUE}Deletion in progress...${NC}"
    
    local deleted_count=0
    local freed_space=0
    
    for version_dir in "${versions_to_remove[@]}"; do
        local version=$(basename "$version_dir")
        local size_mb=$(get_directory_size "$version_dir")
        
        echo -e "Deleting ${YELLOW}$version${NC}..."
        
        if rm -rf "$version_dir" 2>/dev/null; then
            deleted_count=$((deleted_count + 1))
            freed_space=$((freed_space + size_mb))
            echo -e "  ${GREEN}✓ $version deleted (${size_mb}MB)${NC}"
        else
            echo -e "  ${RED}✗ Error deleting $version${NC}"
        fi
    done
    
    echo ""
    echo -e "${GREEN}=== Cleanup Complete ===${NC}"
    echo -e "${GREEN}✓ $deleted_count versions deleted${NC}"
    freed_gb=$(echo "scale=1; $freed_space/1024" | bc -l 2>/dev/null || echo "$((freed_space/1024))")
    echo -e "${GREEN}✓ Space freed: ${freed_space}MB (~${freed_gb}GB)${NC}"
    echo ""
    echo -e "${BLUE}Kept versions:${NC}"
    for version in "${KEEP_VERSIONS[@]}"; do
        echo -e "  ${GREEN}✓ $version${NC}"
    done
}

# Function to check FVM configuration
check_fvm_config() {
    echo -e "${BLUE}=== Checking FVM Configuration ===${NC}"
    echo ""
    
    if ! command -v fvm >/dev/null 2>&1; then
        echo -e "${RED}FVM is not installed or not in your PATH${NC}"
        return 1
    fi
    
    echo -e "${GREEN}✓ FVM is installed${NC}"
    
    local global_version=$(fvm list 2>/dev/null | grep "(global)" | awk '{print $1}')
    if [ -n "$global_version" ]; then
        echo -e "${GREEN}✓ Global version: $global_version${NC}"
    else
        echo -e "${YELLOW}⚠ No global version set${NC}"
    fi
    
    local cache_dir=$(get_fvm_cache_dir)
    if [ -d "$cache_dir" ]; then
        echo -e "${GREEN}✓ Cache directory: $cache_dir${NC}"
        local total_versions=$(find "$cache_dir" -maxdepth 1 -type d | wc -l)
        total_versions=$((total_versions - 1))
        echo -e "${GREEN}✓ Installed versions: $total_versions${NC}"
    else
        echo -e "${RED}✗ Cache directory not found: $cache_dir${NC}"
    fi
    
    echo ""
}

# Function to show the list of versions to keep
show_keep_list() {
    echo -e "${BLUE}=== Versions configured to be kept ===${NC}"
    echo ""
    for version in "${KEEP_VERSIONS[@]}"; do
        echo -e "  ${GREEN}✓ $version${NC}"
    done
    echo ""
    echo -e "${GRAY}To change this list, edit the KEEP_VERSIONS variable in the script.${NC}"
}

# Function to display help
show_help() {
    echo -e "${BLUE}FVM Flutter Cleaner${NC}"
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -l, --list      Lists all installed versions and their status"
    echo "  -c, --clean     Starts the cleanup process (default)"
    echo "  -k, --keep      Shows the list of versions configured to be kept"
    echo "  -s, --status    Checks the FVM configuration"
    echo "  -h, --help      Displays this help message"
    echo ""
    echo "Examples:"
    echo "  $0              # Start the cleanup"
    echo "  $0 -l           # List versions"
    echo "  $0 -s           # Check FVM config"
    echo ""
}

# Main entry point
main() {
    case "${1:-}" in
        -l|--list)
            list_fvm_versions
            ;;
        -c|--clean|"")
            check_fvm_config
            echo ""
            list_fvm_versions
            echo ""
            cleanup_fvm_versions
            ;;
        -k|--keep)
            show_keep_list
            ;;
        -s|--status)
            check_fvm_config
            ;;
        -h|--help)
            show_help
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            show_help
            exit 1
            ;;
    esac
}

main "$@"