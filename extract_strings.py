import os
import re

directories = [
    r'lib\presentation\screens\reports',
    r'lib\presentation\screens\settings'
]

strings = set()

for d in directories:
    for filename in os.listdir(d):
        if not filename.endswith('.dart'):
            continue
        path = os.path.join(d, filename)
        with open(path, 'r', encoding='utf-8') as f:
            content = f.read()
            
            # Find all Text('...') or Text("...")
            for match in re.findall(r"Text\(\s*['\"](.*?)['\"]", content):
                strings.add(match)
            
            # Find common parameter strings
            for match in re.findall(r"(?:label|title|hintText|text)\s*:\s*['\"](.*?)['\"]", content):
                strings.add(match)
                
            # Find string interpolations without variables like 'Total: '
            # (We won't capture everything perfectly but this is a good start)

with open('extracted_strings.txt', 'w', encoding='utf-8') as f:
    for s in sorted(strings):
        f.write(s + '\n')

print(f"Extracted {len(strings)} unique strings.")
