#!/usr/bin/env python3
from pbxproj import XcodeProject

# Load the project
project = XcodeProject.load('MapOutClone.xcodeproj/project.pbxproj')

# Add the fonts folder as a folder reference (create_groups=False)
# This creates a blue folder that preserves directory structure
try:
    result = project.add_folder(
        'MapOutClone/Resources/fonts',
        recursive=False,  # Don't recurse - treat as opaque folder
        create_groups=False,  # Create folder reference, not group
        target_name='MapOutClone'
    )
    print(f"✓ Added fonts folder as folder reference: {result}")

    # Save the project
    project.save()
    print("✓ Project saved successfully")

except Exception as e:
    print(f"Error: {e}")
    import traceback
    traceback.print_exc()
