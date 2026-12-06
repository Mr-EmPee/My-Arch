#!/bin/bash
set -euo pipefail

# Check if input file is provided
if [ -z "${1:-}" ]; then
    echo "Usage: $0 <path_to_mp4_file>"
    exit 1
fi

MP4_FILE="$1"
if [ ! -f "$MP4_FILE" ]; then
    echo "Input file does not exist: $MP4_FILE"
    exit 1
fi

WALLPAPER_DIR="$HOME/.wallpapers"
USER_WALLPAPER="$WALLPAPER_DIR/active.mp4"
THEME_DIR="/usr/share/sddm/themes/sddm-astronaut-theme"
BACKGROUND_DIR="$THEME_DIR/Backgrounds"
THEMES_DIR="$THEME_DIR/Themes"
BASE_CONF="$THEMES_DIR/astronaut.conf"
CUSTOM_CONF="$THEMES_DIR/custom.conf"
METADATA_FILE="$THEME_DIR/metadata.desktop"
SDDM_CONF_DIR="/etc/sddm.conf.d"
SDDM_THEME_CONF="$SDDM_CONF_DIR/theme.conf"

# Ensure required directories and config files exist
if [ ! -d "$BACKGROUND_DIR" ] || [ ! -f "$BASE_CONF" ] || [ ! -f "$METADATA_FILE" ]; then
    echo "Required directories or SDDM theme files do not exist."
    exit 1
fi

# Set user wallpaper (used by Hyprland wallpaper & lockscreen)
mkdir -p "$WALLPAPER_DIR"
if [ "$(realpath -m "$MP4_FILE")" != "$(realpath -m "$USER_WALLPAPER")" ]; then
    rm -f "$USER_WALLPAPER"
    cp "$MP4_FILE" "$USER_WALLPAPER"
fi

# Copy (do not symlink) into SDDM theme dir so the 'sddm' user can read it on boot
sudo rm -f "$BACKGROUND_DIR/active.mp4"
sudo install -m 644 "$MP4_FILE" "$BACKGROUND_DIR/active.mp4"

# Convert MP4 to PNG (first frame) for placeholder
sudo ffmpeg -y -i "$BACKGROUND_DIR/active.mp4" -vf "select=eq(n\,0)" -q:v 2 "$BACKGROUND_DIR/active.png"
sudo chmod 644 "$BACKGROUND_DIR/active.png"

# Copy base theme config and configure it in place
sudo install -m 644 "$BASE_CONF" "$CUSTOM_CONF"

SED_ARGS=(
    # General
    -e 's|^Font=.*|Font="pixelon"|'
    -e 's|^FontSize=.*|FontSize="12"|'
    -e 's|^DateFormat=.*|DateFormat="dddd d"|'

    # Background
    -e 's|^BackgroundPlaceholder=.*|BackgroundPlaceholder="Backgrounds/active.png"|'
    -e 's|^Background=.*|Background="Backgrounds/active.mp4"|'
    -e 's|^BackgroundSpeed=.*|BackgroundSpeed="1.0"|'

    # Colors
    -e 's|^HeaderTextColor=.*|HeaderTextColor="#b4d8ff"|'
    -e 's|^DateTextColor=.*|DateTextColor="#b4d8ff"|'
    -e 's|^TimeTextColor=.*|TimeTextColor="#b4d8ff"|'
    -e 's|^FormBackgroundColor=.*|FormBackgroundColor="#242455"|'
    -e 's|^BackgroundColor=.*|BackgroundColor="#242455"|'
    -e 's|^DimBackgroundColor=.*|DimBackgroundColor="#242455"|'
    -e 's|^LoginFieldBackgroundColor=.*|LoginFieldBackgroundColor="#111111"|'
    -e 's|^PasswordFieldBackgroundColor=.*|PasswordFieldBackgroundColor="#111111"|'
    -e 's|^LoginFieldTextColor=.*|LoginFieldTextColor="#b4d8ff"|'
    -e 's|^PasswordFieldTextColor=.*|PasswordFieldTextColor="#b4d8ff"|'
    -e 's|^UserIconColor=.*|UserIconColor="#b4d8ff"|'
    -e 's|^PasswordIconColor=.*|PasswordIconColor="#b4d8ff"|'
    -e 's|^WarningColor=.*|WarningColor="#b4d8ff"|'
    -e 's|^LoginButtonTextColor=.*|LoginButtonTextColor="#000055"|'
    -e 's|^LoginButtonBackgroundColor=.*|LoginButtonBackgroundColor="#b4d8ff"|'
    -e 's|^SystemButtonsIconsColor=.*|SystemButtonsIconsColor="#b4d8ff"|'
    -e 's|^SessionButtonTextColor=.*|SessionButtonTextColor="#b4d8ff"|'
    -e 's|^VirtualKeyboardButtonTextColor=.*|VirtualKeyboardButtonTextColor="#b4d8ff"|'
    -e 's|^DropdownTextColor=.*|DropdownTextColor="#000055"|'
    -e 's|^DropdownSelectedBackgroundColor=.*|DropdownSelectedBackgroundColor="#b4d8ff"|'
    -e 's|^DropdownBackgroundColor=.*|DropdownBackgroundColor="#90b4ff"|'
    -e 's|^HighlightTextColor=.*|HighlightTextColor="#000055"|'
    -e 's|^HighlightBackgroundColor=.*|HighlightBackgroundColor="#b4d8ff"|'
    -e 's|^HighlightBorderColor=.*|HighlightBorderColor="transparent"|'
    -e 's|^HoverUserIconColor=.*|HoverUserIconColor="#fcfcff"|'
    -e 's|^HoverPasswordIconColor=.*|HoverPasswordIconColor="#fcfcff"|'
    -e 's|^HoverSystemButtonsIconsColor=.*|HoverSystemButtonsIconsColor="#fcfcff"|'
    -e 's|^HoverSessionButtonTextColor=.*|HoverSessionButtonTextColor="#fcfcff"|'
    -e 's|^HoverVirtualKeyboardButtonTextColor=.*|HoverVirtualKeyboardButtonTextColor="#fcfcff"|'

    # Form
    -e 's|^BlurMax=.*|BlurMax="8"|'
    -e 's|^Blur=.*|Blur="2.0"|'
    -e 's|^HaveFormBackground=.*|HaveFormBackground="true"|'
    -e 's|^FormPosition=.*|FormPosition="left"|'

    # Virtual Keyboard
    -e 's|^VirtualKeyboardPosition=.*|VirtualKeyboardPosition="left"|'

    # Interface Behavior
    -e 's|^HideSystemButtons=.*|HideSystemButtons="true"|'
)

sudo sed -i "${SED_ARGS[@]}" "$CUSTOM_CONF"

# Point SDDM to the theme and its custom config
sudo mkdir -p "$SDDM_CONF_DIR"
printf '[Theme]\nCurrent=sddm-astronaut-theme\n' | sudo tee "$SDDM_THEME_CONF" > /dev/null
sudo sed -i 's|^ConfigFile=.*|ConfigFile=Themes/custom.conf|' "$METADATA_FILE"

echo "Wallpaper applied to lock-screen, login-screen, background"
