#!/usr/bin/env python3
from pbxproj import XcodeProject

# Load the project
project = XcodeProject.load('MapOutClone.xcodeproj/project.pbxproj')

# The fonts folder already exists as a file reference (8933A1CD2F24F16F00CD61EC)
# We need to add it to the Resources build phase

# Find the fonts file reference
fonts_ref = None
for obj_id, obj in project.objects.items():
    if hasattr(obj, 'path') and obj.path == 'fonts':
        fonts_ref = obj_id
        print(f"Found fonts reference: {obj_id}")
        break

if not fonts_ref:
    print("ERROR: Could not find fonts file reference")
    exit(1)

# Add the fonts folder to the MapOutClone target's Resources build phase
try:
    # This creates a PBXBuildFile and adds it to Resources phase
    build_file = project.add_file_to_build_phase(
        file_ref=fonts_ref,
        phase_name='Resources',
        target_name='MapOutClone'
    )
    print(f"✓ Added fonts to Resources build phase: {build_file}")

    project.save()
    print("✓ Project saved")

except Exception as e:
    print(f"Error: {e}")
    import traceback
    traceback.print_exc()
