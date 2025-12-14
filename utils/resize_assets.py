import os
from PIL import Image

def resize_image(path, size):
    try:
        if not os.path.exists(path):
            print(f"File not found: {path}")
            return
        
        img = Image.open(path)
        img = img.resize(size, Image.Resampling.NEAREST)
        img.save(path)
        print(f"Resized {path} to {size}")
    except Exception as e:
        print(f"Error resizing {path}: {e}")

if __name__ == "__main__":
    assets = [
        "assets/images/grass.png",
        "assets/images/player.png"
    ]
    
    for asset in assets:
        resize_image(asset, (32, 32))
