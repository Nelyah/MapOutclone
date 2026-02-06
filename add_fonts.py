#!/usr/bin/env python3
import re

# Read the project file
with open('MapOutClone.xcodeproj/project.pbxproj', 'r') as f:
    content = f.read()

# Find the PBXFileSystemSynchronizedBuildFileExceptionSet for MapOutCloneUnitTests
# We need to add fonts folder to the exceptions so it's not auto-discovered
exception_section_pattern = r'(891987FB2F14390000DF8FCA.*?=\s*\{[^}]*membershipExceptions = \(\s*)(.*?)(\s*\);)'
match = re.search(exception_section_pattern, content, re.DOTALL)

if match:
    current_exceptions = match.group(2)
    # Add "Resources/fonts," to the exceptions if not already there
    if 'Resources/fonts' not in current_exceptions:
        new_exceptions = current_exceptions.rstrip() + '\n\t\t\t\t"Resources/fonts",'
        content = content[:match.start(2)] + new_exceptions + content[match.end(2):]
        print("✓ Added Resources/fonts to exception list")
    else:
        print("⚠ Resources/fonts already in exception list")
else:
    print("ERROR: Could not find exception section")
    exit(1)

# Write back
with open('MapOutClone.xcodeproj/project.pbxproj', 'w') as f:
    f.write(content)

print("✓ Fonts folder excluded from auto-discovery")
print("✓ Run script will copy fonts preserving directory structure")
