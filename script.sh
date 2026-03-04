#!/bin/bash

# Complete script to download private GitHub repo, install dependencies, and launch server
# Repository: https://github.com/NilsDavid01/PrivateWebApp.git
if [ "$(id -u)" -eq 0 ]; then
    # Additional check to make sure it's actually root, not just sudo
    if [ -z "$SUDO_USER" ]; then
        echo "Error: This script cannot be run by the root user."
        echo "Please run this script as a regular user (sudo is allowed)."
        exit 1
    fi
fi

set -e  # Exit on error

REPO_NAME="PrivateWebApp"
REPO_URL="https://github.com/NilsDavid01/PrivateWebApp.git"
SERVER_SCRIPT="server.js"
TOKEN_FILE="$HOME/.github_token"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Print colored message
print_message() {
    echo -e "${2}${1}${NC}"
}

# Check if running as root for installations
check_sudo() {
    if [ "$EUID" -ne 0 ]; then 
        print_message "⚠️  Some commands may require sudo. You might be prompted for password." "$YELLOW"
    fi
}

# Install Node.js on Debian
install_nodejs() {
    print_message "📦 Installing Node.js on Debian..." "$YELLOW"
    
    # Update package list
    sudo apt update
    
    # Install prerequisites
    sudo apt install -y curl wget git build-essential
    
    # Check if Node.js is already installed
    if command -v node &> /dev/null; then
        print_message "✅ Node.js $(node --version) is already installed" "$GREEN"
        return 0
    fi
    
    # Install Node.js 18.x LTS from NodeSource
    print_message "Adding NodeSource repository..." "$YELLOW"
    curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
    
    # Install Node.js
    print_message "Installing Node.js..." "$YELLOW"
    sudo apt install -y nodejs
    
    # Verify installation
    if command -v node &> /dev/null; then
        print_message "✅ Node.js $(node --version) installed successfully" "$GREEN"
        print_message "✅ npm $(npm --version) installed successfully" "$GREEN"
    else
        print_message "❌ Node.js installation failed" "$RED"
        exit 1
    fi
}

# Install npm dependencies
install_dependencies() {
    local app_dir="$1"
    
    print_message "📦 Installing npm dependencies..." "$YELLOW"
    
    cd "$app_dir"
    
    # Check if package.json exists
    if [ ! -f "package.json" ]; then
        print_message "No package.json found. Creating one..." "$YELLOW"
        npm init -y
        
        # Install Express and common middleware
        print_message "Installing Express.js and common dependencies..." "$YELLOW"
        npm install express --save
        npm install body-parser cors dotenv --save
    else
        # Install from existing package.json
        print_message "Installing dependencies from package.json..." "$YELLOW"
        npm install
        
        # Check if Express is installed, if not install it
        if ! npm list express --depth=0 >/dev/null 2>&1; then
            print_message "Installing Express.js..." "$YELLOW"
            npm install express --save
        fi
    fi
    
    # Install nodemon as dev dependency for development
    print_message "Installing nodemon for development..." "$YELLOW"
    npm install --save-dev nodemon
    
    cd ..
    
    print_message "✅ All dependencies installed successfully" "$GREEN"
}

# Find the main server file
find_server_file() {
    local app_dir="$1"
    
    cd "$app_dir"
    
    # Look for server.js
    if [ -f "$SERVER_SCRIPT" ]; then
        echo "$SERVER_SCRIPT"
    else
        # Look for other common server file names
        for file in app.js index.js main.js server.ts app.ts; do
            if [ -f "$file" ]; then
                echo "$file"
                cd ..
                return 0
            fi
        done
        
        # Look for any js file that might be the server
        local js_files=$(find . -maxdepth 2 -name "*.js" -type f | grep -v "node_modules" | grep -v "test" | head -5)
        if [ -n "$js_files" ]; then
            print_message "Found these JavaScript files:" "$BLUE"
            echo "$js_files" | sed 's/^\.\///'
            echo ""
            read -p "Enter the server filename (e.g., server.js): " custom_script
            if [ -n "$custom_script" ]; then
                echo "$custom_script"
                cd ..
                return 0
            fi
        fi
    fi
    
    cd ..
    echo ""
}

# Detect port from server file
detect_port() {
    local app_dir="$1"
    local script_file="$2"
    
    cd "$app_dir"
    
    if [ -f "$script_file" ]; then
        # Look for common port patterns
        local port=$(grep -E "port.*[0-9]{4,5}" "$script_file" | grep -oE "[0-9]{4,5}" | head -1)
        if [ -n "$port" ]; then
            echo "$port"
        else
            echo "80"  # Default Express port
        fi
    else
        echo "80"
    fi
    
    cd ..
}

