"""Select the newest iPhone runtime within the active iOS SDK major version."""
import json
import sys

devices = json.load(sys.stdin)["devices"]
major = int(sys.argv[1].split(".")[0])
ios = [(tuple(int(t) for t in key.split("iOS-")[-1].split("-")), rows)
       for key, rows in devices.items() if f"iOS-{major}-" in key]
for _, rows in sorted(ios, key=lambda group: group[0], reverse=True):
    phones = [device for device in rows if device["name"].startswith("iPhone")]
    if phones:
        choice = next((p for p in phones if p["name"].endswith(" Pro")), phones[0])
        print(choice["udid"])
        break
else:
    sys.exit("Install an iOS Simulator runtime with an iPhone first.")
