import json
import os

# Determine path relative to this script location (utils/format_map.py)
# map.json is at ../assets/images/map.json
script_dir = os.path.dirname(os.path.abspath(__file__))
project_root = os.path.dirname(script_dir)
target_file = os.path.join(project_root, 'assets', 'images', 'map.json')

try:
    with open(target_file, 'r', encoding='utf-8') as f:
        data = json.load(f)

    # Extract dimensions
    width = data['width']
    height = data['height']
    # Locate the tile layer
    layers = data['layers']
    tile_layer = next((l for l in layers if l['type'] == 'tilelayer'), None)

    if not tile_layer:
        print("No tile layer found")
        exit(1)

    tile_data = tile_layer['data']

    # Create the custom string for data
    formatted_rows = []
    for y in range(height):
        start = y * width
        end = start + width
        row_items = tile_data[start:end]
        # Format: %2d
        row_str = ", ".join([f"{x:2d}" for x in row_items])
        formatted_rows.append(f"            {row_str}")

    # Join rows with comma and newline
    data_block_str = "[\n" + ",\n".join(formatted_rows) + "\n        ]"

    # Update the 'data' field to a placeholder
    tile_layer['data'] = "PLACEHOLDER_FOR_CUSTOM_DATA"

    # Dump to string
    json_str = json.dumps(data, indent=4)

    # Replace placeholder
    # "data": "PLACEHOLDER..." -> "data": [ ... ]
    final_json_str = json_str.replace('"PLACEHOLDER_FOR_CUSTOM_DATA"', data_block_str)

    # Write back to file
    with open(target_file, 'w', encoding='utf-8') as f:
        f.write(final_json_str)

    print(f"Formatted {target_file} successfully")

except Exception as e:
    print(f"Error: {e}")
    exit(1)