# Launch the server
launch_server() {
    local app_dir="$1"
    local script_file="$2"
    local port="$3"
    
    print_message "\n🚀 Launching web application..." "$GREEN"
    print_message "================================" "$BLUE"
    
    cd "$app_dir"
    
    if [ ! -f "$script_file" ]; then
        print_message "❌ Server file '$script_file' not found!" "$RED"
        exit 1
    fi
    
    print_message "📡 Starting server on port $port" "$BLUE"
    print_message "🌐 Application should be available at: http://localhost:$port" "$GREEN"
    print_message "📝 Press Ctrl+C to stop the server\n" "$YELLOW"
    
    # Run the server
    node "$script_file"
}

# Main script starts here
main() {
    clear
    print_message "╔════════════════════════════════════════╗" "$BLUE"
    print_message "║   GitHub WebApp Installer & Launcher   ║" "$BLUE"
    print_message "║   For Debian Linux with Express.js     ║" "$BLUE"
    print_message "╚════════════════════════════════════════╝" "$BLUE"
    echo ""
    
    # Check sudo access
    check_sudo
    
    # Install Node.js
    install_nodejs
    
    # Check for existing token
    if [ -f "$TOKEN_FILE" ]; then
        TOKEN=$(cat "$TOKEN_FILE")
        print_message "🔑 Using stored GitHub token" "$GREEN"
    else
        # Ask for token
        print_message "Please enter your GitHub Personal Access Token" "$YELLOW"
        echo -n "Token: "
        read -s TOKEN
        echo ""
        
        if [ -z "$TOKEN" ]; then
            print_message "❌ No token provided. Exiting." "$RED"
            exit 1
        fi
        
        # Option to save token
        echo ""
        echo -n "Save token for future use? (y/n): "
        read SAVE_TOKEN
        
        if [ "$SAVE_TOKEN" = "y" ] || [ "$SAVE_TOKEN" = "Y" ]; then
            echo "$TOKEN" > "$TOKEN_FILE"
            chmod 600 "$TOKEN_FILE"
            print_message "✅ Token saved to $TOKEN_FILE" "$GREEN"
            
            # Create alias in bashrc
            if ! grep -q "alias password=" ~/.bashrc 2>/dev/null; then
                echo "" >> ~/.bashrc
                echo "# GitHub token alias" >> ~/.bashrc
                echo "alias password='cat $TOKEN_FILE'" >> ~/.bashrc
                print_message "✅ Alias 'password' created in ~/.bashrc" "$GREEN"
                print_message "   Run 'source ~/.bashrc' to use it immediately" "$YELLOW"
            fi
        fi
    fi
    
    # Remove existing directory if present
    if [ -d "$REPO_NAME" ]; then
        print_message "\n📁 Removing existing $REPO_NAME directory..." "$YELLOW"
        rm -rf "$REPO_NAME"
    fi
    
    # Clone repository
    print_message "\n📥 Cloning private repository..." "$YELLOW"
    if git clone "https://oauth2:${TOKEN}@github.com/NilsDavid01/PrivateWebApp.git" "$REPO_NAME"; then
        print_message "✅ Repository cloned successfully!" "$GREEN"
        
        # Clean up remote URL (remove token)
        cd "$REPO_NAME"
        git remote set-url origin "$REPO_URL"
        cd ..
        print_message "🔒 Git remote URL cleaned up" "$GREEN"
    else
        print_message "❌ Failed to clone repository. Please check:" "$RED"
        print_message "   - Token is valid and has 'repo' scope" "$YELLOW"
        print_message "   - Repository exists and you have access" "$YELLOW"
        exit 1
    fi
    
    # Install dependencies
    install_dependencies "$REPO_NAME"
    
    # Find server file
    print_message "\n🔍 Looking for server file..." "$YELLOW"
    SERVER_FILE=$(find_server_file "$REPO_NAME")
    
    if [ -z "$SERVER_FILE" ]; then
        print_message "❌ Could not find server file automatically." "$RED"
        echo ""
        read -p "Please enter the server filename (e.g., app.js): " SERVER_FILE
        if [ -z "$SERVER_FILE" ]; then
            print_message "❌ No server file specified. Exiting." "$RED"
            exit 1
        fi
    fi
    
    print_message "✅ Using server file: $SERVER_FILE" "$GREEN"
    
    # Detect port
    PORT=$(detect_port "$REPO_NAME" "$SERVER_FILE")
    print_message "📡 Detected/Default port: $PORT" "$BLUE"
    
    # Create a simple .env file if it doesn't exist
    if [ ! -f "$REPO_NAME/.env" ]; then
        cat > "$REPO_NAME/.env" << EOF
PORT=$PORT
NODE_ENV=production
EOF
        print_message "✅ Created .env file with PORT=$PORT" "$GREEN"
    fi
    
    # Launch the server
    launch_server "$REPO_NAME" "$SERVER_FILE" "$PORT"
}

# Handle script interruption
cleanup() {
    print_message "\n\n👋 Shutting down server..." "$YELLOW"
    exit 0
}

trap cleanup SIGINT SIGTERM

# Run main function
main
