#!/bin/bash

# Colors for display
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to display help
show_help() {
    echo -e "${BLUE}Flutter Build Cleaner${NC}"
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -l, --list        Lists all found build/ directories"
    echo "  -s, --size        Displays the size of each build/ directory"
    echo "  -i, --interactive Interactive mode to choose which directories to delete"
    echo "  -a, --all         Deletes all build/ directories (WARNING!)"
    echo "  -h, --help        Displays this help message"
    echo ""
}

# Function to find all build directories
find_build_dirs() {
    echo -e "${BLUE}Searching for build/ directories in Flutter projects...${NC}"
    echo ""
    
    # Find all 'build' directories that contain typical Flutter files
    find . -type d -name "build" -exec sh -c '
        for dir; do
            parent_dir=$(dirname "$dir")
            if [ -f "$parent_dir/pubspec.yaml" ] || [ -f "$parent_dir/android/app/build.gradle" ]; then
                echo "$dir"
            fi
        done
    ' sh {} +
}

# Function to display the size of directories
show_sizes() {
    echo -e "${BLUE}Size of build/ directories:${NC}"
    echo ""
    
    total_size=0
    while IFS= read -r build_dir; do
        if [ -d "$build_dir" ]; then
            size=$(du -sh "$build_dir" 2>/dev/null | cut -f1)
            echo -e "${YELLOW}$size${NC} - $build_dir"
            
            # Calculate total size (approximate in MB)
            size_mb=$(du -sm "$build_dir" 2>/dev/null | cut -f1)
            total_size=$((total_size + size_mb))
        fi
    done < <(find_build_dirs)
    
    echo ""
    echo -e "${GREEN}Approximate total size: ${total_size}MB${NC}"
}

# Function for interactive cleanup mode
interactive_cleanup() {
    echo -e "${BLUE}Interactive Mode - Choose directories to delete${NC}"
    echo ""
    
    build_dirs=()
    while IFS= read -r build_dir; do
        if [ -d "$build_dir" ]; then
            build_dirs+=("$build_dir")
        fi
    done < <(find_build_dirs)
    
    if [ ${#build_dirs[@]} -eq 0 ]; then
        echo -e "${YELLOW}No build/ directories found.${NC}"
        return
    fi
    
    echo "Found directories:"
    for i in "${!build_dirs[@]}"; do
        size=$(du -sh "${build_dirs[$i]}" 2>/dev/null | cut -f1)
        echo -e "$((i+1)). ${YELLOW}$size${NC} - ${build_dirs[$i]}"
    done
    
    echo ""
    echo "Options:"
    echo "  - Numbers separated by spaces (e.g., 1 3 5)"
    echo "  - 'all' to select everything"
    echo "  - 'q' to quit"
    
    read -p "Your choice: " choice
    
    if [ "$choice" = "q" ]; then
        echo "Cancelled."
        return
    fi
    
    if [ "$choice" = "all" ]; then
        echo -e "${RED}Deleting all build/ directories...${NC}"
        for build_dir in "${build_dirs[@]}"; do
            echo "Deleting: $build_dir"
            rm -rf "$build_dir"
        done
        echo -e "${GREEN}Cleanup complete!${NC}"
        return
    fi
    
    # Process selected numbers
    for num in $choice; do
        if [[ "$num" =~ ^[0-9]+$ ]] && [ "$num" -ge 1 ] && [ "$num" -le ${#build_dirs[@]} ]; then
            index=$((num-1))
            echo "Deleting: ${build_dirs[$index]}"
            rm -rf "${build_dirs[$index]}"
        else
            echo -e "${RED}Invalid number: $num${NC}"
        fi
    done
    
    echo -e "${GREEN}Cleanup complete!${NC}"
}

# Function to delete all build directories
cleanup_all() {
    echo -e "${RED}WARNING: This action will delete ALL build/ directories!${NC}"
    read -p "Are you sure? (yes/no): " confirm
    
    if [ "$confirm" = "yes" ] || [ "$confirm" = "y" ]; then
        echo -e "${BLUE}Deletion in progress...${NC}"
        
        count=0
        while IFS= read -r build_dir; do
            if [ -d "$build_dir" ]; then
                echo "Deleting: $build_dir"
                rm -rf "$build_dir"
                count=$((count + 1))
            fi
        done < <(find_build_dirs)
        
        echo -e "${GREEN}$count directories deleted!${NC}"
    else
        echo "Cancelled."
    fi
}

# Main function
main() {
    case "${1:-}" in
        -l|--list)
            echo -e "${BLUE}List of found build/ directories:${NC}"
            echo ""
            find_build_dirs
            ;;
        -s|--size)
            show_sizes
            ;;
        -i|--interactive)
            interactive_cleanup
            ;;
        -a|--all)
            cleanup_all
            ;;
        -h|--help|"")
            show_help
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            show_help
            exit 1
            ;;
    esac
}

# Entry point
main "$@"