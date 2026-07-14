import json

en_file = r'lib\l10n\app_en.arb'
ur_file = r'lib\l10n\app_ur.arb'

new_keys = {
    "clearBtn": "Clear",
    "inWord": "In",
    "outWord": "Out",
    "cashIn": "Cash In",
    "cashOut": "Cash Out",
    "cashWord": "Cash"
}

new_keys_ur = {
    "clearBtn": "صاف کریں",
    "inWord": "آمد",
    "outWord": "اخراج",
    "cashIn": "کیش آمد",
    "cashOut": "کیش اخراج",
    "cashWord": "کیش"
}

with open(en_file, 'r', encoding='utf-8') as f:
    en_data = json.load(f)

for k, v in new_keys.items():
    if k not in en_data:
        en_data[k] = v

with open(en_file, 'w', encoding='utf-8') as f:
    json.dump(en_data, f, indent=2, ensure_ascii=False)


with open(ur_file, 'r', encoding='utf-8') as f:
    ur_data = json.load(f)

for k, v in new_keys_ur.items():
    if k not in ur_data:
        ur_data[k] = v

with open(ur_file, 'w', encoding='utf-8') as f:
    json.dump(ur_data, f, indent=2, ensure_ascii=False)

print("Added Cash Book keys successfully!")
