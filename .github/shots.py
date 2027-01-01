# 画面の写真を小さくして、ログに文字で出す (一時の枝だけ)。
import base64, json, os, subprocess
names = {}
for t in json.load(open("shots/manifest.json")):
    for a in t.get("attachments", []):
        names[a["exportedFileName"]] = a.get("suggestedHumanReadableName", "")
for f, n in sorted(names.items(), key=lambda x: x[1]):
    if n[:1].isdigit():
        out = "small/" + n.split("_")[0].replace(" ", "-") + ".jpg"
        subprocess.run(["sips", "-Z", "1560", "-s", "format", "jpeg", "-s", "formatOptions", "70", "shots/" + f, "--out", out], check=True, capture_output=True)
        b = base64.b64encode(open(out, "rb").read()).decode()
        print("SHOT-BEGIN " + os.path.basename(out))
        for i in range(0, len(b), 3000):
            print("SHOT " + b[i:i + 3000])
        print("SHOT-END")
