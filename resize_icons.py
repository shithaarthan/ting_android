#!/usr/bin/env python3
"""
Resize Android launcher icons by 1.5x
Requires Pillow: pip install Pillow
"""

from PIL import Image
import os

# Icon folders and their new sizes (1.5x of standard)
icon_configs = {
    "mipmap-mdpi": 72,      # 48 * 1.5
    "mipmap-hdpi": 108,     # 72 * 1.5
    "mipmap-xhdpi": 144,    # 96 * 1.5
    "mipmap-xxhdpi": 216,   # 144 * 1.5
    "mipmap-xxxhdpi": 288,  # 192 * 1.5
}

base_path = "android/app/src/main/res"

def resize_icon(folder_name, new_size):
    """Resize an icon in a specific folder"""
    folder_path = os.path.join(base_path, folder_name)
    icon_path = os.path.join(folder_path, "ic_launcher.png")
    
    if not os.path.exists(icon_path):
        print(f"[WARNING] Icon not found: {icon_path}")
        return False
    
    try:
        # Open and resize the image
        img = Image.open(icon_path)
        resized_img = img.resize((new_size, new_size), Image.Resampling.LANCZOS)
        
        # Save the resized image
        resized_img.save(icon_path, "PNG")
        print(f"[OK] Resized {folder_name}/ic_launcher.png to {new_size}x{new_size}")
        return True
    except Exception as e:
        print(f"[ERROR] Error resizing {icon_path}: {e}")
        return False

def main():
    print("Resizing Android launcher icons by 1.5x...\n")
    
    success_count = 0
    for folder_name, new_size in icon_configs.items():
        if resize_icon(folder_name, new_size):
            success_count += 1
    
    print(f"\n[SUCCESS] Resized {success_count}/{len(icon_configs)} icons successfully!")
    print("\nNote: You may need to rebuild the app for changes to take effect.")

if __name__ == "__main__":
    try:
        main()
    except ImportError:
        print("Error: Pillow is required. Install it with: pip install Pillow")
    except Exception as e:
        print(f"Error: {e}")

